"""Refresh current voice metadata and measured delivery results; no engine/network."""
from pathlib import Path
import ast,csv,hashlib,json
ROOT=Path(__file__).resolve().parents[1]
def load(file):return json.loads((ROOT/file).read_text(encoding='utf8'))
manifest=load('docs/voice_rewrite_manifest_2026-11-15.json')
texts={r['stem']:r for r in csv.DictReader((ROOT/'docs/VOICE_LINES_FINAL.csv').open(encoding='utf8'))}
rows=[]
for take in manifest['staged_masters']:
 stem=take['stem'];lang=take['lang'];file=f'assets/audio/voice_final/{lang}/'+('barks/' if stem.startswith('bark_') else '')+stem+'.ogg'
 published=next(r for r in manifest['published_files'] if r['file']==file)
 nonverbal=stem.startswith('bark_laugh') or stem in ('voice_guest_laugh','voice_guest_sigh')
 rows.append({'Character':take['speaker'].replace('Uncle Nadeem','Chachu Nadeem'),'Dialogue':take['text'],'Scene':texts.get(stem,{}).get('first_script') or ('Chachu bark' if stem.startswith('bark_') else 'AudioManager legacy cue'),'Language':'English' if lang=='en' else 'Urdu','Source Voice':take.get('model','Gemini')+' / '+take.get('voice',''),'Audio Status':'Generated; listening review pending','Duration (s)':round(published['seconds'],3),'Subtitle Alignment':'Activity-bounded nonverbal take' if nonverbal else 'Current authored text; ASR-checked take','License Status':'Gemini API generated output; see ASSET_LICENSES.md','File Path':'res://'+file})
with (ROOT/'docs/voice_manifest.csv').open('w',encoding='utf8',newline='') as output:
 writer=csv.DictWriter(output,fieldnames=list(rows[0]));writer.writeheader();writer.writerows(rows)
failures=[]
for record in manifest['published_files']+manifest['raw_fallback_replacements']:
 if hashlib.sha256((ROOT/record['file']).read_bytes()).hexdigest()!=record['sha256']:failures.append(record['file'])
for record in load('docs/horror_sfx_manifest_2026-11-15.json'):
 if hashlib.sha256((ROOT/record['path']).read_bytes()).hexdigest()!=record['sha256']:failures.append(record['path'])
checked_tools=['directed_voices.py','legacy_voice_bank.py','voice_batch_render.py','publish_directed_voices.py','build_voice_review.py','build_lip_sync.py','canonicalize_legacy_uncle.py','report_final_audio_map.py','report_voice_horror_pass.py','finalize_audio_visual_report.py']
for file in checked_tools:ast.parse((ROOT/'tools'/file).read_text(encoding='utf-8-sig'))
artwork=['assets/story_art/tv_anchor_atlas.png','assets/story_art/basmati_rice_tile.png','assets/story_art/mutton_salan_tile.png']
checks={}
for label in ['voice_cache','parsecheck','station','station_gl','sfx','visual_1280','visual_wide_ur','visual_pc']:
 file=ROOT/f'evidence/voice_horror_checks/{label}.result.json'
 if file.exists():checks[label]=json.loads(file.read_text())
bus=ROOT/'default_bus_layout.tres';original=ROOT.parent/'_task_backups/voice_horror_20261115/default_bus_layout.tres'
same_bus=hashlib.sha256(bus.read_bytes()).digest()==hashlib.sha256(original.read_bytes()).digest()
result={'artwork':[{'file':file,'bytes':(ROOT/file).stat().st_size,'sha256':hashlib.sha256((ROOT/file).read_bytes()).hexdigest()} for file in artwork],'checks':checks,'audio_hash_failures':failures,'bus_layout_matches_task_start':same_bus,'voice_manifest_rows':len(rows),'python_tools_syntax_checked':checked_tools,'notes':['Station Forward+ records a renderer light-culling diagnostic; kept as FAIL.','Targeted visual checks are not full-game/physical Android approval.','Unused empty VHS/demo/formant assets are documented separately.']}
(ROOT/'docs/visual_quality_manifest_2026-11-15.json').write_text(json.dumps(result,indent=1),encoding='utf8')
print('Current voice metadata rows',len(rows),'audio hash mismatches',len(failures),'visual artwork bytes',sum(a['bytes'] for a in result['artwork']),'bus unchanged',same_bus)
if failures or not same_bus:raise SystemExit(1)
