"""Apply narrow, named-function SFX replacements. Never touches the protected game files."""
from __future__ import annotations
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CHANGES = {}
RESUME_FROM = sys.argv[1] if len(sys.argv) > 1 else ""


def edit(file, callback, catalog=True):
    global RESUME_FROM
    if RESUME_FROM:
        if file != RESUME_FROM:
            return
        RESUME_FROM = ""
    assert not file.startswith(("scripts/cinematics/", "scripts/vehicles/", "scenes/"))
    assert file != "scripts/ui/phone_ui.gd"
    path = ROOT / file
    raw = path.read_bytes()
    source = raw.decode("utf8").replace("\r\n", "\n")
    if catalog and 'const RecordedSFX :=' not in source:
        declarations = list(re.finditer(r'^(?:extends|class_name) [^\n]+\n', source, re.M))
        at = max(match.end() for match in declarations)
        source = source[:at] + '\nconst RecordedSFX := preload("res://scripts/audio/recorded_sfx.gd")\n' + source[at:]
    result = callback(source)
    path.write_text(result, encoding="utf8", newline="\r\n" if b"\r\n" in raw else "\n")
    CHANGES[file] = True


def function(source, method, body, signature=None):
    found = re.search(r'^(?:static )?func ' + re.escape(method) + r'\([^\n]*\n', source, re.M)
    if found is None:
        raise ValueError("Missing function " + method)
    end = found.end()
    for line in source[found.end():].splitlines(keepends=True):
        if line.strip() and not line.startswith(("\t", " ")):
            break
        end += len(line)
    declaration = signature + "\n" if signature else found.group()
    return source[:found.start()] + declaration + body.rstrip() + "\n\n\n" + source[end:]


def bodies(file, replacements, signatures=None):
    def apply(source):
        for method, body in replacements.items():
            source = function(source, method, body, (signatures or {}).get(method))
        return source
    edit(file, apply)


def one_shot(cue, db):
    return f'\tRecordedSFX.play_at(self, "{cue}", {db})'


