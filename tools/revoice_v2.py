"""V2 audition and QA. Never publishes takes into the game.

Use the private tts_local Python. No tempo/pitch processing; no credentials
except environment variables. The listening gate intentionally precedes batch work.
"""
from __future__ import annotations
import argparse, csv, hashlib, html, io, json, os, re, shutil, subprocess
import time, unicodedata, urllib.request, urllib.error
from pathlib import Path
import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[1]
STAGE = ROOT.parent / "TheUncle_Assets/voice_v2_2026-11-15"
BACKUP = ROOT.parent / "TheUncle_Assets/voice_backup_v1_2026-11-15"
REVIEW = ROOT / "evidence/voice_v2"
import shutil as _shutil
FF = Path(
    next(
        (
            p
            for p in [
                r"C:\Users\error\.gemini\antigravity\scratch\tts_gpu_env\Scripts\ffmpeg.exe",
                r"C:\Users\error\.gemini\antigravity\scratch\pakistan-property-documentary-render\.venv\Scripts\ffmpeg.exe",
                _shutil.which("ffmpeg") or "",
            ]
            if p and Path(p).exists()
        ),
        "ffmpeg",
    )
)
CASES = [
    ("calm_noor", "aarav_door_reply", "Noor", "calm, tired, conversational"),
    ("hiding_noor", "aarav_kitchen_window", "Noor", "hiding from the hunter; close frightened whisper, trying not to be heard"),
    ("warm_chachu", "uncle_door_greeting_n2", "Uncle Nadeem", "warm, familiar welcome"),
    ("menacing_chachu", "uncle_catch_whisper", "Uncle Nadeem", "close, slow, tender whisper; deeply menacing"),
    ("farhan", "police_farhan_greet", "Sub-Inspector Farhan Ali", "tired, matter-of-fact policeman"),
    ("radio", "radio_bulletin", "Radio Announcer", "clear FM newsreader"),
]
DG = {"Noor": ["aura-2-orion-en", "aura-2-apollo-en"],
      "Uncle Nadeem": ["aura-2-draco-en", "aura-2-zeus-en"],
      "Sub-Inspector Farhan Ali": ["aura-2-neptune-en"],
      "Radio Announcer": ["aura-2-odysseus-en"]}


def write_json(path, payload):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=1), encoding="utf8")


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def cases():
    rows = {r["stem"]: r for r in csv.DictReader(open(ROOT / "docs/DIALOGUE_REWRITE.csv", encoding="utf-8-sig"))}
    urdu = json.loads((ROOT / "data/i18n_ur.json").read_text(encoding="utf-8-sig"))["dialogue"]
    result = []
    for label, stem, speaker, direction in CASES:
        row = rows[stem]
        for lang in ["en", "ur"]:
            text = row["new_english"] if lang == "en" else urdu.get(stem)
            if not text:
                base = re.sub(r"_(?:v\d+|n\d+)$", "", stem)
                text = next((v for k, v in urdu.items() if re.sub(r"_(?:v\d+|n\d+)$", "", k) == base), None)
            if not text:
                raise ValueError("Missing Urdu " + stem)
            result.append(dict(label=label, stem=stem, speaker=speaker, direction=direction, lang=lang, text=text))
    return [r for r in result if not globals().get('ONLY') or r['label'] in ONLY]


def ffmpeg(args, data=None):
    result = subprocess.run([str(FF), "-hide_banner", "-nostdin", *args], input=data, capture_output=True)
    if result.returncode:
        raise RuntimeError("Audio processing failed: " + result.stderr.decode(errors="replace")[-800:])
    return result


def loudness(path):
    result = ffmpeg(["-i", str(path), "-af", "loudnorm=I=-18:TP=-2:LRA=11:print_format=json", "-f", "null", "-"])
    text = result.stderr.decode(errors="replace")
    return json.loads(text[text.rfind("{"):text.rfind("}")+1])


