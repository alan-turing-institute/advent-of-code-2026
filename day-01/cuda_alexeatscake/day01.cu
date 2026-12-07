#include <cstdio> 
#include <vector>
#include <fstream>  // For file I/O
#include <iostream>  // For console output
#include <array>  // For fixed-size array
#include <thrust/device_vector.h>
#include <thrust/sequence.h>
#include <thrust/sort.h>
#include <thrust/device_ptr.h>
#include <thrust/functional.h>


const int MAX_NUMBER = 1000;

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


// CUDA kernel to compute the histogram of the numbers
__global__ void sumKernel(int *numbers, int *histogram, int size) {
    int i = blockIdx.x * blockDim.x + threadIdx.x;
    if (i < size) {
        if (numbers[i] >= 0 && numbers[i] < 1000) {  // number is within bounds
            atomicAdd(histogram + numbers[i], 1);  // atomicAdd avoids race conditions
        }
        else {
            printf(
                "Warning: Number %d at index %d is out of bounds.\n", numbers[i], i
            );
        }
    }
}


int main() {
    // Open the input file
    std::ifstream file("input.txt");
    if (!file) {
        std::cerr << "Error opening file." << std::endl;
        return 1;
    }
    std::cout << "File Opened Successfully." << std::endl;

    std::vector<int> all_numbers;
    int number;
    while (file >> number) {
        all_numbers.push_back(number);
    }
    int size = all_numbers.size();
    std::cout << "Number of integers in the file: " << size << std::endl;

    if (size == 0) {
        std::cerr << "No integers found in the file." << std::endl;
        return 1;
    }

    int *d_numbers; // Pointer for device memory to hold the numbers
    CUDA_CHECK(cudaMalloc(&d_numbers, size * sizeof(int)));  // Allocate memory
    CUDA_CHECK(cudaMemcpy(
        d_numbers, // Destination pointer (device)
        all_numbers.data(),  // Source pointer (host)
        size * sizeof(int),  // Number of bytes to copy
        cudaMemcpyHostToDevice  // Direction of copy
    ));
    int *d_histogram; // Pointer for device memory to hold the sum
    CUDA_CHECK(cudaMalloc(&d_histogram, MAX_NUMBER*sizeof(int)));  // Allocate sum (device)
    CUDA_CHECK(cudaMemset(d_histogram, 0, MAX_NUMBER*sizeof(int)));  // Initialize sum to 0
    int threads = 256;  // Number of threads per block
    int blocks = (size + threads - 1) / threads;  // Calculate number of blocks needed

    // Kernel
    sumKernel<<<blocks, threads>>>(d_numbers, d_histogram, size);
    CUDA_CHECK(cudaGetLastError());  // Check for kernel launch errors

    std::array<int, MAX_NUMBER> h_histogram;  // Host array to hold the histogram 
    // Copy the result from device to host
    CUDA_CHECK(cudaMemcpy(
        h_histogram.data(), d_histogram, MAX_NUMBER*sizeof(int), cudaMemcpyDeviceToHost
    ));

    thrust::device_vector<int> idx(MAX_NUMBER);
    thrust::sequence(idx.begin(), idx.end());  // Fill idx

    thrust::device_ptr<int> d_histogram_ptr = thrust::device_pointer_cast(d_histogram);
    thrust::sort_by_key(
        d_histogram_ptr,
        d_histogram_ptr + MAX_NUMBER,
        idx.begin(),
        thrust::greater<int>()  // Sort in descending order
    );

    std::array<int, MAX_NUMBER> sorted_idx;
    thrust::copy(idx.begin(), idx.end(), sorted_idx.begin());

    std::cout << "Top 10 most frequent numbers and their counts:" << std::endl;
    for (int i = 0; i < 10; ++i) {
        int number = sorted_idx[i];
        int count = h_histogram[number];
        std::cout << "Number: " << number << ", Count: " << count << std::endl;
    }

    int count = 0;
    int bigproduct = 1;
    for (int i = 0; i < 3; ++i) {
        bigproduct *= sorted_idx[i];
    }

    std::cout << "Product of the top 3 most frequent numbers: " << 
    bigproduct << std::endl;

    count = 0;
    int i = 0;
    int littleproduct = 1;
    while (count < 3 && i < MAX_NUMBER) {
        if (h_histogram[sorted_idx[MAX_NUMBER - 1 - i]] > 0) {
            littleproduct *= sorted_idx[MAX_NUMBER - 1 - i];
            count++;
        }
        i++;
    }

    std::cout << "Product of the bottom 3 least frequent numbers: " << 
    littleproduct << std::endl;

    cudaFree(d_numbers);  // Free device memory for numbers
    cudaFree(d_histogram);  // Free device memory for histogram
}
