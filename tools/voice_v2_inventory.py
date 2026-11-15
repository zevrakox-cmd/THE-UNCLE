"""Read-only inventory of authored voices, aliases, and subtitle call sites."""
from pathlib import Path
import csv, hashlib, json, re

ROOT=Path(__file__).resolve().parents[1]

def arguments(source, at):
    start=at;depth=1;quote=None;escaped=False;out=[]
    for index in range(at,len(source)):
        char=source[index]
        if quote:
            if escaped:escaped=False
            elif char=='\\':escaped=True
            elif char==quote:quote=None
        elif char in '\"\'':quote=char
        elif char in '([{':depth+=1
        elif char in ')]}':
            depth-=1
            if depth==0:return out+[source[start:index].strip()],index
        elif char==',' and depth==1:
            out.append(source[start:index].strip());start=index+1
    return [],at

def literal(value):
    if not re.fullmatch(r'"(?:[^"\\]|\\.)*"',value,flags=re.S):return None
    try:return json.loads(value)
    except ValueError:return None

def main():
    rows={}
    translations=json.loads((ROOT/'data/i18n_ur.json').read_text(encoding='utf-8-sig'))
    for row in csv.DictReader(open(ROOT/'docs/VOICE_LINES_FINAL.csv',encoding='utf-8-sig')):
        rows[row['stem']]=dict(stem=row['stem'],speaker=row['speaker'],en=row['english'],ur=row['urdu'],sources=[row['first_script']],direction='')
    for row in csv.DictReader(open(ROOT/'docs/DIALOGUE_REWRITE.csv',encoding='utf-8-sig')):
        stem=row['stem'];prior=rows.get(stem,{})
        rows[stem]=dict(stem=stem,speaker=row['speaker'],en=row['new_english'],ur=translations['dialogue'].get(stem,prior.get('ur','')),sources=prior.get('sources',[]),direction=row['delivery_direction'])
    for stem,row in json.loads((ROOT/'data/chacha_barks.json').read_text(encoding='utf-8-sig')).items():
        if not isinstance(row,dict):continue
        rows[stem]=dict(stem=stem,speaker='Chachu Nadeem',en=row['en'],ur=row['ur'],sources=['data/chacha_barks.json'],direction=row.get('mood',''),voice_pending=row.get('voice_pending',False))
    for row in json.loads((ROOT/'data/legacy_voice_lines.json').read_text(encoding='utf-8-sig')):
        stem=row['stem']
        if stem not in rows:rows[stem]=dict(row,sources=['data/legacy_voice_lines.json'],direction=row.get('delivery_direction',''))
    sites=[];missing=[]
    known={row['en']:stem for stem,row in rows.items()}
    for path in sorted((ROOT/'scripts').rglob('*.gd')):
        source=path.read_text(encoding='utf-8-sig')
        for found in re.finditer(r'\b(show_subtitle|_show_subtitle_raw|_set_subtitle|_say|_play_voice_line)\s*\(',source):
            line=source.count('\n',0,found.start())+1
            start=source.rfind('\n',0,found.start())+1
            prefix=source[start:found.start()].strip()
            if prefix == 'func' or prefix.startswith(('func ', '#')):continue
            args,end=arguments(source,found.end())
            spoken=None;speaker=None;path_arg=None
            if found[1] in {'show_subtitle','_show_subtitle_raw'} and len(args)>=2:
                speaker=literal(args[0]);spoken=literal(args[1])
            elif found[1] in {'_say', '_play_voice_line'}:
                if len(args)>=3:path_arg=literal(args[0]);speaker=literal(args[1]);spoken=literal(args[2])
                elif len(args)==1:spoken=literal(args[0])
            status='dynamic/UI/stage-direction site; needs contextual classification'
            stem=None
            if spoken:
                if path_arg and ('audio/voice' in path_arg or re.fullmatch('[a-z0-9_]+',path_arg)):
                    stem=Path(path_arg).stem
                    status=('authored voice row exists' if stem in rows and rows[stem]['en']==spoken else
                            'voiced call text differs from inventory; reconcile before synthesis')
                elif spoken in known:stem=known[spoken];status='authored voice row exists'
                else:status='literal without matching voice row; review before assigning stem'
            record=dict(file=path.relative_to(ROOT).as_posix(),line=line,method=found[1],arguments=args,text=spoken,speaker=speaker,stem=stem,status=status)
            sites.append(record)
            if status.startswith('literal without'):missing.append(record)
    # Explicit recent correction: never regenerate the obsolete fourteen-year line.
    if 'aarav_box_1_v3' in rows:
        rows['aarav_box_1_v3'].update(en='Shoes. A school ID. Bilal Ahmed... seventeen.',ur='جوتے۔ اسکول کا شناختی کارڈ۔ بلال احمد... سترہ سال کا۔',correction='Live story supersedes stale v1 CSV; Bilal is seventeen.')
    inventory=dict(status='Audition phase; no batch or publication authorized until quality is established',authored_rows=list(rows.values()),subtitle_sites=sites,unmatched_literals=missing,
                   current_voice_files=[dict(file=p.relative_to(ROOT).as_posix(),sha256=hashlib.sha256(p.read_bytes()).hexdigest()) for p in sorted((ROOT/'assets/audio').rglob('*')) if p.is_file() and p.suffix in {'.ogg','.wav','.mp3'} and any('voice' in part for part in p.parts)])
    (ROOT/'docs/voice_v2_inventory.json').write_text(json.dumps(inventory,ensure_ascii=False,indent=1),encoding='utf8')
    print('Authored rows',len(rows),'subtitle call sites',len(sites),'unmatched literals',len(missing),'current voice files',len(inventory['current_voice_files']))
    for item in missing:print(item['file']+':'+str(item['line']),item['text'])

if __name__=='__main__':main()
