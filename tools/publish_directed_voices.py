"""Publish directed masters through voice_pacing, then bake device FX and aliases.
Requires verified external backups. Does not launch Godot or change game logic.
"""
from pathlib import Path
import csv,json,hashlib,re,shutil,subprocess,sys
import numpy as np
import gemini_revoice as cloud
import build_recorded_sfx as sfx
ROOT=Path(__file__).resolve().parents[1];STAGE=ROOT.parent/'TheUncle_Assets/voice_rewrite_20261115'
sys.path.insert(0,str(ROOT/'tools/build'));import voice_pacing as pacing
RATE=48000

def base(stem):return re.sub(r'_(?:v\d+|n\d+)$','',stem)
def source_for(lang,stem,text):
 candidates=[STAGE/'direct_takes'/lang/(stem+'.wav'),STAGE/('raw' if lang=='en' else 'raw_ur')/(stem+'.wav')]
 for wav in candidates:
  meta=wav.with_suffix('.json')
  if wav.exists() and meta.exists():
   record=json.loads(meta.read_text(encoding='utf8'))
   if record.get('text')==text and hashlib.sha256(wav.read_bytes()).hexdigest()==record['sha256']:return wav,record
 raise ValueError('No verified current-name take '+lang+'/'+stem)
def read48(path):
 return np.frombuffer(sfx.ffmpeg(['-v','error','-i',str(path),'-ar','48000','-ac','1','-f','f32le','pipe:1']).stdout,dtype='<f4').copy()
def filter48(samples,effect):
 return np.frombuffer(sfx.ffmpeg(['-v','error','-f','f32le','-ar','48000','-ac','1','-i','pipe:0','-af',effect,'-f','f32le','pipe:1'],samples.astype('<f4').tobytes()).stdout,dtype='<f4').copy()
def device(path,kind):
 clean=STAGE/'clean_processed'/path.relative_to(ROOT/'assets/audio/voice_final');clean.parent.mkdir(parents=True,exist_ok=True)
 # Pacing just rebuilt named takes from raw masters. The unchanged Urdu TV
 # performance instead starts from its verified task-start backup every time.
 if path.parent.name=='ur' and path.stem=='tv_news_bulletin_n2' and not (STAGE/'direct_takes/ur/tv_news_bulletin_n2.json').exists():
  backup=ROOT.parent/'TheUncle_Assets/voice_backup_ur_2026-11-15'
  original=next((p for p in backup.glob('*.ogg') if base(p.stem)==base(path.stem)),None)
  if original is None:raise ValueError('Urdu TV backup missing')
  shutil.copy2(original,clean)
 else:shutil.copy2(path,clean)
 samples=read48(clean)
 lower,upper=(300,3400) if kind=='phone' else (150,6000)
 samples=filter48(samples,f'highpass=f={lower},lowpass=f={upper},acompressor=threshold=0.12:ratio=2:attack=10:release=80,volume=1.15,asoftclip=type=tanh:threshold=0.9,aecho=0.8:0.7:17|31:0.06|0.03')
 if kind=='radio':
  samples=np.pad(samples,(int(.18*RATE),int(.08*RATE)))
  noise=filter48(read48(ROOT/'assets/audio/ambience/fs_tv_static.ogg'),'highpass=f=700,lowpass=f=5800')
  noise=np.tile(noise,int(np.ceil(len(samples)/len(noise))))[:len(samples)]
  noise*=10**(-44/20)/max(float(np.sqrt(np.mean(noise**2))),1e-8)
  samples+=noise
  tick=read48(ROOT/'assets/audio/real/horror/dial.ogg');tick*=10**(-22/20)/max(float(np.max(np.abs(tick))),1e-8)
  samples[int(.02*RATE):int(.02*RATE)+len(tick)]+=tick
 # encode() expects int16-amplitude floats, not normalized PCM.
 pacing.encode(samples*32768,path,1.0);pacing.loudness_match(path)
 print('DEVICE',kind,path.name,flush=True)

