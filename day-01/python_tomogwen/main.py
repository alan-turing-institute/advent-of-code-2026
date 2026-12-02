# No AI(?!)

if __name__ == "__main__":

    path = "in.txt"
    with open(path, 'r') as f:
        input_list = [int(line.strip()) for line in f]

    counts = {}
    for key in input_list:
        if key in counts.keys():
            counts[key] += 1
        else:
            counts[key] = 1

    ordered_values = list({k: v for k, v in sorted(counts.items(), key=lambda item: -item[1])}.keys())
    
    print(f"Part One: {ordered_values[0]*ordered_values[1]*ordered_values[2]}")
    print(f"Part Two: {ordered_values[-1]*ordered_values[-2]*ordered_values[-3]}")
