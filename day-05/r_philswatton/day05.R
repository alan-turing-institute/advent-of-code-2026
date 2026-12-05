buttons <- strsplit(readLines("input.txt"), " ")[[1]] |>
  gsub("\\[|\\]", "", x=_)


# Buttons
append_button <- function(input, button) if (input == "0") button else paste0(input, button)

arithmetic_button <- function(input, button) paste0(input, button) |>
  gsub("/", "%/%", x=_) |>
  parse(text=_) |>
  eval() |>
  as.character()

substitute_button <- function(input, button) {
  values <- strsplit(button, "->")[[1]]
  gsub(values[1], values[2], input)
}

oct_button <- function(input) sprintf("%o", as.numeric(input))

bksp_button <- function(input) if (nchar(input) == 1) "0" else substring(input, 1, nchar(input)-1)

# Button routing
apply_button <- function(input, button) {
  if (substr(button, 1, 1) %in% c("*", "/")) return(arithmetic_button(input, button))
  if (grepl("->", button)) return(substitute_button(input, button))
  if (button %in% c("oct", "bksp")) return(list("oct"=oct_button, "bksp"=bksp_button)[[button]](input))
  return(append_button(input, button))
}


# Part 1
options <- c(
  as.list(buttons),
  asplit(expand.grid(buttons, buttons), 1),
  asplit(expand.grid(buttons, buttons, buttons), 1)
)
part1 <- lapply(options, function(buttons) Reduce(apply_button, buttons, "0")) |>
  unlist() |>
  unique() |>
  as.numeric() |>
  sum()


# Part 2
bfs_button <- function(buttons, visited="0", queue="0") {
  if (length(queue) == 0) return(visited)
  state <- queue[1]
  new_states <- sapply(buttons, function(button) apply_button(state, button))
  new_states <- unique(new_states[nchar(new_states) < 5])
  queue <- c(queue[-1], new_states[!new_states %in% visited])
  visited <- unique(c(visited, new_states[!new_states %in% visited]))
  Tailcall(bfs_button, buttons, visited, queue)
}
part2 <- bfs_button(buttons)|>
  unique() |>
  as.numeric() |>
  sum()


# Write out
cat("Part 1: ", part1, "\nPart 2: ", part2)





