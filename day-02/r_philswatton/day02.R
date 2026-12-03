input <- readLines("input.txt")

waypoints <- strsplit("roygbv", "")[[1]]
program <- (match(strsplit(input, "")[[1]], waypoints) - 1) %% 6

travel <- function(program) sum((program - c(0, program[-length(program)]) - 1) %% 6 + 1)

cat("Part 1: ", travel(program), "\nPart 2: ", travel((-sort((-program) %% 6)) %% 6))
