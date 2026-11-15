"""Build the licensed recording library; credentials are read only from .freesound_key.

Sources/cache stay outside the export tree. Old resources and protected files are never written.
Uses the public HQ Vorbis previews with the source author's CC0 grant, as the existing project does.
"""
from __future__ import annotations

import argparse
import concurrent.futures
import hashlib
import json
import math
import subprocess
import threading
import urllib.request
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT.parent / "_task_backups/real_sfx_20261114"
FFMPEG = Path(r"C:\Users\error\.gemini\antigravity\scratch\pakistan-property-documentary-render\.venv\Scripts\ffmpeg.exe")
RATE = 44100
CC0 = "https://creativecommons.org/publicdomain/zero/1.0/"
PLAN: list[dict] = []


def clip(key, source, aliases=(), category="foley", seconds=3.0, start=0.0, loop=False, strongest=False, filters="", foot_index=None, native_loop=False):
    paths = [a if a.startswith("res://") else "res://assets/audio/" + a + ".tres" for a in aliases]
    PLAN.append(dict(key=key, source=source, aliases=paths, category=category, seconds=seconds, start=start,
                     loop=loop, strongest=strongest, filters=filters, foot_index=foot_index, native_loop=native_loop,
                     path=f"assets/audio/real/{category}/{key}.ogg"))


