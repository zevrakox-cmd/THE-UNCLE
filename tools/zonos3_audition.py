"""Scene-directed local GPU auditions. No production audio writes.

Start tools/zonos3_runtime.py serve first. This client sends fictional script
text only to localhost; Deepgram is used solely for transcript QA afterward.
"""
from pathlib import Path
import argparse, hashlib, json, math, os, re, time, urllib.request, urllib.error
from revoice_v2 import ROOT, STAGE, REVIEW, cases, finish, assess, write_json, digest

# Conservative hold after blind screening heard Indian English despite American
# steering. This does not certify that other references meet the listening gate.
ENGLISH_REFERENCE_HOLDS = {'default_c95cf57259ed7313'}

def transcribe(path, lang):
    url='https://api.deepgram.com/v1/listen?model=nova-3&language='+lang+'&smart_format=false'
    if lang=='en':url+='&keyterm=Noor&keyterm=Chachu&keyterm=Farhan&keyterm=Gulshan'
    else:
        from urllib.parse import urlencode
        url+='&'+urlencode([('keyterm',word) for word in ['نور','چاچو','فرحان','علی','گلشن انکلیو','سٹی ایف ایم']])
    req=urllib.request.Request(url,data=path.read_bytes(),headers={'Authorization':'Token '+os.environ['DEEPGRAM_API_KEY'],'Content-Type':'audio/ogg'})
    try:data=json.load(urllib.request.urlopen(req,timeout=90))
    except urllib.error.HTTPError as error:raise RuntimeError('Transcript QA HTTP '+str(error.code)) from None
    return data['results']['channels'][0]['alternatives'][0]['transcript'],'Deepgram nova-3 '+lang+'; proper-name keyterms only, no full script; ASR only, speech generated locally'

def native_controls(values, catalog, spans=False):
    """Expand studio sliders into the runtime's published direction ids.

    UI names are not wire-level API names. Preserve each calibrated sign/map;
    raw speaker-identity directions cannot be applied to word-level spans.
    """
    sliders={c['id']:c for c in catalog['ui']['controls']}
    accents={c['id']:c for c in catalog['ui']['accents']}
    result={}
    for key,value in values.items():
        if key.startswith('accent:'):
            mapping=accents[key.split(':',1)[1]]['map'];dose=value
        else:
            control=sliders[key]
            if spans and not control.get('spannable',False):raise ValueError('Control cannot vary over words: '+key)
            mapping=control['map']['-' if value<0 else '+'];dose=abs(value)
        for direction,coefficient in mapping.items():
            if direction not in catalog['directions']:raise ValueError('Direction absent from loaded model: '+direction)
            result[direction]=result.get(direction,0)+dose*coefficient
    return result


def validate_accent(body, actor, speaker_by_id):
    """Fail before inference if an English request crosses language/accent casts.

    English stock references with unspecified regional labels are permitted only
    with explicit American/British neural conditioning. Reference-only mode must
    instead have a published American/British reference, since raw accent steering
    is unavailable in that mode. Perceptual accent acceptance remains a listening
    check; request metadata alone cannot establish how a take sounds.
    """
    controls = dict(body.get('controls', {}))
    for span in body.get('control_spans', []):
        controls.update(span['controls'])
    accents = {key for key, value in controls.items() if key.startswith('accents_') and value}
    if body['language'] == 'ur':
        if accents:
            raise ValueError('Urdu must not inherit English accent steering')
        return
    accent = actor.get('accent')
    if accent not in {'british', 'american'}:
        raise ValueError('English requires a British or American accent')
    if body['language'] != {'british': 'en_gb', 'american': 'en_us'}[accent]:
        raise ValueError('English language code and selected accent disagree')
    expected = 'accents_en.' + accent
    if accents - {expected}:
        raise ValueError('English request contains an incompatible accent direction')
    if body['speaker_mode'] == 'embedding' and body['controls'].get(expected, 0) <= 0:
        raise ValueError('English embedding mode requires explicit British/American steering')
    ids = [body[key] for key in ['speaker_embedding_id', 'speaker_blend_embedding_id_a',
                                'speaker_blend_embedding_id_b'] if key in body]
    if not ids:
        raise ValueError('English requires an auditable stock reference')
    for voice_id in ids:
        if voice_id in ENGLISH_REFERENCE_HOLDS:
            raise ValueError('English stock actor is on hold for an accent mismatch')
        reference = speaker_by_id[voice_id]['original_name'].lower()
        if '_en' not in reference or re.search(r'indian|hindi|urdu|pakistani|south.?asian', reference):
            raise ValueError('Non-English or South Asian English reference forbidden for English')
        if body['speaker_mode'] == 'reference' and ('en-' + accent) not in reference:
            raise ValueError('Reference-only English needs a published matching British/American actor')

