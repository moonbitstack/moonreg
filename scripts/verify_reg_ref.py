import json

# Reference bitwise field insert/extract + W1C register transitions
raw = 0x12340000
# Field: offset=4, width=3 (bits 6:4), insert val=5
mask = ((1 << 3) - 1) << 4
inserted = (raw & ~mask) | ((5 << 4) & mask)
extracted = (inserted & mask) >> 4

# W1C (Write-1-To-Clear): initial=0x0F, write 0x05 -> 0x0A
w1c_after = 0x0F & (~0x05 & 0xFFFFFFFF)

print(json.dumps({
    "inserted": inserted,
    "extracted": extracted,
    "w1c_after": w1c_after,
}, indent=2))
