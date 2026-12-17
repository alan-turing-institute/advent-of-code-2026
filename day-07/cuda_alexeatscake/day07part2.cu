#include <cstdio> 
#include <vector>
#include <fstream>  // For file I/O
#include <iostream>  // For console output
#include <unordered_map>  // For mapping strings to unique IDs
#include <algorithm>  // Sort
#include <cstdint>  // For flags
#include <random>  // For random number generation
// CUDA headers
#include <thrust/device_ptr.h>  // For device pointers
#include <thrust/reduce.h>  // For summing on device
#include <curand.h>  // link with -lcurand
#include <curand_kernel.h>  // For random number generation on device


std::mt19937 rng(std::random_device{}());  // Random number generator
// std::mt19937 rng(42);  // Fixed seed for reproducibility

// Macro to check for CUDA errors
#define CUDA_CHECK(call)  \
    do {  \
        cudaError_t err = (call);  \
        if (err != cudaSuccess) {  \
            std::cerr << "CUDA error at " << __FILE__ << ":"  \
                      << __LINE__ << ": "  \
                      << cudaGetErrorString(err) << std::endl;  \
            exit(1);  \
        }  \
    } while (0)

template <typename T>
T* to_device(const std::vector<T>& v) {
    T* d_ptr;
    size_t bytes = v.size() * sizeof(T);
    CUDA_CHECK(cudaMalloc(&d_ptr, bytes));
    CUDA_CHECK(cudaMemcpy(d_ptr, v.data(), bytes, cudaMemcpyHostToDevice));
    return d_ptr;
}


// Set up a mapping from strings to unique integer IDs
std::unordered_map<std::string, int> all_ids;
std::vector<std::string> names;
// Function to get a unique ID for a given string
int get_id(const std::string& s) {
    auto it = all_ids.find(s);
    if (it != all_ids.end()) return it->second;
    int new_id = names.size();
    all_ids[s] = new_id;
    names.push_back(s);
    return new_id;
}

struct Instruct {
    char type;
    int xval, yval;
    int loc1, loc2, loc3;
    int il_idx;
};

__global__ void instructions_energy_kernel(
    const Instruct* instructions,
    int num_instructions,
    const float* original_xyvals,
    const float* ref_xyvals,
    int instruc_per_loc,
    float* intermediate_energy
) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (idx >= num_instructions) return; // Out of bounds

    Instruct instr = instructions[idx];

    int loc1 = instr.loc1;
    float x_val = ref_xyvals[loc1 * 2];
    float y_val = ref_xyvals[loc1 * 2 + 1];

    float x_diff = 0.0f;
    float y_diff = 0.0f;

    if (instr.type == 'a') {
        // AT instruction
        x_diff = instr.xval - x_val;
        y_diff = instr.yval - y_val;
    } else if (instr.type == 'f') {
        // FROM instruction
        int loc2 = instr.loc2;
        x_diff = original_xyvals[loc2 * 2] + instr.xval - x_val;
        y_diff = original_xyvals[loc2 * 2 + 1] + instr.yval - y_val;
    } else if (instr.type == 'b') {
        // BETWEEN instruction
        int loc2 = instr.loc2;
        int loc3 = instr.loc3;
        x_diff = (
            original_xyvals[loc2 * 2] + original_xyvals[loc3 * 2]
        ) / 2 - x_val;
        y_diff = (
            original_xyvals[loc2 * 2 + 1] + original_xyvals[loc3 * 2 + 1]
        ) / 2 - y_val;
    }   else if (instr.type == 'j') {
        // JUMP instruction
        int loc2 = instr.loc2;
        int loc3 = instr.loc3;
        x_diff = original_xyvals[loc2 * 2] + (
            original_xyvals[loc2 * 2] - original_xyvals[loc3 * 2]
        ) - x_val;
        y_diff = original_xyvals[loc2 * 2 + 1] + (
            original_xyvals[loc2 * 2 + 1] - original_xyvals[loc3 * 2 + 1]
        ) - y_val;
    } else {
        // Unknown instruction type
        return;
    }
    // Provides the squared energy
    intermediate_energy[loc1 * instruc_per_loc + instr.il_idx] = (
        x_diff * x_diff + y_diff * y_diff
    );
}

