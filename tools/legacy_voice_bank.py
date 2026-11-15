"""Replace the older synthetic voice-id bank with styled bilingual speech.
Uses the documented Interactions API; stock Orus stays Nadeem across both banks.
Only the unrecognized caller uses the additional Alnilam stock voice.
"""
import base64,io,json,os,re,urllib.request,urllib.error,hashlib
from pathlib import Path
import soundfile as sf,numpy as np
from faster_whisper import WhisperModel
import voice_batch_render as b
ROWS=json.loads((b.ROOT/'data/legacy_voice_lines.json').read_text(encoding='utf8'))
NONVERBAL={'voice_guest_laugh','voice_guest_sigh'}

def generate(rows,speaker,lang,folder):
 audio=folder/'session.wav';meta=folder/'session.json'
 if audio.exists() and meta.exists():return audio
 voice='Orus' if speaker=='Uncle Nadeem' else 'Alnilam'
 persona='Pakistani man late40s; fatherly, warm but slightly too calm.' if speaker=='Uncle Nadeem' else 'An unrecognized adult voice, quietly intimate, close to the receiver.'
 content=[]
 for index,r in enumerate(rows):
  text=r['en' if lang=='en' else 'ur']
  if index+1<len(rows):text+=' <long pause>'
  style=persona+' '+r['delivery_direction']+(' Speak native Pakistani Urdu.' if lang=='ur' else ' Natural Pakistani English accent.')
  content.append({'type':'text','text':text,'annotations':[{'type':'speech_metadata','style':style}]})
 body={'model':'gemini-3.8-flash-tts','input':[{'type':'user_input','content':content}],'response_format':{'type':'audio'},'generation_config':{'speech_config':[{'voice':voice}]}}
 request=urllib.request.Request('https://generativelanguage.googleapis.com/v1beta/interactions',data=json.dumps(body).encode(),headers={'x-goog-api-key':os.environ['GEMINI_API_KEY_2'],'Content-Type':'application/json'})
 try:payload=json.load(urllib.request.urlopen(request,timeout=300))
 except urllib.error.HTTPError as e:raise RuntimeError('Legacy voice provider HTTP '+str(e.code)) from None
 chunks=[]
 for step in payload.get('steps',[]):
  for part in step.get('content',[]):
   if part.get('type')=='audio' and part.get('data'):
    samples,rate=sf.read(io.BytesIO(base64.b64decode(part['data'])),dtype='float32')
    if rate!=24000:raise ValueError('Unexpected legacy voice rate')
    chunks.append(samples.mean(axis=1) if samples.ndim>1 else samples)
 if not chunks:raise ValueError('No legacy voice audio')
 samples=np.concatenate(chunks);sf.write(audio,samples,24000,subtype='PCM_16')
 meta.write_text(json.dumps({'model':body['model'],'voice':voice,'api':'Interactions speech_metadata','language':lang,'speaker':speaker,'seconds':len(samples)/24000,'takes':len(rows)},indent=1),encoding='utf8')
 print('LEGACY SESSION',lang,speaker,len(rows),round(len(samples)/24000,2),flush=True);return audio

def main():
 sessions=[]
 for lang in ['en','ur']:
  for speaker in ['Uncle Nadeem','Unknown Caller']:
   rows=[r for r in ROWS if r['speaker']==speaker and r['stem'] not in NONVERBAL and not r['stem'].startswith('vocal_')]
   folder=b.STAGE/'legacy_sessions'/lang/re.sub('[^A-Za-z0-9]+','_',speaker);folder.mkdir(parents=True,exist_ok=True)
   audio=generate(rows,speaker,lang,folder);sessions.append((lang,speaker,rows,folder,audio))
  extras=[r for r in ROWS if r['stem'].startswith('vocal_')]
  if extras:
   folder=b.STAGE/'legacy_sessions'/lang/'Ambient_Whispers';folder.mkdir(parents=True,exist_ok=True)
   audio=generate(extras,'Uncle Nadeem',lang,folder);sessions.append((lang,'Uncle Nadeem',extras,folder,audio))
 models={}
 for lang,speaker,rows,folder,audio in sessions:
  if lang not in models:models[lang]=WhisperModel('base.en' if lang=='en' else 'small',device='cpu',compute_type='int8',cpu_threads=4,download_root=str(b.ROOT.parent/'tts_local/models/whisper'))
  takes=[dict(r,new_english=r['en' if lang=='en' else 'ur']) for r in rows]
  b.align(takes,audio,folder,models[lang],language=lang,output_dir=b.STAGE/('raw' if lang=='en' else 'raw_ur'))
 # Nonverbal cues reuse the SAME new Orus performance, not another voice model.
 for lang in ['en','ur']:
  folder=b.STAGE/('raw' if lang=='en' else 'raw_ur')
  for stem,source_stem in [('voice_guest_laugh','bark_laugh_1'),('voice_guest_sigh','bark_laugh_2')]:
   source=b.STAGE/'raw'/(source_stem+'.wav');x,rate=sf.read(source,dtype='float32')
   if stem=='voice_guest_sigh':x=x[-int(1.8*rate):]
   target=folder/(stem+'.wav');sf.write(target,x,rate,subtype='PCM_16')
   r=next(r for r in ROWS if r['stem']==stem)
   target.with_suffix('.json').write_text(json.dumps({'stem':stem,'lang':lang,'text':r['en' if lang=='en' else 'ur'],'speaker':'Uncle Nadeem','voice':'Orus','model':'gemini-3.8-flash-tts','engine':'Gemini','api':'Interactions nonverbal performance derivative','source':str(source),'sha256':hashlib.sha256(target.read_bytes()).hexdigest()},ensure_ascii=False,indent=1),encoding='utf8')
 print('LEGACY BANK READY',len(ROWS),'English and Urdu',flush=True)
if __name__=='__main__':main()
