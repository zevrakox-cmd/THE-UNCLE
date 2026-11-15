import csv,json,sys
from pathlib import Path
sys.path.insert(0,str(Path('tools').resolve()));import voice_batch_render as b
from faster_whisper import WhisperModel
jobs=json.loads((b.STAGE/'urdu_identity_jobs.json').read_text(encoding='utf8'))
m=WhisperModel('small',device='cpu',compute_type='int8',cpu_threads=4,download_root=str(b.ROOT.parent/'tts_local/models/whisper'))
for speaker in dict.fromkeys(r['speaker'] for r in jobs):
 rows=[dict(r,new_english=r['text']) for r in jobs if r['speaker']==speaker]
 import re
 folder=b.STAGE/'interactions/ur'/re.sub('[^A-Za-z0-9]+','_',speaker)
 b.align(rows,folder/'session.wav',folder,m,language='ur',output_dir=b.STAGE/'raw_ur')
print('All20 Urdu identity takes aligned',flush=True)
