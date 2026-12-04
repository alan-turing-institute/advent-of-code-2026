import itertools

# =========================================
# Load grid
# =========================================

def get_input(filepath="input.txt"):
    with open(filepath) as f:
        lines = f.read().splitlines()
    return [list(line) for line in lines]

grid = get_input()


# =========================================
# Part 1: count number of squares made by trees in a grid
# =========================================

n_squares = 0

# get all pairs of trees in a row
# for each pair, check if a tree pair exists at the same dist exactly below them
for i, row in enumerate(grid[:-1]):
    trees_idx = [j for j,char in enumerate(row) if char=="#"]
    tree_pairs = itertools.combinations(trees_idx, 2)
    for (idx1, idx2) in tree_pairs:
        dist = idx2-idx1
        if i+dist < len(grid):
            if grid[i+dist][idx1]=="#" and grid[i+dist][idx2]=="#":
                n_squares += 1

print("Part 1: ", n_squares)
            

# =========================================
# Part 2: include rotated squares
# =========================================

def finish_square(pt1, pt2):
    i,j = pt1
    i2,j2 = pt2
    j_offset, i_offset = i2-i, j2-j
    pt3 = [i+i_offset, j-j_offset]
    pt4 = [i2+i_offset, j2-j_offset]
    return pt3, pt4

def is_in_grid(pt, g=grid):
    i,j = pt
    return i < len(g) and i >= 0 and j < len(g[0]) and j >= 0
    
def is_tree(pt, g=grid):
    i,j = pt
    return grid[i][j] == "#"

for i, row in enumerate(grid[:-1]):
    trees_idx = [j for j,char in enumerate(row) if char=="#"]
    for j in trees_idx:
        tree1 = [i,j]
        # find trees in rows below and to the right to make top side of a square with
        # then see if trees exist in the grid to finish the square
        for i2 in range(i+1, len(grid)):
            for j2 in range(j+1, len(grid[0])):
                if grid[i2][j2] == "#":
                    tree2 = [i2, j2]
                    pt3, pt4 = finish_square(tree1, tree2)
                    if is_in_grid(pt3) and is_in_grid(pt4):
                        if is_tree(pt3) and is_tree(pt4):
                            n_squares += 1
                
print("Part 2: ", n_squares)