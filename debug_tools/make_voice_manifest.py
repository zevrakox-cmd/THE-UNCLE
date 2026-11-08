import os
import glob

files = glob.glob('assets/audio/voice/**/*.ogg', recursive=True)
with open('docs/voice_manifest.csv', 'w', encoding='utf-8') as f:
    f.write('file_path,file_size_bytes,character,category,status,action_needed\n')
    for p in sorted(files):
        sz = os.path.getsize(p)
        status = 'VALID' if sz > 1000 else 'EMPTY'
        char = 'Uncle Ravi' if ('custom' in p or 'guest' in p) else 'Narrator or Tape'
        cat = 'custom_foley' if 'custom' in p else ('guest_vocal' if 'guest' in p else ('ending' if 'ending' in p else 'tape'))
        action = 'Keep as baseline Foley' if status == 'VALID' else 'NEEDS_REGENERATION (Pending ElevenLabs authorization and approved script)'
        f.write(f'{p},{sz},{char},{cat},{status},{action}\n')
print(f"Cataloged {len(files)} voice files in docs/voice_manifest.csv")
