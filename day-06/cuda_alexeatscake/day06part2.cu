#include <cstdio> 
#include <vector>
#include <fstream>  // For file I/O
#include <iostream>  // For console output
#include <climits>  // For INT_MAX and INT_MIN
#include <algorithm>  // For std::min and std::max
// CUDA headers
#include <cublas_v2.h>  // For matrix-vector multiplication
#include <thrust/device_ptr.h>  // For device pointers
#include <thrust/reduce.h>  // For summing on device
#include <thrust/find.h>  // For finding elements on device
#include <thrust/functional.h>   // for placeholders


constexpr int TARGET = 2026;
constexpr int GRID_SIZE = 512;
constexpr int BLOCK_SIZE = 256;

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


__global__ void chebyshev_hops(
    float *d_chebyshev, float *d_connections, int total_lights
) {
    long tx_id = threadIdx.x;
    long bx_id = blockIdx.x;
    long idx = bx_id * blockDim.x + tx_id;

    if (idx >= total_lights * total_lights) {
        return;  // Out of bounds
    }

    int x_idx = idx % total_lights;
    int y_idx = idx / total_lights;

    if (x_idx == y_idx) {
        // Distance to self is zero
        d_chebyshev[idx] = 0.0f + d_connections[idx];
    } else if (d_chebyshev[idx] == 2.0f) {
        // Diagonal connection
        d_chebyshev[idx] = 1.0f + d_connections[idx];
    }
    else {
        // Everything else
        d_chebyshev[idx] = 0.0f + d_connections[idx];
    }
}

void make_chebyshev(float *d_chebyshev, float *d_connections, int total_lights) {
    cublasHandle_t handle;
    cublasCreate(&handle);
    float alpha = 1.0f;
    float beta = 0.0f;

    // Chebyshev distance can be computed using matrix multiplication
    // Here we will compute the Chebyshev distance matrix
    cublasSgemm(
        handle,
        CUBLAS_OP_N, CUBLAS_OP_N,
        total_lights, total_lights, total_lights,
        &alpha,
        d_connections, total_lights,
        d_connections, total_lights,
        &beta,
        d_chebyshev, total_lights
    );

    int total_blocks = (total_lights * total_lights + BLOCK_SIZE - 1) / BLOCK_SIZE;
    chebyshev_hops<<<total_blocks, BLOCK_SIZE>>>(
        d_chebyshev, d_connections, total_lights
    );
    CUDA_CHECK(cudaGetLastError());

    cublasDestroy(handle);
}

__global__ void mark_mat_options(
    int x_val, int y_val, int steps, int *d_possible, int grid_size
) {
    long tx_id = threadIdx.x;
    long bx_id = blockIdx.x;
    long idx = bx_id * blockDim.x + tx_id;

    if (idx >= grid_size * grid_size) {
        return;  // Out of bounds
    }

    int x_idx = idx % grid_size;
    int y_idx = idx / grid_size;

    int manhattan_distance = abs(x_idx - x_val) + abs(y_idx - y_val);
    if (manhattan_distance != steps) {
        d_possible[idx] = 0;  // Mark as not possible
    }
}

void find_mat_options(
    int light,
    int x_val,
    int y_val,
    float *d_connections,
    int *d_possible,
    int total_lights
) {
    std::vector<float> touched(total_lights, 0.0f);
    touched[light - 1] = 1.0f;
    float *d_touched_in;
    CUDA_CHECK(cudaMalloc(&d_touched_in, total_lights * sizeof(float)));
    CUDA_CHECK(cudaMemcpy(
        d_touched_in,
        touched.data(),
        total_lights * sizeof(float),
        cudaMemcpyHostToDevice)
    );
    float *d_touched_out;
    CUDA_CHECK(cudaMalloc(&d_touched_out, total_lights * sizeof(float)));

    cublasHandle_t handle;
    cublasCreate(&handle);
    int num_steps = 0;
    float alpha = 1.0f;
    float beta = 0.0f;
    float current_value = 0.0f;
    bool is_reached = false;
    while (!is_reached) {
        num_steps++;
        cublasSgemv(
            handle,
            CUBLAS_OP_N,
            total_lights, // rows
            total_lights, // cols
            &alpha,
            d_connections,
            total_lights, // leading dimension
            d_touched_in,
            1, // stride
            &beta,
            d_touched_out,
            1 // stride
        );
        std::swap(d_touched_in, d_touched_out);
        CUDA_CHECK(cudaMemcpy(
            &current_value,
            d_touched_in + (TARGET - 1),
            sizeof(float),
            cudaMemcpyDeviceToHost
        ));
        if (current_value > 0.0f) {
            is_reached = true;
        }
    }

    int num_blocks = (GRID_SIZE * GRID_SIZE + BLOCK_SIZE - 1) / BLOCK_SIZE;
    mark_mat_options<<<num_blocks, BLOCK_SIZE>>>(
        x_val, y_val, num_steps, d_possible, GRID_SIZE
    );
    CUDA_CHECK(cudaGetLastError());

    cublasDestroy(handle);
    CUDA_CHECK(cudaFree(d_touched_in));
    CUDA_CHECK(cudaFree(d_touched_out));
}

