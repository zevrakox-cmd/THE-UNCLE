"""Migrate the older Uncle Ravi display copy to canonical Nadeem.
Resource paths, identifiers, English lookup aliases and the Urdu word for
narrator are preserved. Only translations whose English names Ravi change.
"""
import json,re
from pathlib import Path
import i18n_audit as audit
ROOT=Path(__file__).resolve().parents[1]
BACKUP=ROOT.parent/'_task_backups/legacy_identity_20261115'
pattern=re.compile(r'\bravi\b',re.I)
def rename(text):return pattern.sub(lambda m:'NADEEM' if m.group().isupper() else 'Nadeem',text)
changes=[]
for path in (ROOT/'scripts').rglob('*.gd'):
 if path.name=='i18n.gd':continue
 text=path.read_text(encoding='utf8');edits=[]
 for token in audit.tokenize(text):
  if token.kind!='string' or not audit.english(token.value) or not pattern.search(token.value):continue
  line=text.splitlines()[token.line-1]
  if any(word in line for word in ['get_node','find_child','load(','preload(','bone_name']):continue
  prefix='&' if token.raw.startswith('&') else ''
  edits.append((token.start,token.end,prefix+json.dumps(rename(token.value),ensure_ascii=False)))
  changes.append({'file':path.relative_to(ROOT).as_posix(),'line':token.line,'old':token.value,'new':rename(token.value)})
 if not edits:continue
 saved=BACKUP/path.relative_to(ROOT);saved.parent.mkdir(parents=True,exist_ok=True)
 if not saved.exists():saved.write_bytes(path.read_bytes())
 for begin,end,value in reversed(edits):text=text[:begin]+value+text[end:]
 path.write_text(text,encoding='utf8')
p=ROOT/'data/i18n_ur.json';data=json.loads(p.read_text(encoding='utf8'));strings=data['strings'];added=0
for old,translated in list(strings.items()):
 if pattern.search(old):
  new=rename(old);previous_alias=translated.replace('راوی','ندیم').replace('روی','ندیم')
  updated=re.sub(r'(?<!\w)(?:راوی|روی)(?!\w)','ندیم',translated)
  for key in [new,new.replace('Uncle Nadeem','Chachu Nadeem')]:
   if key not in strings:strings[key]=updated;added+=1
   elif strings[key]==previous_alias:strings[key]=updated
p.write_text(json.dumps(data,ensure_ascii=False,indent=1)+'\n',encoding='utf8')
history=[]
for saved in BACKUP.rglob('*.gd'):
 current=ROOT/saved.relative_to(BACKUP)
 before=audit.tokenize(saved.read_text(encoding='utf8'));after=audit.tokenize(current.read_text(encoding='utf8'))
 if len(before)!=len(after):raise ValueError('Unexpected token-count change '+str(current))
 for old_token,new_token in zip(before,after):
  if old_token.kind!='string':
   if old_token.raw!=new_token.raw:raise ValueError('Non-text change '+str(current))
  elif old_token.value!=new_token.value:
   history.append({'file':current.relative_to(ROOT).as_posix(),'line':old_token.line,'old':old_token.value,'new':new_token.value})
if history:(ROOT/'docs/legacy_identity_changes_2026-11-15.json').write_text(json.dumps(history,ensure_ascii=False,indent=1),encoding='utf8')
print('Canonicalized',len(changes),'legacy display literals;',added,'Urdu lookup aliases; internal paths retained')