def make_plan():
    for surface in ("wood", "carpet", "concrete", "grass"):
        for take in range(5):
            aliases = [f"res://assets/audio/sfx/footsteps/footstep_{surface}_{take:03d}.ogg"]
            if take == 0:
                aliases += {"wood": ["footstep", "footstep_wood", "amb_footstep_own", "footstep_thud"],
                            "carpet": ["footstep_carpet"], "concrete": ["footstep_tile"], "grass": []}[surface]
            if surface == "wood" and take == 1:
                aliases += ["footstep_b", "guest_thump"]
            source_id = {"wood": 148792, "carpet": 138065, "concrete": 272248, "grass": 556042}[surface]
            clip(f"step_{surface}_{take}", source_id, aliases, category="footsteps", seconds=0.55, foot_index=take)
    clip("wood_impact", "assets/audio/sfx/impacts/impactWood_heavy_001.ogg", ["frame_fall", "book_fall"], seconds=2)
    clip("chair_scrape", 485141, ["sfx/wood_furniture"], seconds=2.2)
    clip("plate_clink", 799630, seconds=0.6, strongest=True)
    clip("body_impact", "assets/audio/foley/fs_body_hit.ogg", ["bird_thud"], seconds=1.4)
    clip("metal_impact", "assets/audio/sfx/impacts/impactMetal_heavy_000.ogg", ["sfx/metal_clank", "stinger_b", "stinger"], category="impacts", seconds=3)
    clip("metal_ring", "assets/audio/foley/fs_padlock_drop.ogg", ["sfx/metal_ring", "chandelier_ring"], category="impacts", seconds=2)
    clip("glass_clink", 868467, ["sfx/glass_clink"], category="impacts", seconds=1)
    clip("glass_ring", 763639, ["sfx/glass_ring"], category="impacts", seconds=3, strongest=True)
    clip("glass_break", 848285, ["sfx/glass_break", "stinger_c", "stinger_glass_shatter"], category="impacts", seconds=2)
    clip("bone_crack", 145363, ["stinger_bone_crack"], category="impacts", seconds=1)
    clip("metal_scrape", 534850, ["sfx/metal_scrape", "stinger_metal_scrape", "stinger_a"], category="impacts", seconds=3.0, strongest=True)
    clip("wood_creak_a", "assets/audio/foley/fs_alt_wood_creak_single.ogg", ["creak", "sfx/wood_floor", "amb_wood_creak", "house_settle"], category="doors", seconds=3)
    for take, sound_id in enumerate((455320, 455321, 455319)):
        aliases = ["sfx/wood_door", "door_creak_open"] if take == 0 else ["amb_furniture_settle"] if take == 1 else []
        aliases += [f"res://assets/audio/sfx/doors/door_creak_{i:02d}.ogg" for i in range(take + 1, 13, 3)]
        clip(f"door_creak_{take}", sound_id, aliases, category="doors", seconds=6)
    clip("door_slam", 637482, ["door_slam", "door_draft"], category="doors", seconds=3)
    clip("handle_rattle", 406229, ["guest_door_jiggle"], category="doors", seconds=3.0, strongest=True)
    clip("door_knock", 193863, category="doors", seconds=3)
    clip("doorbell", 640766, category="doors", seconds=5)
    clip("light_click", "assets/audio/foley/fs_light_switch.ogg", ["click"], category="ui", seconds=0.24)
    clip("type_click", 360602, ["ending/type_click", "voice/ending_c_typeclick"], category="ui", seconds=0.7)
    clip("phone_ring", 431669, ["stinger_phone_ring_loud", "ending/ring", "voice/ending_c_ring"], category="ui", seconds=3.5)
    clip("phone_vibrate", 369839, category="ui", seconds=0.7, strongest=True)
    clip("lock_turn", "assets/audio/foley/fs_padlock_unlock.ogg", category="doors", seconds=0.45, strongest=True)
    clip("oven_ping", "assets/audio/foley/fs_microwave_ping.ogg", category="appliances", seconds=0.5)
    clip("tape_rewind", 452901, ["stinger_tape_rewind"], category="ui", seconds=3, strongest=True)
    clip("cloth_move", 435293, ["sfx/fabric_cloth", "spider_web"], seconds=1.8)
    clip("blanket_move", 435289, ["sfx/fabric_blanket"], seconds=2.0)
    clip("paper_move", 426815, ["sfx/fabric_paper"], seconds=1.5)
    clip("wood_scratch", 477709, ["amb_rat_scratch"], seconds=1.6)
    clip("pipe_rattle", 369134, ["pipe_rattle", "amb_gear_turn"], seconds=2)
    clip("pipe_rattle_loop", 776188, ["amb_pipes_rattle"], seconds=18, start=10, loop=True)
    clip("radiator_hiss", 413475, ["radiator_hiss"], seconds=0.8, start=4)
    clip("drip", 609772, ["drip", "sfx/water_drip", "stinger_drip_2", "amb_pipes_drip"], category="water", seconds=1.0, strongest=True)
    clip("water_splash", 867460, ["sfx/water_splash"], category="water", seconds=1.5)
    clip("water_run", 212177, ["sfx/water_pour"], category="water", seconds=4.9)
    clip("water_loop", 212177, category="water", seconds=9, start=1, loop=True)
    clip("stream_loop", 454333, ["amb_water_stream"], category="water", seconds=18, start=3, loop=True)
    clip("flush", 437346, category="water", seconds=7, strongest=True)
    clip("gas_burner_loop", 411532, category="appliances", seconds=12, start=3, loop=True)
    clip("ignition", 234882, ["tv_flicker", "stinger_static_burst"], category="appliances", seconds=0.65, strongest=True)
    clip("fridge_loop", "assets/audio/ambience/fs_fridge_hum.ogg", ["amb_fridge_drone", "amb_electric_hum"], category="appliances", seconds=14, start=1, loop=True)
    clip("fridge_hum", "assets/audio/ambience/fs_fridge_hum.ogg", ["fridge_hum"], category="appliances", seconds=0.9, start=3)
    clip("fan_loop", 630553, ["amb_fan_hum"], category="appliances", seconds=18, start=4, loop=True)
    clip("tv_static_loop", "assets/audio/ambience/fs_tv_static.ogg", ["tv_static"], category="appliances", seconds=8, loop=True)
    clip("tv_static_burst", "assets/audio/ambience/fs_tv_static.ogg", ["radio_static"], category="appliances", seconds=0.4)
    clip("clock_loop", "assets/audio/ambience/fs_clock_tick_loop.ogg", ["amb_clock_parlor", "amb_clock_hall", "amb_clock_kitchen", "amb_clock_grandma"], category="appliances", seconds=10, loop=True, native_loop=True)
    clip("clock_tick", "assets/audio/ambience/fs_clock_tick_loop.ogg", ["clock_tick_louder"], category="appliances", seconds=0.14)
    clip("clock_chime", 73351, ["clock_chime", "stinger_clock_chime"], category="appliances", seconds=4, strongest=True)
    clip("rain_outside_loop", 789161, ["amb_rain_roof", "weather_rain_heavy", "res://assets/audio/ambience/rain_night.ogg"], category="ambience", seconds=18, loop=True)
    clip("rain_window_loop", "assets/audio/ambience/fs_rain_window_interior.ogg", ["amb_rain_window", "weather_rain_light"], category="ambience", seconds=22, start=30, loop=True)
    clip("wind_soft_loop", 376534, ["wind", "weather_snow", "weather_fog", "amb_wind_trees", "res://assets/audio/ambience/wind_outside_a.mp3"], category="ambience", seconds=18, loop=True, filters="lowpass=f=1600")
    clip("wind_gust_loop", 376534, ["amb_wind_chimney", "weather_wind_storm", "res://assets/audio/ambience/wind_outside_b.mp3"], category="ambience", seconds=18, loop=True)
    clip("wind_gust", 376534, ["stinger_wind_gust_strong", "wind_voice"], category="ambience", seconds=5, strongest=True)
    clip("room_tone_loop", 761024, ["ambient"], category="ambience", seconds=22, start=2, loop=True)
    clip("leaves_loop", 81793, ["weather_leaves"], category="ambience", seconds=16, start=8, loop=True)
    clip("leaf_move", 489932, ["leaf_tickle"], category="ambience", seconds=2.2)
    clip("wind_chimes_loop", 437336, ["amb_wind_chimes"], category="ambience", seconds=20, start=4, loop=True)
    clip("wind_chime", 398494, ["chandelier_sway"], category="ambience", seconds=5)
    clip("thunder", 505113, ["weather_thunder"], category="ambience", seconds=12)
    clip("dog_distant", "assets/audio/ambience/fs_dogs_distant.ogg", ["amb_dog_bark", "amb_dog_bark_far"], category="ambience", seconds=4, strongest=True)
    clip("car_pass", 715378, ["amb_car_street", "amb_car_pass"], category="ambience", seconds=6)
    clip("neighbours_loop", 338114, ["amb_voices_distant"], category="ambience", seconds=18, start=3, loop=True, filters="lowpass=f=1800")
    clip("cat_meow", 732520, ["cat_meow", "cat_meow_upstairs"], category="animals", seconds=2)
    clip("cat_meow_b", 110010, ["cat_meow2"], category="animals", seconds=1.3)
    clip("wolf_howl", 500646, ["stinger_wolf_howl"], category="animals", seconds=10, strongest=True)
    clip("rooster", 435507, ["stinger_rooster_crow"], category="animals", seconds=3)
    clip("breath_guest", "assets/audio/ambience/fs_old_man_breathing.ogg", ["guest_breath", "stinger_ghost_breath", "vocal/whispered_shh", "vocal/breathing"], category="body", seconds=2.6, start=3)
    clip("breath_player_loop", 512741, ["amb_breath_own"], category="body", seconds=7, start=1, loop=True)
    clip("breath_player", 512741, [], category="body", seconds=3, start=7)
    clip("heart_beat", 43621, ["heartbeat", "heart_rest", "heart_anxious", "heart_frantic", "stinger_heart_stop"], category="body", seconds=0.8, start=2, filters="lowpass=f=700")
    clip("heart_loop", 43621, ["amb_heartbeat_own"], category="body", seconds=8, start=2, loop=True, filters="lowpass=f=700")
    clip("weep", 643669, ["guest_weep", "vocal/weep"], category="body", seconds=5)
    clip("groan", 786286, ["stinger_deep_groan", "vocal/growl"], category="body", seconds=3)
    clip("gasp", 344407, ["guest_recognize", "vocal/gasp"], category="body", seconds=1)
    clip("sigh", 318081, ["vocal/sigh", "vocal/sigh_long"], category="body", seconds=3.8)
    clip("cough", 272029, ["vocal/cough"], category="body", seconds=1.2)
    clip("laugh", 166140, ["vocal/laugh"], category="body", seconds=3)
    clip("child_laugh", 439666, ["child_laugh", "stinger_doll_laugh"], category="body", seconds=2)
    clip("child_scream", 511320, ["stinger_child_scream"], category="body", seconds=2.5, strongest=True)
    clip("human_hum_loop", 368817, ["lullaby"], category="body", seconds=4.4, loop=True)
    clip("human_hum", 368817, ["vocal/long_low_hum", "vocal/stutter_hum", "vocal/hum_walk", "vocal/different_song", "vocal/hum", "vocal/sing"], category="body", seconds=3.0)
    clip("finger_tap", "assets/audio/sfx/impacts/impactWood_light_000.ogg", ["vocal/tap", "vocal/tapping"], category="body", seconds=0.8)
    clip("shotgun", 687399, category="weapons", seconds=2)
    clip("dry_fire", 725402, category="weapons", seconds=0.9)


