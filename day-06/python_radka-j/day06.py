from collections import defaultdict

# =========================================
# Load input
# =========================================

with open("input.txt") as f:
    lines = f.read().splitlines()
    
# for each light, get all the other lights it is connected to
lights = defaultdict(list)
for line in lines:
    key, vals = line.split("-")
    adj_lights = vals.split(",")
    lights[key].extend(adj_lights)
    # light links go in both directions
    for light_id in adj_lights:
        lights[light_id].append(key)
    
# =========================================
# Part 1: find the light in the middle of the grid
# 
# move along the grid in a "spiral", start on the outer ring and move inwards
# - start with lights on the edge of the grid
# - for each visited light, find lights it is connected to
# - add new adjacent lights to path (i.e., not visited yet & not already in the queue)
# the last light that reach will be the one in the center
# =========================================

# get all lights on the edges based on number of links they have (skip corners)
edge_lights = [l for l in lights.keys() if len(lights[l])==3]

# track what lights already visited so don't backtrack
visited = edge_lights.copy()

queue = [(0, light) for light in edge_lights]
while queue:
    # use a queue instead of a stack to ensure that move inwards (FIFO)
    level, light = queue.pop(0)
    for adj_light in lights[light]:
        # visit each light only once
        if adj_light not in visited:
            queue.append((level+1, adj_light))  
            visited.append(adj_light)

# the last visited light is the one in the middle of the grid
grid_center = visited[-1]
print("Part 1: ", grid_center)

# =========================================
# Part 2: find coordinates of a light with ID 2026.
# 
# Given: 
# - light with ID 1 goes at coordinates 47,30
# - light with ID 2 goes at coordinates 29,59
# - light with ID 3 goes at coordinates 56,35
#
# We can find coordinate of a point if we have distances between that point 
# and the known coordinates (with 3 points this does not guarantee a unique solution)
## =========================================

def manhattan_distance(coord1, coord2):
    return abs(coord1[0] - coord2[0]) + abs(coord1[1] - coord2[1])

def get_distance(light1, light2, lights=lights):
    """
    find minimum numbers of moves to get from light1 to light2
    """
    min_distance = len(lights)
    visited = []
    # get neighbours of first light and continue until reach second light
    queue = [(0, light) for light in lights[light1]]
    while queue:
        dist, light = queue.pop(0)
        dist += 1
        if light == light2:
            min_distance = min(min_distance, dist)
        if dist + 1 < min_distance:
            for light in lights[light]:
                if light not in visited:
                    queue.append((dist, light))
                    visited.append(light)
    return min_distance

def find_candidate_coords(light_id, coords):
    """
    Given a light ID, find possible coordinates for its position given the known
    coordinates for lights 1,2 and 3
    """
    # grid is 41x41 so define large enough seach space around one of the known points
    min_x = coords["1"][0]-40
    max_x = coords["1"][0]+40
    min_y = coords["1"][1]-40
    max_y = coords["1"][1]+40
        
    # search for coordinates that have the right distance to the known lights
    distances = [get_distance(light_id, known_light) for known_light in coords.keys()]
    candidates = []
    for i in range(min_x, max_x):
        for j in range(min_y, max_y):
            found = True
            for n, light in enumerate(coords.values()):
                d = manhattan_distance(light, [i,j])
                if d != distances[n]:
                    found = False
            if found:
                candidates.append([i,j])
    return candidates
    
known_coords = {"1": [47,30], "2":[29,59], "3":[56,35]}
# !! the below returns a line of possible solutions for light 2026 !!
# print("Part 2: ", find_candidate_coords("2026", known_coords))

# to get a unique solution, we need to know at least one other coordinate 
# the trilateration approach does not guarantee a unique solution but it can provide one
# in some cases --> we can use it to locate the position of at least one more light
# below we search through the edge lights until we get the coordinates for one of them
for light in edge_lights:
    candidates = find_candidate_coords(light, known_coords)
    if len(candidates) == 1:
        known_coords[light] = candidates[0]
        break

# we now have 4 known coordinate points to check against
print("Part 2: ", find_candidate_coords("2026", known_coords))
