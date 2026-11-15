"""Recorded UI v2: natural-rate foley, verified backup, staged QA, explicit publish.

Uses the private tts_local Python (numpy/soundfile/scipy). No synthesis or engine.
"""
import argparse, hashlib, html, json, shutil, sys
from pathlib import Path
import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt, resample_poly
sys.path.insert(0, str(Path(__file__).parent))
from revoice_v2 import ROOT, STAGE, BACKUP, FF, ffmpeg, loudness, write_json, digest

# source, offset seconds, length seconds, relative dB, delay seconds.
# All layers retain their recorded pitch and rate. Phone: fabric withdrawal and
# a dry plastic-style switch, rather than a pitched paper whoosh or invented beep.
RECIPES = {
 'ui_cursor': [('ui/type_click',0,.12,0,0)],
 'ui_confirm': [('ui/light_click',0,.18,0,0),('foley/wood_impact',0,.18,-10,.025)],
 'ui_back': [('ui/type_click',.025,.10,-3,0),('foley/cloth_move',.3,.12,-12,.015)],
 'ui_item': [('ui/light_click',.025,.12,-3,0),('impacts/metal_ring',0,.10,-17,.015)],
 'ui_prompt': [('ui/type_click',.035,.08,0,0)],
 'ui_menu_open': [('foley/cloth_move',.25,.34,-5,0),('ui/light_click',0,.16,0,.16),('foley/wood_impact',0,.20,-12,.12)],
 'ui_menu_close': [('foley/cloth_move',.8,.24,-5,0),('ui/light_click',.02,.16,0,.19)],
 'ui_phone_open': [('foley/cloth_move',.45,.32,-5,0),('ui/light_click',.02,.12,-2,.28)],
 'ui_phone_close': [('ui/light_click',0,.12,-2,0),('foley/cloth_move',1.1,.28,-6,.10)],
}
RATE=44100