__global__ void collate_energy_kernel(
    const float* intermediate_energy,
    int instruc_per_loc,
    int num_locations,
    float* total_energy
) {
    int loc_idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (loc_idx >= num_locations) return; // Out of bounds

    float sum_energy = 0.0f;
    for (int i = 0; i < instruc_per_loc; ++i) {
        sum_energy += intermediate_energy[loc_idx * instruc_per_loc + i];
    }
    total_energy[loc_idx] = sum_energy;
}


__global__ void setup_rng_kernel(
    curandState* states,
    unsigned long seed,
    int num_locations
) {
    int loc_idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (loc_idx >= num_locations) return; // Out of bounds
    curand_init(seed, loc_idx, 0, &states[loc_idx]);
}


__global__ void update_pos_energy_kernel(
    float* original_xyvals,
    float* new_xyvals,
    float* original_energy,
    float* new_energy,
    float* hop_sizes,
    int num_locations,
    float temperature,
    float max_hop_size,
    float min_hop_size,
    curandState* states
) {
    int loc_idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (loc_idx >= num_locations) return; // Out of bounds

    curandState local = states[loc_idx];

    bool accept_move = false;
    if (new_energy[loc_idx] < original_energy[loc_idx]) {
        accept_move = true;
    } else {
        float p_accept = expf(
            (original_energy[loc_idx] - new_energy[loc_idx]) / temperature
        );
        accept_move = curand_uniform(&local) < p_accept;
    }

    // Update positions and hop sizes based on acceptance
    if (accept_move) {
        original_xyvals[loc_idx * 2] = new_xyvals[loc_idx * 2];
        original_xyvals[loc_idx * 2 + 1] = new_xyvals[loc_idx * 2 + 1];
        hop_sizes[loc_idx] *= 1.05f; // Increase hop size slightly
    } else {
        hop_sizes[loc_idx] *= 0.95f; // Decrease hop size slightly
    }

    // Generate new positions based on the updated hop sizes
    new_xyvals[loc_idx * 2] = (
        original_xyvals[loc_idx * 2] + curand_normal(&local) * hop_sizes[loc_idx]
    );
    new_xyvals[loc_idx * 2 + 1] = (
        original_xyvals[loc_idx * 2 + 1] + curand_normal(&local) * hop_sizes[loc_idx]
    );

    // Clamp hop sizes to be within the specified range
    if (hop_sizes[loc_idx] > max_hop_size) hop_sizes[loc_idx] = max_hop_size;
    if (hop_sizes[loc_idx] < min_hop_size) hop_sizes[loc_idx] = min_hop_size;

    // Save the updated state back to global memory
    states[loc_idx] = local;
}