__global__ void mark_cheb_options(
    int x_val, int y_val, int steps, int *d_possible, int grid_size
) {
    long tx_id = threadIdx.x;
    long bx_id = blockIdx.x;
    long idx = bx_id * blockDim.x + tx_id;

    if (idx >= grid_size * grid_size) {
        return;  // Out of bounds
    }

    int x_idx = idx % grid_size;
    int y_idx = idx / grid_size;

    int chebyshev_distance = max(abs(x_idx - x_val), abs(y_idx - y_val));
    if (chebyshev_distance != steps) {
        d_possible[idx] = 0;  // Mark as not possible
    }
}

void find_cheb_options(
    int light,
    int x_val,
    int y_val,
    float *d_chebyshev,
    int *d_possible,
    int total_lights
) {
    std::vector<float> touched(total_lights, 0.0f);
    touched[light - 1] = 1.0f;
    float *d_touched_in;
    CUDA_CHECK(cudaMalloc(&d_touched_in, total_lights * sizeof(float)));
    CUDA_CHECK(cudaMemcpy(
        d_touched_in,
        touched.data(),
        total_lights * sizeof(float),
        cudaMemcpyHostToDevice)
    );
    float *d_touched_out;
    CUDA_CHECK(cudaMalloc(&d_touched_out, total_lights * sizeof(float)));

    cublasHandle_t handle;
    cublasCreate(&handle);
    int num_steps = 0;
    float alpha = 1.0f;
    float beta = 0.0f;
    float current_value = 0.0f;
    bool is_reached = false;
    while (!is_reached) {
        num_steps++;
        cublasSgemv(
            handle,
            CUBLAS_OP_N,
            total_lights, // rows
            total_lights, // cols
            &alpha,
            d_chebyshev,
            total_lights, // leading dimension
            d_touched_in,
            1, // stride
            &beta,
            d_touched_out,
            1 // stride
        );
        std::swap(d_touched_in, d_touched_out);
        CUDA_CHECK(cudaMemcpy(
            &current_value,
            d_touched_in + (TARGET - 1),
            sizeof(float),
            cudaMemcpyDeviceToHost
        ));
        if (current_value > 0.0f) {
            is_reached = true;
        }
    }

    int num_blocks = (GRID_SIZE * GRID_SIZE + BLOCK_SIZE - 1) / BLOCK_SIZE;
    mark_cheb_options<<<num_blocks, BLOCK_SIZE>>>(
        x_val, y_val, num_steps, d_possible, GRID_SIZE
    );
    CUDA_CHECK(cudaGetLastError());

    cublasDestroy(handle);
    CUDA_CHECK(cudaFree(d_touched_in));
    CUDA_CHECK(cudaFree(d_touched_out));
}


