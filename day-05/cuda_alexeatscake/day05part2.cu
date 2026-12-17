#include <cstdio> 
#include <vector>
#include <fstream>  // For file I/O
#include <iostream>  // For console output
// CUDA headers
#include <thrust/device_ptr.h>  // For device pointers
#include <thrust/sort.h>  // For sorting on device
#include <thrust/unique.h>  // For unique on device
#include <thrust/reduce.h>  // For summing on device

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
struct Instruct {char op; int a, b; };

__host__ __device__ long long ipow(long long base, int exp) {
    long long r = 1;
    while (exp-- > 0) r *= base;
    return r;
}

__device__ int apply_instruction(Instruct instruction, int value) {
    int result = 0, digit, place = 1, original = value;
    switch (instruction.op) {
        case 'n': // Store number
            result = value * 10 + instruction.a;
            break;
        case 'm': // Multiply
            result = value * instruction.a;
            break;
        case 'd': // Divide
            result = value / instruction.a;
            break;
        case 's': // Swap
            if (value == 0) {
                result = (instruction.a == 0) ? instruction.b : 0;
                break;
            }
            while (value > 0) {
                digit = value % 10;
                if (digit == instruction.a) digit = instruction.b;
                result += digit * place;
                place *= 10;
                value /= 10;
            }
            break;
        case 'o': // Octal
            while (value > 0) {
                result += (value % 8) * place;
                place *= 10;
                value /= 8;
            }
            break;
        case 'b': // Backspace
            result = value / 10;
            break;
        case 'x': // Null operation
            result = value;
            break;
        default:
            // Throw an error
            printf("Unknown instruction: %c\n", instruction.op);
            break;
    }
    if (result > 9999) {
        // If the result exceeds 4 digits, return the original value
        return original; 
    }else {
        // Otherwise, return the computed result
        return result;
    }
}

__global__ void microwave_kernel(
    Instruct *instructions,
    int *start_values,
    int *result_values,
    int unique_count
) {
    long tx_id = threadIdx.x;
    long bx_id = blockIdx.x;
    long by_id = blockIdx.y;
    long idx = bx_id * blockDim.x + tx_id;

    if (idx >= unique_count) {
        return; // Out of bounds, exit early
    }

    int result_loc = by_id * unique_count + idx;

    result_values[result_loc] = apply_instruction(
        instructions[by_id], start_values[idx]
    );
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
    Reading the file:
    [A]: _Number_ Stored as 'n'. Stores 1 number.
    [*A]: _Multiply_ Stored as 'm'. Stores 1 number.
    [/A]: _Divide_ Stored as 'd'. Stores 1 number.
    [A->B]: _Swap_ Stored as 's'. Stores 2 numbers.
    [oct]: _Octal_ Stored as 'o'. Stores 0 numbers.
    [bksp]: _Backspace_ Stored as 'b'. Stores 0 numbers.
    */

    std::vector<Instruct> instructions; // To store the instructions

    std::string in_tok;
    while (file >> in_tok) {
        if (in_tok[2] == ']') {
            // This is a single number instruction
            int value = in_tok[1] - '0'; // Convert char to int
            instructions.push_back({'n',value, 0});
        } else if (in_tok[1] == '*') {
            // This is a multiply instruction
            int value = in_tok[2] - '0'; // Convert char to int
            instructions.push_back({'m', value, 0});
        } else if (in_tok[1] == '/') {
            // This is a divide instruction
            int value = in_tok[2] - '0'; // Convert char to int
            instructions.push_back({'d', value, 0});
        } else if (in_tok[2] == '-' && in_tok[3] == '>') {
            // This is a swap instruction
            int value1 = in_tok[1] - '0'; // Convert char to int
            int value2 = in_tok[4] - '0'; // Convert char to int
            instructions.push_back({'s', value1, value2});
        } else if (in_tok == "[oct]") {
            // This is an octal instruction
            instructions.push_back({'o', 0, 0});
        } else if (in_tok == "[bksp]") {
            // This is a backspace instruction
            instructions.push_back({'b', 0, 0});
        } else {
            std::cerr << "Unknown instruction: " << in_tok << std::endl;
            return 1;
        }
    }

    // Add the null instruction at the end
    instructions.push_back({'x', 0, 0});
    // Print the instructions and their associated values
    // example input 12:
    for (int i = 0; i < instructions.size(); ++i) {
        std::cout << "Instruction: " << instructions[i].op
                  << ", Values: (" << instructions[i].a
                  << ", " << instructions[i].b << ")" << std::endl;
    }

    int start_value = 0; // Starting value for the microwave
    int num_instructions = instructions.size();
    int old_unique_count = 0;
    int unique_count = 1;
    int num_applications = 0;
    long long total = 0;

    Instruct *d_instructions;
    CUDA_CHECK(cudaMalloc(&d_instructions, instructions.size() * sizeof(Instruct)));
    CUDA_CHECK(cudaMemcpy(
        d_instructions,
        instructions.data(),
        instructions.size() * sizeof(Instruct),
        cudaMemcpyHostToDevice
    ));

    int *d_unique_values;
    CUDA_CHECK(cudaMalloc(&d_unique_values, unique_count * sizeof(int)));
    CUDA_CHECK(cudaMemset(
        d_unique_values,
        start_value,
        unique_count * sizeof(int)
    ));

    int *d_calculated_values;


    while (unique_count > old_unique_count) {
        num_applications++;
        old_unique_count = unique_count;

        CUDA_CHECK(cudaMalloc(
            &d_calculated_values, num_instructions * unique_count * sizeof(int)
        ));
        cudaMemset(
            d_calculated_values,
            start_value,
            num_instructions * unique_count * sizeof(int)
        );


        int num__blocks = (unique_count + BLOCK_SIZE - 1) / BLOCK_SIZE;
        dim3 grid(num__blocks, num_instructions);
        
        microwave_kernel<<<grid, BLOCK_SIZE>>>(
            d_instructions, d_unique_values, d_calculated_values, unique_count
        );

        thrust::device_ptr<int> t_values = thrust::device_pointer_cast(
            d_calculated_values
        );
        thrust::sort(t_values, t_values + num_instructions * unique_count);
        thrust::device_ptr<int> t_new_end = thrust::unique(
            t_values, t_values + num_instructions * unique_count
        );
        unique_count = t_new_end - t_values;
        total = thrust::reduce(t_values, t_values + unique_count, 0LL);

        CUDA_CHECK(cudaFree(d_unique_values));
        CUDA_CHECK(cudaMalloc(&d_unique_values, unique_count * sizeof(int)));
        CUDA_CHECK(cudaMemcpy(
            d_unique_values,
            d_calculated_values,
            unique_count * sizeof(int),
            cudaMemcpyDeviceToDevice
        ));
        CUDA_CHECK(cudaFree(d_calculated_values));

        printf(
            "After %d applications, unique values: %d, sum: %lld\n",
            num_applications, unique_count, total
        );

    }

    std::cout << "--- Final Results ---" << std::endl;
    std::cout << "Total unique values: " << unique_count << std::endl;
    std::cout << "Sum of unique values: " << total << std::endl;

    return 0;
}