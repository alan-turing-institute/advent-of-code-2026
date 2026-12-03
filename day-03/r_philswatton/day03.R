trees <- readLines("input.txt") |>
  strsplit("") |>
  do.call(rbind, args=_) == "#"

n <- nrow(trees)
m <- ncol(trees)

# From a corner P w/ coords (x,y), other corners from vector (a,b) are at
# (x+a, y+b), (x-b, y+a), (x+a-b, y+a+b). row=y coord, col=x coord
count_squares <- function(a, b) {
  y <- 1:(n - a - b)
  x <- (b + 1):(m - a)
  sum(trees[y, x] & trees[y+b, x+a] & trees[y+a, x-b] & trees[y+a+b, x+a-b])
}

part1 <- sapply(1:(m-1), function(x) count_squares(x, 0)) |> sum()
grid <- expand.grid(1:(m-1), 1:(m-1))
part2 <- apply(grid[rowSums(grid) <= (m-1),], 1, function(p) count_squares(p[1], p[2])) |> sum()

cat("Part 1: ", part1, "\nPart 2: ", part1 + part2)
