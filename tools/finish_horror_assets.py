"""Complete sting/device/car derivatives and publish only audio/catalogue changes."""
from pathlib import Path
import json,shutil,re,hashlib
import numpy as np
import build_horror_pass as build
ROOT=build.ROOT;STAGE=build.STAGE
manifest=json.loads((ROOT/'docs/horror_sfx_manifest_2026-11-15.json').read_text(encoding='utf8'))
old=json.loads((ROOT/'docs/real_sfx_manifest_2026-11-14.json').read_text());by={r['key']:r for r in old}
# The main scare uses shared metal impact aliases. Keep item cues dry by giving
# their three heavy-metal references preserved originals before routing the aliases.
for i in range(3):
 original=ROOT/('assets/audio/sfx/impacts/impactMetal_heavy_%03d.ogg'%(i+1));target=STAGE/('assets/audio/real/horror/item_metal_dry_%d.ogg'%i)
 target.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(original,target)
 y=build.audio.decode(target)
 build.MANIFEST.append({'key':'item_metal_dry_'+str(i),'path':target.relative_to(STAGE).as_posix(),'source':{'author':'Kenney','title':original.name,'url':'https://kenney.nl/assets/impact-sounds','licence':'CC0 1.0'},'processing':'unchanged dry original; protect item cues from scare-tail alias','loop':False,'seconds':len(y)/44100,'channels':1,'rate':44100,'bytes':target.stat().st_size,'sha256':hashlib.sha256(target.read_bytes()).hexdigest()})
entry=by['metal_scrape'];source=build.audio.decode(ROOT/entry['path'])
for i in range(5):
 # Pre-compensate the fixed .42 pitch at the scare caller; no gameplay edit.
 factor=1.8+i*.08
 clip=build.process(source,'asetrate=%d,aresample=44100,atrim=duration=1.1,apad=pad_dur=1.8,aecho=0.8:0.7:79|163|317|601:0.42|0.28|0.17|0.08'%int(44100*factor))
 build.save('metal_sting_'+str(i),clip,entry['metadata'],'real metal scrape/impact, compensated for scare pitch .42, baked echo tail')
x=build.audio.decode(ROOT/'assets/audio/foley/fs_car_door.ogg');meta={'title':'Car Door open and close 3.wav','author':'NachtmahrTV','url':'https://freesound.org/people/NachtmahrTV/sounds/556690/','licence':'CC0 1.0'}
build.save('car_door_open',x[:int(2.7*44100)],meta,'first recorded open action, trimmed')
build.save('car_door_close',x[int(2.7*44100):],meta,'second recorded close action, trimmed')
p,meta=build.fetch(818293,'microman502');x=build.audio.decode(p)
build.save('car_gentle_rev',build.process(x[2*44100:7*44100],'highpass=f=65,lowpass=f=5500,afade=t=in:d=0.03,afade=t=out:st=4.8:d=0.2'),meta,'real2006 Mazda6 cabin rev;5s cut, no artificial pitch ramp')
for entry in build.MANIFEST:
 manifest=[r for r in manifest if r['key']!=entry['key']]+[entry]
 dest=ROOT/entry['path'];dest.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(STAGE/entry['path'],dest)
(ROOT/'docs/horror_sfx_manifest_2026-11-15.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=1),encoding='utf8')
p=ROOT/'scripts/audio/recorded_sfx.gd';s=p.read_text(encoding='utf8')
for i in range(5):
 key='metal_sting_'+str(i);path='res://assets/audio/real/horror/'+key+'.ogg';alias='res://assets/audio/sfx/impacts/impactMetal_heavy_%03d.ogg'%i
 if '"'+key+'":' not in s:s=s.replace('const PATHS: Dictionary = {','const PATHS: Dictionary = {\n\t"'+key+'": "'+path+'",',1)
 if '"'+alias+'":' not in s:s=s.replace('const LEGACY: Dictionary = {','const LEGACY: Dictionary = {\n\t"'+alias+'": "'+key+'",',1)
p.write_text(s,encoding='utf8')
p=ROOT/'scripts/systems/item_sfx.gd';s=p.read_text(encoding='utf8')
for i in range(3):s=s.replace('IMP + "impactMetal_heavy_%03d.ogg"'%(i+1),'"res://assets/audio/real/horror/item_metal_dry_%d.ogg"'%i)
p.write_text(s,encoding='utf8')
p=ROOT/'scripts/cinematics/intro_director.gd';s=p.read_text(encoding='utf8').replace('res://assets/models/vehicles/arrival_sedan/audio/Car_Door_Open.ogg','res://assets/audio/real/horror/car_door_open.ogg');p.write_text(s,encoding='utf8')
def credit(src):
 if 'primary' in src:return credit(src['primary'])+'; recorded wind: '+credit(by['wind_soft_loop']['metadata'])
 return str(src.get('title','Recording'))+' — '+str(src.get('author','See source'))+' — '+str(src.get('url','See existing credit'))+' — '+str(src.get('licence','CC0 1.0'))
section='## Directed horror pass recordings —15 November2026\n\n| File | Recording / author / source / licence | Processing |\n|---|---|---|\n'
for e in manifest:section+='| '+e['path']+' | '+credit(e['source']).replace('|',' / ')+' | '+e['processing']+' |\n'
p=ROOT/'docs/ASSET_LICENSES.md';s=p.read_text(encoding='utf8');s=re.sub(r'## Directed horror pass recordings[\s\S]*?(?=\n## |\Z)',lambda _:section,s);p.write_text(s,encoding='utf8')
p=ROOT/'assets/licenses/GAME_CREDITS.txt';s=p.read_text(encoding='utf8');s='\n'.join(line for line in s.splitlines() if not line.startswith('assets/audio/real/horror/'));s+='\n'+'\n'.join(e['path']+' — '+credit(e['source']) for e in manifest)+'\n';p.write_text(s,encoding='utf8')
print('Recorded pass assets',len(manifest),flush=True)