void print_remaining_possible(int *d_possible) {
    thrust::device_ptr<int> t_possible = thrust::device_pointer_cast(d_possible);
    int count = thrust::reduce(
        t_possible,
        t_possible + GRID_SIZE * GRID_SIZE,
        0
    );
    std::cout << "Remaining possible positions: " << count << std::endl;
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

    std::string line;
    int lo = INT_MAX, hi = INT_MIN;
    int begin;
    int end;
    size_t string_pos;

    while (std::getline(file, line)) {
        if (line.empty()) {
            continue; // Skip empty lines
        }
        // number at start of line
        begin = std::stoi(line);
        lo = std::min(lo, begin);
        hi = std::max(hi, begin);

        // numbers 
        string_pos = line.find('-');
        while (string_pos != std::string::npos) {
            end = std::stoi(line.substr(string_pos + 1));
            lo = std::min(lo, end);
            hi = std::max(hi, end);
            string_pos = line.find(',', string_pos + 1);
        }
    }

    std::cout << "Range: [" << lo << ", " << hi << "]" << std::endl;

    if (lo != 1) {
        std::cerr << "Error: The lowest number in the input is not 1." << std::endl;
        return 1;
    }

    file.clear();                 // clear the EOF/fail flags
    file.seekg(0);                // go back to the start

    int total_lights = hi;
    std::vector<float> connections(total_lights * total_lights, 0.0f);

    while (std::getline(file, line)) {
        if (line.empty()) {
            continue; // Skip empty lines
        }
        // number at start of line
        begin = std::stoi(line);

        // numbers 
        string_pos = line.find('-');
        while (string_pos != std::string::npos) {
            end = std::stoi(line.substr(string_pos + 1));
            string_pos = line.find(',', string_pos + 1);
            // Set the connection in both directions
            connections[(begin - 1) * total_lights + (end - 1)] = 1.0f;
            connections[(end - 1) * total_lights + (begin - 1)] = 1.0f;
        }
    }

    /* print connections
    for (int i = 0; i < total_lights; ++i) {
        for (int j = 0; j < total_lights; ++j) {
            std::cout << connections[i * total_lights + j] << " ";
        }
        std::cout << std::endl;
    }
    */

    float *d_connections;
    CUDA_CHECK(cudaMalloc(&d_connections, total_lights * total_lights * sizeof(float)));
    CUDA_CHECK(cudaMemcpy(
        d_connections,
        connections.data(),
        total_lights * total_lights * sizeof(float),
        cudaMemcpyHostToDevice)
    );

    float *d_chebyshev;
    CUDA_CHECK(cudaMalloc(&d_chebyshev, total_lights * total_lights * sizeof(float)));
    make_chebyshev(d_chebyshev, d_connections, total_lights);
    
    std::vector<int> possible(GRID_SIZE * GRID_SIZE, 1);
    int *d_possible;
    CUDA_CHECK(cudaMalloc(&d_possible, possible.size() * sizeof(int)));
    CUDA_CHECK(cudaMemcpy(
        d_possible,
        possible.data(),
        possible.size() * sizeof(int),
        cudaMemcpyHostToDevice)
    );

    /*
    This builds two contextion matrices:
    One for Manhattan distance |x_diff + y_diff|
    One for Chebyshev distance |max(x_diff, y_diff)|
    It is then possible to locate the 2026 point by the distance from know ones
    */

    cudaDeviceSynchronize();
    std::cout << "Starting with 1 at (47, 30)" << std::endl;
    std::cout << "Manhattan reduce:" << std::endl;
    find_mat_options(1, 47, 30, d_connections, d_possible, total_lights);
    print_remaining_possible(d_possible);
    std::cout << "Chebyshev reduce:" << std::endl;
    find_cheb_options(1, 47, 30, d_chebyshev, d_possible, total_lights);
    print_remaining_possible(d_possible);
    std::cout << "Calculating 2 at (29, 59)" << std::endl;
    std::cout << "Manhattan reduce:" << std::endl;
    find_mat_options(2, 29, 59, d_connections, d_possible, total_lights);
    print_remaining_possible(d_possible);
    std::cout << "Chebyshev reduce:" << std::endl;
    find_cheb_options(2, 29, 59, d_chebyshev, d_possible, total_lights);
    print_remaining_possible(d_possible);
    std::cout << "Calculating 3 at (56, 35)" << std::endl;
    std::cout << "Manhattan reduce:" << std::endl;
    find_mat_options(3, 56, 35, d_connections, d_possible, total_lights);
    print_remaining_possible(d_possible);
    std::cout << "Chebyshev reduce:" << std::endl;
    find_cheb_options(3, 56, 35, d_chebyshev, d_possible, total_lights);
    print_remaining_possible(d_possible);

    auto t_possible = thrust::device_pointer_cast(d_possible);
    auto it = thrust::find_if(
        t_possible, t_possible + GRID_SIZE * GRID_SIZE, thrust::placeholders::_1 > 0.0f
    );
    int idx = it - t_possible;
    int x_idx = idx % GRID_SIZE;
    int y_idx = idx / GRID_SIZE;
    std::cout << "Final possible position: (" 
    << x_idx << ", " << y_idx << ")" << std::endl;

    CUDA_CHECK(cudaFree(d_connections));
    CUDA_CHECK(cudaFree(d_chebyshev));
    CUDA_CHECK(cudaFree(d_possible));
    return 0;
}