EXISTING = {
    "fs_padlock_unlock.ogg": ("colinpoh", "https://freesound.org/people/colinpoh/sounds/146348/"),
    "fs_microwave_ping.ogg": ("LewisEmmott5", "https://freesound.org/people/LewisEmmott5/sounds/732667/"),
    "fs_body_hit.ogg": ("insanity54", "https://freesound.org/people/insanity54/sounds/276600/"),
    "fs_padlock_drop.ogg": ("waheegle", "https://freesound.org/people/waheegle/sounds/738634/"),
    "fs_alt_wood_creak_single.ogg": ("Rudmer_Rotteveel", "https://freesound.org/people/Rudmer_Rotteveel/sounds/506664/"),
    "fs_light_switch.ogg": ("Breviceps", "https://freesound.org/people/Breviceps/sounds/457037/"),
    "fs_fridge_hum.ogg": ("FOSSarts", "https://freesound.org/people/FOSSarts/sounds/740088/"),
    "fs_tv_static.ogg": ("MieckevanHoek", "https://freesound.org/people/MieckevanHoek/sounds/765159/"),
    "fs_clock_tick_loop.ogg": ("modusmogulus", "https://freesound.org/people/modusmogulus/sounds/790486/"),
    "fs_rain_window_interior.ogg": ("AderuMoro", "https://freesound.org/people/AderuMoro/sounds/845591/"),
    "fs_dogs_distant.ogg": ("IENBA", "https://freesound.org/people/IENBA/sounds/820267/"),
    "fs_old_man_breathing.ogg": ("harleto", "https://freesound.org/people/harleto/sounds/204469/"),
}


