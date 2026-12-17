#include <cstdio> 
#include <vector>
#include <fstream>  // For file I/O
#include <iostream>  // For console output
#include <unordered_map>  // For mapping strings to unique IDs
#include <algorithm>  // Sort
#include <cstdint>  // For flags
// CUDA headers
#include <thrust/device_ptr.h>  // For device pointers
#include <thrust/reduce.h>  // For summing on device

constexpr int BLOCK_SIZE = 64;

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
};

__global__ void apply_instructions_kernel(
    const Instruct* instructions,
    int num_instructions,
    int* xyvals,
    uint8_t* flags,
    uint8_t* new_flags
) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (idx >= num_instructions) return; // Out of bounds

    Instruct instr = instructions[idx];

    int loc1 = instr.loc1;

    if (flags[loc1] == 1) {
        // The location is already known
        new_flags[loc1] = 1;
        return;
    }

    if (instr.type == 'a') {
        // AT instruction
        xyvals[loc1 * 2] = instr.xval;
        xyvals[loc1 * 2 + 1] = instr.yval;
    } else if (instr.type == 'f') {
        // FROM instruction
        int loc2 = instr.loc2;
        if (flags[loc2] != 1) {
            // The reference location is not known yet
            return;
        }
        xyvals[loc1 * 2] = xyvals[loc2 * 2] + instr.xval;
        xyvals[loc1 * 2 + 1] = xyvals[loc2 * 2 + 1] + instr.yval;
    } else if (instr.type == 'b') {
        // BETWEEN instruction
        int loc2 = instr.loc2;
        int loc3 = instr.loc3;
        if (flags[loc2] != 1 || flags[loc3] != 1) {
            // One of the reference locations is not known yet
            return;
        }
        xyvals[loc1 * 2] = (xyvals[loc2 * 2] + xyvals[loc3 * 2]) / 2;
        xyvals[loc1 * 2 + 1] = (xyvals[loc2 * 2 + 1] + xyvals[loc3 * 2 + 1]) / 2;
    }   else if (instr.type == 'j') {
        // JUMP instruction
        int loc2 = instr.loc2;
        int loc3 = instr.loc3;
        if (flags[loc2] != 1 || flags[loc3] != 1) {
            // One of the reference locations is not known yet
            return;
        }
        xyvals[loc1 * 2] = xyvals[loc2 * 2] + (
            xyvals[loc2 * 2] - xyvals[loc3 * 2]
        );
        xyvals[loc1 * 2 + 1] = xyvals[loc2 * 2 + 1] + (
            xyvals[loc2 * 2 + 1] - xyvals[loc3 * 2 + 1]
        );
    } else {
        // Unknown instruction type
        return;
    }
    new_flags[loc1] = 1; // Mark this instruction as applied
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

    // it = all_ids.find("X");
    // if (it == all_ids.end()) {
    //     std::cerr << "Target location X not found." << std::endl;
    //     return 1;
    // }
    // const int cross_id = it->second;

    int total_locations = names.size();
    int total_instructions = instructions.size();
    std::vector<int> xyvals(total_locations * 2, -1);  // X,Y values for each location
    std::vector<uint8_t> flags(total_locations, 0);  // Flags for each location

    Instruct *d_instructions;
    CUDA_CHECK(cudaMalloc(&d_instructions, total_instructions * sizeof(Instruct)));
    CUDA_CHECK(cudaMemcpy(
        d_instructions,
        instructions.data(),
        total_instructions * sizeof(Instruct),
        cudaMemcpyHostToDevice
    ));
    int *d_xyvals;
    CUDA_CHECK(cudaMalloc(&d_xyvals, total_locations * 2 * sizeof(int)));
    CUDA_CHECK(cudaMemcpy(
        d_xyvals,
        xyvals.data(),
        total_locations * 2 * sizeof(int),
        cudaMemcpyHostToDevice
    ));
    uint8_t *d_flags;
    CUDA_CHECK(cudaMalloc(&d_flags, total_locations * sizeof(uint8_t)));
    CUDA_CHECK(cudaMemcpy(
        d_flags,
        flags.data(),
        total_locations * sizeof(uint8_t),
        cudaMemcpyHostToDevice
    ));
    uint8_t *d_new_flags;
    CUDA_CHECK(cudaMalloc(&d_new_flags, total_locations * sizeof(uint8_t)));
    CUDA_CHECK(cudaMemcpy(
        d_new_flags,
        flags.data(),
        total_locations * sizeof(uint8_t),
        cudaMemcpyHostToDevice
    ));

    int num_blocks = (total_instructions + BLOCK_SIZE - 1) / BLOCK_SIZE;
    uint8_t shovel_flag = 0;
    // uint8_t cross_flag = 0;
    bool found_target = false;
    thrust::device_ptr<uint8_t> t_flags = thrust::device_pointer_cast(d_flags);
    int total_set = 0;

    while (!found_target) {
        apply_instructions_kernel<<<num_blocks, BLOCK_SIZE>>>(
            d_instructions, total_instructions, d_xyvals, d_flags, d_new_flags
        );
        CUDA_CHECK(cudaDeviceSynchronize());

        // Copy new_flags to flags for the next iteration
        CUDA_CHECK(cudaMemcpy(
            d_flags,
            d_new_flags,
            total_locations * sizeof(uint8_t),
            cudaMemcpyDeviceToDevice
        ));

        // Get the target location's flags
        CUDA_CHECK(cudaMemcpy(
            &shovel_flag,
            d_flags + shovel_id,
            sizeof(uint8_t),
            cudaMemcpyDeviceToHost
        ));
        // CUDA_CHECK(cudaMemcpy(
        //     &cross_flag,
        //     d_flags + cross_id,
        //     sizeof(uint8_t),
        //     cudaMemcpyDeviceToHost
        // ));
        if (shovel_flag == 1) {
            found_target = true;
        }
        total_set = thrust::reduce(t_flags, t_flags + total_locations, 0);
        std::cout << "Total known locations: " << total_set << std::endl;
        
    }

    // Copy the target xyvals back to host

    CUDA_CHECK(cudaMemcpy(
        xyvals.data(),
        d_xyvals,
        total_locations * 2 * sizeof(int),
        cudaMemcpyDeviceToHost
    ));

    std::cout << "SHOVEL location: (" << xyvals[shovel_id * 2]
              << ", " << xyvals[shovel_id * 2 + 1] << ")" << std::endl;
    // std::cout << "X location: (" << xyvals[cross_id * 2]
    //           << ", " << xyvals[cross_id * 2 + 1] << ")" << std::endl;

    return 0;
}