def request_for(row, directions, decoder, catalog):
    scene=directions['scenes'][row['label']];character=directions['roles'][row['speaker']]
    actor=character[row['lang']];controls=dict(actor['identity_controls'],**scene['controls'])
    controls.update(scene.get(row['lang']+'_controls',{}))
    if row['lang']=='en':
        if actor.get('accent') not in {'british','american'}:raise ValueError('English accent must be British or American')
        controls['accent:'+actor['accent']]=.6
        if any('indian' in key or 'urdu' in key for key in controls):raise ValueError('Asian accent conditioning forbidden for English')
    elif any(key.startswith('accent:') for key in controls):raise ValueError('Do not apply English accent controls to Urdu')
    whisper='whisper' in scene['intent'].lower()
    target_rate=2.1 if whisper else 2.3
    seconds=len(row['text'].split())/target_rate
    # This native condition is UTF8 BYTES/sec, not words/sec or playback speed.
    native_bytes_per_second=len(row['text'].encode('utf8'))/max(.5,seconds)
    body=dict(text=row['text'],language='en_us' if row['lang']=='en' and actor['accent']=='american' else 'en_gb' if row['lang']=='en' else 'ur',
              text_normalization=False,stream=False,format='wav',stream_decode='whole',stream_codebooks=10,stream_codebooks_scope='all',
              decoder=decoder,speaker_mode='embedding',speaker_cfg_scale=1.2,controls_cfg_scale=1.0,
              seed=character['seed'],temperature=.75,topk=80,top_p=.69,repetition_penalty=2.4,
              condition_values={'speaking_rate':native_bytes_per_second,'loudness':-22 if whisper else -18,'fmax':18000},
              controls=native_controls(controls,catalog),max_tokens=math.ceil((seconds*1.8+6)*15))
    # Native trained IPA rows correct pronunciation without adding spoken
    # instructions, changing subtitles, or changing the language/accent.
    for word,ipa in sorted(scene.get('pronunciations_'+row['lang'],{}).items(),key=lambda item:-len(item[0])):
        if any(symbol not in directions['phoneme_symbols'] for symbol in ipa):raise ValueError('Unsupported native phoneme')
        body['text']=re.sub(r'(?<!\w)'+re.escape(word)+r'(?!\w)',lambda match:'\ue000'+ipa+'\ue001',body['text'])
    if actor.get('blend_voice_id'):
        body.update(speaker_blend_embedding_id_a=actor['voice_id'],speaker_blend_embedding_id_b=actor['blend_voice_id'],speaker_blend_t=actor['blend_t'])
    else:body['speaker_embedding_id']=actor['voice_id']
    if scene.get('final_word_controls'):
        final=re.search(r'\S+\s*$',body['text'])
        if final:body['control_spans']=[dict(start=final.start(),end=final.end(),controls=native_controls(scene['final_word_controls'],catalog,True))]
    return body,actor,scene

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--only',default='calm_noor')
    parser.add_argument('--lang',choices=['en','ur','both'],default='both')
    parser.add_argument('--decoder',choices=['keep2_plain','full_mr'],default='full_mr')
    parser.add_argument('--port',type=int,default=1927)
    parser.add_argument('--variant',default='directed_1')
    parser.add_argument('--take-index',type=int,choices=[1,2,3,4],default=1)
    parser.add_argument('--alignment',action='store_true')
    parser.add_argument('--temperature',type=float,default=.75)
    parser.add_argument('--repetition-penalty',type=float,default=2.4)
    parser.add_argument('--speaker-mode',choices=['embedding','reference'],default='embedding')
    args=parser.parse_args()
    if not re.fullmatch(r'[a-zA-Z0-9_]+',args.variant):raise ValueError('Use a simple variant label')
    directions=json.loads((ROOT/'data/voice_v2_directions.json').read_text(encoding='utf8'))
    speakers=json.load(urllib.request.urlopen(f'http://127.0.0.1:{args.port}/v2/speakers',timeout=20))['speakers']
    speaker_by_id={s['id']:s for s in speakers}
    catalog=json.load(urllib.request.urlopen(f'http://127.0.0.1:{args.port}/v2/controls',timeout=20))
    selected=[r for r in cases() if r['label'] in args.only.split(',') and (args.lang=='both' or r['lang']==args.lang)]
    folder=STAGE/'auditions/zonos3';folder.mkdir(parents=True,exist_ok=True)
    for row in selected:
        body,actor,scene=request_for(row,directions,args.decoder,catalog)
        body.update(laci=args.alignment,temperature=args.temperature,repetition_penalty=args.repetition_penalty)
        if args.speaker_mode=='reference':
            # Raw human-style reference codes carry cadence as well as timbre.
            # Raw-space embedding edits are incompatible with reference-only
            # conditioning; retain the supported neural delivery directions.
            body['speaker_mode']='reference'
            body['speaker_embedding_id']=actor['voice_id']
            for key in ['speaker_blend_embedding_id_a','speaker_blend_embedding_id_b','speaker_blend_t']:body.pop(key,None)
            body['controls']={key:value for key,value in body['controls'].items() if catalog['directions'][key]['space']=='hidden'}
            if row['lang']=='en' and not any(label in actor['voice_label'].lower() for label in ['american','british']):raise ValueError('Reference-mode English needs an explicitly British/American stock actor')
        if args.alignment:
            # The published alignment guard is incompatible with CFG twin
            # passes. Keep its supported settings rather than combining flags.
            body.update(speaker_cfg_scale=1.0,controls_cfg_scale=1.0)
        ids=[body[k] for k in ['speaker_embedding_id','speaker_blend_embedding_id_a','speaker_blend_embedding_id_b'] if k in body]
        for voice_id in ids:
            if voice_id not in speaker_by_id:raise ValueError('Unknown released stock voice')
            if row['lang']=='en' and '_en' not in speaker_by_id[voice_id]['original_name']:raise ValueError('English must use English stock reference')
        validate_accent(body, actor, speaker_by_id)
        stem=row['lang']+'__'+row['label']+'__'+args.decoder+'__'+args.variant
        meta=folder/(stem+'.json');source=folder/(stem+'.wav');target=REVIEW/'samples'/row['lang']/(stem+'.ogg')
        fingerprint=hashlib.sha256(json.dumps(body,ensure_ascii=False,sort_keys=True).encode()).hexdigest()
        if meta.exists():
            prior=json.loads(meta.read_text(encoding='utf8'))
            if prior['request']!=body:raise ValueError('Existing take has different directions; choose a new variant label')
            continue
        request_path=source.with_suffix('.request.json')
        if request_path.exists() and json.loads(request_path.read_text(encoding='utf8'))!=body:
            raise ValueError('Raw take directions changed; choose a new variant label')
        write_json(request_path,body)
        started=time.monotonic()
        if not source.exists():
            print('LOCAL GPU TAKE',row['lang'],row['label'],actor['voice_label'],args.decoder,flush=True)
            req=urllib.request.Request(f'http://127.0.0.1:{args.port}/v2/generate',data=json.dumps(body,ensure_ascii=False).encode(),headers={'Content-Type':'application/json'})
            try:
                with urllib.request.urlopen(req,timeout=1200) as response:
                    waveform=response.read();returned_seed=response.headers.get('X-Seed');returned_decoder=response.headers.get('X-Decoder')
            except urllib.error.HTTPError as error:
                detail=error.read().decode(errors='replace')[:1200]
                print('Local runtime HTTP',error.code,detail,flush=True);return
            if not waveform.startswith(b'RIFF'):raise ValueError('Local runtime returned no WAV')
            source.write_bytes(waveform)
        else:returned_seed=str(body['seed']);returned_decoder=args.decoder
        synthesis_seconds=time.monotonic()-started
        whisper='whisper' in scene['intent'].lower()
        stats=finish(source,target,whisper)
        # Use the direction's actual whisper status for the rate gate.
        row=dict(row,direction=scene['intent']+(' whisper' if whisper else ''))
        qa=assess(row,target,stats,transcribe(target,row['lang']))
        record=dict(row,engine='ZONOS3-Mini local WebGPU',voice=actor['voice_label'],actor_ids=ids,accent=actor.get('accent', 'Urdu'),accent_listening='Pending human listening; conditioning is not proof of perceived accent',seed=body['seed'],returned_seed=returned_seed,
                    decoder=returned_decoder,native_controls=body['controls'],request=body,request_fingerprint=fingerprint,scene=scene,takes_tried=args.take_index,file=target.relative_to(ROOT).as_posix(),raw=str(source),sha256=digest(target),qa=qa,
                    synthesis_seconds=synthesis_seconds,weights_revision='d2d142a86b1e6aeb4252679673c86ecd86177bf8',source_revision='96d9e0ec1e39083ed336ac78f24e3dbc93721c0f',
                    human_listening='Pending; previous Deepgram/Matcha candidates were rejected by the developer')
        write_json(meta,record)
        print('LOCAL QA',row['lang'],row['label'],'WER',round(qa['wer'],3),'rate',round(qa['words_per_second'],2),'failures',qa['failures'],'synthesis_s',round(synthesis_seconds,1),flush=True)

if __name__=='__main__':main()