def ffmpeg(args, raw=None):
    result = subprocess.run([str(FFMPEG), "-nostdin", "-hide_banner", *args], input=raw, capture_output=True)
    if result.returncode:
        raise RuntimeError(result.stderr.decode("utf8", "replace")[-2000:])
    return result


def metadata_for(source, search):
    if isinstance(source, int):
        data = next((item for rows in search.values() for item in rows if item["id"] == source), None)
        if data is None:
            raise ValueError(f"Missing public source metadata: {source}")
        if "/publicdomain/zero/1.0" not in data["license"]:
            raise ValueError(f"Not CC0: {source}")
        return {"author": data["username"], "url": data["url"], "licence": "CC0 1.0", "licence_url": CC0,
                "title": data["name"], "description": data["description"], "preview": data["previews"]["preview-hq-ogg"], "id": source}
    if source.startswith("assets/audio/sfx/"):
        return {"author": "Kenney", "url": "https://kenney.nl/assets/impact-sounds", "licence": "CC0 1.0", "licence_url": CC0,
                "title": Path(source).name, "existing": source, "licence_evidence": "assets/audio/sfx/LICENSE_kenney_impact_sounds.txt"}
    author, url = EXISTING[Path(source).name]
    return {"author": author, "url": url, "licence": "CC0 1.0", "licence_url": CC0, "title": Path(source).name,
            "existing": source, "licence_evidence": "docs/ASSET_LICENSES.md (existing Freesound recording)"}


