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

// Main Kernel
__global__ void stepKernel(
    int *positions, int *differences, unsigned long long *result, int size
) {
    // Calculate the global thread index
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    int thread_id = threadIdx.x;
    
    // Shared memory for local sum
    // Can be int as 6*256 = 1536
    __shared__ int local_sum[BLOCK_SIZE];

    // Calculate the difference between consecutive positions
    if (idx < size - 1) {
        unsigned int diff = positions[idx + 1] - positions[idx];
        diff = diff + 6;
        diff = diff % 6;
        if (diff == 0) {
            diff = 6;
        }
        differences[idx] = diff;
    }
    
    // build the local sum
    // This is a reduction operation to sum the differences in each block
    local_sum[thread_id] = (idx < size - 1) ? differences[idx] : 0;
    __syncthreads();
    for (int stride = 1; stride < blockDim.x; stride *= 2) {
        if (thread_id % (2 * stride) == 0 && thread_id + stride < blockDim.x) {
            local_sum[thread_id] += local_sum[thread_id + stride];
        }
        __syncthreads();
    }
    // The sum is acculated in local_sum[0] for each block
    // Use add to build the global sum in result
    if (thread_id == 0) {
        atomicAdd(result, local_sum[0]);
    }
}

// Strane Sort Kernel
__global__ void sortKernel(int *positions, int *sorted_positions, int size) {
    // Calculate the global thread index
    // As we want to do everything in one block as interblock communication is slow
    int tx = threadIdx.x;
    int n_fracs = (size + BLOCK_SIZE - 1) / BLOCK_SIZE;
    int idx;
    // want to sort the positions in a strange way
    // so that 1 is at the start and the rest are negated
    
    for (int frac = 0; frac < n_fracs; frac++) {
        idx = frac * BLOCK_SIZE + tx;
        if (idx < size) {
            int pos = positions[idx];
            if (pos == 1) {
                pos = -7;
            } else {
                pos = - pos;
            }
            sorted_positions[idx] = pos;
        }
    }
    __syncthreads();  // Synchronize threads before sorting

    // DO SORTING
    for (int stage = 0; stage < size + 1; stage++) {
        for (int frac = 0; frac < n_fracs; frac++) {
            idx = frac * BLOCK_SIZE + tx;
            if (stage % 2 == 0 && idx < size / 2) {
                // Even stage
                int even = sorted_positions[idx * 2];
                int odd = sorted_positions[idx * 2 + 1];
                if (even > odd) {
                    sorted_positions[idx * 2] = odd;
                    sorted_positions[idx * 2 + 1] = even;
                }
            } else if (stage % 2 == 1 && idx < (size - 1) / 2) {
                // Odd stage
                int odd = sorted_positions[idx * 2 + 1];
                int even = sorted_positions[idx * 2 + 2];
                if (odd > even) {
                    sorted_positions[idx * 2 + 1] = even;
                    sorted_positions[idx * 2 + 2] = odd;
                }
            }
            __syncthreads();  // Synchronize threads before the next stage
        }
    }


    //Put the sorted positions back into orignal format
    for (int frac = 0; frac < n_fracs; frac++) {
        idx = frac * BLOCK_SIZE + tx;
        if (idx < size) {
            int pos = sorted_positions[idx];
            if (pos == -7) {
                pos = 1;
            } else {
                pos = - pos;
            }
            sorted_positions[idx] = pos;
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

    // Read the characters from the file into a vector
    std::string line;
    std::getline(file, line);
    std::vector<char> code(line.begin(), line.end());

    // Store the potitions of the characters in a vector
    std::vector<int> positions;

    positions.push_back(1);

    std::cout << "Code: " << std::endl;
    for (char c : code) {
        std::cout << c; // Print the character to the console
        // Store the location in "roygbv"
        switch (c) {
            case 'r':
                positions.push_back(1);
                break;
            case 'o':
                positions.push_back(2);
                break;
            case 'y':
                positions.push_back(3);
                break;
            case 'g':
                positions.push_back(4);
                break;
            case 'b':
                positions.push_back(5);
                break;
            case 'v':
                positions.push_back(6);
                break;
        }
    }
    std::cout << std::endl;

    // Put data on the device
    int *d_positions; // Pointer for device memory to hold the positions
    CUDA_CHECK(cudaMalloc(&d_positions, positions.size() * sizeof(int))); // Allocate
    CUDA_CHECK(cudaMemcpy(
        d_positions,
        positions.data(),
        positions.size() * sizeof(int),
        cudaMemcpyHostToDevice
    ));  // Copy data to device

    // Pointer for device memory to hold the result
    unsigned long long *d_result; 
    CUDA_CHECK(cudaMalloc(&d_result, sizeof(unsigned long long)));
    CUDA_CHECK(cudaMemset(d_result, 0, sizeof(unsigned long long)));

    int *d_differences; // Pointer for device memory to hold the differences
    CUDA_CHECK(cudaMalloc(&d_differences, (positions.size() - 1) * sizeof(int)));
    CUDA_CHECK(cudaMemcpy(
        d_differences,
        positions.data() + 1,
        (positions.size() - 1) * sizeof(int),
        cudaMemcpyHostToDevice
    ));

    // Run the kernel to process the data
    int threads = BLOCK_SIZE;
    int blocks = (positions.size() + threads - 1) / threads;
    stepKernel<<<blocks, threads>>>(
        d_positions, d_differences, d_result, positions.size()
    );

    // Copy the result back to the host
    unsigned long long h_result;
    CUDA_CHECK(cudaMemcpy(
        &h_result,
        d_result, 
        sizeof(unsigned long long),
        cudaMemcpyDeviceToHost
    ));

    std::cout << "Number of steps: " << h_result << std::endl;

    // PART 2

    // Pointer for device memory to hold the positions
    int *d_sorted_positions; 
    CUDA_CHECK(cudaMalloc(
        &d_sorted_positions, positions.size() * sizeof(int)
    ));
    CUDA_CHECK(cudaMemset(
        d_sorted_positions, 0, positions.size() * sizeof(int)   
    ));

    // Reset the differences and result for the next kernel
    CUDA_CHECK(cudaMemset(
        d_differences, 0, (positions.size() - 1) * sizeof(int)
    ));
    CUDA_CHECK(cudaMemset(
        d_result, 0, sizeof(unsigned long long)
    ));


    // Run the sorting kernel
    sortKernel<<<1, threads>>>(
        d_positions, d_sorted_positions, positions.size()
    );
    
    stepKernel<<<blocks, threads>>>(
        d_sorted_positions, d_differences, d_result, positions.size()
    );

    /* Print The sorted positions
    std::vector<int> sorted_positions(positions.size());
    CUDA_CHECK(cudaMemcpy(
        sorted_positions.data(),
        d_sorted_positions,
        positions.size() * sizeof(int),
        cudaMemcpyDeviceToHost
    ));
    for (int i = 0; i < sorted_positions.size(); i++) {
        std::cout << sorted_positions[i] << " ";
    }
    std::cout << std::endl;
    */

    // Copy the result back to the host
    CUDA_CHECK(cudaMemcpy(
        &h_result,
        d_result,
        sizeof(unsigned long long),
        cudaMemcpyDeviceToHost
    )); 

    std::cout << "Number of steps (part 2): " << h_result << std::endl;

    CUDA_CHECK(cudaFree(d_positions));
    CUDA_CHECK(cudaFree(d_sorted_positions));
    CUDA_CHECK(cudaFree(d_differences));

    /* OLD ALGORITHM
    // THIS solves part 2 but does not use the GPU :(
    long long result2 = 6 * (positions.size() - 2);

    bool found = false;
    for (int stop = 2; stop <= 6; stop++) {
        for (int i = 0; i < positions.size(); i++) {
            if (positions[i] == stop) {
                result2 += stop - 1;
                found = true;
                break;
            }
        }
        if (found) {
            break;
        }
    }
     */

    return 0;
}

