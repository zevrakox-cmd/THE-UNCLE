import re

with open('g:/Games For Playstore/the-uncle/assets/environment/house/Models/House.fbx', 'rb') as fb:
    data = fb.read()

models = re.findall(b'Model::([a-zA-Z0-9_]+)', data)
unique_models = sorted(list(set(m.decode('utf-8', errors='ignore') for m in models)))
print('Total models in House.fbx:', len(unique_models))
for m in unique_models:
    if any(k in m.lower() for k in ['chair', 'table', 'flower', 'couch', 'sofa', 'desk', 'plate', 'food', 'seat', 'dining']):
        print('  -', m)
