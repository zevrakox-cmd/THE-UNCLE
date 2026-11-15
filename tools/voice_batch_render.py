"""Directed character sessions, then local word-timestamp alignment into stable stems.
Uses only environment API keys and never sends names/emails from machine/account data.
A character keeps one stock voice. Provider daily exhaustion advances to another
available model; original batches, ASR and matching diagnostics stay outside game.
"""
from pathlib import Path
import base64,csv,json,os,re,urllib.request,urllib.error,hashlib,difflib,time
import numpy as np,soundfile as sf
import unicodedata
from scipy.signal import resample_poly
from faster_whisper import WhisperModel
from voice_horror_pass import CAST,STAGE,ROOT

def normalized(word):
 if re.search(r'[\u0600-\u06ff]',word):
  word=unicodedata.normalize('NFKC',word).translate(str.maketrans({'ي':'ی','ك':'ک','ے':'ی','ں':'ن','ہ':'ه','آ':'ا'}))
  word=''.join(c for c in word if unicodedata.category(c)[0] in ('L','N'))
  # ASR spelling variants of proper names only; never alter the authored text.
  return {'چاهچو':'چاچو','چچو':'چاچو','گلچن':'گلشن','انکلیف':'انکلیو','پیس':'پلیز'}.get(word,word)
 word=re.sub('[^a-z0-9]','',word.lower())
 return {'chacha':'chachu','chachoo':'chachu','chachu':'chachu','nor':'noor','nadeem':'nadim','heh':'ha','jaju':'chachu','jadju':'chachu','fourteen':'14','eleven':'11','two':'2','nour':'noor'}.get(word,word)
def render(rows,speaker,folder,language="en",jobs=None):
 text=('Record separate natural Pakistani Urdu dialogue takes for a game. ' if language=='ur' else 'Record separate English dialogue takes for a game. ')+CAST[speaker][1]+' Speak ONLY each quoted dialogue, never the take numbers or acting directions. Do not add or paraphrase words. Leave TWO SECONDS of silence between takes. Each direction applies only to its following dialogue.\n'
 for i,r in enumerate(rows):text+=f"Take {i+1}; acting direction: {r['delivery_direction']}. Dialogue: {json.dumps(r['new_english'])}\n"
 fingerprint=hashlib.sha256(text.encode()).hexdigest();audio=folder/'session.wav';meta=folder/'session.json'
 if audio.exists() and meta.exists() and json.loads(meta.read_text())['fingerprint']==fingerprint:return audio
 jobs=jobs or [('gemini-2.5-flash-preview-tts','GEMINI_API_KEY_2'),('gemini-3.1-flash-tts-preview','GEMINI_API_KEY_2')]
 for model,keyname in jobs:
  body={'contents':[{'parts':[{'text':text}]}],'generationConfig':{'responseModalities':['AUDIO'],'maxOutputTokens':16384,'speechConfig':{'voiceConfig':{'prebuiltVoiceConfig':{'voiceName':CAST[speaker][0]}}}}}
  request=urllib.request.Request('https://generativelanguage.googleapis.com/v1beta/models/'+model+':generateContent',data=json.dumps(body).encode(),headers={'x-goog-api-key':os.environ[keyname],'Content-Type':'application/json'})
  try:
   payload=json.load(urllib.request.urlopen(request,timeout=300))
  except urllib.error.HTTPError as e:
   print('PROVIDER',model,'HTTP',e.code,flush=True)
   if e.code in [403,404,429,500,503]:continue
   raise RuntimeError('Provider request rejected: '+str(e.code)) from None
  parts=payload.get('candidates',[{}])[0].get('content',{}).get('parts',[])
  pcm=next((base64.b64decode(p['inlineData']['data']) for p in parts if p.get('inlineData',{}).get('data')),None)
  if not pcm:print('NO AUDIO',model,flush=True);continue
  sf.write(audio,np.frombuffer(pcm,dtype='<i2'),24000,subtype='PCM_16')
  meta.write_text(json.dumps({'speaker':speaker,'voice':CAST[speaker][0],'model':model,'fingerprint':fingerprint,'takes':len(rows),'seconds':len(pcm)/48000},indent=1),encoding='utf8')
  print('SESSION',speaker,model,len(rows),round(len(pcm)/48000,2),flush=True);return audio
 raise RuntimeError('No available cloud session; no partial publication')
