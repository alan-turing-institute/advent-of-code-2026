use aoc_2026::utils::read_input;

fn main() {
    // Read the input file, parse by character, and print the content to check it's working
    let file_path = "inputs/day2_input.txt";
    let content = read_input(file_path).expect("Failed to read input from the file").trim().chars().collect::<Vec<char>>();
    
    // Add initial distance from start to first character
    let mut total_distance = compare_current_and_next('r', content[0]);

    // Iterate through the characters in the input string and sum the distances between them
    for i in 0..content.len() - 1 {
        total_distance += compare_current_and_next(content[i], content[i + 1]);
    }

    println!("The total distance travelled is: {}", total_distance);

    // Part 2: Rearrange the input string to maximise the distance travelled
    let mut rearranged_content = content.clone();
    rearranged_content.sort_by_key(|&c| match c {
        'r' => 0,
        'v' => 1,
        'b' => 2,
        'g' => 3,
        'y' => 4,
        'o' => 5,
        _ => 6, // For any other characters, place them at the end
    });

    let mut max_distance = compare_current_and_next('r', rearranged_content[0]);
    for i in 0..rearranged_content.len() - 1 {
        max_distance += compare_current_and_next(rearranged_content[i], rearranged_content[i + 1]);
    }
    
    println!("The maximum distance travelled is: {}", max_distance);
}


fn compare_current_and_next(current: char, next: char) -> i32 {
    let pattern = ['r', 'o', 'y', 'g', 'b', 'v'];
    let current_index = pattern.iter().position(|&c| c == current).unwrap();
    let next_index = pattern.iter().position(|&c| c == next).unwrap();
    match next_index.cmp(&current_index) {
        std::cmp::Ordering::Greater => (next_index - current_index) as i32,
        std::cmp::Ordering::Less => (pattern.len() - current_index + next_index) as i32,
        std::cmp::Ordering::Equal => pattern.len() as i32, // If they are the same, we need to complete a full cycle
    }
}


// Ponytail Claude suggested optimised version

// use itertools::Itertools;
// use std::iter::once;

// const CYCLE: &str = "roygbv";

// /// Steps forward around the colour cycle from `a` to the next `b` (a full lap if equal).
// fn step(a: char, b: char) -> usize {
//     let (n, i, j) = (CYCLE.len(), CYCLE.find(a).unwrap(), CYCLE.find(b).unwrap());
//     (j + n - 1 - i) % n + 1
// }

// fn distance(path: impl Iterator<Item = char>) -> usize {
//     once('r').chain(path).tuple_windows().map(|(a, b)| step(a, b)).sum()
// }

// fn main() {
//     let input = read_input("inputs/day2_input.txt").unwrap();
//     let chars = input.trim().chars();
//     println!("Part 1: {}", distance(chars.clone()));
//     println!("Part 2: {}", distance(chars.sorted_by_key(|&c| "rvbgyo".find(c))));
// }