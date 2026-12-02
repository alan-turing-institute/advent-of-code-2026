input <- readLines("input.txt")

waypoints <- ("roygbv" |> strsplit(""))[[1]]
idx <- seq_along(waypoints)
d <- outer(idx, idx, function(x, y) (y-x) %% length(waypoints))
diag(d) <- 6

traverse <- function(program, position="r", travelled=0) {
  if (nchar(program) == 0) return(travelled)
  target <- substr(program, 1, 1)
  travelled <- travelled + d[which(position == waypoints), which(target == waypoints)]
  Tailcall(traverse, substr(program, 2, nchar(program)), target, travelled)
}

rearrange <- function(program) {
  counts <- (program |> strsplit(""))[[1]] |> table()
  lapply(c("r", "v", "b", "g", "y", "o"), function(x) {
    n <- if (x %in% names(counts)) counts[[x]] else 0
    rep(x, n)
  }) |> Reduce(c, x=_) |> paste0(collapse="")
}

cat("Part 1: ", traverse(input), "\nPart 2: ", traverse(rearrange(input)))

