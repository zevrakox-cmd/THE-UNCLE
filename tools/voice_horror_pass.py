"""Directed English voice pass. Raw takes are staged outside the project; no engine required.
Keys come only from the process environment and are never persisted. --generate stages
all reviewed takes; publication is a separate, guarded step after validation.
"""
from pathlib import Path
import argparse,csv,json,os,sys,time,urllib.error,hashlib
ROOT=Path(__file__).resolve().parents[1]
STAGE=ROOT.parent/'TheUncle_Assets/voice_rewrite_20261115'
sys.path.insert(0,str(ROOT/'tools'))
import gemini_revoice as cloud
CAST={
 'Unknown Caller':('Alnilam','An unrecognized adult voice, quiet, close and restrained, never theatrical.'),
 'Uncle Nadeem':('Orus','Pakistani man in his late forties. Soft fatherly voice, warm but slightly too calm. Threats get quieter, not theatrical.'),
 'Noor':('Achird','Pakistani man,22. Ordinary tired Karachi English. Quiet and increasingly frightened; no caricature accent.'),
 'Sub-Inspector Farhan Ali':('Charon','Pakistani police sub-inspector in his forties, tired after a night shift, firm and careful, speaking to a person at a door.'),
 'Attendant':('Algenib','Older Pakistani petrol attendant, sleepy night shift, slightly rough voice, plain ordinary speech.'),
 'Radio Announcer':('Rasalgethi','Pakistani FM newsreader. Clear everyday broadcast diction, short station ident, sober news bulletin.'),
 'TV Anchor':('Schedar','Pakistani TV news anchor, controlled neutral authority, measured urgency.')}
cloud.CAST.update(CAST)

def generate():
 rows=list(csv.DictReader(open(ROOT/'docs/DIALOGUE_REWRITE.csv',encoding='utf8')))
 out=STAGE/'raw';out.mkdir(parents=True,exist_ok=True)
 for i,r in enumerate(rows):
  dest=out/(r['stem']+'.wav');meta=dest.with_suffix('.json')
  fingerprint=hashlib.sha256((r['new_english']+'|'+r['delivery_direction']).encode()).hexdigest()
  if dest.exists() and meta.exists() and json.loads(meta.read_text())['fingerprint']==fingerprint:continue
  success=False
  for model in ['gemini-3.1-flash-tts-preview', 'gemini-2.5-pro-preview-tts']:
   cloud._model_i=cloud.MODELS.index(model)
   for attempt in range(2):
    try:
     pcm=cloud.synth(r['new_english'],r['speaker'],'en',r['delivery_direction'],os.environ['GEMINI_API_KEY'])
     seconds=len(pcm)/48000
     if seconds<.3 or seconds>max(6,len(r['new_english'].split())/1.0+3):raise ValueError('Duration outside take guard')
     cloud.write_wav(dest,pcm)
     meta.write_text(json.dumps({'stem':r['stem'],'speaker':r['speaker'],'text':r['new_english'],'direction':r['delivery_direction'],'engine':'Gemini','model':model,'voice':CAST[r['speaker']][0],'seconds':seconds,'fingerprint':fingerprint,'sha256':hashlib.sha256(dest.read_bytes()).hexdigest()},indent=1),encoding='utf8')
     print('TAKE',i+1,len(rows),r['stem'],model,round(seconds,2),flush=True);success=True;break
    except urllib.error.HTTPError as e:
     print('HTTP',e.code,r['stem'],model,flush=True)
     if e.code==429:
      time.sleep(30)
     elif e.code not in (403,404,500,503):raise RuntimeError('Provider rejected generation: HTTP '+str(e.code)) from None
    except (TimeoutError,ValueError):print('RETRY take guard/network',r['stem'],flush=True)
   if success:break
  if not success:raise RuntimeError('Cloud unavailable; preserve staged takes and choose a consistent per-character local fallback before publication')
  time.sleep(1.0)
 print('STAGED',len(rows),'takes',flush=True)

if __name__=='__main__':
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--generate',action='store_true');a=p.parse_args()
 if a.generate:generate()
