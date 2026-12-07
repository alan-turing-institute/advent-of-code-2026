with open("input.txt") as f:
    barcodes = f.read().splitlines()
    
# =========================================
# Part 1: find minimum number of instruction needed to print each barcode
# 
# barcode can be made up of a repeating pattern, find that pattern
# --> start with length 1 instructions and gradually build up
# =========================================

def can_print(barcode, instruct):
    """check if instruction is sufficient to print full barcode"""
    # instruction is repeated until the barcode is completed
    repeat_instruct = instruct * len(barcode)
    for i, char in enumerate(barcode):
        if char != "?":
            if char != repeat_instruct[i]:
                return False
    return True

def get_min_instructions(barcode):
    """get minimum number of instructions required to print barcode"""
    
    # get the set of characters used in the barcode
    to_print_chars = set([char for char in barcode if char != "?"])
    
    # start with single character instructions - some barcodes are completed with this
    instructions = list(to_print_chars)
    if len(instructions) <= 1:
        return 1
    
    # gradually build up lenght of instructions to check
    else:
        while instructions:
            instruct = instructions.pop(0)
            if can_print(barcode, instruct):
                return len(instruct)
            else:
                # get characters left to print in the barcode
                to_print_chars = set([char for char in barcode[len(instruct):] if char != "?"])
                for char in to_print_chars:
                    # only consider instructions consistent with the remaining pattern
                    if barcode[len(instruct)] == char or barcode[len(instruct)] == "?":
                        instructions.append(instruct+char)
         
# return sum of all instructions             
n_instructions = 0
for barcode in barcodes:
    n_instructions += get_min_instructions(barcode)

print("Part 1: ", n_instructions)

# =========================================
# Part 2: treat all barcodes as a single one, find min instructions to print it
# 
# the barcode is now too long to do the same as above
#
# the instructions have to start with the first character in the barcode ("r")
# --> get all "r" indexes, for each one check if it can be used to split the barcode
#     such that the pattern before the split repeats in the remainder
#     this is the minimum instruction required to print the full barcode
# =========================================

def create_chunks(end_idx, barcode=barcode):
    """Chunk the barcode given an end index of first chunk"""
    first_chunk = barcode[:end_idx]
    size = len(first_chunk)
    start = 0
    chunks = []
    while start < len(barcode):
        chunks.append(barcode[start:start + size])
        start += size
    return chunks

def check(chunks):
    """Check if all chunks follow the same pattern of instructions"""
    # all chunks are equal size except last one, which might be shorter
    for i in range(len(chunks[0])):
        chars = [chunk[i] for chunk in chunks if len(chunk) > i and chunk[i] != "?"]
        if len(set(chars)) > 1:
            return False
    return True

# we are looking for character sequence that starts with "r" and repeats in the barcode 
# i.e., r***r***r...
barcode = "".join(barcodes)
r_idx = [i for i,char in enumerate(barcode) if char=="r"]
n_instructions = len(barcode)
for i in r_idx[1:]:
    chunks = create_chunks(i, barcode)
    if check(chunks):
        n_instructions = i
        break
    
# it is possible for the instruction to be a multiple repeat of a smaller set
# this would happen if the start of the next repeat of the instruction was degraded 
# i.e., the barcode would have "?" instead of "r" (e.g., r***?***r...)
for i in range(2, n_instructions // 2):
    if n_instructions % i == 0:
        chunks = create_chunks(n_instructions//i)
        if check(chunks):
            n_instructions //= i
            break

print("Part 2: ", n_instructions)
        