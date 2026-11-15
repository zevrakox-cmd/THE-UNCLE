"""Local MECT voice-identity comparison. Never changes production voices."""
from pathlib import Path
import argparse,base64,json,urllib.request,urllib.error
import numpy as np
import soundfile as sf
from revoice_v2 import ROOT,STAGE,write_json

def periodicity(path):
    audio,rate=sf.read(path,dtype='float32',always_2d=True);audio=audio.mean(axis=1)
    width=int(rate*.04);hop=int(rate*.02);estimates=[];active=0;voiced=0
    for start in range(0,len(audio)-width+1,hop):
        frame=audio[start:start+width].astype('float64');frame-=frame.mean()
        if np.sqrt(np.mean(frame**2))<.008:continue
        active+=1;frame*=np.hanning(width)
        spectrum=np.fft.rfft(frame,n=width*2)
        acf=np.fft.irfft(np.abs(spectrum)**2)[:width]
        if acf[0]<=0:continue
        low,high=int(rate/500),min(width-1,int(rate/65))
        lag=int(np.argmax(acf[low:high])+low);strength=float(acf[lag]/acf[0])
        if strength>.55:voiced+=1;estimates.append(rate/lag)
    return dict(periodic_frame_fraction=voiced/max(1,active),median_f0_hz=float(np.median(estimates)) if estimates else None,
                note='Rough autocorrelation diagnostic; not a gender or acting classifier')

def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--port',type=int,default=1927);parser.add_argument('--only',default='calm_noor,hiding_noor');args=parser.parse_args()
    output=STAGE/'speaker_qa';output.mkdir(exist_ok=True)
    records=[]
    for meta in (STAGE/'auditions/zonos3').glob('*.json'):
        if meta.name.endswith('.request.json'):continue
        row=json.loads(meta.read_text(encoding='utf8'))
        if row['label'] not in args.only.split(',') or not row['qa']['technical_pass']:continue
        saved=output/(meta.stem+'.json')
        if saved.exists():records.append(json.loads(saved.read_text()));continue
        payload=dict(label='QA '+meta.stem,speaker_audio_name=meta.stem+'.wav',speaker_audio_base64=base64.b64encode(Path(row['raw']).read_bytes()).decode())
        headers={'Content-Type':'application/json','X-TTS-Session-ID':'the-uncle-voice-v2-local-qa'}
        request=urllib.request.Request(f'http://127.0.0.1:{args.port}/v2/speakers',data=json.dumps(payload).encode(),headers=headers)
        try:
            speaker=json.load(urllib.request.urlopen(request,timeout=180))
            emb_req=urllib.request.Request(f"http://127.0.0.1:{args.port}/v2/speakers/{speaker['id']}/embedding",headers=headers)
            embedding=json.load(urllib.request.urlopen(emb_req,timeout=30))['embedding']
        except urllib.error.HTTPError as error:
            print('Local speaker QA HTTP',error.code,error.read().decode()[:250],flush=True);return
        vector=np.asarray(embedding,dtype='float32');assert vector.shape==(192,)
        np.save(output/(meta.stem+'.npy'),vector,allow_pickle=False)
        result=dict(file=row['file'],sha256=row['sha256'],speaker=row['speaker'],lang=row['lang'],label=row['label'],actor_ids=row['actor_ids'],conditioning=row['request']['speaker_mode'],vector_file=meta.stem+'.npy',periodicity=periodicity(ROOT/row['file']))
        write_json(saved,result);records.append(result);print('LOCAL SPEAKER EMBEDDING',row['lang'],row['label'],result['conditioning'],flush=True)
    comparisons=[]
    for index,left in enumerate(records):
        for right in records[index+1:]:
            if (left['speaker'],left['lang'])!=(right['speaker'],right['lang']):continue
            a=np.load(output/left['vector_file']);b=np.load(output/right['vector_file'])
            cosine=float(np.dot(a,b)/max(float(np.linalg.norm(a)*np.linalg.norm(b)),1e-12))
            comparisons.append(dict(a=left['file'],b=right['file'],cosine=cosine,interpretation='Diagnostic only; whispering and role controls affect embeddings'))
    write_json(output/'comparison.json',dict(encoder='ZONOS3 bundled MECT-B2, local WebGPU',utterances=records,comparisons=comparisons))
    for result in comparisons:print('SPEAKER COSINE',round(result['cosine'],3),Path(result['a']).name,Path(result['b']).name,flush=True)

if __name__=='__main__':main()
