"""Directed per-line Gemini3.8 speech via the documented Interactions API.

Transcript stays separate from speech_metadata.style. Raw masters, manifest and
provider research stay outside the project. Keys are environment-only. Nothing
is published into the game by this generator.
"""
from pathlib import Path
import argparse,base64,csv,hashlib,io,json,os,re,time,urllib.request,urllib.error
import concurrent.futures,threading
import numpy as np,soundfile as sf
from voice_horror_pass import CAST,STAGE,ROOT
LOCK=threading.Lock()
MODEL_COOLDOWN={}
KEY_ENV='GEMINI_API_KEY'

def jobs():
 english=[dict(r,lang='en',text=r['new_english']) for r in csv.DictReader(open(ROOT/'docs/DIALOGUE_REWRITE.csv',encoding='utf8'))]
 urdu=[dict(r,new_english=r['text']) for r in json.loads((STAGE/'urdu_identity_jobs.json').read_text(encoding='utf8'))]
 return english+urdu

def render(row):
 language=row['lang'];speaker=row['speaker'];stem=row['stem'];voice,persona=CAST[speaker]
 text=row['text']
 if stem=='bark_laugh_1':text='<chuckle>'
 if stem=='bark_laugh_2':text='<laugh> <sigh>'
 style=persona+' '+row['delivery_direction']+(' Speak native Pakistani Urdu.' if language=='ur' else ' Natural Pakistani English accent.')+' Conversational timing; no prolonged lead-in or added words.'
 content={'type':'text','text':text,'annotations':[{'type':'speech_metadata','style':style}]}
 base={'input':[{'type':'user_input','content':[content]}],'response_format':{'type':'audio'},'generation_config':{'speech_config':[{'voice':voice}]}}
 fingerprint=hashlib.sha256(json.dumps(base,ensure_ascii=False,sort_keys=True).encode()).hexdigest()
 dest=STAGE/'direct_takes'/language/(stem+'.wav');meta=dest.with_suffix('.json');dest.parent.mkdir(parents=True,exist_ok=True)
 if dest.exists() and meta.exists() and json.loads(meta.read_text(encoding='utf8')).get('fingerprint')==fingerprint:return json.loads(meta.read_text(encoding='utf8'))
 for model in ['gemini-3.8-flash-tts','gemini-3.8-flash-lite-tts']:
  with LOCK:
   unavailable=MODEL_COOLDOWN.get(model,0)>time.time()
  if unavailable:continue
  for attempt in range(2):
   body=dict(base,model=model)
   req=urllib.request.Request('https://generativelanguage.googleapis.com/v1beta/interactions',data=json.dumps(body).encode(),headers={'x-goog-api-key':os.environ[KEY_ENV],'Content-Type':'application/json'})
   try:payload=json.load(urllib.request.urlopen(req,timeout=180))
   except urllib.error.HTTPError as e:
    with LOCK:print('PROVIDER',model,language,stem,'HTTP',e.code,flush=True)
    if e.code==429:
     detail=json.load(e)
     # Per-minute throttling is waited; a daily exhausted model is not hammered.
     retry=30
     daily=False
     for item in detail.get('error',{}).get('details',[]):
      if item.get('retryDelay'):retry=int(re.sub('[^0-9]','',item['retryDelay']) or '30')
      if any('PerDay' in v.get('quotaId','') for v in item.get('violations',[])):daily=True
     if daily or retry>60:
      with LOCK:MODEL_COOLDOWN[model]=time.time()+max(retry,3600)
      break
     time.sleep(retry)
    elif e.code in [403,404,500,503]:break
    else:raise RuntimeError('Speech API rejected request HTTP '+str(e.code)) from None
    continue
   samples=[]
   for step in payload.get('steps',[]):
    for part in step.get('content',[]):
     if part.get('type')=='audio' and part.get('data'):
      chunk,rate=sf.read(io.BytesIO(base64.b64decode(part['data'])),dtype='float32')
      if rate!=24000:raise ValueError('Unexpected speech sample rate')
      samples.append(chunk.mean(axis=1) if chunk.ndim>1 else chunk)
   if not samples:raise ValueError('No speech output for '+stem)
   waveform=np.concatenate(samples);seconds=len(waveform)/24000
   if not np.isfinite(waveform).all() or np.max(np.abs(waveform))<.0001 or seconds<.2:raise ValueError('Invalid speech '+stem)
   if seconds>max(12,len(row['text'].split())+6):
    with LOCK:print('REJECT overlong take',stem,round(seconds,2),flush=True)
    continue
   sf.write(dest,waveform,24000,subtype='PCM_16')
   record={'stem':stem,'lang':language,'speaker':speaker,'text':row['text'],'spoken_transcript':text,'direction':row['delivery_direction'],'persona':persona,'engine':'Gemini','api':'Interactions speech_metadata','model':model,'voice':voice,'seconds':seconds,'fingerprint':fingerprint,'sha256':hashlib.sha256(dest.read_bytes()).hexdigest()}
   meta.write_text(json.dumps(record,ensure_ascii=False,indent=1),encoding='utf8')
   with LOCK:print('DIRECT TAKE',language,stem,model,round(seconds,2),flush=True)
   time.sleep(.3)
   return record
 raise RuntimeError('No valid directed take for '+stem+'; staged masters preserved, no publication')

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--lang',choices=['en','ur']);p.add_argument('--only');p.add_argument('--workers',type=int,choices=[1,2],default=2);a=p.parse_args()
 selected=[r for r in jobs() if (not a.lang or r['lang']==a.lang) and (not a.only or r['stem'] in a.only.split(','))]
 pool=concurrent.futures.ThreadPoolExecutor(max_workers=a.workers)
 pending=[pool.submit(render,row) for row in selected]
 records=[]
 try:
  for future in concurrent.futures.as_completed(pending):records.append(future.result())
 except BaseException:
  for future in pending:future.cancel()
  pool.shutdown(wait=False,cancel_futures=True)
  raise
 else:pool.shutdown(wait=True)
 (STAGE/'direct_takes/manifest.json').write_text(json.dumps(records,ensure_ascii=False,indent=1),encoding='utf8')
 print('DIRECTED TAKES READY',len(records),flush=True)
if __name__=='__main__':main()