def finish(source, target, whisper=False):
    """Zero-crossing trim, 80/150ms pads, DC highpass, fades, loudness match.

    No stretch or internal-silence editing. If loudness and true-peak targets
    conflict, leave headroom and report a failure instead of squashing the take.
    """
    audio, rate = sf.read(source, dtype="float32", always_2d=True)
    audio = audio.mean(axis=1)
    frame = max(1, int(rate * .01))
    levels = np.sqrt(np.mean(np.pad(audio, (0, (-len(audio)) % frame)).reshape(-1, frame)**2, axis=1))
    active = np.flatnonzero(levels > max(.001, float(np.max(levels)) * .012))
    if not len(active):
        raise ValueError("Silent take")
    start = max(0, int(active[0] * frame))
    end = min(len(audio), int((active[-1]+1) * frame))
    # Crossings nearest the VAD boundaries avoid slicing voiced waveforms.
    def crossing(index):
        left, right = max(0, index-int(rate*.005)), min(len(audio)-1, index+int(rate*.005))
        candidates = np.flatnonzero(np.signbit(audio[left:right]) != np.signbit(audio[left+1:right+1])) + left
        return int(candidates[np.argmin(np.abs(candidates-index))]) if len(candidates) else index
    start, end = crossing(start), crossing(end)
    audio = np.pad(audio[start:end], (int(rate*.08), int(rate*.15)))
    fade = int(rate*.01)
    audio[:fade] *= np.linspace(0, 1, fade)
    audio[-fade:] *= np.linspace(1, 0, fade)
    target.parent.mkdir(parents=True, exist_ok=True)
    intermediate = target.with_suffix(".trim.wav")
    sf.write(intermediate, audio, rate, subtype="PCM_24")
    stats = loudness(intermediate)
    desired = -22 if whisper else -18
    # Two-pass BS.1770 loudness normalization, including true-peak headroom.
    # This is amplitude normalization, not a change to speech timing or pitch.
    norm=(f"loudnorm=I={desired}:TP=-2.6:LRA=11:measured_I={stats['input_i']}:"
          f"measured_TP={stats['input_tp']}:measured_LRA={stats['input_lra']}:"
          f"measured_thresh={stats['input_thresh']}:offset={stats['target_offset']}:linear=true")
    ffmpeg(["-v", "error", "-y", "-i", str(intermediate), "-af", f"highpass=f=35,{norm}", "-ar", "44100", "-ac", "1", "-c:a", "libvorbis", "-q:a", "6", str(target)])
    intermediate.unlink()
    return dict(loudness(target), target_lufs=desired)


def normalize(text, lang, canonicalize=True):
    text = unicodedata.normalize("NFKC", text).casefold().replace("’", "'")
    if lang == "ur":
        text = text.translate(str.maketrans({"ي":"ی", "ى":"ی", "ك":"ک", "ۀ":"ہ", "ة":"ہ"}))
        text = "".join(c for c in text if unicodedata.category(c) != "Mn")
    tokens=re.findall(r"[^\W_]+(?:'[^\W_]+)?", text, re.UNICODE)
    if lang=='ur' and canonicalize:
        # Common spellings of the SAME spoken words, applied globally, not
        # substitutions for mispronounced or missing words. Raw WER is retained.
        spellings={'کیجئے':'کیجیے','پٹرول':'پیٹرول','لاپتہ':'لاپتا','اؤ':'آؤ'}
        tokens=[spellings.get(word,word) for word in tokens]
    return tokens


def wer(reference, hypothesis):
    prior = list(range(len(hypothesis)+1))
    for i, a in enumerate(reference, 1):
        row = [i]
        for j, b in enumerate(hypothesis, 1):
            row.append(min(row[-1]+1, prior[j]+1, prior[j-1]+(a!=b)))
        prior = row
    return prior[-1]/max(1, len(reference))


