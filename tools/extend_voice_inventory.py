"""Author the overlooked ambient whispered dialogue; preserve runtime cue IDs."""
import csv,json
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
STAGE=ROOT.parent/'TheUncle_Assets/voice_rewrite_20261115'
lines=[
 ('whisper_sorry',"I'm sorry. I didn't mean to scare you.",'معاف کرنا۔ میرا تمہیں ڈرانے کا ارادہ نہیں تھا۔','apologetic close whisper, hesitant, quiet breath'),
 ('whisper_miss','I miss you. Where are you?','تمہاری یاد آتی ہے۔ کہاں ہو؟','longing whisper, searching, softly wrong'),
 ('whisper_angry','Why did you leave me alone?','مجھے اکیلا چھوڑ کر کیوں گئے؟','restrained angry whisper, never a shout'),
 ('whisper_fear','I heard something. Did you?','کوئی آواز آئی ہے۔ تم نے سنی؟','frightened conspiratorial whisper'),
 ('whisper_joy','You came back. You came back.','تم واپس آ گئے۔ تم واپس آ گئے۔','relieved whisper, a small unsteady smile'),
 ('hello_repeat','Hello? Hello?','ہیلو؟ ہیلو؟','two soft questioning whispers, patient pause'),
 ('counting','One. Two. Three.','ایک۔ دو۔ تین۔','quiet slow counting under the breath'),
]
def load(p):return json.loads(p.read_text(encoding='utf8'))
def save(p,data):p.write_text(json.dumps(data,ensure_ascii=False,indent=1)+'\n',encoding='utf8')
bank=load(ROOT/'data/legacy_voice_lines.json');existing={r['stem'] for r in bank}
added=[dict(stem='vocal_'+cue,speaker='Uncle Nadeem',en=en,ur=ur,delivery_direction=direction,device='direct',legacy_path='res://assets/audio/vocal/'+cue+'.tres') for cue,en,ur,direction in lines if 'vocal_'+cue not in existing]
bank+=added;save(ROOT/'data/legacy_voice_lines.json',bank)
for path,kind in [(ROOT/'docs/DIALOGUE_REWRITE.csv','rewrite'),(ROOT/'docs/VOICE_LINES_FINAL.csv','final')]:
 with path.open(encoding='utf8',newline='') as f:reader=csv.DictReader(f);fields=reader.fieldnames;rows=list(reader)
 for r in added:
  row={key:'' for key in fields};row.update(stem=r['stem'],speaker=r['speaker'])
  if kind=='rewrite':row.update(old_english=r['en'],new_english=r['en'],delivery_direction=r['delivery_direction'])
  else:row.update(english=r['en'],has_final_en='no')
  rows.append(row)
 with path.open('w',encoding='utf8',newline='') as f:w=csv.DictWriter(f,fieldnames=fields);w.writeheader();w.writerows(rows)
i18n=load(ROOT/'data/i18n_ur.json');jobs=load(STAGE/'urdu_identity_jobs.json')
for r in added:
 i18n['strings'][r['en']]=r['ur'];i18n['dialogue'][r['stem']]=r['ur']
 jobs.append(dict(stem=r['stem'],speaker=r['speaker'],text=r['ur'],delivery_direction=r['delivery_direction'],lang='ur',legacy_bank=True))
save(ROOT/'data/i18n_ur.json',i18n);save(STAGE/'urdu_identity_jobs.json',jobs)
p=ROOT/'scripts/audio/packaged_dialogue.gd';text=p.read_text(encoding='utf8')
for r in added:text=text.replace('}\nstatic var language:', '\t"'+r['legacy_path']+'": "'+r['stem']+'",\n}\nstatic var language:',1)
p.write_text(text,encoding='utf8');print('Added',len(added),'ambient spoken cues')
