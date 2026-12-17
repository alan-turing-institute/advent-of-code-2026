#include <cstdio> 
#include <vector>
#include <fstream>  // For file I/O
#include <iostream>  // For console output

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
constexpr int code_length = 8; // Maximum length of a barcode line

__global__ void fitKernel(
    char *barcodes,
    long *powers_of_6,
    int *flag_grid
) {
    long tx_id = threadIdx.x;
    long bx_id = blockIdx.x;
    long code_id = blockIdx.y;
    long idx = bx_id * blockDim.x + tx_id; 

    char colours[6] = {'r', 'o', 'y', 'g', 'b', 'v'};

    // Get the barcode for this thread
    char code[code_length];
    for (int i = 0; i < code_length; ++i) {
        code[i] = barcodes[code_id * (code_length) + i];
    }

    // This is indexing the thread location
    long loc_in_group = idx;
    int colour_complexity = 1;
    for (int i = 1; i < code_length; ++i) {
        if (loc_in_group < powers_of_6[i]) {
            colour_complexity = i;
            break;
        }
        loc_in_group -= powers_of_6[i];
    }

    if (colour_complexity == code_length) {
        return; // Uneeded threads, exit early
    }


    // Buiklding the pattern for this thread
    char pattern[code_length];
    long colour_idx = loc_in_group;
    for (int i = 0; i < colour_complexity; ++i) {
        pattern[i] = colours[colour_idx % 6];
        colour_idx /= 6;
    }
    for (int i = colour_complexity; i < code_length; ++i) {
        // Repeat the pattern to fill the rest of the code length
        pattern[i] = pattern[i % colour_complexity];
    }

    // Check if the pattern fits the code
    bool fits = true;
    for (int i = 0; i < code_length; ++i) {
        if (code[i] != '.' && code[i] != '?' && code[i] != pattern[i]) {
            fits = false;
            break;
        }
    }

    if (fits) {
        flag_grid[code_id * code_length + colour_complexity - 1] = 1;
    }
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

    std::vector<char> barcodes;
    std::string line;
    int line_idx = 0;
    while (std::getline(file, line)) {
        line_idx = 0;
        for (char c : line) {
            barcodes.push_back(c);
            line_idx++;
            if (line_idx > code_length) {
                std::cerr << "Error: line exceeds maximum length of " <<
                code_length << " characters." << std::endl;
                std::cerr << "Line: " << line << std::endl;
                return 1; // Error: line exceeds maximum length
            }
        }
        // Fill the rest of the line with dots if it's shorter than the maximum length
        for (int i = line_idx; i < code_length; ++i) {
            barcodes.push_back('.'); // Fill with spaces if line is shorter
        }
    }

    int num_lines = barcodes.size() / code_length;

    /* Print the barcodes for debugging
    std::cout << "Barcodes read from file:" << std::endl;
    for (size_t i = 0; i < barcodes.size(); i += code_length) {
        std::cout << std::string(barcodes.begin() + i, barcodes.begin() + i + code_length) << std::endl;
    }
    */

    // Get powers of 6
    std::vector<long> powers_of_6(code_length);
    for (int i = 1; i < code_length; ++i) {
        powers_of_6[i] = std::pow(6, i);
    }

    // Flag grid
    std::vector<int> flag_grid(num_lines * code_length, 0);
    for (int i = 0; i < num_lines; ++i) {
        for (int j = 0; j < code_length; ++j) {
            if (j == code_length - 1) {
                flag_grid[i * code_length + j] = 1; // Last column is always 1
            } else {
                flag_grid[i * code_length + j] = 0; // Initialize to 0
            }
        }
    }

    // Put data on to the GPU
    char *d_barcodes;
    CUDA_CHECK(cudaMalloc(&d_barcodes, barcodes.size() * sizeof(char)));
    CUDA_CHECK(cudaMemcpy(
        d_barcodes, 
        barcodes.data(),
        barcodes.size() * sizeof(char),
        cudaMemcpyHostToDevice
    ));
    long *d_powers_of_6;
    CUDA_CHECK(cudaMalloc(&d_powers_of_6, powers_of_6.size() * sizeof(long)));
    CUDA_CHECK(cudaMemcpy(
        d_powers_of_6,
        powers_of_6.data(),
        powers_of_6.size() * sizeof(long),
        cudaMemcpyHostToDevice
    ));
    int *d_flag_grid;  // Flag grid initialized
    CUDA_CHECK(cudaMalloc(&d_flag_grid, num_lines * code_length * sizeof(int)));
    CUDA_CHECK(cudaMemcpy(
        d_flag_grid,
        flag_grid.data(),
        num_lines * code_length * sizeof(int),
        cudaMemcpyHostToDevice
    ));

    // Launch the kernel
    long total_threads = 0;
    for (int i = 1; i < code_length; ++i) {
        total_threads += powers_of_6[i];
    }
    dim3 threads(BLOCK_SIZE);
    dim3 blocks((total_threads + BLOCK_SIZE - 1) / BLOCK_SIZE, num_lines);

    std::cout << "Launching kernel with " << blocks.x << " blocks and " << threads.x << " threads per block, "<< blocks.y << " lines." << std::endl;
    fitKernel<<<blocks, threads>>>(
        d_barcodes, d_powers_of_6, d_flag_grid
    );
    CUDA_CHECK(cudaGetLastError());  // Check for kernel launch

    // Copy the result back to the host
    CUDA_CHECK(cudaMemcpy(
        flag_grid.data(),
        d_flag_grid,
        num_lines * code_length * sizeof(int),
        cudaMemcpyDeviceToHost
    ));

    // Get the complexity of the 
    long total_complexities = 0;
    for (int code_id = 0; code_id < num_lines; ++code_id) {
        for (int complex_id = 0; complex_id < code_length; ++complex_id) {
            if (flag_grid[code_id * code_length + complex_id] == 1) {
                total_complexities += (complex_id + 1);
                std::cout << "Code ID: " << code_id
                << ", Code: " << std::string(
                    barcodes.begin() + code_id * code_length,
                    barcodes.begin() + (code_id + 1) * code_length
                )
                << ", Complexity: " << (complex_id + 1) << std::endl;
                break; // Only count the first complexity that fits
            }
        }
    }

    std::cout << "Total complexity: " << total_complexities << std::endl;

}