def signal_metrics(path):
    audio, rate = sf.read(path, dtype="float32")
    if audio.ndim > 1: audio = audio.mean(axis=1)
    frame = int(rate*.01)
    n = len(audio)//frame
    rms = np.sqrt(np.mean(audio[:n*frame].reshape(n, frame)**2, axis=1)+1e-15)
    threshold = max(.001, float(np.max(rms))*.012)
    active = np.flatnonzero(rms > threshold)
    gaps = []
    if len(active):
        last = active[0]
        for at in active[1:]:
            if at-last > 1:gaps.append((at-last-1)*.01)
            last = at
    # Near-identical adjacent 80-200 ms segments: require both waveform
    # correlation and a matching amplitude envelope; report suspicious spans.
    from scipy.signal import resample_poly
    reduced = resample_poly(audio, 8000, rate)
    suspicious = []
    for milliseconds in [80,100,120,150,180,200]:
        width = int(8*milliseconds)
        for start in range(0, len(reduced)-width*2+1, 80):
            a,b = reduced[start:start+width],reduced[start+width:start+2*width]
            aa,bb = float(np.dot(a,a)),float(np.dot(b,b))
            if min(aa,bb)/width < .0001:continue
            corr = float(np.dot(a,b)/(aa*bb)**.5)
            if corr > .985 and .9 < (aa/bb)**.5 < 1.1:
                suspicious.append([round(start/8000,3),milliseconds,round(corr,4)])
    return dict(seconds=len(audio)/rate, sample_rate=rate, channels=1,
                peak_dbfs=20*np.log10(max(float(np.max(np.abs(audio))),1e-9)),
                dc=float(np.mean(audio)), clipping_samples=int(np.sum(np.abs(audio)>=.999)),
                leading_silence=round(active[0]*.01,3) if len(active) else len(audio)/rate,
                trailing_silence=round((n-1-active[-1])*.01,3) if len(active) else len(audio)/rate,
                max_internal_silence=max(gaps,default=0), repeated_audio_segments=suspicious)


def asr(path, lang):
    if lang == "en":
        request = urllib.request.Request("https://api.deepgram.com/v1/listen?model=nova-3&language=en&smart_format=false&keyterm=Noor&keyterm=Chachu&keyterm=Farhan&keyterm=Gulshan", data=path.read_bytes(), headers={"Authorization":"Token "+os.environ["DEEPGRAM_API_KEY"], "Content-Type":"audio/ogg"})
        try:
            data = json.load(urllib.request.urlopen(request,timeout=90))
        except urllib.error.HTTPError as error:
            raise RuntimeError("Deepgram STT HTTP "+str(error.code)) from None
        return data["results"]["channels"][0]["alternatives"][0]["transcript"],"Deepgram nova-3; proper-noun keyterms Noor/Chachu/Farhan/Gulshan (no full script)"
    from faster_whisper import WhisperModel
    global WHISPER
    if "WHISPER" not in globals():
        WHISPER=WhisperModel("small",device="cpu",compute_type="int8",cpu_threads=4,download_root=str(ROOT.parent/"tts_local/models/whisper"),local_files_only=True)
    # Pass decoded samples: avoids an incompatible PyAV metadata_errors API
    # in the pre-existing private environment without changing that environment.
    pcm=ffmpeg(["-v","error","-i",str(path),"-ar","16000","-ac","1","-f","f32le","pipe:1"]).stdout
    segments,_=WHISPER.transcribe(np.frombuffer(pcm,dtype="<f4"),language="ur",beam_size=5,condition_on_previous_text=False,vad_filter=False)
    return " ".join(s.text for s in segments),"Whisper small multilingual CPU int8"


