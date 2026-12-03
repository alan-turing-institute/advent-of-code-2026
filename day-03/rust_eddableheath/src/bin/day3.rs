use aoc_2026::utils::read_input;
use std::collections::HashSet;


fn main() {
    // Read input file and parse it into a matrix of ones and zeros
    let input = read_input("inputs/day3_input.txt").expect("Failed to read input from the file");    

    // Count points only
    let points: HashSet<(usize, usize)> = input
        .lines()
        .enumerate()
        .flat_map(|(r, line)| {
            line.chars()
                .enumerate()
                .filter(|&(_, ch)| ch == '#')
                .map(move |(c, _)| (r, c))
        })
        .collect();
    
    let size = input.lines().count();

    let squares: usize = points
        .iter()
        .map(|&(r, c)| {
            (1..size)
                .filter(|&d| {
                    [(r, c+d), (r+d, c), (r+d, c+d)]
                        .iter()
                        .all(|p| points.contains(p))
                })
                .count()
        })
        .sum();

    println!("The total number of squares is: {}", squares);
    
    // Part two, count all rotated squares
    let new_points: HashSet<(i32, i32)> = input
        .lines()
        .enumerate()
        .flat_map(|(r, line)| {
            line.chars()
                .enumerate()
                .filter(|&(_, ch)| ch == '#')
                .map(move |(c, _)| (r as i32, c as i32))
        })
        .collect();

    let all_squares = new_points
        .iter()
        .flat_map(|&a| new_points.iter().map(move |&b| (a, b)))
        .filter(|&(a, b)| a != b)
        .filter(|&((ar, ac), (br, bc))| {
            let (pr, pc) = (ac - bc, br - ar);
            new_points.contains(&(ar + pr, ac + pc)) &&  new_points.contains(&(br + pr, bc + pc))
        })
        .count();

    assert_eq!(all_squares % 4, 0);
    println!("The total number of rotated squares is: {}", all_squares / 4);
}


// Claude suggested optimised version
// use aoc_2026::utils::read_input;
// use std::collections::HashSet;

// type Point = (i32, i32);

// /// Counts squares with corners in `points` whose side vector `(dr, dc)` passes `keep`.
// fn count_squares(points: &HashSet<Point>, keep: impl Fn(i32, i32) -> bool) -> usize {
//     let hits = points
//         .iter()
//         .flat_map(|&a| points.iter().map(move |&b| (a, b)))
//         .filter(|&((ar, ac), (br, bc))| {
//             let (dr, dc) = (br - ar, bc - ac);
//             (dr, dc) != (0, 0)
//                 && keep(dr, dc)
//                 && points.contains(&(ar - dc, ac + dr))
//                 && points.contains(&(br - dc, bc + dr))
//         })
//         .count();
//     hits / 4 // each square is found once per side
// }

// fn main() {
//     let input = read_input("inputs/day3_input.txt").expect("Failed to read input");
//     let points: HashSet<Point> = input
//         .lines()
//         .enumerate()
//         .flat_map(|(r, line)| line.match_indices('#').map(move |(c, _)| (r as i32, c as i32)))
//         .collect();

//     println!("Part 1: {}", count_squares(&points, |dr, dc| dr == 0 || dc == 0));
//     println!("Part 2: {}", count_squares(&points, |_, _| true));
// }