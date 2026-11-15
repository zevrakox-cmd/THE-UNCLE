import csv,json,shutil
from pathlib import Path
import voice_batch_render as b
from faster_whisper import WhisperModel
rows=list(csv.DictReader(open(b.ROOT/'docs/DIALOGUE_REWRITE.csv',encoding='utf8')))
rejected=b.STAGE/'rejected_prompt_readout';rejected.mkdir(exist_ok=True)
for meta in (b.STAGE/'raw').glob('*.json'):
 d=json.loads(meta.read_text(encoding='utf8'))
 if d.get('model','').startswith('gemini-3.8'):
  for f in [meta,meta.with_suffix('.wav')]:
   if f.exists():shutil.move(str(f),str(rejected/f.name))
pending=[r for r in rows if not (b.STAGE/'raw'/(r['stem']+'.json')).exists()]
print('Remaining',len(pending),flush=True)
folder=b.STAGE/'sessions/Uncle_Nadeem/repair_directed_31';folder.mkdir(parents=True,exist_ok=True)
audio=b.render(pending,'Uncle Nadeem',folder,jobs=[('gemini-3.1-flash-tts-preview','GEMINI_API_KEY_2')])
m=WhisperModel('base.en',device='cpu',compute_type='int8',cpu_threads=4,download_root=str(b.ROOT.parent/'tts_local/models/whisper'))
b.align(pending,audio,folder,m)
print('All English directed takes ready',flush=True)
