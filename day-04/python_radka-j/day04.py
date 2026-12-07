with open("input.txt") as f:
    barcodes = f.read().splitlines()
    
# =========================================
# Part 1: find minimum number of instruction needed to print each barcode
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
    
    # start with single character instructions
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
# instead of creating full instructions to test gradually
# grab first N elements of barcode - does repeating it complete the barcode?
# if not -> try N+1
# =========================================

def create_chunks(end_idx, barcode):
    """Chunk the barcode given an end index of first chunk"""
    first_chunk = barcode[:end_idx]
    size = len(first_chunk)
    start = 0
    chunks = []
    while start < len(barcode):
        chunks.append(barcode[start:start + size])
        start += size
    return chunks

def check_the_same(chunks):
    """Check if all chunks follow the same pattern of instructions"""
    # all chunks are equal size except last one, which might be shorter
    for i in range(len(chunks[0])):
        chars = [chunk[i] for chunk in chunks if len(chunk) > i and chunk[i] != "?"]
        if len(set(chars)) > 1:
            return False
    return True

barcode = "".join(barcodes)
n_instructions = len(barcode)
for i in range(1, len(barcode)):
    chunks = create_chunks(i, barcode)
    if check_the_same(chunks):
        n_instructions = i
        break
        
print("Part 2: ", n_instructions)  