def main():
 previous_manifest=ROOT/'docs/voice_rewrite_manifest_2026-11-15.json'
 raw_fallbacks=json.loads(previous_manifest.read_text(encoding='utf8')).get('raw_fallback_replacements',[]) if previous_manifest.exists() else []
 for lang in ['en','ur']:
  backup=ROOT.parent/('TheUncle_Assets/voice_backup_'+lang+'_2026-11-15')
  if not (backup/'manifest.json').exists():raise ValueError('Verified backup missing: '+lang)
 english=[dict(r,lang='en',text=r['new_english']) for r in csv.DictReader(open(ROOT/'docs/DIALOGUE_REWRITE.csv',encoding='utf8'))]
 urdu=json.loads((STAGE/'urdu_identity_jobs.json').read_text(encoding='utf8'));jobs=english+urdu
 chosen=[]
 # Verify the entire planned set before publishing a single file.
 for r in jobs:
  source,meta=source_for(r['lang'],r['stem'],r['text']);chosen.append((r,source,meta))
 staged=[]
 for r,source,meta in chosen:
  import soundfile as sf
  samples,rate=sf.read(source,dtype='int16')
  if rate!=24000 or samples.ndim!=1:raise ValueError('Expected mono24k master')
  pcm=cloud.tighten(samples.astype('<i2').tobytes())
  target=STAGE/'publish_sources'/r['lang']/(r['stem']+'.wav');cloud.write_wav(target,pcm)
  staged.append(dict(meta,lang=r['lang'],path=str(target),original_master=str(source)))
 for lang in ['en','ur']:
  stems=[r['stem'] for r in jobs if r['lang']==lang]
  subprocess.run([sys.executable,str(ROOT/'tools/build/voice_pacing.py'),'--new='+','.join(stems),'--lang='+lang,'--source-dir='+str(STAGE/'publish_sources'/lang)],cwd=ROOT,check=True)
 for lang in ['en','ur']:
  for stem,kind in [('radio_bulletin','radio'),('tv_news_bulletin_n2','tv')]:
   target=ROOT/'assets/audio/voice_final'/lang/(stem+'.ogg')
   if lang=='ur' and stem=='tv_news_bulletin_n2' and not target.exists():
    original=next((p for p in (ROOT.parent/'TheUncle_Assets/voice_backup_ur_2026-11-15').glob('*.ogg') if base(p.stem)==base(stem)),None)
    if original is not None:shutil.copy2(original,target)
   if target.exists():device(target,kind)
  for row in json.loads((ROOT/'data/legacy_voice_lines.json').read_text(encoding='utf8')):
   if row['device']=='phone':device(ROOT/'assets/audio/voice_final'/lang/(row['stem']+'.ogg'),'phone')
 # Map all older versioned runtime names and both English voice-set slots to
 # the new recordings; keep their file IDs, not their old spoken performances.
 by={base(r['stem']):r for r in english}
 updated=[]
 for lang in ['en','en_dg','ur']:
  folder=ROOT/'assets/audio/voice_final'/lang
  if lang=='ur':
   mapping={base(r['stem']):r for r in urdu}
   mapping['tv_news_bulletin']={'stem':'tv_news_bulletin_n2','speaker':'TV Anchor'}
  else:mapping=by
  targets=set(folder.rglob('*.ogg'))
  if lang=='en_dg':targets.update(folder/(r['stem']+'.ogg') for r in english if not r['stem'].startswith('bark_'))
  for dest in sorted(targets):
   key=base(dest.stem)
   if key=='aarav_cellar_key_found':key='aarav_cellar_key'
   r=mapping.get(key)
   if r is None:continue
   source=ROOT/'assets/audio/voice_final'/('ur' if lang=='ur' else 'en')/('barks' if r['stem'].startswith('bark_') else '')/(r['stem']+'.ogg')
   if source.resolve()!=dest.resolve():dest.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(source,dest)
   samples=read48(dest);peak=float(20*np.log10(max(1e-9,float(np.max(np.abs(samples))))))
   if peak>-.8:
    # Vorbis reconstruction can overshoot a limited PCM master. Re-encode
    # with measured headroom, then measure the decoded stream again.
    pacing.encode(samples*32768*10**((-2.5-peak)/20),dest,1.0)
    samples=read48(dest);peak=float(20*np.log10(max(1e-9,float(np.max(np.abs(samples))))))
   if not np.isfinite(samples).all() or peak>-.8 or len(samples)<RATE*.2:raise ValueError('Invalid final audio '+str(dest))
   updated.append({'file':dest.relative_to(ROOT).as_posix(),'canonical_stem':r['stem'],'speaker':r['speaker'],'seconds':len(samples)/RATE,'peak_dbfs':peak,'sha256':hashlib.sha256(dest.read_bytes()).hexdigest(),'sample_rate':RATE,'channels':1})
 for row in raw_fallbacks:
  row['sha256']=hashlib.sha256((ROOT/row['file']).read_bytes()).hexdigest()
 (ROOT/'docs/voice_rewrite_manifest_2026-11-15.json').write_text(json.dumps({'staged_masters':staged,'published_files':updated,'raw_fallback_replacements':raw_fallbacks},ensure_ascii=False,indent=1),encoding='utf8')
 print('PUBLISHED',len(updated),'runtime voice files from',len(chosen),'directed masters',flush=True)
if __name__=='__main__':main()
