"""Re-record only Urdu lines affected by the approved identity correction.
Two-actor Urdu sessions retain their named Gemini voices; raw masters and ASR
stay outside the game. Also repairs the final two English performance takes.
"""
import json,csv,os,base64,urllib.request,urllib.error,re,hashlib
from pathlib import Path
import numpy as np,soundfile as sf
from faster_whisper import WhisperModel
from scipy.signal import resample_poly
import voice_batch_render as b

def request(text,voices,folder):
 audio=folder/'session.wav'
 if audio.exists():return audio
 cfg={'multiSpeakerVoiceConfig':{'speakerVoiceConfigs':[{'speaker':speaker,'voiceConfig':{'prebuiltVoiceConfig':{'voiceName':voice}}} for speaker,voice in voices]}} if len(voices)>1 else {'voiceConfig':{'prebuiltVoiceConfig':{'voiceName':voices[0][1]}}}
 body={'contents':[{'parts':[{'text':text}]}],'generationConfig':{'responseModalities':['AUDIO'],'maxOutputTokens':16384,'speechConfig':cfg}}
 model='gemini-3.1-flash-tts-preview'
 req=urllib.request.Request('https://generativelanguage.googleapis.com/v1beta/models/'+model+':generateContent',data=json.dumps(body).encode(),headers={'x-goog-api-key':os.environ['GEMINI_API_KEY_2'],'Content-Type':'application/json'})
 try:payload=json.load(urllib.request.urlopen(req,timeout=300))
 except urllib.error.HTTPError as e:
  detail=json.load(e).get('error',{}).get('message','')
  for secret_name in ['GEMINI_API_KEY','GEMINI_API_KEY_2']:
   secret=os.environ.get(secret_name)
   if secret:detail=detail.replace(secret,'[redacted]')
  raise RuntimeError('Urdu provider HTTP '+str(e.code)+': '+detail[:350]) from None
 pcm=next((base64.b64decode(p['inlineData']['data']) for p in payload.get('candidates',[{}])[0].get('content',{}).get('parts',[]) if p.get('inlineData',{}).get('data')),None)
 if not pcm:raise ValueError('No Urdu session audio')
 sf.write(audio,np.frombuffer(pcm,dtype='<i2'),24000,subtype='PCM_16')
 (folder/'session.json').write_text(json.dumps({'model':model,'voice':'mixed named stock voices' if len(voices)>1 else voices[0][1],'voices':voices,'seconds':len(pcm)/48000},ensure_ascii=False,indent=1),encoding='utf8')
 print('UR SESSION',len(pcm)/48000,flush=True);return audio

def main():
 jobs=json.loads((b.STAGE/'urdu_identity_jobs.json').read_text(encoding='utf8'))
 pairs=[r for r in jobs if r['speaker'] in ['Noor','Uncle Nadeem']]
 en=list(csv.DictReader(open(b.ROOT/'docs/DIALOGUE_REWRITE.csv',encoding='utf8')));repairs=[r for r in en if r['stem'] in ['bark_hurt','bark_night']]
 folder=b.STAGE/'sessions_ur/identity_pair';folder.mkdir(parents=True,exist_ok=True)
 prompt='Voice-act separate takes in natural Pakistani Urdu exactly as written; the final two takes are English. Noor is a tired Pakistani man aged22. Nadeem is his uncle, late40s, warm but slightly wrong, same voice throughout. Do NOT speak acting directions or take numbers. Leave TWO SECONDS of silence between takes. Speak only the dialogue.\n'
 for i,r in enumerate(pairs):
  who='Noor' if r['speaker']=='Noor' else 'Nadeem'
  prompt+=f"Take {i+1}, direction ({r['delivery_direction']}).\n{who}: {r['text']}\n"
 for i,r in enumerate(repairs):prompt+=f"Final English take {i+1}, direction ({r['delivery_direction']}).\nNadeem: {r['new_english']}\n"
 audio=request(prompt,[('Noor','Achird'),('Nadeem','Orus')],folder)
 m=WhisperModel('small',device='cpu',compute_type='int8',cpu_threads=4,download_root=str(b.ROOT.parent/'tts_local/models/whisper'))
 rows=[dict(r,new_english=r['text']) for r in pairs]
 b.align(rows,audio,folder,m,language='ur',output_dir=b.STAGE/'raw_ur')
 # English repair references are unique. Restrict transcription to the tail so
 # a multilingual ASR pass cannot confuse Urdu dialogue with the English takes.
 samples,rate=sf.read(audio,dtype='float32');tail=folder/'english_tail';tail.mkdir(exist_ok=True)
 sf.write(tail/'session.wav',samples[max(0,len(samples)-60*rate):],rate,subtype='PCM_16')
 (tail/'session.json').write_text((folder/'session.json').read_text(),encoding='utf8')
 english_model=WhisperModel('base.en',device='cpu',compute_type='int8',cpu_threads=4,download_root=str(b.ROOT.parent/'tts_local/models/whisper'))
 b.align(repairs,tail/'session.wav',tail,english_model)
 for r in jobs:
  if r in pairs:continue
  speaker=r['speaker'];folder=b.STAGE/'sessions_ur'/re.sub('[^A-Za-z0-9]+','_',speaker);folder.mkdir(parents=True,exist_ok=True)
  prompt='Speak only this Urdu dialogue in a natural Pakistani voice. '+b.CAST[speaker][1]+' Direction: '+r['delivery_direction']+'.\nDialogue: '+r['text']
  audio=request(prompt,[(speaker,b.CAST[speaker][0])],folder)
  b.align([dict(r,new_english=r['text'])],audio,folder,m,language='ur',output_dir=b.STAGE/'raw_ur')
 print('URDU NAME REPLACEMENT COMPLETE',len(jobs),flush=True)
if __name__=='__main__':main()
