with open("input.txt") as f:
    instructions = [instruct.split() for instruct in f.read().splitlines()]
    
# =========================================
# Part 1: find coordinates of SHOVEL
# =========================================

# store coordinates of all points until find SHOVEL
coordinates = {}
while instructions:
    if "SHOVEL" in coordinates:
        break
    instruct = instructions.pop(0)
    loc = instruct[0]
    if "at" in instruct:
        coordinates[loc] = [int(val) for val in instruct[3].split(",")]
    elif "between" in instruct:
        loc1, loc2 = instruct[-1], instruct[-3]
        # put instruction back on stack if dont have coordinates yet
        if loc1 not in coordinates or loc2 not in coordinates:
            instructions.append(instruct)
        else:
            coord1, coord2 = coordinates[loc1], coordinates[loc2]
            coordinates[loc] = [(coord1[0]+coord2[0])/2, (coord1[1]+coord2[1])/2]
    elif "from" in instruct:
        from_loc = instruct[-1]
        if from_loc in coordinates:
            coord = coordinates[from_loc]
            dist = [int(val) for val in instruct[2].split(',')]
            coordinates[loc] = [coord[0]+dist[0], coord[1]+dist[1]]
        # put instruction back on stack if dont have coordinates yet
        else:
            instructions.append(instruct)

print("Part 1: ", coordinates['SHOVEL'])

# ========================================
# Part 2: find coordinates of X
#
# Doing the same as above does not work
# Instead, solve a linear system of equations Ax = b
# =========================================

import numpy as np

with open("input.txt") as f:
    instructions = [instruct.split() for instruct in f.read().splitlines()]
   
# get all unique variables
variables = []
for instruct in instructions:
    variables.append(instruct[0])
    if "from" in instruct:
        variables.append(instruct[-1])
    if "between" in instruct:
        variables.append(instruct[-3])
        variables.append(instruct[-1])
        
variables = list(set(variables))
n = len(variables)
x_idx = variables.index("X")

# construct A and b matrices
A = []
b = []
for instruct in instructions:
    row = np.zeros(n)
    if "at" in instruct:
        # loc = [x,y]
        loc = instruct[0]
        coords = [int(val) for val in instruct[3].split(",")]
        idx = variables.index(loc)
        row[idx] = 1
    elif "from" in instruct:
        # loc1 - loc2 = [x,y]
        loc1, loc2 = instruct[0], instruct[-1]
        idx1, idx2 = [variables.index(loc) for loc in [loc1, loc2]]
        row[idx1] = 1
        row[idx2] = -1
        coords = [int(val) for val in instruct[2].split(',')]        
    elif "between" in instruct:
        # loc1 is between loc2 and loc3
        # --> loc1 = (loc2 + loc3)/2
        # --> loc2 + loc3 - 2loc1 = 0
        loc1, loc2, loc3 = [instruct[idx] for idx in [0,-1,-3]]
        idx1, idx2, idx3 = [variables.index(loc) for loc in [loc1, loc2, loc3]]
        row[idx1] = -2
        row[idx2] = 1
        row[idx3] = 1
        coords = [0,0]
    A.append(row)
    b.append(coords)
    
# solve
A = np.array(A)
b = np.array(b)
solution, residuals, rank, _ = np.linalg.lstsq(A, b, rcond=None)

print("Part 2: ", solution[x_idx])