def urdu_asr():
    """Cross-check corrected Urdu waveforms with an Urdu-specialist recognizer.

    Preserve Whisper's result alongside Nova-3, rather than replacing an
    inconvenient transcript. No script or keyword hints are supplied.
    """
    for folder in ['matcha_istft','smol']:
        for meta in (STAGE/'auditions'/folder).glob('*.json'):
            row=json.loads(meta.read_text(encoding='utf8'))
            if row['qa']['asr_engine']=='Deepgram nova-3 Urdu; no hints':continue
            request=urllib.request.Request('https://api.deepgram.com/v1/listen?model=nova-3&language=ur&smart_format=false',data=(ROOT/row['file']).read_bytes(),headers={'Authorization':'Token '+os.environ['DEEPGRAM_API_KEY'],'Content-Type':'audio/ogg'})
            try:data=json.load(urllib.request.urlopen(request,timeout=90))
            except urllib.error.HTTPError as error:
                print('Urdu STT HTTP',error.code,flush=True);continue
            transcript=data['results']['channels'][0]['alternatives'][0]['transcript']
            old=row['qa'];stats=dict(input_i=old['lufs'],input_tp=old['true_peak_dbtp'],target_lufs=-22 if 'whisper' in row['direction'] else -18)
            row['secondary_asr']=old
            row['qa']=assess(row,ROOT/row['file'],stats,(transcript,'Deepgram nova-3 Urdu; no hints'))
            write_json(meta,row)
            print('URDU CROSS-CHECK',row['label'],row['engine'],'WER',round(row['qa']['wer'],3),'failures',row['qa']['failures'],flush=True)


def assess(row, path, stats, transcription=None):
    transcript, engine = transcription if transcription else asr(path,row["lang"])
    ref,hyp=normalize(row["text"],row["lang"]),normalize(transcript,row["lang"])
    value=wer(ref,hyp)
    raw_value=wer(normalize(row['text'],row['lang'],False),normalize(transcript,row['lang'],False))
    duplicate=[]
    for width in [1,2,3]:
        for at in range(len(hyp)-2*width+1):
            phrase=hyp[at:at+width]
            if phrase==hyp[at+width:at+2*width] and not any(ref[i:i+2*width]==phrase*2 for i in range(len(ref)-2*width+1)):
                duplicate.append(" ".join(phrase))
    metrics=signal_metrics(path)
    active_seconds=max(.1,metrics["seconds"]-metrics["leading_silence"]-metrics["trailing_silence"])
    rate=len(ref)/active_seconds
    whisper="whisper" in row["direction"]
    lower,upper=(1.8,3.0) if whisper else (2.0,3.6)
    failures=[]
    if value>.05:failures.append("WER > 5%")
    if duplicate or metrics["repeated_audio_segments"]:failures.append("possible repetition")
    if not lower<=rate<=upper:failures.append("speaking rate")
    if metrics["max_internal_silence"]>.9 and "..." not in row["text"] and "…" not in row["text"]:failures.append("internal silence > 900ms")
    if abs(float(stats["input_i"])-stats["target_lufs"])>1.0:failures.append("loudness")
    if float(stats["input_tp"])>-2:failures.append("true peak")
    if metrics["clipping_samples"] or abs(metrics["dc"])>.001:failures.append("clipping/DC")
    return dict(transcript=transcript,asr_engine=engine,wer=value,raw_wer=raw_value,repeated_transcript_ngrams=duplicate,normalization='Unicode/case/punctuation; Urdu common spelling variants کیجئے/کیجیے, پٹرول/پیٹرول, لاپتہ/لاپتا, اؤ/آؤ; no word deletion',words_per_second=rate,lufs=float(stats["input_i"]),true_peak_dbtp=float(stats["input_tp"]),metrics=metrics,failures=failures,technical_pass=not failures,
                listening_status="Pending native-language listening; ASR is not an acting score",speaker_similarity="Not measured; fixed speaker id only")


