import csv,json,re,shutil
from pathlib import Path
import voice_batch_render as batch
from faster_whisper import WhisperModel
rows=list(csv.DictReader(open(batch.ROOT/'docs/DIALOGUE_REWRITE.csv',encoding='utf8')))
model=WhisperModel('base.en',device='cpu',compute_type='int8',cpu_threads=4,download_root=str(batch.ROOT.parent/'tts_local/models/whisper'))
uncle=[r for r in rows if r['speaker']=='Uncle Nadeem'];folder=batch.STAGE/'sessions/Uncle_Nadeem/part_01'
batch.align(uncle[8:12],folder/'session.wav',folder,model)
pending=[]
for r in rows:
 p=batch.STAGE/'raw'/(r['stem']+'.json')
 if not p.exists() or json.loads(p.read_text(encoding='utf8')).get('text')!=r['new_english']:pending.append(r)
print('PENDING',len(pending),flush=True)
# Available newer Gemini models retain the same named stock voice; exhausted
# free-tier models are not retried. This is a resumable repair of missing takes.
batch_source=Path(batch.__file__);s=batch_source.read_text(encoding='utf-8-sig');s=s.replace("jobs=[('gemini-2.5-flash-preview-tts','GEMINI_API_KEY_2'),('gemini-3.1-flash-tts-preview','GEMINI_API_KEY_2'),('gemini-3.8-flash-tts','GEMINI_API_KEY')]","jobs=[('gemini-3.8-flash-tts','GEMINI_API_KEY'),('gemini-3.8-flash-lite-tts','GEMINI_API_KEY')]")
namespace=dict(batch.__dict__);exec(compile(s,str(batch_source),'exec'),namespace)
for speaker in dict.fromkeys(r['speaker'] for r in pending):
 takes=[r for r in pending if r['speaker']==speaker]
 for start in range(0,len(takes),4):
  group=takes[start:start+4];folder=batch.STAGE/'sessions'/re.sub('[^A-Za-z0-9]+','_',speaker)/('repair_%02d'%start);folder.mkdir(parents=True,exist_ok=True)
  audio=namespace['render'](group,speaker,folder);batch.align(group,audio,folder,model)
print('DIRECTED ENGLISH COMPLETE',len(rows),flush=True)
