
# input
buttons = "[/3] [7] [*9] [0->1] [9] [*6] [bksp] [1->9] [oct]".split()

def compute(val, button):
    "update val given button press"
    if button[1] == "*":
        return val * int(button[2:-1])
    elif button[1] == "/":
        return val // int(button[2:-1])
    elif button[1] == "o":
        return int(oct(val)[2:])
    elif button[1] == "b":
        if val < 10:
            return 0
        else:
            return int(str(val)[:-1])
    elif button[2] == "-":
        char1, char2 = button[1:-1].split("->")
        return int(str(val).replace(char1, char2))
    else:
        return int(str(val) + button[1:-1])


# =========================================
# Part 1: what number can get to with at most 3 button presses
# =========================================

# store all values reached
all_vals = []

# start val is always 0, also track number of button presses
stack = [(0, button, 1) for button in buttons]

while stack:
    val, button, n_press = stack.pop()
    new_val = compute(val, button)
    all_vals.append(new_val) 
    if n_press < 3:
        for button in buttons:
            stack.append((new_val, button, n_press + 1))   

# sum all unique values reached
print("Part 1: ", sum(set(all_vals)))

# =========================================
# Part 2: what number can get to with ANY number of button presses (max 4 digits)
# =========================================

all_vals = []
stack = [(0, button) for button in buttons]

while stack:
    val, button = stack.pop()
    new_val = compute(val, button)
    # no longer track button presses
    # stop if reach a value that have already seen or exceed 4 digit limit
    if len(str(new_val)) <= 4 and new_val not in all_vals:
        all_vals.append(new_val) 
        for button in buttons:
            stack.append((new_val, button))   

# sum all unique values reached
print("Part 2: ", sum(all_vals))