int main(int argc, char **argv) {
    // check if the input file is provided as an argument
    if (argc < 2) {
        std::cerr << "Usage: " << argv[0] << " <input_file>" << std::endl;
        return 1;
    }

    // Open the input file
    std::ifstream file(argv[1]);
    if (!file) {
        std::cerr << "Error opening file: " << argv[1] << std::endl;
        return 1;
    }

    /*
    There are 3 options for each instruction:
    1. An AT instruction with gives the location
    'a' - LOC1 is at xval,yval
    2. A FROM instruction with gives the relative location
    'f' - LOC1 is xval,yval from LOC2
    3. A BETWEEN instruction with gives two locations
    'b' - LOC1 is between LOC2 and LOC3

    To make the instructions symmetric we all so need a jump
    4. A JUMP instruction that is the counterpart of the between instruction
    'j' - LOC1 is from LOC2 and as LOC2 is from LOC3
    */

    std::vector<Instruct> instructions;
    std::string line;

    while (std::getline(file, line)) {
        if (line.empty()) continue;  // Skip empty lines

        Instruct instr, other_instr;
        
        if (line.find(" is at ") != std::string::npos) {
            auto at_pos = line.find(" is at ");
            auto comma = line.find(',');

            instr.type  = 'a';
            instr.loc1  = get_id(line.substr(0, at_pos));
            instr.xval  = std::stoi(line.substr(at_pos + 7, comma - (at_pos + 7)));
            instr.yval  = std::stoi(line.substr(comma + 1));
            instr.loc2  = -1;  // Not used
            instr.loc3  = -1;  // Not used
        } else if (line.find(" from ") != std::string::npos ) {
            // FROM instruction
            auto is_pos = line.find(" is ");
            auto comma_pos = line.find(',', is_pos);
            auto from_pos = line.find(" from ");

            instr.type = 'f';
            instr.loc1 = get_id(line.substr(0, is_pos));
            instr.loc2 = get_id(line.substr(from_pos + 6));
            instr.loc3 = -1;  // Not used
            instr.xval = std::stoi(
                line.substr(is_pos + 4, comma_pos - (is_pos + 4))
            );
            instr.yval = std::stoi(
                line.substr(comma_pos + 1, from_pos - (comma_pos + 1))
            );
            instr.loc3 = -1;  // Not used
        
        } else if (line.find("is between") != std::string::npos) {
            // BETWEEN instruction
            auto be_pos = line.find(" is between ");
            auto and_pos = line.find(" and ");

            instr.type = 'b';
            instr.loc1 = get_id(line.substr(0, be_pos));
            instr.loc2 = get_id(line.substr(be_pos + 12, and_pos - (be_pos + 12)));
            instr.loc3 = get_id(line.substr(and_pos + 5));
            instr.xval = 0;  // Not used
            instr.yval = 0;  // Not used
        } else {
            std::cerr << "Unknown instruction format: " << line << std::endl;
            return 1;
        }

        // Add the instruction to the vector
        instructions.push_back(instr);
        if (instr.type == 'a') {
            // There is no other verion
        } else if (instr.type == 'f') {
            other_instr = instr;
            other_instr.loc1 = instr.loc2;
            other_instr.loc2 = instr.loc1;
            other_instr.xval = -instr.xval;
            other_instr.yval = -instr.yval;
            instructions.push_back(other_instr);
        } else if (instr.type == 'b') {
            other_instr = instr;
            other_instr.type = 'j';
            other_instr.loc1 = instr.loc2;
            other_instr.loc2 = instr.loc1;
            instructions.push_back(other_instr);
            other_instr = instr;
            other_instr.type = 'j';
            other_instr.loc1 = instr.loc3;
            other_instr.loc2 = instr.loc1;
            other_instr.loc3 = instr.loc2;
            instructions.push_back(other_instr);
        } else {
            std::cerr << "Unknown instruction type: " << instr.type << std::endl;
            return 1;
        }
    }

    std::cout << "Read " << instructions.size() << " instructions." << std::endl;

    std::cout << "First 5 instructions:" << std::endl;
    for (int i=0; i < 5; ++i) {
        std::cout << "Instruction " << i << ": Type: " << instructions[i].type
                  << ", loc1: " << instructions[i].loc1
                  << ", loc2: " << instructions[i].loc2
                  << ", loc3: " << instructions[i].loc3
                  << ", xval: " << instructions[i].xval
                  << ", yval: " << instructions[i].yval
                  << std::endl;
    }
    std::cout << "Total unique locations: " << names.size() << std::endl << std::endl;

    // Sorting speeds up the GPU work
    std::stable_sort(
        instructions.begin(),
        instructions.end(),
        [](const Instruct& a, const Instruct& b) { return a.type < b.type; }
    );

    auto it = all_ids.find("SHOVEL");
    if (it == all_ids.end()) {
        std::cerr << "Target location SHOVEL not found." << std::endl;
        return 1;
    }
    const int shovel_id = it->second;

    it = all_ids.find("X");
    if (it == all_ids.end()) {
        std::cerr << "Target location X not found." << std::endl;
        return 1;
    }
    const int cross_id = it->second;

    int total_locations = names.size();
    int total_instructions = instructions.size();

    // This will hold the scores for each instruction per location
    // The il_idx is so the value can be added in parallel without race conditions
    std::vector<int> count_instruc_per_loc(total_locations, 0);
    int max_instruc_per_loc = 0;
    for (auto& instr : instructions) {
        instr.il_idx = count_instruc_per_loc[instr.loc1];
        count_instruc_per_loc[instr.loc1]++;
        if (count_instruc_per_loc[instr.loc1] > max_instruc_per_loc) {
            max_instruc_per_loc = count_instruc_per_loc[instr.loc1];
        }
    }
    std::cout << "Total instructions: " << total_instructions << std::endl;
    std::cout << "Total locations: " << total_locations << std::endl;
    std::cout << "Max instructions per location: " << max_instruc_per_loc << std::endl;  
    
    // This allows to build an instruction/location table
    std::vector<float> intermediate_energy(total_locations * max_instruc_per_loc, 0.0f);

    // Get the box to place the points in
    float min_x = std::numeric_limits<float>::max();
    float max_x = std::numeric_limits<float>::lowest();
    float min_y = std::numeric_limits<float>::max();
    float max_y = std::numeric_limits<float>::lowest();
    for (const auto& instr : instructions) {
        if (instr.type == 'a') {
            min_x = std::min(min_x, static_cast<float>(instr.xval));
            max_x = std::max(max_x, static_cast<float>(instr.xval));
            min_y = std::min(min_y, static_cast<float>(instr.yval));
            max_y = std::max(max_y, static_cast<float>(instr.yval));
        }
    }
    std::cout << "X range: [" << min_x << ", " << max_x << "]" << std::endl;
    std::cout << "Y range: [" << min_y << ", " << max_y << "]" << std::endl;
    std::uniform_real_distribution<float> dist_x(min_x, max_x);
    std::uniform_real_distribution<float> dist_y(min_y, max_y);
    // Build some original values
    std::vector<float> original_xyvals(total_locations * 2);
    std::vector<float> new_xyvals(total_locations * 2);
    for (int i = 0; i < total_locations; ++i) {
        original_xyvals[i * 2] = dist_x(rng);
        original_xyvals[i * 2 + 1] = dist_y(rng);
        new_xyvals[i * 2] = original_xyvals[i * 2];
        new_xyvals[i * 2 + 1] = original_xyvals[i * 2 + 1];
    }


    // Add some energy place holders
    std::vector<float> original_energy(total_locations, 0.0f);
    std::vector<float> new_energy(total_locations, 0.0f);
    
    // Need a hop size for each point
    float initial_hop_size = std::max(max_x - min_x, max_y - min_y) / 10.0f;
    std::vector<float> hop_sizes(total_locations, initial_hop_size);

    float min_hop_size = 0.05f;
    float max_hop_size = initial_hop_size * 10.0f;
    float temperature = 1.0f;

    // Copy data to device
    Instruct *d_instructions = to_device(instructions);
    float *d_original_xyvals = to_device(original_xyvals);
    float *d_new_xyvals = to_device(new_xyvals);
    float *d_original_energy = to_device(original_energy);
    float *d_new_energy = to_device(new_energy);
    float *d_hop_sizes = to_device(hop_sizes);
    float *d_intermediate_energy = to_device(intermediate_energy);

    thrust::device_ptr<float> t_intermediate_energy = thrust::device_pointer_cast(
        d_intermediate_energy
    );

    const int INTRUC_BLOCK_SIZE = 64;
    const int INTRUC_NUM_BLOCKS = 
        (total_instructions + INTRUC_BLOCK_SIZE - 1) / INTRUC_BLOCK_SIZE;
    const int LOC_BLOCK_SIZE = 512;
    const int LOC_NUM_BLOCKS = 
        (total_locations + LOC_BLOCK_SIZE - 1) / LOC_BLOCK_SIZE;

    // Do one pass of the energy calculation to set the temperature
    instructions_energy_kernel<<<INTRUC_NUM_BLOCKS, INTRUC_BLOCK_SIZE>>>(
        d_instructions,
        total_instructions,
        d_original_xyvals,
        d_new_xyvals,
        max_instruc_per_loc,
        d_intermediate_energy
    );
    CUDA_CHECK(cudaGetLastError());
    CUDA_CHECK(cudaDeviceSynchronize());
    double avg_energy = thrust::reduce(
        t_intermediate_energy,
        t_intermediate_energy + total_locations * max_instruc_per_loc,
        0.0,
        thrust::plus<double>()
    ) / (total_locations);
    temperature = static_cast<float>(avg_energy) / 10000.0f;

    std::cout << "Initial average energy: " << avg_energy << std::endl;

    curandState* d_states;
    CUDA_CHECK(cudaMalloc(&d_states, total_locations * sizeof(curandState)));
    setup_rng_kernel<<<LOC_NUM_BLOCKS, LOC_BLOCK_SIZE>>>(d_states, 42, total_locations);
    CUDA_CHECK(cudaGetLastError());
    CUDA_CHECK(cudaDeviceSynchronize());

    float cross_x, cross_y;

    for (int iter = 0; iter < 50000000; ++iter) {
        if (temperature < 0.0001f) {

        } else {
            temperature *= 0.999999f;  // Cool down
        }


        // calculate the energy for the original positions
        instructions_energy_kernel<<<INTRUC_NUM_BLOCKS, INTRUC_BLOCK_SIZE>>>(
            d_instructions,
            total_instructions,
            d_original_xyvals,
            d_original_xyvals,
            max_instruc_per_loc,
            d_intermediate_energy
        );
        CUDA_CHECK(cudaGetLastError());
        CUDA_CHECK(cudaDeviceSynchronize());
        collate_energy_kernel<<<LOC_NUM_BLOCKS, LOC_BLOCK_SIZE>>>(
            d_intermediate_energy,
            max_instruc_per_loc,
            total_locations,
            d_original_energy
        );
        CUDA_CHECK(cudaGetLastError());
        CUDA_CHECK(cudaDeviceSynchronize());
        // calculate the energy for the new positions
        instructions_energy_kernel<<<INTRUC_NUM_BLOCKS, INTRUC_BLOCK_SIZE>>>(
            d_instructions,
            total_instructions,
            d_original_xyvals,
            d_new_xyvals,
            max_instruc_per_loc,
            d_intermediate_energy
        );
        CUDA_CHECK(cudaGetLastError());
        CUDA_CHECK(cudaDeviceSynchronize());
        collate_energy_kernel<<<LOC_NUM_BLOCKS, LOC_BLOCK_SIZE>>>(
            d_intermediate_energy,
            max_instruc_per_loc,
            total_locations,
            d_new_energy
        );
        // Update positions and energy
        update_pos_energy_kernel<<<LOC_NUM_BLOCKS, LOC_BLOCK_SIZE>>>(
            d_original_xyvals,
            d_new_xyvals,
            d_original_energy,
            d_new_energy,
            d_hop_sizes,
            total_locations,
            temperature,
            max_hop_size,
            min_hop_size,
            d_states
        );
        CUDA_CHECK(cudaGetLastError());
        CUDA_CHECK(cudaDeviceSynchronize());

        if (iter % 100000 == 0) {
            avg_energy = thrust::reduce(
                t_intermediate_energy,
                t_intermediate_energy + total_locations * max_instruc_per_loc,
                0.0,
                thrust::plus<double>()
            ) / (total_locations);

            CUDA_CHECK(cudaMemcpy(
                &cross_x,
                d_original_xyvals + cross_id * 2,
                sizeof(float),
                cudaMemcpyDeviceToHost
            ));
            CUDA_CHECK(cudaMemcpy(
                &cross_y,
                d_original_xyvals + cross_id * 2 + 1,
                sizeof(float),
                cudaMemcpyDeviceToHost
            ));

            std::cout << "Iteration " << iter 
                << ", Average Energy: " << avg_energy 
                << ", Average Distance: " << std::sqrt(avg_energy)
                << ", Temperature: " << temperature 
                << ", Cross Position: (" << cross_x << ", " << cross_y << ")"
                << std::endl;
    }
    }

    // Copy final positions back to host
    CUDA_CHECK(cudaMemcpy(
        original_xyvals.data(),
        d_original_xyvals,
        total_locations * 2 * sizeof(float),
        cudaMemcpyDeviceToHost
    ));

    // Output the final positions of shovel and cross
    std::cout << "Final positions:" << std::endl;
    std::cout << "SHOVEL: (" 
              << original_xyvals[shovel_id * 2] << ", " 
              << original_xyvals[shovel_id * 2 + 1] << ")" << std::endl;
    std::cout << "CROSS: (" 
              << original_xyvals[cross_id * 2] << ", " 
              << original_xyvals[cross_id * 2 + 1] << ")" << std::endl;

    CUDA_CHECK(cudaFree(d_instructions));
    CUDA_CHECK(cudaFree(d_original_xyvals));
    CUDA_CHECK(cudaFree(d_new_xyvals));
    CUDA_CHECK(cudaFree(d_original_energy));
    CUDA_CHECK(cudaFree(d_new_energy));
    CUDA_CHECK(cudaFree(d_intermediate_energy));
    CUDA_CHECK(cudaFree(d_states));

    return 0;
}
