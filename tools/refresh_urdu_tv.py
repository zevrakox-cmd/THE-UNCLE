"""Give the retained Urdu TV bulletin the same verified Schedar stock voice.
Updates only its canonical/alias streams, raw fallback copies and source manifest.
"""
import json,hashlib,subprocess,sys,shutil
import numpy as np
import directed_voices as directed
import publish_directed_voices as publish
ROOT=directed.ROOT;STAGE=directed.STAGE
data=json.loads((ROOT/'data/i18n_ur.json').read_text(encoding='utf8'))
stem='tv_news_bulletin_n2';text=data['dialogue'].get(stem) or data['dialogue']['tv_news_bulletin']
row={'stem':stem,'lang':'ur','speaker':'TV Anchor','text':text,'delivery_direction':'Pakistani TV anchor delivering a sober missing-person bulletin, clear native Urdu, controlled concern, unhurried broadcast diction'}
directed.KEY_ENV='GEMINI_API_KEY_2'
record=directed.render(row)
jobs=json.loads((STAGE/'urdu_identity_jobs.json').read_text(encoding='utf8'))
if not any(r['stem']==stem for r in jobs):jobs.append(row)
(STAGE/'urdu_identity_jobs.json').write_text(json.dumps(jobs,ensure_ascii=False,indent=1),encoding='utf8')
data['dialogue'][stem]=text
(ROOT/'data/i18n_ur.json').write_text(json.dumps(data,ensure_ascii=False,indent=1)+'\n',encoding='utf8')
source=STAGE/'direct_takes/ur'/(stem+'.wav')
subprocess.run([sys.executable,str(ROOT/'tools/build/voice_pacing.py'),'--new='+stem,'--lang=ur','--source-dir='+str(source.parent)],cwd=ROOT,check=True)
canonical=ROOT/'assets/audio/voice_final/ur'/(stem+'.ogg');publish.device(canonical,'tv')
shutil.copy2(canonical,canonical.with_name('tv_news_bulletin.ogg'))
manifest_path=ROOT/'docs/voice_rewrite_manifest_2026-11-15.json';manifest=json.loads(manifest_path.read_text(encoding='utf8'))
masters=[r for r in manifest['staged_masters'] if (r['stem'],r['lang'])!=(stem,'ur')]
masters.append(dict(record,path=str(source),original_master=str(source)));manifest['staged_masters']=masters
for item in manifest['published_files']:
 if item['file'].startswith('assets/audio/voice_final/ur/tv_news_bulletin'):
  path=ROOT/item['file'];samples=publish.read48(path)
  peak=float(20*np.log10(max(1e-9,float(np.max(np.abs(samples))))))
  if peak>-.8:raise ValueError('Urdu TV peak exceeded final ceiling')
  item.update(sha256=hashlib.sha256(path.read_bytes()).hexdigest(),seconds=len(samples)/48000,peak_dbfs=peak)
for item in manifest['raw_fallback_replacements']:
 if item.get('language')=='ur' and publish.base(item['canonical_stem'])=='tv_news_bulletin':
  path=ROOT/item['file'];args=['-v','error','-y','-i',str(canonical),'-ac','1','-ar','24000']
  args+=['-c:a','pcm_s16le'] if path.suffix=='.wav' else ['-c:a','libmp3lame','-q:a','3']
  publish.sfx.ffmpeg(args+[str(path)]);item['sha256']=hashlib.sha256(path.read_bytes()).hexdigest()
manifest_path.write_text(json.dumps(manifest,ensure_ascii=False,indent=1),encoding='utf8')
print('Published verified Urdu TV source, aliases and raw fallbacks',flush=True)
