"""Build the per-stem old/new listening page and file-level voice provenance."""
from pathlib import Path
import csv,json,re,shutil,html,hashlib
import soundfile as sf,numpy as np
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'evidence/voice_rewrite';OUT.mkdir(parents=True,exist_ok=True)
STAGE=ROOT.parent/'TheUncle_Assets';rows=list(csv.DictReader(open(ROOT/'docs/DIALOGUE_REWRITE.csv',encoding='utf8')));urjobs=json.loads((STAGE/'voice_rewrite_20261115/urdu_identity_jobs.json').read_text(encoding='utf8'))
base=lambda s:re.sub(r'_(?:v\d+|n\d+)$','',s)
sections=[];references=[]
def player(label,path):
 samples,rate=sf.read(path,dtype='float32',always_2d=True);samples=samples.mean(axis=1);active=samples[np.abs(samples)>.004];rms=np.sqrt(np.mean(active**2)) if len(active) else .0001;db=float(20*np.log10(max(float(rms),1e-9)))
 relative=path.relative_to(OUT).as_posix();return '<li><span>'+html.escape(label)+'</span><audio controls preload="none" data-level="'+str(db)+'" src="'+html.escape(relative,quote=True)+'"></audio></li>'
for lang,jobs in [('en',rows),('ur',[dict(r,new_english=r['text']) for r in urjobs])]:
 for row in jobs:
  stem=row['stem'];bark=stem.startswith('bark_');clips=[]
  oldset=STAGE/('voice_backup_'+lang+'_2026-11-15')
  candidates=(oldset/'en' if lang=='en' else oldset)/('barks' if bark else '')
  options=list(candidates.glob('*.ogg'));old=next((f for f in options if f.stem==stem),None) or next((f for f in options if base(f.stem)==base(stem)),None)
  if old:
   copied=OUT/'old'/lang/('barks' if bark else '')/old.name;copied.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(old,copied);clips.append(player('Old ('+old.stem+')',copied));references.append({'source':str(old),'copy':str(copied),'sha256':hashlib.sha256(copied.read_bytes()).hexdigest()})
  elif row['stem'] in {r['stem'] for r in json.loads((ROOT/'data/legacy_voice_lines.json').read_text(encoding='utf8'))}:
   clips.append('<li>Previous cue had no packaged spoken take; runtime generation is disabled in builds.</li>')
  if lang=='en' and not bark:
   alternate=next((f for f in (oldset/'en_dg').glob('*.ogg') if base(f.stem)==base(stem)),None)
   if alternate:
    copied=OUT/'old/en_dg'/alternate.name;copied.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(alternate,copied);clips.append(player('Old Deepgram slot',copied))
  current=ROOT/'assets/audio/voice_final'/lang/('barks' if bark else '')/(stem+'.ogg')
  if not current.exists():raise ValueError('Missing final take '+str(current))
  copied=OUT/'new'/lang/('barks' if bark else '')/current.name;copied.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(current,copied);clips.append(player('New directed take',copied))
  sections.append('<section data-filter="'+html.escape((row['speaker']+' '+stem+' '+lang).lower(),quote=True)+'"><h2>'+html.escape(stem)+' · '+lang+'</h2><p>'+html.escape(row['speaker'])+' — '+html.escape(row['delivery_direction'])+'</p><blockquote dir="'+('rtl' if lang=='ur' else 'ltr')+'">'+html.escape(row['new_english'])+'</blockquote><ul>'+''.join(clips)+'</ul></section>')
