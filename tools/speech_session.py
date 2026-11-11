"""Ephemeral OpenRouter session. Key is read without echo, never persisted.

Only zero-priced live-catalog speech models may be used. JSON commands on
stdin after credential entry; audio previews stay in excluded evidence.
"""
from pathlib import Path
import getpass, hashlib, json, urllib.request, urllib.error, sys, time

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'evidence/manual_feedback_2026_11_11/speech_previews'
BASE='https://openrouter.ai/api/v1'

class SameHostRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self,req,fp,code,msg,headers,newurl):
        from urllib.parse import urlsplit
        if urlsplit(newurl).hostname!='openrouter.ai':
            raise RuntimeError('Refused authenticated redirect to another host')
        return super().redirect_request(req,fp,code,msg,headers,newurl)

def main():
    OUT.mkdir(exist_ok=True,parents=True)
    key=getpass.getpass('Private OpenRouter key (no echo): ')
    while key=='echo_probe':
        print('Credential echo probe received; no credential stored.',flush=True)
        key=getpass.getpass('Private OpenRouter key (no echo): ')
    opener=urllib.request.build_opener(SameHostRedirect())
    def request(path,payload=None,auth=True):
        headers={'User-Agent':'TheUncle-Development/1.0'}
        if auth: headers['Authorization']='Bearer '+key
        if payload is not None: headers['Content-Type']='application/json'
        data=json.dumps(payload,ensure_ascii=False).encode('utf8') if payload is not None else None
        return opener.open(urllib.request.Request(BASE+path,data=data,headers=headers),timeout=90)
    try:
        with request('/auth/key') as response: metadata=json.load(response).get('data',{})
        print(json.dumps({'authenticated':True,'free_tier':metadata.get('is_free_tier'),'expires_at':metadata.get('expires_at')}),flush=True)
    except Exception as exc:
        print(json.dumps({'authenticated':False,'error':str(exc).replace(key,'[redacted]')}),flush=True)
        return
    with request('/models?output_modalities=speech',auth=False) as response:
        models={m['id']:m for m in json.load(response)['data']}
    free={identifier:m for identifier,m in models.items() if identifier.endswith(':free') and all(float(v)==0 for v in m.get('pricing',{}).values())}
    print(json.dumps({'free_models':[{'id':i,'voices':m.get('supported_voices')} for i,m in free.items()]}),flush=True)
    for line in sys.stdin:
        try:
            command=json.loads(line)
            if command['op']=='quit': break
            if command['op']!='sample': raise ValueError('Only sample/quit commands supported')
            model=command['model']
            if model not in free: raise ValueError('Model is not confirmed zero-priced')
            name=command['name']
            if not name.replace('_','').isalnum(): raise ValueError('Invalid output name')
            payload={'model':model,'input':command['text'],'voice':command['voice'],'response_format':'mp3','provider':{'allow_fallbacks':False,'max_price':{'prompt':0,'completion':0}}}
            started=time.monotonic()
            with request('/audio/speech',payload) as response:
                kind=response.headers.get('Content-Type','')
                audio=response.read()
                generation=response.headers.get('X-Generation-Id','')
            if not kind.startswith('audio/') or len(audio)<1000: raise ValueError('Provider did not return a valid audio payload')
            target=OUT/(name+'.mp3')
            target.write_bytes(audio)
            record={'model':model,'voice':command['voice'],'language':command.get('language'),'bytes':len(audio),'sha256':hashlib.sha256(audio).hexdigest(),'generation_id':generation,'seconds':round(time.monotonic()-started,3),'catalog_price_zero':True}
            target.with_suffix('.json').write_text(json.dumps(record,indent=2),encoding='utf8')
            print(json.dumps({'saved':str(target),**record}),flush=True)
        except urllib.error.HTTPError as exc:
            detail=exc.read().decode('utf8',errors='replace').replace(key,'[redacted]')
            print(json.dumps({'http_status':exc.code,'error_detail':detail[:1200]}),flush=True)
        except Exception as exc:
            print(json.dumps({'error':str(exc).replace(key,'[redacted]')}),flush=True)
    key=''

if __name__=='__main__': main()
