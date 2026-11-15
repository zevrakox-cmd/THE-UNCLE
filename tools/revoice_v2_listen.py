"""Independent model-based audio criticism, NOT a human listening sign-off.

Speech is still generated only by the requested Deepgram/local engines.
Gemini3.5 Flash receives finished audition audio solely for evaluation.
Only fictional role/delivery information is sent; keys stay in the environment.
"""
import base64, concurrent.futures, json, os, threading, time, urllib.request, urllib.error
from pathlib import Path
from revoice_v2 import ROOT, STAGE, REVIEW, write_json, digest

MODEL='gemini-3.5-flash'
RATE_LOCK=threading.Lock()
NEXT_REQUEST=0.0

def selected():
    rows=[json.loads(p.read_text(encoding='utf8')) for p in (STAGE/'auditions').rglob('*.json')]
    rows=[r for r in rows if r.get('engine') and r['engine']!='Urdu Matcha + Vocos']
    groups={}
    for row in rows:groups.setdefault((row['lang'],row['label'],row['engine']),[]).append(row)
    result=[]
    for group in groups.values():
        # Same candidate actors for BOTH moods; do not mix different Chachus.
        if group[0]['engine']=='Deepgram Aura-2':
            actor={'Noor':'aura-2-apollo-en','Uncle Nadeem':'aura-2-draco-en','Sub-Inspector Farhan Ali':'aura-2-neptune-en','Radio Announcer':'aura-2-odysseus-en'}[group[0]['speaker']]
            group=[r for r in group if r['voice']==actor]
        result.append(min(group,key=lambda r:(not r['qa']['technical_pass'],r['qa']['wer'],len(r['qa']['failures']),abs(r['qa']['words_per_second']-2.5))))
    return result

def evaluate(row):
    global NEXT_REQUEST
    dest=STAGE/'listening'/(row['lang']+'__'+Path(row['file']).stem+'.json')
    if dest.exists():return
    role={'Noor':'a tired, increasingly frightened22-year-old Pakistani man','Uncle Nadeem':'a middle-aged Pakistani uncle, friendly but quietly threatening','Sub-Inspector Farhan Ali':'a tired, matter-of-fact Pakistani police officer','Radio Announcer':'a sober Pakistani FM newsreader'}[row['speaker']]
    prompt=('Listen critically to this game voice audition in '+('Pakistani Urdu' if row['lang']=='ur' else 'English')+'. Role: '+role+'. Desired delivery: '+row['direction']+'. '
            'Judge ONLY the actual audio. Output JSON with: naturalness_1_to_5, actor_fit_1_to_5, pronunciation_issues (list), artifacts (list of specific audible glitches/repeated syllables or empty), '
            'actual_delivery (describe what is heard), genuine_whisper (true/false; only true if actually whispered, not simply quiet), accent_description, '
            'recommendation (accept/reject/review), reason. Be demanding. An intelligible but robotic reading is not high quality; do not assume direction was followed. Do not generate speech.')
    body={'contents':[{'parts':[{'inlineData':{'mimeType':'audio/ogg','data':base64.b64encode((ROOT/row['file']).read_bytes()).decode()}},{'text':prompt}]}],'generationConfig':{'responseMimeType':'application/json','temperature':0}}
    key_env=os.environ.get('VOICE_V2_CRITIC_KEY_ENV','GEMINI_API_KEY')
    if key_env not in {'GEMINI_API_KEY','GEMINI_API_KEY_2'}:raise ValueError('Unknown credential environment name')
    req=urllib.request.Request('https://generativelanguage.googleapis.com/v1beta/models/'+MODEL+':generateContent',data=json.dumps(body).encode(),headers={'x-goog-api-key':os.environ[key_env],'Content-Type':'application/json'})
    with RATE_LOCK:
        delay=max(0,NEXT_REQUEST-time.monotonic())
        NEXT_REQUEST=time.monotonic()+delay+6.5
    if delay:time.sleep(delay)
    try:
        data=json.load(urllib.request.urlopen(req,timeout=60))
        response=json.loads(''.join(p.get('text','') for c in data.get('candidates',[]) for p in c.get('content',{}).get('parts',[])))
    except urllib.error.HTTPError as error:
        detail=json.load(error).get('error',{})
        quota=[v.get('quotaId','') for item in detail.get('details',[]) for v in item.get('violations',[])]
        write_json(STAGE/'audio_critic_status.json',dict(http=error.code,quota_ids=quota,model=MODEL))
        print('Listening evaluator HTTP',error.code,'quotas',quota,flush=True);return
    except (TimeoutError,ValueError):
        print('Listening evaluator timeout/invalid response',row['label'],flush=True);return
    write_json(dest,dict(model=MODEL,file=row['file'],sha256=digest(ROOT/row['file']),lang=row['lang'],label=row['label'],engine=row['engine'],voice=row['voice'],review=response,status='Automated audio critic; human native-language sign-off remains pending'))
    print('AUDIO CRITIC',row['lang'],row['label'],row['engine'],response.get('naturalness_1_to_5'),response.get('recommendation'),flush=True)

if __name__=='__main__':
    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
        list(pool.map(evaluate,selected()))
    records=[json.loads(p.read_text(encoding='utf8')) for p in (STAGE/'listening').glob('*.json')]
    write_json(REVIEW/'listening_reviews.json',records)
    print('Automated audio critiques',len(records),flush=True)