def source_file(meta):
    if "existing" in meta:
        return ROOT / meta["existing"]
    target = CACHE / "downloads" / f"{meta['id']}.ogg"
    target.parent.mkdir(parents=True, exist_ok=True)
    if not target.exists():
        request = urllib.request.Request(meta["preview"], headers={"User-Agent": "TheUncle-RecordedSFX/1.0"})
        temporary = target.with_suffix(f".{threading.get_ident()}.part")
        with urllib.request.urlopen(request, timeout=90) as response:
            temporary.write_bytes(response.read())
        if target.exists():
            temporary.unlink()
        else:
            temporary.replace(target)
    return target


def decode(path):
    return np.frombuffer(ffmpeg(["-v", "error", "-i", str(path), "-vn", "-ar", str(RATE), "-ac", "1", "-f", "f32le", "pipe:1"]).stdout, dtype="<f4").copy()


def trim_edges(samples):
    threshold = max(10 ** (-55 / 20), float(np.max(np.abs(samples))) * 0.008)
    active = np.flatnonzero(np.abs(samples) > threshold)
    if not active.size:
        raise ValueError("Silent source")
    margin = int(RATE * 0.015)
    return samples[max(0, active[0] - margin):min(len(samples), active[-1] + margin + 1)]


def encode(samples, dest, loop):
    raw = samples.astype("<f4").tobytes()
    common = ["-v", "error", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "pipe:0"]
    if loop:
        measure = ffmpeg(["-v", "info", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "pipe:0", "-af", "loudnorm=I=-20:TP=-3:LRA=11:print_format=json", "-f", "null", "-"], raw)
        import re
        found = re.findall(r'\{\s*"input_i".*?\}', measure.stderr.decode("utf8", "replace"), re.S)
        metrics = json.loads(found[-1])
        if not math.isfinite(float(metrics["input_i"])):
            raise ValueError("Loop cannot be loudness measured")
        filt = f"loudnorm=I=-20:TP=-3:LRA=11:measured_I={metrics['input_i']}:measured_TP={metrics['input_tp']}:measured_LRA={metrics['input_lra']}:measured_thresh={metrics['input_thresh']}:offset={metrics['target_offset']}:linear=true"
        common += ["-af", filt]
    else:
        peak = max(1e-8, float(np.max(np.abs(samples))))
        raw = (samples * (10 ** (-3.1 / 20) / peak)).astype("<f4").tobytes()
    ffmpeg([*common, "-ar", str(RATE), "-ac", "1", "-c:a", "libvorbis", "-q:a", "5", "-y", str(dest)], raw)
    # Vorbis can overshoot. Correct against decoded output, re-encoding the original PCM.
    if not loop:
        for _ in range(4):
            rendered = decode(dest)
            peak_db = 20 * math.log10(max(1e-8, float(np.max(np.abs(rendered)))))
            if abs(peak_db + 3.0) <= 0.25:
                break
            correction = 10 ** ((-3.0 - peak_db) / 20)
            corrected = np.frombuffer(raw, dtype="<f4") * correction
            ffmpeg([*common, "-ar", str(RATE), "-ac", "1", "-c:a", "libvorbis", "-q:a", "5", "-y", str(dest)], corrected.astype("<f4").tobytes())
            raw = corrected.astype("<f4").tobytes()


