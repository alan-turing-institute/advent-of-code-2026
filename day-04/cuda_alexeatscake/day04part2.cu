#include <cstdio> 
#include <vector>
#include <fstream>  // For file I/O
#include <iostream>  // For console output
#include <cstdint>  // For uint8_t and other fixed-width integer types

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

constexpr int BLOCK_SIZE = 256;
constexpr int NUM_COLOURS = 6;
constexpr char COLOURS[6] = {'r', 'o', 'y', 'g', 'b', 'v'};
__constant__ char d_COLOURS[6] = {'r', 'o', 'y', 'g', 'b', 'v'};


__global__ void fitKernel(
    char *barcodes,
    uint8_t *colour_flags,
    long *group_starts,
    int code_length
) {
    long tx_id = threadIdx.x;
    long bx_id = blockIdx.x;
    long idx = bx_id * blockDim.x + tx_id;

    // Find the calulation to do

    if (idx >= group_starts[code_length]) {
        return; // Out of bounds, exit early
    }
    
    int group_id = 0;
    while (idx >= group_starts[group_id]) {
        group_id++;
    }
    group_id--; // The last increment will be one too many
    
    int letter_loc = idx - group_starts[group_id];
    int current_place = letter_loc;
    int group_size = group_id + 1;
    
    // Loop through the barcode and set the flags for the colours
    while (current_place < code_length) {
        for (int i = 0; i < NUM_COLOURS; ++i) {
            if (barcodes[current_place] == d_COLOURS[i]) {
                colour_flags[idx * NUM_COLOURS + i] = 1;
            }
        }
        current_place += group_size;
    }
}

__global__ void validCodes(
    uint8_t *color_flags,
    uint8_t *length_flags,
    long *group_starts,
    int code_length
) {
    long tx_id = threadIdx.x;
    long bx_id = blockIdx.x;
    long idx = bx_id * blockDim.x + tx_id;

    if (idx >= code_length) {
        return; // Out of bounds, exit early
    }

    // Find the calculation to do
    int group_size = idx + 1;
    int group_start = group_starts[idx];
    int group_end = group_starts[idx + 1];

    // Check that all the letters in the group have at most one colour
    for (int i = group_start; i < group_end; ++i) {
        int seen_letters = 0;
        for (int j = 0; j < NUM_COLOURS; ++j) {
            if (color_flags[i * NUM_COLOURS + j] == 1) {
                seen_letters++;
            }
        }
        if (seen_letters > 1) {
            return;  // Invalid code, leave length_flags[idx] as 0 and exit
        }
    }
    // If we reach here, it means no letters clash and the code is valid
    length_flags[idx] = 1;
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

    std::vector<char> barcode;
    std::string line;
    while (std::getline(file, line)) {
        for (char c : line) {
            barcode.push_back(c);
        }
    }

    int code_length = barcode.size();

    // Going to build an array which is:
    //  number of colours * every possible code length

    std::vector<long> group_starts(code_length + 1);
    group_starts[0] = 0;
    for (int i = 1; i <= code_length; ++i) {
        group_starts[i] = group_starts[i - 1] + i;
    }

    long total_flags = group_starts[code_length] * NUM_COLOURS;

    char *d_barcodes;
    CUDA_CHECK(cudaMalloc(&d_barcodes, code_length * sizeof(char)));
    CUDA_CHECK(cudaMemcpy(
        d_barcodes,
        barcode.data(),
        code_length * sizeof(char),
        cudaMemcpyHostToDevice
    ));
    uint8_t *d_colour_flags;
    CUDA_CHECK(cudaMalloc(&d_colour_flags, total_flags * sizeof(uint8_t)));
    CUDA_CHECK(cudaMemset(
        d_colour_flags,
        0,
        total_flags * sizeof(uint8_t)
    ));
    long *d_group_starts;
    CUDA_CHECK(cudaMalloc(&d_group_starts, group_starts.size() * sizeof(long)));
    CUDA_CHECK(cudaMemcpy(
        d_group_starts,
        group_starts.data(),
        group_starts.size() * sizeof(long),
        cudaMemcpyHostToDevice
    ));

    long fit_blocks = (group_starts[code_length] + BLOCK_SIZE - 1) / BLOCK_SIZE;
    fitKernel<<<fit_blocks, BLOCK_SIZE>>>(
        d_barcodes, d_colour_flags, d_group_starts, code_length
    );
    CUDA_CHECK(cudaDeviceSynchronize());

    CUDA_CHECK(cudaFree(d_barcodes));
    uint8_t *d_length_flags;
    CUDA_CHECK(cudaMalloc(&d_length_flags, code_length * sizeof(uint8_t)));
    CUDA_CHECK(cudaMemset(
        d_length_flags,
        0,
        code_length * sizeof(uint8_t)
    ));

    validCodes<<<(code_length + BLOCK_SIZE - 1) / BLOCK_SIZE, BLOCK_SIZE>>>(
        d_colour_flags,
        d_length_flags,
        d_group_starts,
        code_length
    );
    CUDA_CHECK(cudaDeviceSynchronize());

    std::vector<uint8_t> length_flags(code_length);
    CUDA_CHECK(cudaMemcpy(
        length_flags.data(),
        d_length_flags,
        code_length * sizeof(uint8_t),
        cudaMemcpyDeviceToHost
    ));

    int smallest_valid_length = 0;
    for (int i = 0; i < code_length; ++i) {
        if (length_flags[i] == 1) {
            smallest_valid_length = i + 1;
            break;
        }
    }

    std::cout << "Total code length: " << code_length << std::endl;
    std::cout << "Group toal: " << group_starts[code_length] << std::endl;
    std::cout << "Smallest valid length: " << smallest_valid_length << std::endl;
    
    /* VIEW THE CODES FLAGS FOR DEBUGGING
    std::vector<uint8_t> colour_flags(total_flags);
    CUDA_CHECK(cudaMemcpy(
        colour_flags.data(),
        d_colour_flags,
        total_flags * sizeof(uint8_t),
        cudaMemcpyDeviceToHost
    ));

    for (int g = 0; g < code_length; ++g) {
        std::cout << "Group " << g + 1 << ": ";
        for (int p = 0; p < g + 1; ++p) {
            std::cout << "[";
            for (int c = 0; c < NUM_COLOURS; ++c) {
                if (colour_flags[(group_starts[g] + p) * NUM_COLOURS + c] == 1) {
                    std::cout << COLOURS[c];
                } else {
                    std::cout << "-";
                }
            }
            std::cout << "]";
            if (p < g) {
                std::cout << ", ";
            }
        }
        std::cout << std::endl;
    }
    */

}

