"""Blind audio screening: no role, ethnicity, desired accent or script in prompt.

This is an automated critic, never a substitute for the developer's listening.
It does not generate speech. Provider credentials remain environment-only.
"""
from pathlib import Path
import argparse, base64, json, os, time, urllib.request, urllib.error
from revoice_v2 import ROOT, STAGE, write_json

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--only',default='calm_noor,hiding_noor')
    parser.add_argument('--lang', choices=['en', 'ur', 'both'], default='both')
    parser.add_argument('--variant', help='Limit to an exact local take suffix')
    parser.add_argument('--include-failed', action='store_true', help='Screen acting/accent without overriding technical failures')
    parser.add_argument('--key-env',choices=['GEMINI_API_KEY','GEMINI_API_KEY_2'],default='GEMINI_API_KEY_2')
    args=parser.parse_args()
    rows=[]
    for p in (STAGE/'auditions/zonos3').glob('*.json'):
        if p.name.endswith('.request.json'):continue
        row=json.loads(p.read_text(encoding='utf8'))
        if row['label'] not in args.only.split(','):continue
        if args.lang!='both' and row['lang']!=args.lang:continue
        if args.variant and not p.stem.endswith('__'+args.variant):continue
        if row['qa']['technical_pass'] or args.include_failed:rows.append(row)
    prompt=('Listen to the audio without assumptions about who the speaker is. Return JSON: heard_language; heard_accent '
            '(be specific only if supported by actual vowels/consonants, otherwise uncertain); actual_delivery; '
            'genuine_whisper (true/false); robotic_or_synthetic_cues (specific audible evidence, or empty list); '
            'artifacts_or_repeated_syllables (specific audible evidence, or empty list); unclear_words; '
            'first_words_heard; approximate_age_gender; overall_observation. Do not give a numeric MOS score. '
            'Do not infer an accent from the names spoken. Distinguish accent from proper-name pronunciation. '
            'Avoid assuming that intelligible means natural. No role, expected accent or script has been provided.')
    for row in rows:
        dest=STAGE/'blind_listening'/(Path(row['file']).stem+'.json')
        if dest.exists():continue
        body={'contents':[{'parts':[{'inlineData':{'mimeType':'audio/ogg','data':base64.b64encode((ROOT/row['file']).read_bytes()).decode()}},{'text':prompt}]}],'generationConfig':{'responseMimeType':'application/json','temperature':0}}
        request=urllib.request.Request('https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash:generateContent',data=json.dumps(body).encode(),headers={'x-goog-api-key':os.environ[args.key_env],'Content-Type':'application/json'})
        try:
            data=json.load(urllib.request.urlopen(request,timeout=60))
            result=json.loads(''.join(p.get('text','') for c in data.get('candidates',[]) for p in c.get('content',{}).get('parts',[])))
        except urllib.error.HTTPError as error:
            print('Blind evaluator HTTP',error.code,flush=True);break
        except (TimeoutError,ValueError):
            print('Blind evaluator response unavailable',flush=True);continue
        write_json(dest,dict(file=row['file'],sha256=row['sha256'],review=result,model='gemini-3.5-flash',method='Blind automated screening; native human listening is the acceptance gate'))
        print('BLIND SCREEN',row['lang'],row['label'],json.dumps(result,ensure_ascii=False),flush=True)
        time.sleep(6.5)

if __name__=='__main__':main()
