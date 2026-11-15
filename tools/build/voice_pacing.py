"""Voice pacing pass: makes the TTS lines in assets/audio/voice_final/<lang>/ breathe like speech.

TTS rushes through punctuation. For every line this finds the silent gaps between phrases, then lengthens the longest gaps
to match the punctuation in the line's text (from docs/VOICE_LINES_FINAL.csv + data/i18n_ur.json):
  "..." / "…"         -> 0.75 s   (a trailing-off pause)
  . ? !  (mid-line)   -> 0.48 s   (sentence break)
  , ; :  —            -> 0.24 s   (breath)
Chacha (Uncle Nadeem) is also slowed slightly (older, heavier delivery); pitch is kept.
Originals are copied once to TheUncle_Assets/voice_backup_<lang>/ (outside the project) and never overwritten again;
the pass always starts from that backup, so running it twice gives the same result.

    python tools/build/voice_pacing.py            # both languages, from the original takes (revert)
    python tools/build/voice_pacing.py --gemini   # the Gemini re-voice where it exists, originals elsewhere
    python tools/build/voice_pacing.py --gemini --lang=ur   # one language only
    python tools/build/voice_pacing.py --new=station_attendant_1,aarav_station_reply   # brand-new lines only (see new_lines)
"""
import csv, json, os, pathlib, re, shutil, subprocess, sys, tempfile, wave
import numpy as np

ROOT = pathlib.Path(__file__).resolve().parents[2]
FF = r"C:/Users/error/.gemini/antigravity/scratch/pakistan-property-documentary-render/.venv/Scripts/ffmpeg.exe"
BACKUP = ROOT.parent / "TheUncle_Assets"
RATE = 48000
TEMPO = {"Uncle Nadeem": 0.93, "Sub-Inspector Farhan Ali": 0.98}


def texts():
    en, spk = {}, {}
    for r in csv.DictReader(open(ROOT / "docs/VOICE_LINES_FINAL.csv", encoding="utf-8")):
        en[r["stem"]] = r["english"]
        spk[r["stem"]] = r["speaker"]
    ur = json.load(open(ROOT / "data/i18n_ur.json", encoding="utf-8"))["dialogue"]
    return en, ur, spk


def base_stem(stem):
    return re.sub(r"_(v\d+|n\d+)$", "", stem)


def decode(path):
    with tempfile.TemporaryDirectory() as td:
        out = os.path.join(td, "a.wav")
        subprocess.run([FF, "-v", "error", "-y", "-i", str(path), "-ac", "1", "-ar", str(RATE), "-c:a", "pcm_s16le", out], check=True)
        with wave.open(out) as w:
            return np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float32)


