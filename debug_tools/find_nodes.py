import os
import re

path = 'the-uncle/scenes/environment/house.tscn'
with open(path, 'r', encoding='utf-8') as f:
    text = f.read()

nodes = re.findall(r'\[node name="([^"]+)"', text)
print('Total nodes in house.tscn:', len(nodes))
print('Sample nodes:', nodes[:20])
matches = [n for n in nodes if any(k in n.lower() for k in ['chair', 'table', 'dining', 'kitchen', 'foyer', 'door', 'uncle'])]
print('Relevant matches:', matches)