def deepgram():
    output=STAGE/"auditions/deepgram";output.mkdir(parents=True,exist_ok=True)
    for row in [r for r in cases() if r["lang"]=="en"]:
        for voice in DG[row["speaker"]]:
            # Native synthesis speed, never post-processing. Compare default
            # with a restrained delivery; same actor for both character moods.
            speed=.9 if row["label"] in {"warm_chachu","menacing_chachu","hiding_noor"} else 1.0
            stem=row["label"]+"__"+voice+"__"+str(speed)
            source=output/(stem+".wav");dest=REVIEW/"samples/en"/(stem+".ogg");meta=output/(stem+".json")
            if meta.exists():
                record=json.loads(meta.read_text(encoding="utf8"))
                if record.get("qa_version")==2:continue
            t0=time.monotonic()
            if not source.exists():
                url=f"https://api.deepgram.com/v1/speak?model={voice}&encoding=linear16&sample_rate=48000&container=wav&speed={speed}"
                request=urllib.request.Request(url,data=json.dumps({"text":row["text"]}).encode(),headers={"Authorization":"Token "+os.environ["DEEPGRAM_API_KEY"],"Content-Type":"application/json"})
                try:source.write_bytes(urllib.request.urlopen(request,timeout=120).read())
                except urllib.error.HTTPError as error:
                    print("Deepgram generation HTTP",error.code,flush=True);continue
            stats=finish(source,dest,"whisper" in row["direction"])
            qa=assess(row,dest,stats)
            record=dict(row,engine="Deepgram Aura-2",voice=voice,native_speed=speed,seed=None,takes_tried=1,file=str(dest.relative_to(ROOT).as_posix()),raw=str(source),sha256=digest(dest),qa=qa,qa_version=2,elapsed_seconds=time.monotonic()-t0)
            write_json(meta,record);print("AUDITION",row["label"],voice,"WER",round(qa["wer"],3),"rate",round(qa["words_per_second"],2),"failures",qa["failures"],flush=True)


def repair_deepgram():
    output=STAGE/"auditions/deepgram"
    originals=[p for p in output.glob("*.json") if json.loads(p.read_text())["takes_tried"]==1]
    for meta in originals:
        row=json.loads(meta.read_text(encoding="utf8"))
        if globals().get('ONLY') and row['label'] not in ONLY:continue
        if row["qa"]["technical_pass"]:continue
        for take in range(2,5):
            stem=meta.stem+f"__take{take}"
            current=output/(stem+".json")
            if current.exists():
                candidate=json.loads(current.read_text(encoding="utf8"))
                if candidate["qa"]["technical_pass"]:break
                row=candidate;continue
            # Change the synthesis speed, never the recorded waveform.
            target_rate=2.4 if "whisper" in row["direction"] else 2.7
            speed=max(.7,min(1.5,round(row["native_speed"]*target_rate/max(.2,row["qa"]["words_per_second"])*20)/20))
            source=output/(stem+".wav");dest=REVIEW/"samples/en"/(stem+".ogg")
            text=row["text"]
            for word,ipa in [("Noor","nˈuːɹ"),("Chachu","tʃɑːtʃˈuː")]:
                text=re.sub(r"\b"+word+r"\b",lambda m:'\\{'+json.dumps({'word':word,'pronounce':ipa},ensure_ascii=False)[1:-1]+'\\}',text)
            if not source.exists():
                url=f"https://api.deepgram.com/v1/speak?model={row['voice']}&encoding=linear16&sample_rate=48000&container=wav&speed={speed}"
                request=urllib.request.Request(url,data=json.dumps({"text":text}).encode(),headers={"Authorization":"Token "+os.environ["DEEPGRAM_API_KEY"],"Content-Type":"application/json"})
                try:source.write_bytes(urllib.request.urlopen(request,timeout=120).read())
                except urllib.error.HTTPError as error:
                    print("Deepgram retake HTTP",error.code,flush=True);break
            stats=finish(source,dest,"whisper" in row["direction"])
            qa=assess(row,dest,stats)
            row=dict(row,native_speed=speed,takes_tried=take,file=dest.relative_to(ROOT).as_posix(),raw=str(source),sha256=digest(dest),qa=qa,pronunciation_input=text)
            write_json(current,row);print("RETAKE",row["label"],row["voice"],take,"WER",round(qa["wer"],3),"rate",round(qa["words_per_second"],2),"failures",qa["failures"],flush=True)
            if qa["technical_pass"]:break


