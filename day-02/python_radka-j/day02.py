
# =============================
# Part 1
# follow program and compute distance travelled
# =============================

def calc_distance(program, start_pos="r"):

    waypoints = "roygbv" # repeating pattern

    # start at "r" waypoint
    curr_pos = waypoints.index(start_pos)

    dist_travelled = 0
    for waypoint in program:
        found = False
        while not found:
            curr_pos += 1
            dist_travelled += 1
            if curr_pos >= len(waypoints):
                curr_pos = 0
            if waypoints[curr_pos] == waypoint:
                found = True
    
    return dist_travelled
      
test_programs = ["roygbv", "vbgyor", "vvvvvv"]
program = test_programs[0]
          
print("Part 1: ", calc_distance(program))   


# =============================
# Part 2
# rearrange program to maximize distance travelled
# =============================

from collections import Counter

test_programs = ["vrvbvg", "groovyyoyo", "roygbvroygbvroygbv"]
program = test_programs[0]

waypoint_counts = Counter(program)

# max distance is to the same waypoint, then the one before it etc.
# loop backwards through waypoint order 
new_program = ""
for waypoint in "rvbgyo":
    if waypoint in waypoint_counts:
        new_program += waypoint * waypoint_counts[waypoint]

print("Part 2: ", calc_distance(new_program))