def process(item, search):
    meta = metadata_for(item["source"], search)
    source = source_file(meta)
    samples = decode(source)
    if item["foot_index"] is not None:
        # Extract different, isolated heel/toe contacts from a real walking sequence.
        window = int(RATE * 0.02)
        padded = samples[:len(samples) // window * window].reshape(-1, window)
        rms = np.sqrt(np.mean(padded * padded, axis=1))
        peaks = np.flatnonzero(rms > max(0.001, float(np.quantile(rms, 0.98)) * 0.30))
        groups = np.split(peaks, np.flatnonzero(np.diff(peaks) > 7) + 1)
        groups = [g for g in groups if g.size]
        if len(groups) < 5:
            raise ValueError(f"Fewer than five distinct steps in {item['source']}: {len(groups)}")
        event = groups[item["foot_index"]]
        begin = max(0, int(event[0]) * window - int(RATE * 0.04))
        finish = min(len(samples), (int(event[-1]) + 1) * window + int(RATE * 0.06))
        samples = samples[begin:finish]
    start = min(int(item["start"] * RATE), max(0, len(samples) - RATE // 4))
    samples = samples[start:] if item["native_loop"] else trim_edges(samples[start:])
    if item["strongest"]:
        # Use the strongest physical event, with pre-roll to preserve the attack.
        peak = int(np.argmax(np.abs(samples)))
        begin = max(0, peak - int(0.12 * RATE))
        samples = samples[begin:]
    samples = samples[:int(item["seconds"] * RATE)]
    if item["filters"]:
        result = ffmpeg(["-v", "error", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "pipe:0", "-af", item["filters"], "-f", "f32le", "pipe:1"], samples.astype("<f4").tobytes())
        samples = np.frombuffer(result.stdout, dtype="<f4").copy()
    if item["loop"] and not item["native_loop"]:
        width = min(int(RATE * 0.35), len(samples) // 6)
        phase = np.linspace(0, math.pi / 2, width)
        seam = samples[-width:] * np.cos(phase) + samples[:width] * np.sin(phase)
        samples = np.concatenate([samples[width:-width], seam]).astype("<f4")
    elif not item["loop"]:
        samples = trim_edges(samples)
        fade = min(int(RATE * 0.012), len(samples) // 8)
        samples[:fade] *= np.linspace(0, 1, fade)
        samples[-fade:] *= np.linspace(1, 0, fade)
    dest = ROOT / item["path"]
    dest.parent.mkdir(parents=True, exist_ok=True)
    encode(samples, dest, item["loop"])
    rendered = decode(dest)
    measured = ffmpeg(["-v", "info", "-i", str(dest), "-af", "loudnorm=I=-20:TP=-3:LRA=11:print_format=json", "-f", "null", "-"])
    import re
    metrics = json.loads(re.findall(r'\{\s*"input_i".*?\}', measured.stderr.decode("utf8", "replace"), re.S)[-1])
    result = {**item, "metadata": meta, "source_sha256": hashlib.sha256(source.read_bytes()).hexdigest(),
              "sha256": hashlib.sha256(dest.read_bytes()).hexdigest(), "bytes": dest.stat().st_size,
              "duration": len(rendered) / RATE, "sample_rate": RATE, "channels": 1,
              "peak_dbfs": 20 * math.log10(max(1e-8, float(np.max(np.abs(rendered))))),
              "integrated_lufs": metrics["input_i"], "true_peak_dbtp": metrics["input_tp"],
              "seam_jump": float(abs(rendered[-1] - rendered[0])) if item["loop"] else None}
    # Godot will fill importer/remap/UID fields on --import; only the user-facing setting is authored here.
    import_file = dest.with_suffix(".ogg.import")
    if not import_file.exists():
        import_file.write_text('[remap]\nimporter="oggvorbisstr"\ntype="AudioStreamOggVorbis"\n\n[deps]\nsource_file="res://' + item["path"] + '"\n\n[params]\nloop=' + str(item["loop"]).lower() + '\nloop_offset=0.0\n', encoding="utf8")
    print(f"Built {item['key']}: {result['duration']:.2f}s, {result['peak_dbfs']:.2f} dBFS, {result['bytes']} bytes", flush=True)
    return result


def write_catalog(results):
    path = ROOT / "scripts/audio/recorded_sfx.gd"
    text = '''extends RefCounted
## Licensed, processed recordings. Generated by tools/build_recorded_sfx.py.
## Export presets already include all resources. Paths are deliberately lazy-loaded, not PCM-synthesized.
const PATHS: Dictionary = {
'''
    for item in results:
        text += f'\t"{item["key"]}": "res://{item["path"]}",\n'
    text += '}\n\nconst LOOPS: Array[String] = [\n'
    text += ''.join(f'\t"{item["key"]}",\n' for item in results if item["loop"])
    text += ']\n\nconst LEGACY: Dictionary = {\n'
    for item in results:
        for alias in item["aliases"]:
            text += f'\t"{alias}": "{item["key"]}",\n'
    text += '''}

static var _cache: Dictionary = {}
static var _cache_lock: Mutex = Mutex.new()
static var _last_step: Dictionary = {}

static func footstep(material: String) -> AudioStream:
	var surface: String = "concrete" if material == "tile" else material
	if not surface in ["wood", "carpet", "concrete", "grass"]:
		surface = "wood"
	var take: int = randi_range(0, 4)
	if take == int(_last_step.get(surface, -1)):
		take = (take + randi_range(1, 4)) % 5
	_last_step[surface] = take
	return stream("step_%s_%d" % [surface, take])

static func stream(cue_id: String, force_loop: bool = false) -> AudioStream:
	var key: String = String(LEGACY.get(cue_id, cue_id))
	if not PATHS.has(key):
		return null
	_cache_lock.lock()
	if not _cache.has(key):
		_cache[key] = load(String(PATHS[key])) as AudioStream
	var source: AudioStream = _cache[key]
	_cache_lock.unlock()
	if source == null:
		return null
	var result: AudioStream = source.duplicate() as AudioStream
	result.set_meta("recorded_sfx_source", String(PATHS[key]))
	result.set_meta("recorded_sfx_cue", key)
	if result is AudioStreamOggVorbis:
		(result as AudioStreamOggVorbis).loop = force_loop or key in LOOPS
	return result

static func play_at(host: Node3D, cue_id: String, db: float = -12.0) -> AudioStreamPlayer3D:
	if not is_instance_valid(host) or not host.is_inside_tree():
		return null
	var recording: AudioStream = stream(cue_id)
	if recording == null:
		return null
	var player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	player.stream = recording
	player.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	player.volume_db = db
	player.max_distance = 24.0
	host.add_child(player)
	if not cue_id in LOOPS:
		player.finished.connect(player.queue_free)
	player.play()
	return player
'''
    path.write_text(text, encoding="utf8")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--only", default="")
    args = parser.parse_args()
    make_plan()
    search = json.loads((CACHE / "search_results.json").read_text(encoding="utf8"))
    selected = [item for item in PLAN if not args.only or item["key"] in args.only.split(",")]
    with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:
        results = list(pool.map(lambda item: process(item, search), selected))
    manifest = ROOT / "docs/real_sfx_manifest_2026-11-14.json"
    if args.only and manifest.exists():
        previous = json.loads(manifest.read_text(encoding="utf8"))
        changed = {item["key"]: item for item in results}
        previous_keys = {item["key"] for item in previous}
        results = [changed.get(item["key"], item) for item in previous] + [item for item in results if item["key"] not in previous_keys]
        plan_by_key = {item["key"]: item for item in PLAN}
        for item in results:
            item["aliases"] = plan_by_key[item["key"]]["aliases"]
    manifest.write_text(json.dumps(results, ensure_ascii=False, indent=2) + "\n", encoding="utf8")
    write_catalog(results)
    print(json.dumps({"clips": len(results), "aliases": sum(len(x["aliases"]) for x in results), "bytes": sum(x["bytes"] for x in results)}, indent=2))


if __name__ == "__main__":
    main()
