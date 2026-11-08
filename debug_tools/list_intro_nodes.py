import re

with open(r'G:\Games For Playstore\the-uncle\scenes\cinematics\intro_prologue.tscn', 'r', encoding='utf-8') as f:
    text = f.read()

nodes = re.findall(r'\[node name="([^"]+)"\s*(?:type="([^"]+)")?(?:\s*parent="([^"]+)")?', text)
for n, t, p in nodes:
    print(f'{n} | type={t} | parent={p}')