def flux():
    """Compare Deepgram's newer engine, including its native expressivity.

    Audition-only beta settings are identified explicitly. Expressivity is
    not a guarantee of whisper acting and is never described as such.
    """
    cast={'Noor':'flux-kit-en','Uncle Nadeem':'flux-colin-en','Sub-Inspector Farhan Ali':'flux-cliff-en','Radio Announcer':'flux-miles-en'}
    output=STAGE/'auditions/flux';output.mkdir(parents=True,exist_ok=True)
    for row in [r for r in cases() if r['lang']=='en']:
        voice=cast[row['speaker']];speed=1.0
        expressivity=-1 if 'whisper' in row['direction'] else 0
        for take in range(1,5):
            stem=f"{row['label']}__{voice}__take{take}";meta=output/(stem+'.json')
            if meta.exists():
                prior=json.loads(meta.read_text(encoding='utf8'))
                if prior['qa']['technical_pass'] and prior['qa']['words_per_second']<=2.6:break
                speed=prior['next_native_speed'];continue
            source=output/(stem+'.wav');dest=REVIEW/'samples/en'/(stem+'.ogg')
            if not source.exists():
                url=f'https://api.deepgram.com/v2/speak?model={voice}&encoding=linear16&sample_rate=48000&container=wav&speed={speed}&expressivity={expressivity}'
                request=urllib.request.Request(url,data=json.dumps({'text':row['text']}).encode(),headers={'Authorization':'Token '+os.environ['DEEPGRAM_API_KEY'],'Content-Type':'application/json'})
                try:source.write_bytes(urllib.request.urlopen(request,timeout=90).read())
                except urllib.error.HTTPError as error:
                    write_json(STAGE/'provider_flux_status.json',dict(status='Unavailable',http=error.code,voice=voice,endpoint='/v2/speak'))
                    print('Flux audition unavailable HTTP',error.code,flush=True);return
            stats=finish(source,dest,'whisper' in row['direction']);qa=assess(row,dest,stats)
            next_speed=max(.5,min(1.5,round(speed*2.4/max(.2,qa['words_per_second'])*20)/20))
            record=dict(row,engine='Deepgram Flux TTS',voice=voice,native_speed=speed,next_native_speed=next_speed,expressivity=expressivity,expressivity_note='Nonzero expressivity is beta; listening gate required',seed=None,takes_tried=take,file=dest.relative_to(ROOT).as_posix(),raw=str(source),sha256=digest(dest),qa=qa)
            write_json(meta,record);print('FLUX',row['label'],take,'WER',round(qa['wer'],3),'rate',round(qa['words_per_second'],2),'failures',qa['failures'],flush=True)
            if qa['technical_pass'] and qa['words_per_second']<=2.6:break
            speed=next_speed


def refresh():
    """Correct menacing-whisper category from the authored direction, not rate.

    The source CSV explicitly calls uncle_catch_whisper a tender menacing
    whisper. Keep the raw takes and transcript measurements; normalize that
    category to -22 LUFS and assess its authored 1.8-3.0 words/s gate.
    """
    authored={(r['lang'],r['label']):r for r in cases()}
    for meta in (STAGE/'auditions').rglob('*.json'):
        row=json.loads(meta.read_text(encoding='utf8'))
        if 'qa' not in row or row.get('qa_version')==3:continue
        current=authored.get((row['lang'],row['label']))
        if current is None:continue
        if row['label']!='menacing_chachu':continue
        row['direction']=current['direction']
        stats=finish(Path(row['raw']),ROOT/row['file'],True)
        row['qa']=assess(row,ROOT/row['file'],stats,(row['qa']['transcript'],row['qa']['asr_engine']))
        row['sha256']=digest(ROOT/row['file']);row['qa_version']=3
        write_json(meta,row)
        print('WHISPER CATEGORY',row['engine'],row['voice'],row['takes_tried'],row['qa']['failures'],flush=True)


