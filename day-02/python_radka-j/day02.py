# =============================
# Part 1
# follow program and compute distance travelled
# =============================

def dist(wpt1, wpt2):
    """Return distance between two waypoints ordered in repeating pattern of roygbv"""
    diff = "roygbv".index(wpt2) - "roygbv".index(wpt1)
    if diff > 0:
        return diff
    else:
        return diff + 6

def calc_distance(program):    
    """Return distance travelled"""
    curr_waypoint = "r"
    dist_travelled = 0
    for waypoint in program:   
        dist_travelled += dist(curr_waypoint, waypoint)
        curr_waypoint = waypoint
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