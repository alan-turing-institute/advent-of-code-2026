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
visited_lights = edge_lights

queue = edge_lights.copy()
while queue:
    # use a queue instead of a stack to ensure that move inwards (FIFO)
    light = queue.pop(0)
    visited_lights.append(light)
    for adj_light in lights[light]:
        # visit each light only once
        if adj_light not in visited_lights and adj_light not in queue:
            queue.append(adj_light)  

# the last visited light is the one in the middle of the grid
print("Part 1: ", visited_lights[-1])

# =========================================
# Part 2: find coordinates of a light with ID 2026
# 
# from the instructions: 
# - light with ID 1 goes at coordinates 47,30
# - light with ID 2 goes at coordinates 29,59
# - light with ID 3 goes at coordinates 56,35
# use this to figure out the grid orientation 
## =========================================

print("Part 2: ")