def rescore():
    for meta in (STAGE/'auditions').rglob('*.json'):
        row=json.loads(meta.read_text(encoding='utf8'))
        if 'qa' not in row:continue
        old=row['qa'];stats=dict(input_i=old['lufs'],input_tp=old['true_peak_dbtp'],target_lufs=-22 if 'whisper' in row['direction'] else -18)
        row['qa']=assess(row,ROOT/row['file'],stats,(old['transcript'],old['asr_engine']))
        write_json(meta,row)
    print('QA rescored with raw and spelling-normalized WER retained',flush=True)


def matcha():
    from local_tts import Runtime,CAST
    model=Runtime("matcha","cpu",4)
    output=STAGE/"auditions/matcha_istft";output.mkdir(parents=True,exist_ok=True)
    for row in [r for r in cases() if r["lang"]=="ur"]:
        stem=row["label"]+"__matcha_istft";meta=output/(stem+".json")
        if meta.exists():continue
        source=output/(stem+".wav");dest=REVIEW/"samples/ur"/(stem+".ogg")
        t0=time.monotonic()
        # A single native speaker, unaltered. Do not disguise it as a cast.
        np.random.seed(1729)
        native_speed=.85 if 'whisper' in row['direction'] else 1.0
        samples,rate=model.generate(row["text"],dict(CAST["Noor"],ur_speed=native_speed,ur_pitch=0),"ur")
        sf.write(source,samples,rate,subtype="PCM_24")
        stats=finish(source,dest,"whisper" in row["direction"])
        qa=assess(row,dest,stats)
        record=dict(row,engine="Urdu Matcha + Vocos (correct inverse STFT)",voice="single native speaker",native_speed=native_speed,seed=None,takes_tried=1,file=dest.relative_to(ROOT).as_posix(),raw=str(source),sha256=digest(dest),qa=qa,elapsed_seconds=time.monotonic()-t0,
                    seed_note="NumPy seed does not control ONNX RandomNormalLike; single fixed trained speaker, no multi-actor claim")
        write_json(meta,record);print("AUDITION",row["label"],"Matcha WER",round(qa["wer"],3),"failures",qa["failures"],flush=True)


