use aoc_2026::utils::read_lines;
use std::collections::HashMap;
use itertools::Itertools;

fn main() {
    // Read the input file and parse the lines into a vector of integers
    let file_path = "inputs/day1_input.txt";
    let lines = read_lines(file_path).expect("Failed to read lines from the file");

    // Count the occurrences of each number in the vector and sort by frequency in descending order
    let counts: HashMap<&i32, usize> = lines
        .iter()
        .counts();
    let mut count_vec: Vec<(&&i32, &usize)> = counts.iter().collect();
    count_vec.sort_by(|a, b| b.1.cmp(&a.1));

    // Part 1: Calculate the product of the top three numbers
    let top_three_multiplied: i32 = count_vec
        .iter()
        .take(3)
        .map(|(num, _)| **num)
        .product();
    println!("The product of the top three numbers is: {}", top_three_multiplied);

    // Part 2: Calculate the product of the bottom three numbers
    let bottom_three_multiplied: i32 = count_vec
        .iter()
        .rev()
        .take(3)
        .map(|(num, _)| **num)
        .product();
    println!("The product of the bottom three numbers is: {}", bottom_three_multiplied);
}


// Claude suggested optimised version
// fn main() {
//     let ranked: Vec<i32> = read_lines("inputs/day1_input.txt")
//         .unwrap()
//         .into_iter()
//         .counts()
//         .into_iter()
//         .sorted_by_key(|&(n, c)| (Reverse(c), n))
//         .map(|(n, _)| n)
//         .collect();

//     let top: i32 = ranked.iter().take(3).product();
//     let bottom: i32 = ranked.iter().rev().take(3).product();
//     println!("Part 1: {top}\nPart 2: {bottom}");
// }