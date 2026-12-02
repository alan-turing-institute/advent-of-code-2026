input <- readLines("input.txt")

sorted_id_counts <- input |> table() |> sort(decreasing=TRUE)
id_product <- function(f) names(f(sorted_id_counts, 3)) |> as.integer() |> prod()

cat("Part 1: ", id_product(head), "\nPart 2: ", id_product(tail))
