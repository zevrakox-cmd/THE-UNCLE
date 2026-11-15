"""Horror UI sound set (Resident-Evil-like feel: low, soft, tactile, a short room tail) built from the game's own
REAL recordings (assets/audio/real, CC0 - see docs/ASSET_LICENSES.md). No synthesis.
    python tools/build/make_ui_sfx.py
Output: assets/audio/ui_horror/*.ogg (mono, 44.1 kHz, Vorbis q5).
"""
import os
import subprocess

FF = r"C:/Users/error/.gemini/antigravity/scratch/pakistan-property-documentary-render/.venv/Scripts/ffmpeg.exe"
R = r"G:/Games For Playstore/the-uncle/assets/audio/real/"
OUT = r"G:/Games For Playstore/the-uncle/assets/audio/ui_horror/"

# each layer: (file, trim_start, trim_len, pitch, delay_ms, gain_db, lowpass_hz, highpass_hz, reverse)
SOUNDS = {
    # dry and short, survival-horror menu feel (original sounds from our own real recordings - no echo, no rustle)
    "ui_cursor": [("ui/type_click", 0.0, 0.05, 0.85, 0, -6, 3500, 300, False)],
    "ui_item": [("ui/type_click", 0.0, 0.06, 0.72, 0, -5, 3000, 200, False)],
    "ui_confirm": [("foley/wood_impact", 0.0, 0.12, 0.75, 0, -2, 3200, 80, False),
                   ("ui/light_click", 0.0, 0.08, 0.9, 6, -9, 5000, 400, False)],
    "ui_back": [("ui/type_click", 0.0, 0.07, 0.62, 0, -6, 2200, 120, False)],
    "ui_menu_open": [("foley/wood_impact", 0.0, 0.16, 0.6, 0, -1, 2600, 60, False),
                     ("ui/light_click", 0.0, 0.08, 0.7, 30, -10, 3500, 200, False)],
    "ui_menu_close": [("ui/light_click", 0.0, 0.09, 0.66, 0, -6, 3000, 150, False),
                      ("foley/wood_impact", 0.0, 0.1, 0.7, 20, -10, 2400, 60, False)],
    # the phone: a firm plastic click (no whoosh)
    "ui_phone_open": [("ui/light_click", 0.0, 0.07, 1.05, 0, -4, 6000, 300, False),
                      ("ui/type_click", 0.0, 0.05, 1.2, 45, -10, 6000, 500, False)],
    "ui_phone_close": [("ui/light_click", 0.0, 0.07, 0.9, 0, -5, 5000, 300, False)],
    "ui_prompt": [("ui/type_click", 0.0, 0.035, 1.1, 0, -18, 4000, 600, False)],
    # MAIN MENU set (its own, never used in play): the old finger-tap / light-click feel the developer preferred, with
    # more weight - a fingertip on old wood to move, a click with a low knock to choose, a dull type key to go back,
    # and a heavy door shutting somewhere in the house when the game starts.
    "menu_hover": [("body/finger_tap", 0.0, 0.09, 0.92, 0, -3, 4200, 140, False)],
    "menu_select": [("ui/light_click", 0.0, 0.1, 0.84, 0, -2, 6000, 120, False),
                    ("foley/wood_impact", 0.0, 0.18, 0.55, 8, -9, 1800, 50, False)],
    "menu_back": [("ui/type_click", 0.0, 0.09, 0.7, 0, -3, 3000, 100, False),
                  ("body/finger_tap", 0.0, 0.08, 0.75, 25, -12, 2500, 100, False)],
    "menu_start": [("foley/wood_impact", 0.0, 0.3, 0.45, 0, 0, 1500, 40, False),
                   ("doors/door_slam", 0.0, 0.9, 0.72, 30, -5, 1800, 40, False)],
}

TAIL = "anull"   # dry: no room tail (it read as a wet, splashy sound)


def build(name, layers):
    cmd = [FF, "-y", "-hide_banner", "-loglevel", "error"]
    chains = []
    for i, (f, ss, ln, pitch, delay, gain, lp, hp, rev) in enumerate(layers):
        cmd += ["-i", R + f + ".ogg"]
        c = f"[{i}:a]aformat=channel_layouts=mono,atrim={ss}:{ss + ln},asetpts=PTS-STARTPTS"
        if rev:
            c += ",areverse"
        c += f",asetrate=44100*{pitch},aresample=44100,highpass=f={hp},lowpass=f={lp},volume={gain}dB"
        c += f",afade=t=out:st={max(ln / pitch - 0.04, 0.01):.3f}:d=0.04,adelay={delay}"
        c += f"[a{i}]"
        chains.append(c)
    mix = "".join(f"[a{i}]" for i in range(len(layers)))
    graph = ";".join(chains) + f";{mix}amix=inputs={len(layers)}:normalize=0,{TAIL},alimiter=limit=0.7,apad=pad_dur=0.05[o]"
    cmd += ["-filter_complex", graph, "-map", "[o]", "-ac", "1", "-ar", "44100", "-c:a", "libvorbis", "-q:a", "5",
            OUT + name + ".ogg"]
    subprocess.run(cmd, check=True)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for n, l in SOUNDS.items():
        build(n, l)
        print("built", n)
