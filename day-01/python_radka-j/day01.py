from collections import Counter

with open("input.txt") as f:
    lines = f.read().splitlines()
    
    
def multiply(kv_pairs):
    res = 1
    for (k,_) in kv_pairs:
        res *= int(k)
    return res


counts = Counter(lines)
sorted_counts = counts.most_common()

# ======================================
# PART 1: multiply most common 3
# ======================================

print("Part 1: ", multiply(sorted_counts[:3]))

# ======================================
# PART 2: multiply least common 3
# ======================================

print("Part 2: ", multiply(sorted_counts[-3:]))