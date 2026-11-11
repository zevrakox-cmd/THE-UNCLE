import re

with open('assets/models/environment/House.fbx', 'rb') as f:
    data = f.read()

for m in re.finditer(rb'Model:\s*\d+,\s*"Model::Door"', data):
    start = max(0, m.start() - 50)
    end = min(len(data), m.end() + 800)
    print(data[start:end].decode('ascii', errors='ignore'))
