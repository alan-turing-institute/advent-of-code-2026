seed = "mqgvswdt"
start_idx = 1243 # Python idx 1242 
length = 16

# =========================================
# Part 1: extend sequence and find password given start index in sequence and length
# =========================================

# extend sequence to desired length
seq = seed
i = 0
while len(seq) < start_idx+length:
    chunk = seq[i:i*2+1]
    seq += chunk[::-1]
    i += 1

# get section of sequence that holds the password, account for Python indexing
print("Part 1: ", seq[start_idx-1:start_idx+length-1])

# =========================================
# Part 2: find password if start index is much later in the sequence
#
# indexes of chars being appended at each n-th iteration (before reversing them):
# 1 [1] 
# 2 [2, 3]
# 3 [3, 4, 5]
# 4 [4, 5, 6, 7]
# 5 [5, 6, 7, 8, 9]
# ...
# n  [n, n+1, ..., 2n-1]
#
# if we can figure out what iteration creates the index we are looking for
# we can work backwords to a character in the original seed sequence that 
# is the one that will appear at the target index
# =========================================

def find_iter(idx):
    """find iteration at which idx was added to the sequence"""
    i = 1
    while idx > 0:
        idx -= i
        i += 1
    return i
    
def find_char_idx(target_idx, niter, nchars):
    """
    find index of the seed char that corresponds to char at target_idx given the: 
    - n-th iteration the target_idx was created at (niter)
    - sequence length at that iteration (nchars)
    """
    for n in range(niter, 0, -1):
        # check if idx was created during this iteration
        # by comparing against number of characters in sequence at previous iteration
        prev_nchars = nchars - n
        if target_idx >= prev_nchars:
            # find where in the chunk created at this iteration the char is placed
            offset = target_idx - prev_nchars
            # update what idx in the sequence the char at target_idx came from
            target_idx = (2 * n - 2) - offset
        nchars = prev_nchars
    return target_idx
    
# find iteration number and sequence length to get to the desired password start index
start_idx += 100000000000000
seed_length = len(seed)
niter = find_iter(start_idx)
nchars = niter * (niter + 1) // 2 + seed_length

# construct password
password = ""
# account for Python indexing
for idx in range(start_idx-1, start_idx+length-1):
    i = find_char_idx(idx, niter, nchars)
    password += seed[i]
    
print("Part 2: ", password)
