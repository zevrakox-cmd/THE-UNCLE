"""Document the current loader catalogue, including later horror overrides."""
import json,re,collections
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
source=(ROOT/'scripts/audio/recorded_sfx.gd').read_text(encoding='utf8')
def dictionary(label):
 block=re.search(r'const '+label+r'[^=]*=\s*\{(.*?)\n\}',source,re.S).group(1)
 return dict(re.findall(r'"([^"]+)"\s*:\s*"([^"]+)"',block))
paths=dictionary('PATHS');aliases=dictionary('LEGACY');by_cue=collections.defaultdict(list)
for old,cue in aliases.items():by_cue[cue].append(old)
recordings={}
for file in ['docs/real_sfx_manifest_2026-11-14.json','docs/horror_sfx_manifest_2026-11-15.json']:
 for row in json.loads((ROOT/file).read_text(encoding='utf8')):
  credit=row.get('metadata') or row.get('source')
  if isinstance(credit,dict):credit=credit.get('primary',credit)
  recordings[row['path']]=credit
scripts=[(p.relative_to(ROOT).as_posix(),p.read_text(encoding='utf8')) for p in (ROOT/'scripts').rglob('*.gd') if p.name not in ('recorded_sfx.gd','recorded_sfx_loader.gd')]
def references(cue,old_paths,recording):
 probes={'"'+cue+'"'}
 if recording:probes.add(recording)
 for old in old_paths:
  probes.add(old);probes.add('"'+Path(old).name+'"');probes.add('"'+Path(old).stem+'"')
 hits=[file for file,text in scripts if any(probe in text for probe in probes)]
 return '; '.join(hits) or 'No direct static reference; catalogue asset available for director use'
text='''# Current audio cue map — 15 November 2026

This is the **current** path/recording table, generated from the actual catalogue after the horror enhancements. The 14 November report remains the historical initial audit and plan. Static script references below identify source callers; dynamic IDs also pass through AudioManager and the compatibility loader. An available cue without a call site is explicitly marked. Original .tres resources are retained, and exported/runtime generation is disabled.

## Recorded SFX

| Legacy synthesized / input path or direct cue | Current recording file | Source / licence | Static script references |
|---|---|---|---|
'''
for cue,recording in sorted(paths.items()):
 file=recording.removeprefix('res://');credit=recordings.get(file)
 if not isinstance(credit,dict) or not credit.get('author'):raise ValueError('Missing source credit '+file)
 old=by_cue.get(cue,[]);label='; '.join('`'+p.removeprefix('res://')+'`' for p in old) or 'Direct cue `'+cue+'`'
 text+=f"| {label} | `{file}` | [{credit['author']}]({credit['url']}) — {credit['licence']} | {references(cue,old,recording)} |\n"
if 'assets/audio/real/ambience/police_siren.ogg' not in recordings:
 text+='| Police ending SIREN | `assets/audio/real/ambience/police_siren.ogg` | [chimerical](https://freesound.org/people/chimerical/sounds/385867/) — CC0 1.0 | scripts/systems/escape_house.gd |\n'
text+='''
## Previously missing / synthesized spoken IDs

These are **generated dialogue**, not CC0 recordings. One fixed Gemini stock voice per character under the [Gemini API terms](https://aistudio.google.com/docs/terms). They are deliberately maintained in a separate catalogue. Every EN/UR file is individually logged in ASSET_LICENSES.md; text, direction and source hashes are in the voice manifest and DIALOGUE_REWRITE.csv.

| Older cue path | Packaged English / Urdu | Voice | Use |
|---|---|---|---|
'''
bank=json.loads((ROOT/'data/legacy_voice_lines.json').read_text(encoding='utf8'))
for row in bank:
 old=row.get('legacy_path','res://assets/audio/voice/'+row['stem']+'.tres')
 voice='Alnilam' if row['speaker']=='Unknown Caller' else 'Orus'
 text+=f"| `{old}` | `assets/audio/voice_final/en/{row['stem']}.ogg`; `ur/{row['stem']}.ogg` | {row['speaker']} / {voice} | {references(row['stem'],[old],'')} |\n".replace(' | No direct static reference;', ' | No direct static reference;')
text+='''
Five unused character-formant placeholders (`voice_mother`, `voice_grandmother`, `voice_aarav`, `voice_stranger`, `voice_house`) have no gameplay callers in the checked scripts. No invented speech was added for them. Composed music is excluded. Approved wordless humming is recorded SFX. The extra car rev/stop/rolling/gear/close assets are staged in the horror manifest; only existing drive/start/open call sites were rewired in this pass.

Main dialogue/bark replacements, tests and limitations: [VOICE_HORROR_WORK_REPORT.md](VOICE_HORROR_WORK_REPORT.md). Subjective listening review: `evidence/voice_rewrite/index.html`. This table establishes source routing and provenance, not final listening approval.
'''
(ROOT/'docs/FINAL_AUDIO_CUE_MAP.md').write_text(text,encoding='utf8')
print('Current catalogue:',len(paths),'recorded cues;',len(aliases),'legacy aliases;',len(bank),'bilingual spoken IDs')
