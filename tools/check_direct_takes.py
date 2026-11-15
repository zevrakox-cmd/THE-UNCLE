"""Locally verify the selected single-line takes, independently of the prompt.
Character sessions have their own saved timestamp alignment diagnostics.
"""
import json,hashlib,difflib
from pathlib import Path
import soundfile as sf
from scipy.signal import resample_poly
from faster_whisper import WhisperModel
import voice_batch_render as batch
path=batch.ROOT/'docs/voice_rewrite_manifest_2026-11-15.json'
manifest=json.loads(path.read_text(encoding='utf8'));models={};checked=0
for record in manifest['staged_masters']:
 source=Path(record.get('original_master',record.get('path','')))
 if 'direct_takes' not in source.parts:continue
 language=record['lang'];out=batch.STAGE/'direct_takes/checks'/(language+'_'+record['stem']+'.json');out.parent.mkdir(parents=True,exist_ok=True)
 fingerprint=hashlib.sha256(source.read_bytes()).hexdigest()
 if out.exists() and json.loads(out.read_text(encoding='utf8')).get('sha256')==fingerprint:
  result=json.loads(out.read_text(encoding='utf8'))
 else:
  if language not in models:models[language]=WhisperModel('base.en' if language=='en' else 'small',device='cpu',compute_type='int8',cpu_threads=4,download_root=str(batch.ROOT.parent/'tts_local/models/whisper'))
  samples,rate=sf.read(source,dtype='float32')
  if rate!=24000:raise ValueError('Unexpected master rate')
  segments,_=models[language].transcribe(resample_poly(samples,2,3),language=language,beam_size=5)
  heard=' '.join(segment.text.strip() for segment in segments)
  reference=[batch.normalized(w) for w in record['text'].split()];actual=[batch.normalized(w) for w in heard.split()]
  if language=='ur':reference=list(''.join(reference));actual=list(''.join(actual))
  ratio=difflib.SequenceMatcher(None,reference,actual,autojunk=False).ratio()
  result={'sha256':fingerprint,'reference':record['text'],'asr':heard,'match_fraction':ratio,'language':language}
  out.write_text(json.dumps(result,ensure_ascii=False,indent=1),encoding='utf8')
 if result['match_fraction']<.55:raise ValueError('Direct take needs transcript review: '+record['stem'])
 record['independent_asr_check']=result
 checked+=1
 print('ASR',language,record['stem'],round(result['match_fraction'],2),flush=True)
path.write_text(json.dumps(manifest,ensure_ascii=False,indent=1),encoding='utf8')
print('DIRECT MASTERS CHECKED',checked,flush=True)
