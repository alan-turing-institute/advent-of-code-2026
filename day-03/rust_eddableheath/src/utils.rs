pub fn read_input(file_path: &str) -> Result<String, std::io::Error> {
    std::fs::read_to_string(file_path)
}

pub fn parse_input(input: &str) -> Vec<i32> {
    input
        .lines()
        .filter_map(|line| line.parse::<i32>().ok())
        .collect()
}

pub fn read_lines(file_path: &str) -> Result<Vec<i32>, std::io::Error> {
    let content = read_input(file_path)?;
    Ok(parse_input(&content))
}