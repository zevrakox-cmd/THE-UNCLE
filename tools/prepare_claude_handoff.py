"""Record local art/source identities for continuation; never collect secrets/saves."""
from pathlib import Path
import hashlib
import json
import subprocess
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'evidence/manual_feedback_2026_11_11'
JOBS = {
    'uncle': ('Character_01.png', 'Uncle_Nadeem.png', 'Uncle_Nadeem_baked.png', 'scripts/systems/story_quest_director.gd'),
    'monster': ('Character_01.png', 'Uncle_Nadeem_monster.png', 'Uncle_Nadeem_monster_baked.png', 'scripts/enemy/guest_ai.gd'),
    'player': ('aarav/Character_12.png', 'aarav/Character_12_aarav.png', 'aarav/Character_12_aarav_baked.png', 'scripts/characters/player_body.gd'),
    'officer': ('police/Character_17_Police.png', 'police/Character_17_farhan.png', 'police/Character_17_farhan_baked.png', 'scripts/characters/officer_actor.gd'),
}


def identity(relative):
    file = ROOT / relative
    raw = file.read_bytes()
    result = {'path': relative, 'bytes': len(raw), 'sha256': hashlib.sha256(raw).hexdigest()}
    if file.suffix == '.png':
        with Image.open(file) as image:
            image.load()
            result.update(size=list(image.size), mode=image.mode, alpha_range=list(image.convert('RGBA').getchannel('A').getextrema()))
    return result


def main():
    OUT.mkdir(exist_ok=True, parents=True)
    assets = []
    for role, (original, draft, baked, consumer) in JOBS.items():
        prefix = 'assets/characters/'
        texture = prefix + baked
        record = {
            'role': role,
            'runtime_texture': identity(texture),
            'original_uv_texture': identity(prefix + original),
            'generated_clothing_draft': identity(prefix + draft),
            'generated_frontal_reference': identity(prefix + 'source_art/face_' + role + '.png'),
            'projection': identity('evidence/codex_2026_11_11/face_projection_' + ('uncle' if role == 'monster' else role) + '.json'),
            'consumer': consumer,
            'consumer_references_runtime_texture': texture in (ROOT / consumer).read_text(encoding='utf8'),
            'status': 'Existing ImageGen art, UV-baked and statically connected; latest manual character/motion acceptance remains open.',
        }
        if record['runtime_texture']['size'] != [512, 512]:
            raise ValueError('Unexpected runtime atlas size: ' + texture)
        if not record['consumer_references_runtime_texture']:
            raise ValueError('Runtime consumer does not reference atlas: ' + texture)
        assets.append(record)
    manifest = {
        'schema': 1,
        'date': '2026-11-11',
        'purpose': 'Reuse inside the existing THE UNCLE project during the Codex-to-Claude handoff. Not a standalone asset-pack redistribution.',
        'generation': 'OpenAI ImageGen from the previous development work; no new image was generated during this handoff.',
        'pipeline': 'Generated frontal references projected onto original head UVs by debug_tools/bake_face_atlases.gd; generated clothing retained on original mesh islands.',
        'rights': 'Generated appearance does not clear underlying character, rig, animation or texture rights. See docs/ASSET_LICENSES.md and current publisher terms.',
        'verification': 'PNG decode, dimensions, alpha range, SHA256 and source references checked now. Historical on-model captures inspected; not a new runtime posture/speech/animation acceptance.',
        'assets': assets,
        'bake_utility': identity('debug_tools/bake_face_atlases.gd'),
        'appearance_utility': identity('scripts/characters/character_appearance.gd'),
        'jaw_utility': identity('scripts/characters/face_rig.gd'),
        'speech_envelopes': identity('data/voice_envelopes.json'),
    }
    (ROOT / 'docs/GENERATED_ART_HANDOFF.json').write_text(json.dumps(manifest, indent=2), encoding='utf8')
    tracked = [
        'scripts/systems/game_manager.gd', 'scripts/systems/static_geometry_batcher.gd',
        'debug_tools/manual_baseline_probe.gd', 'debug_tools/manual_baseline_probe.tscn',
        'debug_tools/manual_material_probe.gd', 'debug_tools/manual_material_probe.tscn',
        'debug_tools/batch_surface_regression.gd', 'tools/run_godot_check.py',
        'tools/speech_session.py', 'tools/prepare_claude_handoff.py',
        'docs/CLAUDE_CONTINUATION_PROMPT.md', 'docs/CODEX_TO_CLAUDE_HANDOFF.md',
        'docs/CODEX_DEVELOPMENT_CHECKPOINT.md', 'docs/MANUAL_PLAYTHROUGH_REPAIR_PLAN.md',
        'docs/GENERATED_ART_HANDOFF.json', 'docs/ASSET_LICENSES.md',
        'project.godot', 'default_bus_layout.tres',
    ]
    state = {
        'schema': 1, 'date': '2026-11-11', 'owner_after_transfer': 'Claude: all remaining areas',
        'branch': subprocess.check_output(['git', 'branch', '--show-current'], cwd=ROOT, text=True).strip(),
        'head': subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=ROOT, text=True).strip(),
        'files': [identity(p) for p in tracked],
        'tests': {},
    }
    for test in ('baseline_1', 'material_old_1', 'material_fixed_1', 'batch_surface_handoff_1', 'batch_surface_handoff_2'):
        state['tests'][test] = json.loads((OUT / (test + '.result.json')).read_text(encoding='utf8'))
    (OUT / 'claude_handoff_state.json').write_text(json.dumps(state, indent=2), encoding='utf8')
    (OUT / 'git_status_at_claude_handoff.txt').write_bytes(subprocess.check_output(['git', 'status', '--short'], cwd=ROOT))
    print(json.dumps({'art_assets_checked': len(assets), 'source_identities': len(tracked), 'art_manifest': 'docs/GENERATED_ART_HANDOFF.json', 'source_manifest': 'evidence/manual_feedback_2026_11_11/claude_handoff_state.json'}))


if __name__ == '__main__':
    main()