def build():
 manifest=json.loads((BACKUP/'manifest.json').read_text(encoding='utf8'))['files']
 for cue in RECIPES:
  rel='assets/audio/ui_horror/'+cue+'.ogg'
  entry=next(row for row in manifest if row['file']==rel)
  if digest(BACKUP/rel)!=entry['sha256']:raise ValueError('Backup integrity failure')
 source_rows=json.loads((ROOT/'docs/real_sfx_manifest_2026-11-14.json').read_text(encoding='utf8'))
 sources={row['path']:row for row in source_rows}
 folder=STAGE/'ui_v2';folder.mkdir(exist_ok=True)
 records=[]
 for cue,layers in RECIPES.items():
  mixed=np.zeros(RATE,dtype='float64');credits=[]
  end=0
  for source,offset,duration,gain,delay in layers:
   rel='assets/audio/real/'+source+'.ogg';metadata=sources[rel]
   if metadata['metadata']['licence']!='CC0 1.0':raise ValueError('Unreviewed source licence')
   path=ROOT/rel
   if digest(path)!=metadata['sha256']:raise ValueError('Source changed since provenance audit: '+rel)
   samples,sr=sf.read(path,always_2d=True);samples=samples.mean(axis=1)
   if sr!=RATE:samples=resample_poly(samples,RATE,sr)
   samples=samples[int(offset*RATE):int((offset+duration)*RATE)]
   if not len(samples):raise ValueError('Empty source slice')
   samples=sosfilt(butter(2,[85,6500],btype='bandpass',fs=RATE,output='sos'),samples)
   fade=min(len(samples)//2,int(.006*RATE))
   samples[:fade]*=np.linspace(0,1,fade);samples[-fade:]*=np.linspace(1,0,fade)
   start=int(delay*RATE);mixed[start:start+len(samples)]+=samples*10**(gain/20)
   end=max(end,start+len(samples));credits.append(dict(path=rel,sha256=digest(path),source=metadata['metadata']))
  # Very short early room reflections, no long metallic hall or artificial bass.
  tail=np.zeros_like(mixed)
  for seconds,level in [(.023,.075),(.047,.035)]:
   n=int(seconds*RATE);tail[n:]+=mixed[:-n]*level
  mixed+=tail;mixed=mixed[:end+int(.075*RATE)]
  target=-20 if cue in ['ui_prompt','ui_cursor','ui_back'] else -18
  raw=folder/(cue+'.wav');sf.write(raw,mixed,RATE,subtype='PCM_24')
  # Transient compression is SFX design, never a dialogue processing step.
  # Prevent a single mechanical spike from setting the entire cue's quiet level.
  compressed=folder/(cue+'.compressed.wav')
  ffmpeg(['-v','error','-y','-i',str(raw),'-af','acompressor=threshold=0.015:ratio=6:attack=0.01:release=12:knee=4:mix=1','-c:a','pcm_s24le',str(compressed)])
  mixed,_=sf.read(compressed)
  shutil.copy2(compressed,raw);compressed.unlink()
  # BS.1770 needs >=400ms. Use silence only in measurement, never extend a UI cue.
  meter=folder/(cue+'.meter.wav');sf.write(meter,np.pad(mixed,(0,max(0,int(.4*RATE)-len(mixed)))),RATE,subtype='PCM_24')
  stats=loudness(meter);measured=float(stats['input_i'])
  if not np.isfinite(measured):raise ValueError('Loudness meter could not measure '+cue)
  gain_db=min(target-measured,-2.8-float(stats['input_tp']))
  output=folder/(cue+'.ogg')
  ffmpeg(['-v','error','-y','-i',str(raw),'-af',f'volume={gain_db}dB','-ar','44100','-ac','1','-c:a','libvorbis','-q:a','6',str(output)])
  decoded,sr=sf.read(output);sf.write(meter,np.pad(decoded,(0,max(0,int(.4*RATE)-len(decoded)))),sr,subtype='PCM_24')
  final=loudness(meter);meter.unlink()
  seconds=len(decoded)/sr;peak=float(final['input_tp']);lufs=float(final['input_i'])
  limit=.9 if cue in ['ui_menu_open','ui_menu_close','ui_phone_open','ui_phone_close'] else .4
  failures=[]
  if not .06<=seconds<=limit:failures.append('duration')
  if peak>-2:failures.append('true peak')
  if not -21<=lufs<=-16:failures.append('loudness')
  records.append(dict(cue=cue,path='assets/audio/ui_horror/'+cue+'.ogg',stage=str(output),sha256=digest(output),seconds=seconds,rate=sr,channels=1,lufs=lufs,true_peak=peak,loudness_method='BS.1770 integrated, 400ms minimum window with silence padding for short transients; not 3-second short-term LUFS',target_lufs=target,gain_db=gain_db,sources=credits,failures=failures))
  print(cue,round(seconds,3),lufs,peak,failures,flush=True)
 write_json(folder/'manifest.json',records)
 review=ROOT/'evidence/voice_v2/ui';review.mkdir(parents=True,exist_ok=True)
 blocks=[]
 for row in records:
  cue=row['cue'];shutil.copy2(row['stage'],review/(cue+'.ogg'))
  shutil.copy2(BACKUP/row['path'],review/(cue+'_old.ogg'))
  blocks.append(f'<section><h2>{cue}</h2><p>Old</p><audio controls src="{cue}_old.ogg"></audio><p>New</p><audio controls src="{cue}.ogg"></audio><p>{row["seconds"]:.3f}s · {row["lufs"]:.1f} LUFS · {row["true_peak"]:.1f} dBTP · {html.escape(str(row["failures"]))}</p></section>')
 (review/'index.html').write_text('<!doctype html><meta charset="utf-8"><title>Recorded UI v2</title><style>body{background:#191816;color:#eee;font:17px system-ui;max-width:850px;margin:30px auto;padding:20px}section{padding:18px;border-top:1px solid #675}audio{width:100%}</style><h1>Recorded UI v2 — old/new</h1><p>Natural-rate CC0 recordings; no pitched paper whoosh. Short cues use a 400ms minimum loudness measurement window, not a 3-second short-term claim. Final mix still needs in-game listening.</p>'+''.join(blocks),encoding='utf8')
 return records

def publish(records):
 if any(row['failures'] for row in records):raise ValueError('Do not publish failed UI measurements')
 for row in records:
  if digest(Path(row['stage']))!=row['sha256']:raise ValueError('Staged UI changed after QA')
  if digest(ROOT/row['path']) not in [digest(BACKUP/row['path']),row['sha256']]:raise ValueError('Production UI changed concurrently; preserve it')
 for row in records:shutil.copy2(row['stage'],ROOT/row['path'])
 write_json(ROOT/'docs/UI_V2_MANIFEST.json',records)
 licence=ROOT/'docs/ASSET_LICENSES.md';credits=ROOT/'assets/licenses/GAME_CREDITS.txt'
 heading='Recorded UI v2 — natural-rate foley, 15 November 2026'
 if heading not in licence.read_text(encoding='utf8'):
  table='\n\n## '+heading+'\n\n| File | Authors / original sources | Licence | Processing |\n|---|---|---|---|\n'
  credit_lines=['\n\n'+heading]
  for row in records:
   source_text='; '.join('['+s['source']['author']+']('+s['source']['url']+')' for s in row['sources'])
   table+='| `'+row['path']+'` | '+source_text+' | CC0 1.0 | Natural pitch/rate, trim, EQ, transient compression, gain, short reflections; mono44.1kHz Vorbisq6 |\n'
   credit_lines.append(row['path']+' — '+'; '.join(s['source']['author']+' — '+s['source']['url'] for s in row['sources'])+' — CC0 1.0')
  with licence.open('a',encoding='utf8') as stream:stream.write(table)
  with credits.open('a',encoding='utf8') as stream:stream.write('\n'.join(credit_lines)+'\n')
 print('Published nine same-name UI recordings; source and output hashes recorded.')

if __name__=='__main__':
 parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--publish',action='store_true');args=parser.parse_args()
 result=build()
 if args.publish:publish(result)
