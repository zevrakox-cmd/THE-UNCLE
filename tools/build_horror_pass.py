"""Recording-derived horror audio staging. No game publication or engine launch.
Public CC0 source pages/previews are cached outside the project; all processing
starts from preserved originals. Run with the private audio Python environment.
"""
from pathlib import Path
import json,hashlib,re,urllib.request,html,subprocess
import numpy as np
from scipy.signal import find_peaks,resample_poly
from math import gcd
import build_recorded_sfx as audio
ROOT=Path(__file__).resolve().parents[1]
STAGE=ROOT.parent/'TheUncle_Assets/voice_rewrite_20261115'
SOURCES=ROOT.parent/'_task_backups/voice_horror_20261115/sources'
OUT=STAGE/'assets/audio/real/horror'
MANIFEST=[]
PUBLIC=[(798870,'Stefan021'),(802694,'Vrymaa'),(439641,'jzielke011'),(405322,'tbsounddesigns'),(795866,'bmacphail'),(475376,'thom_cookes'),(629324,'greatsoundstube')]
def fetch(ident,author):
 url=f'https://freesound.org/people/{author}/sounds/{ident}/';page=SOURCES/f'{ident}.html'
 if not page.exists():page.write_text(urllib.request.urlopen(urllib.request.Request(url,headers={'User-Agent':'Mozilla/5.0'}),timeout=60).read().decode(),encoding='utf8')
 text=page.read_text(encoding='utf8')
 if 'creativecommons.org/publicdomain/zero' not in text:raise ValueError('CC0 not verified '+str(ident))
 target=SOURCES/f'{ident}.mp3'
 if not target.exists():
  previews=re.findall(r'https://cdn\.freesound\.org/previews/[^"\s<>]+?hq\.(?:mp3|ogg)',text)
  if not previews:raise ValueError('No public preview '+str(ident))
  target.write_bytes(urllib.request.urlopen(previews[0],timeout=90).read())
 title=re.search(r'<title>(.*?)</title>',text,re.S)
 return target,{'author':author,'url':url,'licence':'CC0 1.0','title':html.unescape(re.sub(r'\s+',' ',title[1])).strip() if title else str(ident),'source_sha256':hashlib.sha256(target.read_bytes()).hexdigest()}
def process(x,filters):
 return np.frombuffer(audio.ffmpeg(['-v','error','-f','f32le','-ar','44100','-ac','1','-i','pipe:0','-af',filters,'-f','f32le','pipe:1'],x.astype('<f4').tobytes()).stdout,dtype='<f4').copy()
def save(key,x,source,processing,loop=False):
 OUT.mkdir(parents=True,exist_ok=True);dest=OUT/(key+'.ogg')
 audio.encode(x,dest,loop)
 y=audio.decode(dest)
 MANIFEST.append({'key':key,'path':'assets/audio/real/horror/'+dest.name,'source':source,'processing':processing,'loop':loop,'seconds':len(y)/44100,'rate':44100,'channels':1,'bytes':dest.stat().st_size,'sha256':hashlib.sha256(dest.read_bytes()).hexdigest(),'decoded_peak_dbfs':float(20*np.log10(max(1e-9,float(np.max(np.abs(y))))))})
 print('SFX',key,round(len(y)/44100,2),flush=True)
