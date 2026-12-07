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

__global__ void squareKernel(
    int *forrest,
    int grid_l,
    unsigned long long *result_p1,
    unsigned long long *result_p2
) {
    int bid = blockIdx.x;
    int tid = threadIdx.x;

    if (tid >= grid_l) {
        return;
    }
    
    int r = bid / grid_l;
    int c = bid % grid_l;

    int row1, row2;

    if (c > r) {
        row1 = r;
        row2 = c;
    } else {
        row1 = (grid_l - 2) - r;
        row2 = (grid_l - 1) - c;
    }

    int distance = row2 - row1;

    if (
        (tid + distance) < grid_l &&
        forrest[row1 * grid_l + tid] == 1 && 
        forrest[row2 * grid_l + tid] == 1 &&
        forrest[row1 * grid_l + tid + distance] == 1 && 
        forrest[row2 * grid_l + tid + distance] == 1
        ) {
            atomicAdd(result_p1, 1);
        
    }

    int top_c, left_c, right_c, bottom_c;

    for (int i = 0; i <= tid; i++) {
        top_c = row1 * grid_l + tid;
        left_c = row2 * grid_l + i;
        right_c = (row1 + tid - i) * grid_l + tid + distance;
        bottom_c = (row2 + tid - i) * grid_l + i + distance;
        if (
            (tid + distance) < grid_l &&
            (row2 + tid - i) < grid_l &&
            forrest[top_c] == 1 &&
            forrest[left_c] == 1 &&
            forrest[right_c] == 1 &&
            forrest[bottom_c] == 1
        ) {
            atomicAdd(result_p2, 1);
        }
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

    std::vector<int> forrest;
    std::string line;
    int grid_l = 0;  // Initialize grid length to 0
    int old_grid_l = 0;  // Initialize old grid length to 0
    while (std::getline(file, line)) {
        for (char c : line) {
            if (c == '#') {
                forrest.push_back(1);
            } else if (c == '.') {
                forrest.push_back(0);
            }
        }
        grid_l = line.length();
        old_grid_l = grid_l;
        if (grid_l != old_grid_l && old_grid_l != 0) {
            std::cerr << "Error: Inconsistent grid length in file." << std::endl;
            return 1;
        }
        
    }

    /* print the grid for debugging
    std::cout << "Grid loaded successfully. Grid length: " << grid_l << std::endl;
    for (size_t i = 0; i < forrest.size(); ++i) {
        std::cout << forrest[i];
        if ((i + 1) % grid_l == 0) {
            std::cout << std::endl;
        }
    }
    */

    // Load data to GPU
    int *d_forrest;  // The forsest data
    CUDA_CHECK(cudaMalloc(&d_forrest, forrest.size() * sizeof(int)));
    CUDA_CHECK(cudaMemcpy(
        d_forrest, 
        forrest.data(),
        forrest.size() * sizeof(int),
        cudaMemcpyHostToDevice
    ));
    int *d_grid_l;  // The size of the forrest grid
    CUDA_CHECK(cudaMalloc(&d_grid_l, sizeof(int)));
    CUDA_CHECK(cudaMemcpy(
        d_grid_l,
        &grid_l,
        sizeof(int),
        cudaMemcpyHostToDevice
    ));
    unsigned long long *d_result_p1;  // The result of the calculation
    CUDA_CHECK(cudaMalloc(&d_result_p1, sizeof(unsigned long long)));
    CUDA_CHECK(cudaMemset(d_result_p1, 0, sizeof(unsigned long long)));
    unsigned long long *d_result_p2;  // The result of the calculation
    CUDA_CHECK(cudaMalloc(&d_result_p2, sizeof(unsigned long long)));
    CUDA_CHECK(cudaMemset(d_result_p2, 0, sizeof(unsigned long long)));

    if (grid_l > BLOCK_SIZE) {
        std::cerr << "Error: Grid length exceeds block size of " 
        << BLOCK_SIZE << "." << std::endl;
        return 1;
    }

    int NUM_BLOCKS = (grid_l - 1) * grid_l / 2;

    squareKernel<<<NUM_BLOCKS, BLOCK_SIZE>>>(
        d_forrest, grid_l, d_result_p1, d_result_p2
    );
    CUDA_CHECK(cudaDeviceSynchronize());

    unsigned long long h_result_p1;
    CUDA_CHECK(cudaMemcpy(
        &h_result_p1,
        d_result_p1,
        sizeof(unsigned long long),
        cudaMemcpyDeviceToHost
    ));
    unsigned long long h_result_p2;
    CUDA_CHECK(cudaMemcpy(
        &h_result_p2,
        d_result_p2,
        sizeof(unsigned long long),
        cudaMemcpyDeviceToHost
    ));

    std::cout << "Number of squares found part 1: " << h_result_p1 << std::endl;
    std::cout << "Number of squares found part 2: " << h_result_p2 << std::endl;


    return 0;
}

