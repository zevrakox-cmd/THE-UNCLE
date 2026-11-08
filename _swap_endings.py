#!/usr/bin/env python3
"""Swap existing Fragment Endings W/X/Y/Z/AA with new Story Variations."""
import io
import sys

path = r"G:\Games For Playstore\the-uncle\scripts\systems\game_manager.gd"

with io.open(path, "r", encoding="utf-8") as f:
    src = f.read()

# Locate the FRAGMENT ENDINGS block, from its comment header through the
# closing `}` of the "AA" entry (which is also the closing of ENDING_TEXT).
marker_start = "# ===========================================================================\n\t# FRAGMENT ENDINGS (W / X / Y / Z / AA)"
i_start = src.find(marker_start)
if i_start < 0:
    print("ERROR: start marker not found", file=sys.stderr)
    sys.exit(1)

# End marker: locate the AA entry's closing body line + the dictionary's
# final `\t}`. We search for the exact byte sequence that uniquely marks
# the end of the AA entry.
aa_body_end_marker = 'You wait for the kitchen to be quiet again.""",\n\t},\n}'
i_end = src.find(aa_body_end_marker, i_start)
if i_end < 0:
    print("ERROR: AA-end marker not found", file=sys.stderr)
    sys.exit(1)
# i_end points to the start of `You wait...`; the slice [i_start:i_end] is
# everything we want to replace. The full AA entry (including its body)
# starts BEFORE this position. We want to keep the original closing of
# the AA entry (which is `""",\n\t},\n}`). So old_block = src[i_start:i_end].
# Replacement must end with `"""\n\t},\n}` to close the AA entry and the
# ENDING_TEXT dictionary cleanly.
old_block = src[i_start:i_end]

# Build new_block from a single raw string read from an external file so
# we can avoid Python triple-quote edge cases. Write the new block first.
new_block_path = r"G:\Games For Playstore\the-uncle\_new_block.txt"
with io.open(new_block_path, "r", encoding="utf-8") as f:
    new_block = f.read()

# Append the closing `,\n\t},\n}` — the body string ends with `"""`
# in the file; we need to add `,` to terminate the body key-value pair,
# then `\n\t},` to close the AA entry, then `\n}` to close ENDING_TEXT.
new_block += ",\n\t},\n}"

new_src = src[:i_start] + new_block

with io.open(path, "w", encoding="utf-8") as f:
    f.write(new_src)

print(f"OK: replaced {len(old_block)} chars with {len(new_block)} chars")
print(f"old start offset: {i_start}")
print(f"old end offset: {i_end}")