def looped(x,seconds):
 # Overlap-add real audio, equal-gain seam preserves level/correlation.
 cross=min(22050,len(x)//6);fade=np.linspace(0,1,cross,dtype=np.float32)
 z=x.copy()
 while len(z)<int(seconds*44100)+cross:
  z=np.concatenate([z[:-cross],z[-cross:]*(1-fade)+x[:cross]*fade,x[cross:]])
 z=z[:int(seconds*44100)+cross]
 z[:cross]=z[:cross]*fade+z[-cross:]*(1-fade)
 return z[:-cross]
def main():
 SOURCES.mkdir(parents=True,exist_ok=True)
 public={}
 for ident,author in PUBLIC:
  path,meta=fetch(ident,author);public[ident]=(audio.decode(path),meta)
  print('SOURCE',ident,flush=True)
 x,meta=public[798870];fr=441;energy=np.sqrt(np.mean(x[:len(x)//fr*fr].reshape(-1,fr)**2,axis=1));peaks,_=find_peaks(energy,distance=55)
 chosen=sorted(sorted(peaks,key=lambda n:energy[n],reverse=True)[:5])
 for i,p in enumerate(chosen):
  clip=x[max(0,p*fr-1800):min(len(x),p*fr+19000)]
  save('actor_boot_'+str(i),process(clip,'highpass=f=45,lowpass=f=5500,asetrate=41454,aresample=44100'),meta,'isolated steel-toe wood step, pitch -1.1st, low-cut; actor pool only')
 x,meta=public[802694];energy=np.convolve(x*x,np.ones(4410)/4410,mode='same');at=max(0,int(np.argmax(energy))-22050);clip=x[at:at+int(2.4*44100)]
 clip=process(clip,'asetrate=37485,aresample=44100,lowpass=f=3800,apad=whole_dur=2.4,atrim=duration=2.4,afade=t=in:d=0.03,afade=t=out:st=2.15:d=0.25')
 save('bookcase',clip,meta,'strong wood drag, lowered hinge grind,2.4s fades')
 x,meta=public[439641];# isolate one small wheel transient, not the full unlock sequence
 window=x[int(8*44100):int(45*44100)];energy=np.convolve(window*window,np.ones(220)/220,mode='same');peaks,_=find_peaks(energy,distance=6000)
 middle=sorted(peaks,key=lambda p:energy[p]);p=middle[len(middle)//2] if middle else int(np.argmax(energy));clip=window[max(0,p-500):p+5000]
 save('dial',process(clip,'highpass=f=180,afade=t=out:st=0.08:d=0.04'),meta,'one isolated combination-lock tumbler click, ~120ms')
 old=json.loads((ROOT/'docs/real_sfx_manifest_2026-11-14.json').read_text())
 for i in range(4):
  entry=next(r for r in old if r['key']=='door_creak_'+str(i%3));x=audio.decode(ROOT/entry['path']);x=process(x,'asetrate=39690,aresample=44100,highpass=f=65,apad=pad_dur=0.6,aecho=0.8:0.7:77:0.12,afade=t=in:d=0.02')
  save('slow_door_'+str(i),x,entry['metadata'],'slowed real heavy-door creak, short room reflection')
 for key in ['metal_scrape','metal_impact','wood_creak_a','breath_guest']:
  entry=next(r for r in old if r['key']==key);x=audio.decode(ROOT/entry['path'])
  effect='asetrate=35280,aresample=44100,apad=pad_dur=3,aecho=0.8:0.7:137|271|487|811:0.45|0.32|0.22|0.13' if key.startswith('metal') else 'asetrate=41454,aresample=44100,highpass=f=60,lowpass=f=4500'
  save('fear_'+key,process(x,effect),entry['metadata'],'lowered recording; extended room echoes' if key.startswith('metal') else 'close/darker real foley')
 x=audio.decode(ROOT/'assets/audio/ambience/fs_fridge_hum.ogg');meta={'author':'Existing project field recording','url':'See original assets/audio/ambience/fs_fridge_hum.ogg row in docs/ASSET_LICENSES.md','licence':'CC0 1.0'}
 save('deep_room_drone',looped(process(x,'asetrate=22050,aresample=44100,highpass=f=30,lowpass=f=280'),64),meta,'real fridge resonance lowered one octave;64s overlap loop',True)
 x,meta=public[475376];wind=looped(audio.decode(ROOT/'assets/audio/real/ambience/wind_soft_loop.ogg'),64);forest=looped(x,64)
 t=np.arange(len(forest))/44100;envelope=np.ones(len(t),dtype=np.float32)
 for center in [18,47]:envelope*=1-.93*np.exp(-((t-center)/3.5)**4)
 bed=(forest*.8+wind*.09)*envelope
 save('jungle_silence_loop',bed,{'primary':meta,'wind':'assets/audio/real/ambience/wind_soft_loop.ogg, original CC0 credit retained'},'64s field forest/wind; two gradual near-silence windows; seamless overlap',True)
 forest_source,owlmeta=public[475376];owl=forest_source[15*44100:19*44100]
 for i in range(8):
  if i<3:clip=owl;src=owlmeta;clip=process(clip,f'asetrate={44100-int(i*700)},aresample=44100,lowpass=f=2800')
  elif i<5:clip=wind[(i*5)*44100:(i*5+5)*44100];src={'existing':'wind_soft_loop','licence':'CC0 1.0'}
  else:
   e=next(r for r in old if r['key']==['wood_creak_a','door_creak_1','chair_scrape'][i-5]);clip=audio.decode(ROOT/e['path']);src=e['metadata']
  save('night_event_'+str(i),clip,src,'distant owl/wind/house event; scheduler applies low level')
 x,meta=public[405322]
 save('car_start',x[:int(4.2*44100)],meta,'recorded petrol start, trim first4.2s')
 save('car_stop',x[int(9.3*44100):],meta,'recorded ignition shutdown')
 save('car_idle_loop',looped(x[int(5*44100):int(8.8*44100)],12),meta,'recorded petrol idle;12s seam overlap',True)
 save('car_gentle_rev',process(x[int(4.3*44100):int(8.8*44100)],'highpass=f=65'),meta,'recorded settling engine speed; gentle rev candidate, not a new synthesized motor')
 x,meta=public[795866];save('car_asphalt_loop',looped(x[int(6*44100):int(20*44100)],20),meta,'recorded wet-pavement cabin road noise;20s seamless loop; speed not source-certified',True)
 x,meta=public[629324];save('car_gear',x,meta,'real unloaded gear selector clunk')
 (STAGE/'horror_sfx_manifest.json').write_text(json.dumps(MANIFEST,ensure_ascii=False,indent=1),encoding='utf8')
 print('STAGED SFX',len(MANIFEST),flush=True)
if __name__=='__main__':main()