def main():
    bodies("scripts/ai/guest_navigation.gd", {"_gen_break_door_stream": '\treturn RecordedSFX.stream("door_slam")'})
    # Keep compatibility ensure methods, but no disk generation is needed for recorded aliases.
    for file in ("scripts/ambient/random_events.gd", "scripts/ambient/water_drip.gd", "scripts/systems/story_details.gd"):
        def apply(source):
            methods = list(re.finditer(r'^func (_ensure_\w+)\([^\n]*\n', source, re.M))
            for match in methods[::-1]:
                tail = source[match.end():]
                stop = re.search(r'^\S', tail, re.M)
                body = tail[:stop.start() if stop else len(tail)]
                if 'AudioStreamWAV.new()' in body:
                    source = function(source, match[1], '\t# Packaged recordings are supplied by the compatibility loader.\n\treturn')
            return source
        edit(file, apply)
    # Guest nonverbal cache now loads packaged recordings without generating files.
    edit("scripts/ai/guest_vocalizer.gd", lambda s: function(s, "_ensure_generated", '\t# All five aliases are packaged recordings.\n\treturn'))
    bodies("scripts/ambient/weather.gd", {"_ensure_audio_files": '\t# Weather recordings are already packaged; never write into res://.\n\treturn',
                                          "_build_loop_wav": '\treturn RecordedSFX.stream("res://assets/audio/weather_" + kind + ".tres")'})
    bodies("scripts/ambient/water_drip.gd", {"_ensure_drip_wav": '\treturn'})
    bodies("scripts/player/player_controller.gd", {"_play_flashlight_click_sfx": '\tAudio.play_sfx(RecordedSFX.stream("light_click"), -12.0)',
                                                    "_play_heavy_breath": '\tAudio.play_sfx(RecordedSFX.stream("breath_player"), -14.0)'})
    bodies("scripts/player/gun_system.gd", {"_make_shot": '\treturn RecordedSFX.stream("shotgun" if loud else "dry_fire")'},
           {"_make_shot": 'static func _make_shot(_length: float, loud: bool) -> AudioStream:'})
    edit("scripts/player/gun_system.gd", lambda s: s.replace('var _shot_stream: AudioStreamWAV', 'var _shot_stream: AudioStream').replace('var _dry_stream: AudioStreamWAV', 'var _dry_stream: AudioStream'))
    bodies("scripts/fx/jumpscare_fx.gd", {"_make_sting": '\tif _sting_stream == null:\n\t\t_sting_stream = RecordedSFX.stream("metal_impact")\n\treturn _sting_stream'},
           {"_make_sting": 'static func _make_sting() -> AudioStream:'})
    edit("scripts/fx/jumpscare_fx.gd", lambda s: s.replace('static var _sting_stream: AudioStreamWAV', 'static var _sting_stream: AudioStream'))
    bodies("scripts/systems/jumpscare_variants.gd", {"_play_procedural_stinger": '\tAudio.play_stinger(RecordedSFX.stream("metal_impact"), 0.0)'})
    bodies("scripts/systems/scare_scheduler.gd", {"_ensure_footstep_thud": '\t_footstep_thud_cached = RecordedSFX.footstep("wood")\n\treturn _footstep_thud_cached',
                                                   "_ensure_whisper_behind_stream": '\t_whisper_behind_cached = RecordedSFX.stream("breath_guest")\n\treturn _whisper_behind_cached'})
    bodies("scripts/systems/ending_sequences.gd", {"_ensure_phone_ring": '\treturn RecordedSFX.stream("phone_ring")',
                                                   "_ensure_typewriter_click": '\treturn RecordedSFX.stream("type_click")'})
    bodies("scripts/interactables/bathtub.gd", {"_play_drip": one_shot("drip", -17.0)})
    bodies("scripts/interactables/dining_table.gd", {"_play_clink": one_shot("glass_clink", -19.0)})
    bodies("scripts/interactables/doorbell.gd", {"_play_ding_dong": one_shot("doorbell", -12.0)})
    bodies("scripts/interactables/light_switch.gd", {"_make_click_stream": '\treturn RecordedSFX.stream("light_click")'})
    bodies("scripts/interactables/toilet.gd", {"_play_flush": one_shot("flush", -12.0)})
    for file, method, cue, db in [("scripts/interactables/faucet.gd", "interact", "drip", -17.0),
                                  ("scripts/interactables/radio.gd", "interact", "light_click", -16.0)]:
        def apply(source, cue=cue, db=db):
            pattern = r'\t(?:# Procedural drip[^\n]*\n|# Click sound\n).*?\taudio.call\("play_sfx", (?:stream|click), [^\n]+(?:\n|$)'
            result, count = re.subn(pattern, one_shot(cue, db) + '\n', source, count=1, flags=re.S)
            if count != 1:
                raise ValueError("Expected interactable placeholder")
            return result
        edit(file, apply)
    def sink(source):
        source = source.replace('var _running: bool = false', 'var _running: bool = false\nvar _water_audio: AudioStreamPlayer3D = null')
        source = function(source, "_play_water_loop", '\tif is_instance_valid(_water_audio):\n\t\t_water_audio.queue_free()\n\t_water_audio = RecordedSFX.play_at(self, "water_loop", -20.0)')
        return function(source, "_stop_water", '\t_running = false\n\tprompt = "Wash Hands"\n\tif is_instance_valid(_water_audio):\n\t\t_water_audio.stop()\n\t\t_water_audio.queue_free()\n\t_water_audio = null\n\tRecordedSFX.play_at(self, "drip", -22.0)')
    edit("scripts/interactables/sink.gd", sink)
    def stove(source):
        at = source.index('\nfunc ')
        source = source[:at] + '\nvar _burner_audio: AudioStreamPlayer3D = null\n' + source[at:]
        source = source.replace('func _turn_off() -> void:\n', 'func _turn_off() -> void:\n\tif is_instance_valid(_burner_audio):\n\t\t_burner_audio.stop()\n\t\t_burner_audio.queue_free()\n\t_burner_audio = null\n')
        return function(source, "_play_cooking", '\tif not is_instance_valid(_burner_audio):\n\t\t_burner_audio = RecordedSFX.play_at(self, "gas_burner_loop", -22.0)')
    edit("scripts/interactables/stove.gd", stove)
    bodies("scripts/visual/landline_cinematic.gd", {"_play_crackle": '\tAudio.play_sfx(RecordedSFX.stream("tv_static_burst"), -15.0)'})
    def tutorial(source):
        source = source.replace('var _synth_stream: AudioStreamGenerator', 'var _synth_stream: AudioStream')
        source = function(source, "_build_audio", '\t_sfx_player = AudioStreamPlayer.new()\n\t_sfx_player.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"\n\tadd_child(_sfx_player)\n\t_synth_stream = RecordedSFX.stream("light_click")\n\t_synth_player = _sfx_player')
        source = function(source, "_lookup_hint_stream", '\treturn RecordedSFX.stream("finger_tap")')
        source = function(source, "_play_synth_beep", '\tif _sfx_player != null:\n\t\t_sfx_player.stream = RecordedSFX.stream("finger_tap")\n\t\t_sfx_player.volume_db = -18.0 + extra_db\n\t\t_sfx_player.play()')
        return function(source, "_fill_synth_buffer", '\t# Kept for compatibility. Audio is now a packaged recording.\n\treturn')
    edit("scripts/ui/tutorial_overlay.gd", tutorial)
    bodies("scripts/ui/chilla_ui.gd", {"_ui_stream": '\tif not _ui_streams.has(kind):\n\t\tvar cue: String = "finger_tap" if kind == "hover" else ("type_click" if kind == "back" else "light_click")\n\t\t_ui_streams[kind] = RecordedSFX.stream(cue)\n\treturn _ui_streams[kind]'},
           {"_ui_stream": 'static func _ui_stream(kind: String) -> AudioStream:'})
    # Keep cutscene timing/visuals; replace just four inline PCM SFX blocks. The ending chord is music/out of scope.
    def cutscenes(source):
        for method, cue in [("_run_first_flashlight_off", "breath_guest"), ("_run_first_hide", "breath_player"), ("_run_first_outside_glance", "wind_gust")]:
            start = source.index('func ' + method)
            end = source.find('\nfunc ', start + 1)
            end = len(source) if end < 0 else end
            block = source[start:end]
            block, count = re.subn(r'\tvar sr := 22050\n.*?\tAudio.play_sfx\(stream, ([^\n]+)\)',
                                   lambda m: '\tAudio.play_sfx(RecordedSFX.stream("' + cue + '"), ' + m[1] + ')', block, count=1, flags=re.S)
            if count != 1:
                raise ValueError('Missing cutscene SFX block: ' + method)
            source = source[:start] + block + source[end:]
        start = source.index('func _play_clock_tick()')
        end = source.find('\nfunc ', start + 1)
        end = len(source) if end < 0 else end
        block = source[start:end]
        block, count = re.subn(r'\tvar sr := 22050\n.*?\tstream.stereo = false', '\tvar stream: AudioStream = RecordedSFX.stream("clock_tick")', block, count=1, flags=re.S)
        if count != 1:
            raise ValueError('Missing clock tick block')
        return source[:start] + block + source[end:]
    edit("scripts/visual/cutscenes.gd", cutscenes)
    # Guard out-of-scope voice/music fallback writers only. Preserve the existing recordings and compositions.
    for file, methods in {"scripts/visual/dream_sequences.gd": ["_ensure_dream_voice", "_ensure_dream_bed"],
                          "scripts/systems/ending_sequences.gd": ["_ensure_chord", "_ensure_whisper"]}.items():
        def guard(source, methods=methods):
            for method in methods:
                start = source.index('func ' + method)
                end = source.find('\nfunc ', start + 1)
                end = len(source) if end < 0 else end
                block = source[start:end]
                at = block.find('\tDirAccess.')
                if at < 0:
                    raise ValueError('Missing fallback writer ' + method)
                block = block[:at] + '\tif not (OS.has_feature("editor") and Engine.is_editor_hint()):\n\t\treturn null\n' + block[at:]
                source = source[:start] + block + source[end:]
            return source
        edit(file, guard, catalog=False)
    for path in (ROOT / "scripts").rglob("*.gd"):
        if 'const RecordedSFX :=' in path.read_text(encoding="utf8"):
            CHANGES[path.relative_to(ROOT).as_posix()] = True
    (ROOT / "docs/real_sfx_code_changes_2026-11-14.json").write_text(json.dumps(sorted(CHANGES), indent=2) + "\n", encoding="utf8")
    print(json.dumps({"changed_source_files": sorted(CHANGES)}, indent=2))


if __name__ == "__main__":
    main()
