#include <cstdio> 
#include <vector>
#include <fstream>  // For file I/O
#include <iostream>  // For console output
#include <climits>  // For INT_MAX and INT_MIN
#include <algorithm>  // For std::min and std::max
// CUDA headers
#include <cublas_v2.h>  // For matrix-vector multiplication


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

    std::vector<float> touched(total_lights, 1.0f);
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

    float alpha = 1.0f;
    float beta = 0.0f;
    float norm, inv;
    for (int i =0; i < total_lights; ++i) {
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
        cublasSnrm2(
            handle,
            total_lights,
            d_touched_out,
            1,
            &norm
        );
        inv = 1.0f / norm;
        cublasSscal(
            handle,
            total_lights,
            &inv,
            d_touched_out,
            1
        );
        std::swap(d_touched_in, d_touched_out);
    }

    // Copy the final touched values back to host
    CUDA_CHECK(cudaMemcpy(
        touched.data(),
        d_touched_in,
        total_lights * sizeof(float),
        cudaMemcpyDeviceToHost
    ));

    int max_idx;
    float max_touched = 0.0f;

    for (int i = 0; i < total_lights; ++i) {
        std::cout << "Light " << (i + 1) << " touched: " << touched[i] << std::endl;
        if (touched[i] > max_touched) {
            max_touched = touched[i];
            max_idx = i + 1; // Store the light number (1-based index)
        }
    }

    std::cout << "Max touched: " << max_idx << std::endl;

    CUDA_CHECK(cudaFree(d_connections));
    CUDA_CHECK(cudaFree(d_touched_in));
    CUDA_CHECK(cudaFree(d_touched_out));
    return 0;
}