def review():
    REVIEW.mkdir(parents=True,exist_ok=True)
    (REVIEW/".gdignore").write_text("",encoding="utf8")
    records=[json.loads(p.read_text(encoding="utf8")) for p in (STAGE/"auditions").rglob("*.json") if not p.name.startswith("_")]
    records=[r for r in records if 'qa' in r and 'engine' in r]
    invalid=[r for r in records if r['engine']=='Urdu Matcha + Vocos']
    write_json(REVIEW/'invalid_pre_fix_diagnostics.json',invalid)
    records=[r for r in records if r not in invalid]
    write_json(REVIEW/"audition_qa.json",records)
    criticisms={r['file']:r for p in (STAGE/'listening').glob('*.json') for r in [json.loads(p.read_text(encoding='utf8'))]}
    esc=html.escape
    sections=[]
    for case in cases():
        takes=[r for r in records if r["label"]==case["label"] and r["lang"]==case["lang"]]
        takes.sort(key=lambda r:(not r['qa']['technical_pass'],r['engine'],r['qa']['wer'],len(r['qa']['failures']),abs(r['qa']['words_per_second']-2.5)))
        clips=[]
        old=BACKUP/"assets/audio/voice_final"/case["lang"]/(case["stem"]+".ogg")
        if old.exists():
            dest=REVIEW/"old"/case["lang"]/old.name;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(old,dest)
            clips.append('<p>V1 reference</p><audio controls preload="none" src="'+dest.relative_to(REVIEW).as_posix()+'"></audio>')
        for take in takes:
            q=take["qa"]
            critic=criticisms.get(take['file'],{}).get('review')
            critic_html=''
            if critic:
                critic_html='<details open><summary>Automated audio critique — not human sign-off</summary><p>'+esc(str(critic.get('naturalness_1_to_5'))+'/5 naturalness; '+str(critic.get('actor_fit_1_to_5'))+'/5 actor fit. '+str(critic.get('recommendation')))+ '</p><p>'+esc(str(critic.get('actual_delivery')))+' '+esc(str(critic.get('reason')))+'</p></details>'
            raw=q.get('raw_wer',q['wer'])
            clips.append('<article><h3>'+esc(take["engine"]+" / "+take["voice"])+ '</h3><audio controls preload="none" src="'+esc(os.path.relpath(ROOT/take["file"],REVIEW).replace('\\','/'))+'"></audio><p>WER '+f'{q["wer"]:.1%} (raw {raw:.1%}) · {q["words_per_second"]:.2f} words/s · {q["lufs"]:.1f} LUFS · {q["true_peak_dbtp"]:.1f} dBTP · take {take["takes_tried"]}'+'</p><p class="'+('pass' if q["technical_pass"] else 'fail')+'">'+esc('Technical PASS; performance review remains required' if q["technical_pass"] else 'REJECT: '+', '.join(q["failures"]))+'</p>'+critic_html+'<details><summary>ASR transcript and limitations</summary><p dir="auto">'+esc(q["transcript"])+'</p><p>'+esc(q["listening_status"])+'. '+esc(q["speaker_similarity"])+'</p><p>'+esc(q.get('normalization',''))+'</p></details></article>')
        sections.append('<section><h2>'+esc(case["label"]+' · '+case["lang"])+'</h2><p>'+esc(case["speaker"]+' — '+case["direction"])+'</p><blockquote dir="auto">'+esc(case["text"])+'</blockquote>'+''.join(clips)+'</section>')
    page='''<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>THE UNCLE — voice v2 auditions</title><style>body{font:17px/1.6 system-ui;max-width:1080px;margin:36px auto;padding:0 24px;background:#191715;color:#eee4dc}section{border-top:1px solid #736353;padding:20px 0}article{padding:16px;background:#29231e;margin:12px 0}h2{font-size:23px}h3{font-size:18px}blockquote{margin:14px 0;font-size:20px}audio{width:100%;max-width:600px}.fail{color:#ffb1a5}.pass{color:#bde0b5}a{color:#edc49c}</style><h1>Voice v2 — audition gate</h1><p>Examples first, following the developer's direction. English: Deepgram Aura-2. Urdu: local engines. No production voice replaced. No pitch-shift, time-stretch, atempo, or internal silence manipulation. All quality failures remain visible. Technical metrics cannot certify natural acting or native pronunciation.</p><p>Listen especially for: Noor's age and fear; the same Chachu actor in both moods; an actual whisper rather than lowered volume; natural Pakistani Urdu; no added words, repeated syllables, robotic vowels, or clipped endings. Matcha is a single-speaker baseline, not a seven-character cast.</p>'''
    (REVIEW/"index.html").write_text(page+''.join(sections)+'''<script>document.querySelectorAll('audio').forEach(a=>a.addEventListener('play',()=>document.querySelectorAll('audio').forEach(b=>{if(a!==b)b.pause()})))</script></html>''',encoding="utf8")
    print("REVIEW",len(records),"takes",sum(r["qa"]["technical_pass"] for r in records),"technical passes",flush=True)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action",choices=["deepgram","repair_deepgram","flux","matcha","refresh","urdu_asr","rescore","review"])
    parser.add_argument('--only',help='Comma-separated audition labels; never changes production files')
    args=parser.parse_args()
    globals()['ONLY']=set(args.only.split(',')) if args.only else set()
    if not (BACKUP/"manifest.json").exists():raise RuntimeError("Verified v1 backup is required first")
    globals()[args.action]()

if __name__=="__main__":main()