def align(rows,audio,folder,model,language="en",output_dir=None,interval_overrides=None):
 waveform,rate=sf.read(audio,dtype='float32');asr=folder/'asr.json'
 if asr.exists():words=json.loads(asr.read_text(encoding='utf8'))
 else:
  segments,_=model.transcribe(resample_poly(waveform,2,3),word_timestamps=True,beam_size=5,vad_filter=False,language=language)
  words=[{'word':w.word,'start':float(w.start),'end':float(w.end)} for s in segments for w in s.words]
  asr.write_text(json.dumps(words,ensure_ascii=False,indent=1),encoding='utf8')
 refs=[];ranges=[]
 for r in rows:
  start=len(refs)
  units=[normalized(w) for w in r['new_english'].split()]
  # Urdu token boundaries vary (e.g. a compound versus two ASR words). Align
  # normalized characters and retain their source word timestamps instead.
  refs.extend(list(''.join(units)) if language=='ur' else units)
  ranges.append((start,len(refs)))
 heard=[];heard_words=[]
 for ordinal,word in enumerate(words):
  units=list(normalized(word['word'])) if language=='ur' else [normalized(word['word'])]
  heard.extend(units);heard_words.extend([ordinal]*len(units))
 matches={}
 for block in difflib.SequenceMatcher(None,refs,heard,autojunk=False).get_matching_blocks():
  for offset in range(block.size):matches[block.a+offset]=block.b+offset
 intervals=[];diagnostics=[]
 for r,(begin,end) in zip(rows,ranges):
  matched_units=[matches[x] for x in range(begin,end) if x in matches]
  indexes=[heard_words[x] for x in matched_units]
  ratio=len(matched_units)/max(1,end-begin)
  nonverbal=r['stem'].startswith('bark_laugh')
  diagnostics.append({'stem':r['stem'],'word_match_fraction':ratio,'reference':r['new_english']})
  if ratio<.55 and not nonverbal:raise ValueError('Session needs review: '+r['stem']+' match='+str(round(ratio,2)))
  if indexes and not nonverbal:
   matched_refs=[x for x in range(begin,end) if x in matches]
   first_index=min(indexes) if language=='ur' else max(0,min(indexes)-(min(matched_refs)-begin))
   last_index=max(indexes) if language=='ur' else min(len(words)-1,max(indexes)+(end-1-max(matched_refs)))
   intervals.append((max(0,words[first_index]['start']-.16),min(len(waveform)/rate,words[last_index]['end']+.2)))
  else:intervals.append(None)
 for index,row in enumerate(rows):
  if interval_overrides and row['stem'] in interval_overrides:
   intervals[index]=tuple(interval_overrides[row['stem']])
   diagnostics[index]['activity_verified_bounds']=list(intervals[index])
 # Nonverbal laughter takes have no reliable ASR words. Locate their interval
 # between neighboring spoken takes and split at the longest quiet middle gap.
 for i,interval in enumerate(intervals):
  if interval is not None:continue
  first=i
  while first>0 and intervals[first-1] is None:first-=1
  last=i
  while last+1<len(intervals) and intervals[last+1] is None:last+=1
  start=intervals[first-1][1] if first else 0.;end=intervals[last+1][0] if last+1<len(intervals) else len(waveform)/rate
  parts=last-first+1
  for offset in range(parts):intervals[first+offset]=(start+(end-start)*offset/parts,start+(end-start)*(offset+1)/parts)
  diagnostics[i]['nonverbal_interval_review']=True
 out=output_dir or STAGE/'raw';out.mkdir(exist_ok=True)
 session=json.loads((folder/'session.json').read_text())
 for i,(r,(start,end)) in enumerate(zip(rows,intervals)):
  if i and intervals[i-1][1]>start:start=(start+intervals[i-1][1])/2
  if i+1<len(intervals) and intervals[i+1][0]<end:end=(end+intervals[i+1][0])/2
  clip=waveform[int(start*rate):int(end*rate)]
  if len(clip)<rate*.25:raise ValueError('Take too short: '+r['stem'])
  dest=out/(r['stem']+'.wav');sf.write(dest,clip,rate,subtype='PCM_16')
  record={'stem':r['stem'],'speaker':r['speaker'],'text':r['new_english'],'direction':r['delivery_direction'],'engine':'Gemini character session','model':session['model'],'voice':session['voice'],'seconds':len(clip)/rate,'session':str(audio),'start':start,'end':end,'alignment':diagnostics[i],'sha256':hashlib.sha256(dest.read_bytes()).hexdigest()}
  dest.with_suffix('.json').write_text(json.dumps(record,ensure_ascii=False,indent=1),encoding='utf8')
 (folder/'alignment.json').write_text(json.dumps(diagnostics,ensure_ascii=False,indent=1),encoding='utf8')
 print('ALIGNED',rows[0]['speaker'],len(rows),'takes',flush=True)
def main():
 rows=list(csv.DictReader(open(ROOT/'docs/DIALOGUE_REWRITE.csv',encoding='utf8')))
 model=None
 for speaker in dict.fromkeys(r['speaker'] for r in rows):
  character_rows=[r for r in rows if r['speaker']==speaker]
  for part in range(0,len(character_rows),8):
   takes=character_rows[part:part+8]
   folder=STAGE/'sessions'/re.sub('[^A-Za-z0-9]+','_',speaker)/('part_%02d'%(part//8));folder.mkdir(parents=True,exist_ok=True)
   audio=render(takes,speaker,folder)
   if model is None:model=WhisperModel('base.en',device='cpu',compute_type='int8',cpu_threads=4,download_root=str(ROOT.parent/'tts_local/models/whisper'))
   align(takes,audio,folder,model)
 print('ALL DIRECTED TAKES READY',len(rows),flush=True)
if __name__=='__main__':main()