def encode(samples, path, tempo):
    with tempfile.TemporaryDirectory() as td:
        src = os.path.join(td, "a.wav")
        with wave.open(src, "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
            w.writeframes(np.clip(samples, -32768, 32767).astype(np.int16).tobytes())
        af = ["-af", "atempo=%.3f" % tempo] if abs(tempo - 1.0) > 0.001 else []
        subprocess.run([FF, "-v", "error", "-y", "-i", src, *af, "-c:a", "libvorbis", "-q:a", "5", str(path)], check=True)


def gaps(x):
    """Internal silent gaps as (start, end) sample indices: 20 ms frames under -38 dBFS, at least 60 ms long."""
    fr = int(RATE * 0.02)
    n = len(x) // fr
    if n < 3:
        return []
    rms = np.sqrt(np.mean(x[: n * fr].reshape(n, fr) ** 2, axis=1) + 1e-9)
    quiet = 20 * np.log10(rms / 32768.0) < -38.0
    voiced = np.where(~quiet)[0]
    if len(voiced) == 0:
        return []
    first, last = voiced[0], voiced[-1]
    out, i = [], first
    while i <= last:
        if quiet[i]:
            j = i
            while j <= last and quiet[j]:
                j += 1
            if (j - i) * 0.02 >= 0.06:
                out.append((i * fr, j * fr))
            i = j
        else:
            i += 1
    return out


def targets(text):
    """Pause lengths wanted for this line, longest first."""
    t = text.replace("…", "...")
    body = t.rstrip(" .!?…\"'")   # punctuation at the very end is not a pause inside the line
    want = [0.75] * body.count("...")
    body = body.replace("...", " ")
    want += [0.48] * len(re.findall(r"[.?!۔؟]\s", body))
    want += [0.24] * len(re.findall(r"[,;:،—]", body))
    return sorted(want, reverse=True)


def pace(x, text):
    g = gaps(x)
    if not g:
        return x
    want = targets(text)
    order = sorted(range(len(g)), key=lambda k: g[k][1] - g[k][0], reverse=True)
    new_len = {}
    for rank, k in enumerate(order):
        cur = (g[k][1] - g[k][0]) / RATE
        if rank < len(want):
            new_len[k] = max(cur, want[rank])
        else:
            new_len[k] = cur
    out, pos = [], 0
    for k, (a, b) in enumerate(g):
        out.append(x[pos:a])
        n = int(new_len[k] * RATE)
        sil = x[a:b]
        if n > len(sil):   # room tone: repeat the gap's own quiet samples (no digital-silence holes)
            reps = int(np.ceil(n / max(len(sil), 1)))
            sil = np.tile(sil, reps)[:n] * 0.6
        out.append(sil[:n])
        pos = b
    out.append(x[pos:])
    return np.concatenate(out)


def missing_en(en, spk):
    """Lines the game plays from a raw take (no voice_final/en file yet, e.g. the _v3/_n2 re-records): level-match them
    to the processed lines (-19 dB mean, peaks under -1.5 dB), then pace them like the rest."""
    out_dir = ROOT / "assets/audio/voice_final/en"
    made = set()
    for stem, text in en.items():
        if (BACKUP / "voice_backup_en" / (stem + ".ogg")).exists() or stem.startswith(("radio_", "tv_")):
            continue   # has a processed original (main pass), or a broadcast that keeps its radio/TV treatment
        src = next((ROOT / d / (stem + e) for d in ("assets/audio/voice_or", "assets/audio/voice") for e in (".wav", ".ogg", ".mp3")
                    if (ROOT / d / (stem + e)).exists()), None)
        if src is None:
            print("no source for", stem)
            continue
        x = decode(src)
        rms = np.sqrt(np.mean(x ** 2) + 1e-9)
        x = x * (10 ** ((-19.0 - 20 * np.log10(rms / 32768.0)) / 20.0))
        peak = np.max(np.abs(x)) / 32768.0
        lim = 10 ** (-1.5 / 20.0)
        if peak > lim:
            x = x * (lim / peak)
        y = pace(x, text)
        encode(y, out_dir / (stem + ".ogg"), TEMPO.get(spk.get(stem, ""), 1.0))
        print("new en", stem, "%.2fs" % (len(y) / RATE))
        made.add(stem)
    return made


USE_GEMINI = "--gemini" in sys.argv   # take the Gemini re-voice (TheUncle_Assets/voice_gemini_<lang>/<stem>.wav) where it exists


ONLY = [a.split("=", 1)[1] for a in sys.argv if a.startswith("--lang=")]   # e.g. --lang=ur: leave the other language alone


def main():
    en, ur, spk = texts()
    made = missing_en(en, spk) if (not ONLY or "en" in ONLY) else set()
    for lang in ("en", "ur"):
        if ONLY and lang not in ONLY:
            continue
        src_dir = ROOT / "assets/audio/voice_final" / lang
        bak = BACKUP / ("voice_backup_" + lang)
        bak.mkdir(parents=True, exist_ok=True)
        done = 0
        for f in sorted(src_dir.glob("*.ogg")):
            if lang == "en" and f.stem in made:
                continue   # built from its raw take above, already paced
            b = bak / f.name
            if not b.exists():
                shutil.copy2(f, b)
            stem = f.stem
            text = (en if lang == "en" else ur).get(stem) or (en if lang == "en" else ur).get(base_stem(stem)) or ""
            if not text:
                for k, v in (en if lang == "en" else ur).items():
                    if base_stem(k) == base_stem(stem):
                        text = v
                        break
            speaker = spk.get(stem) or next((v for k, v in spk.items() if base_stem(k) == base_stem(stem)), "")
            g = BACKUP / ("voice_gemini_" + lang) / (stem + ".wav")
            from_g = USE_GEMINI and g.exists()
            x = decode(g if from_g else b)
            y = pace(x, text) if text else x
            tempo = TEMPO.get(speaker, 1.0)
            if from_g:
                tempo = max(tempo, 0.97)   # the Gemini takes are already directed slow: only a touch
            encode(y, f, tempo)
            done += 1
            print("%s %-28s %5.2fs -> %5.2fs %s" % (lang, stem, len(x) / RATE, len(y) / RATE / TEMPO.get(speaker, 1.0), "" if text else "(no text: tempo only)"))
        print(lang, "lines:", done)


def deepgram_set():
    """English Deepgram takes -> assets/audio/voice_final/en_dg/ (the game's "English voices: Deepgram" option)."""
    en, ur, spk = texts()
    src = BACKUP / "voice_deepgram_en"
    out_dir = ROOT / "assets/audio/voice_final/en_dg"
    out_dir.mkdir(parents=True, exist_ok=True)
    n = 0
    for f in sorted((ROOT / "assets/audio/voice_final/en").glob("*.ogg")):
        stem = f.stem
        w = src / (stem + ".wav")
        if not w.exists():
            continue
        text = en.get(stem) or next((v for k, v in en.items() if base_stem(k) == base_stem(stem)), "")
        speaker = spk.get(stem) or next((v for k, v in spk.items() if base_stem(k) == base_stem(stem)), "")
        x = decode(w)
        y = pace(x, text) if text else x
        encode(y, out_dir / (stem + ".ogg"), max(TEMPO.get(speaker, 1.0), 0.97))
        n += 1
    print("en_dg lines:", n)


def loudness_match(path, target=-18.0, ceiling=-1.5):
    """Gain an encoded line to `target` LUFS (the processed dialogue sits at ~-18), peaks held under `ceiling` dBFS."""
    r = subprocess.run([FF, "-hide_banner", "-nostats", "-i", str(path), "-af", "ebur128=peak=sample", "-f", "null", "-"],
                       capture_output=True, text=True, errors="replace").stderr
    lufs = float(re.findall(r"I:\s+(-?[\d.]+) LUFS", r)[-1])
    peak = float(re.findall(r"Peak:\s+(-?[\d.inf]+) dBFS", r)[-1])
    gain = target - lufs
    af = "volume=%.2fdB" % gain
    if peak + gain > ceiling:
        af += ",alimiter=limit=%.4f:attack=2:release=60:level=disabled" % (10 ** (ceiling / 20.0))
    with tempfile.TemporaryDirectory() as td:
        tmp = os.path.join(td, "n.ogg")
        subprocess.run([FF, "-v", "error", "-y", "-i", str(path), "-af", af, "-ar", str(RATE), "-ac", "1",
                        "-c:a", "libvorbis", "-q:a", "5", tmp], check=True)
        shutil.move(tmp, path)


def new_lines(stems):
    """Lines that have no voice_final file yet (e.g. the petrol-station opening): the Deepgram take
    (TheUncle_Assets/voice_deepgram_en/) -> voice_final/en AND voice_final/en_dg, the Gemini Urdu take
    (TheUncle_Assets/voice_gemini_ur/) -> voice_final/ur. Paced like the rest, loudness-matched to -18 LUFS."""
    en, ur, spk = texts()
    explicit = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--source-dir=")), None)
    if explicit:
        # Directed sessions are staged separately from the older cloud takes.
        # An explicit source never reads those older folders or changes Urdu
        # unless --lang=ur is deliberately requested.
        language = ONLY[0] if ONLY else "en"
        if language not in ("en", "ur"):
            raise ValueError("--source-dir requires --lang=en or --lang=ur")
        barks = json.load(open(ROOT / "data/chacha_barks.json", encoding="utf8"))
        for stem in stems:
            bark = barks.get(stem, {})
            text = (en if language == "en" else ur).get(stem) or bark.get(language, "")
            if not text:
                raise ValueError("No authored text for " + stem)
            src = pathlib.Path(explicit) / (stem + ".wav")
            if not src.exists():
                raise FileNotFoundError(src)
            out = ROOT / "assets/audio/voice_final" / language
            if stem.startswith("bark_"):
                out /= "barks"
            out.mkdir(parents=True, exist_ok=True)
            target = out / (stem + ".ogg")
            samples = pace(decode(src), text)
            speaker = "Uncle Nadeem" if bark else spk.get(stem, "")
            encode(samples, target, max(TEMPO.get(speaker, 1.0), 0.97))
            loudness_match(target)
            print("directed", language, stem, flush=True)
        return
    for stem in stems:
        speaker = spk.get(stem, "")
        jobs = [(BACKUP / "voice_deepgram_en" / (stem + ".wav"), en.get(stem, ""), ("en", "en_dg")),
                (BACKUP / "voice_gemini_ur" / (stem + ".wav"), ur.get(stem, ""), ("ur",))]
        for src, text, langs in jobs:
            if not src.exists():
                print("missing take", src)
                continue
            x = decode(src)
            y = pace(x, text) if text else x
            for lang in langs:
                out = ROOT / "assets/audio/voice_final" / lang / (stem + ".ogg")
                out.parent.mkdir(parents=True, exist_ok=True)
                encode(y, out, max(TEMPO.get(speaker, 1.0), 0.97))
                loudness_match(out)
                print("%-5s %-24s %5.2fs" % (lang, stem, len(y) / RATE))


if __name__ == "__main__":
    NEW = [a.split("=", 1)[1] for a in sys.argv if a.startswith("--new=")]
    if NEW:
        new_lines(NEW[0].split(","))
    elif "--deepgram" in sys.argv:
        deepgram_set()
    else:
        main()
