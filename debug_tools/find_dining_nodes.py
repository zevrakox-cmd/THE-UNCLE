import os

path = os.path.join(os.path.dirname(__file__), '..', 'scenes', 'environment', 'house.tscn')
with open(path, 'r', encoding='utf-8') as f:
    lines = f.readlines()

for i, l in enumerate(lines):
    if 'node name="Chair' in l or 'node name="DiningTable' in l or 'name="Table' in l:
        print(f'{i}: {l.strip()}')
        for j in range(1, 6):
            if i+j < len(lines):
                print(f'   {lines[i+j].strip()}')
