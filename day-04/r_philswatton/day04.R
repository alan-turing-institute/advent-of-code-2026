barcodes <- readLines("input.txt")


is_periodic <- function(chars, size) {
  if (length(chars) < size) return(FALSE)
  Find(
    f = function(n) {
      group <- chars[(seq_along(chars) %% size) == n]
      length(unique(group[group != "?"])) > 1
    },
    x = seq_len(size) - 1
  ) |> is.null()
}

check_barcodes <- function(size) {
  sapply(strsplit(barcodes, ""), function(x) is_periodic(x, size))
}

# Part 1
sizes <- seq_len(max(nchar(barcodes)))
matches <- sapply(sizes, check_barcodes)
part1 <- apply(matches, 1, which.max) |> sum()

# Part 2
one_big_barcode <- unlist(strsplit(barcodes, ""))
part2 <- Find(function(n) is_periodic(one_big_barcode, n), seq_along(one_big_barcode))

# Print out
cat("Part 1: ", part1, "\nPart 2: ", part2)




# Original Part 1 fn
is_periodic <- function(chars, size) {
  if (length(chars) < size) return(FALSE)
  groups <- split(chars, seq_along(chars) %% size)
  all(sapply(groups, function(group) length(unique(group[group != "?"])) <= 1))
}