page='''<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>THE UNCLE — directed voice review</title><style>body{font:17px/1.5 system-ui;max-width:1080px;margin:36px auto;padding:0 24px;background:#171514;color:#eee4da}h1,h2{line-height:1.25}h2{font-size:22px}section{border-top:1px solid #66564a;margin-top:28px;padding-top:18px}blockquote{margin:12px 0;padding:14px;background:#27221e}ul{list-style:none;padding:0}li{display:flex;justify-content:space-between;align-items:center;gap:20px;margin:12px 0}audio{width:390px;max-width:100%}input[type=search]{padding:12px;width:90%;font:inherit;background:#29231f;color:#fff;border:1px solid #8e7967}p{color:#c9bbaa}@media(max-width:640px){li{display:block}audio{display:block;margin:8px 0}}</style><h1>THE UNCLE — old / new voices</h1><p>73 English stems and20 Urdu name/ident corrections. Noor is the player; Chachu is the spoken family address. Internal file IDs remain stable. Old source takes are copied from the verified external backup. This page is for listening review; automated alignment does not certify pronunciation or acting.</p><input type="search" id="search" placeholder="Filter speaker, stem or language" aria-label="Filter takes"><p><label><input type="checkbox" id="levels" checked> Match approximate active speech level</label></p>'''
script='''<script>function levels(){document.querySelectorAll('section').forEach(s=>{let a=[...s.querySelectorAll('audio')],target=Math.min(...a.map(x=>Number(x.dataset.level)));a.forEach(x=>x.volume=document.querySelector('#levels').checked?Math.min(1,10**((target-Number(x.dataset.level))/20)):1)})}document.querySelector('#search').addEventListener('input',e=>document.querySelectorAll('section').forEach(s=>s.hidden=!s.dataset.filter.includes(e.target.value.toLowerCase())));document.querySelector('#levels').addEventListener('change',levels);document.querySelectorAll('audio').forEach(a=>a.addEventListener('play',()=>document.querySelectorAll('audio').forEach(b=>{if(a!==b)b.pause()})));levels();</script></html>'''
page=page.replace('73 English stems and20 Urdu name/ident corrections.',str(len(rows))+' English stems and '+str(len(urjobs))+' Urdu corrections/new legacy takes.')
(OUT/'index.html').write_text(page+''.join(sections)+script,encoding='utf8');(OUT/'references.json').write_text(json.dumps(references,ensure_ascii=False,indent=1),encoding='utf8')
manifest=json.loads((ROOT/'docs/voice_rewrite_manifest_2026-11-15.json').read_text(encoding='utf8'));sources={(r['lang'],r['stem']):r for r in manifest['staged_masters']}
section='\n\n## Directed voice performances —15 November2026\n\nGenerated speech, not field recordings and not CC0. Google Gemini API output under the applicable [Gemini API terms](https://ai.google.dev/gemini-api/terms). Seven stock voices, no voice cloning. ElevenLabs free-tier output was not generated for this pass. Raw masters, delivery directions and hashes are in the external staging folder and docs/voice_rewrite_manifest_2026-11-15.json.\n\n| File | Engine / stock voice | Source / rights |\n|---|---|---|\n'
for r in manifest['published_files']+manifest['raw_fallback_replacements']:
 lang=r.get('language') or ('ur' if '/ur/' in r['file'] else 'en');s=sources.get((lang,r['canonical_stem']),{})
 model=s.get('model','Existing Urdu performance, device FX only');voice=s.get('voice',r['speaker'])
 extra='; radio also contains CC0 fs_tv_static.ogg and combination-wheel tick (credited source rows retained)' if r['canonical_stem']=='radio_bulletin' else ''
 section+='| '+r['file']+' | '+model+' / '+voice+' | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms)'+extra+' |\n'
p=ROOT/'docs/ASSET_LICENSES.md';text=p.read_text(encoding='utf8')
if '## Directed voice performances' in text:
 text=re.sub(r'\n*## Directed voice performances[^\n]*\n.*?(?=\n## |\Z)',lambda m:section,text,flags=re.S)
else:text+=section
p.write_text(text,encoding='utf8')
p=ROOT/'assets/licenses/GAME_CREDITS.txt';text=p.read_text(encoding='utf8')
if 'Directed voice performances —15 November2026' not in text:
 text+='\n\nDirected voice performances —15 November2026\nGoogle Gemini TTS, named stock voices: Noor — Achird; Chachu Nadeem — Orus; Sub-Inspector Farhan Ali — Charon; attendant — Algenib; FM newsreader — Rasalgethi; TV anchor — Schedar.\nGenerated under the Gemini API terms: https://ai.google.dev/gemini-api/terms\nRadio speaker texture uses the already-credited CC0 TV-static recording and jzielke011 combination-lock click (Freesound439641).\n'
 p.write_text(text,encoding='utf8')
if 'Unknown Caller — Alnilam' not in text:
 p.write_text(p.read_text(encoding='utf8')+'\nLegacy landline / unknown caller: Unknown Caller — Alnilam (Gemini stock voice).\n',encoding='utf8')
print('Listening page sections',len(sections),'players',(page+''.join(sections)).count('<audio '),'credited voice paths',len(manifest['published_files'])+len(manifest['raw_fallback_replacements']))
