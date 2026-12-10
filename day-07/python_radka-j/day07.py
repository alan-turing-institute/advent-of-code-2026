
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
    location = instruct[0]
    if "at" in instruct:
        coordinates[location] = [int(val) for val in instruct[3].split(",")]
    elif "between" in instruct:
        loc1, loc2 = instruct[-1], instruct[-3]
        # put instruction back on stack if dont have coordinates yet
        if loc1 not in coordinates or loc2 not in coordinates:
            instructions.append(instruct)
        else:
            coord1, coord2 = coordinates[loc1], coordinates[loc2]
            coordinates[location] = [(coord1[0]+coord2[0])/2, (coord1[1]+coord2[1])/2]
    elif "from" in instruct:
        from_loc = instruct[-1]
        # put instruction back on stack if dont have coordinates yet
        if from_loc not in coordinates:
            instructions.append(instruct)
        else:
            coord = coordinates[from_loc]
            dist = [int(val) for val in instruct[2].split(',')]
            coordinates[location] = [coord[0]+dist[0], coord[1]+dist[1]]
            
print("Part 1: ", coordinates['SHOVEL'])

# =========================================
# Part 2: find coordinates of X
# =========================================