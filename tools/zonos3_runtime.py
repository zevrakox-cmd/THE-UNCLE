"""Local-only ZONOS3 WebGPU runtime: verify files, apply Windows harness fixes, serve.

All dependencies and weights live outside the Godot project. No credentials or
user browser profile are used. Requires the pinned publisher checkout and build.
"""
from pathlib import Path
import argparse, hashlib, json, os, subprocess

ROOT=Path(__file__).resolve().parents[1]
SOURCE=ROOT.parent/'tts_local/zonos3-src'
MODELS=ROOT.parent/'tts_local/models/zonos3-mini/web'
STAGE=ROOT.parent/'TheUncle_Assets/voice_v2_2026-11-15'
SOURCE_REV='96d9e0ec1e39083ed336ac78f24e3dbc93721c0f'
WEIGHTS_REV='d2d142a86b1e6aeb4252679673c86ecd86177bf8'

def ready(part):
    path=MODELS/part/'manifest.json'
    if not path.exists():return [str(path)]
    manifest=json.loads(path.read_text(encoding='utf8'))
    return [part+'/'+shard for shard in manifest['shards'] if not (path.parent/shard).exists()]

def prepare():
    revision=subprocess.check_output(['git','rev-parse','HEAD'],cwd=SOURCE,text=True).strip()
    if revision!=SOURCE_REV:raise RuntimeError('Unexpected runtime revision; review before use')
    patches=[('servers/web/harness/chrome.mjs',
              "args: ['--enable-unsafe-webgpu', '--enable-features=Vulkan,WebGPU', '--use-angle=metal'],",
              "args: process.platform === 'win32' ? ['--enable-unsafe-webgpu', '--ignore-gpu-blocklist', '--use-angle=d3d11', '--disable-extensions', '--disable-component-extensions-with-background-pages', '--disable-background-networking', '--disable-sync'] : ['--enable-unsafe-webgpu', '--enable-features=Vulkan,WebGPU', '--use-angle=metal'],"),
             ('servers/web/harness/server.mjs',
              "['/models/', path.join(root, 'public/models')],",
              "['/models/', process.env.ZONOS3_MODELS_PATH ?? path.join(root, 'public/models')],")]
    modified=[]
    for rel,old,new in patches:
        path=SOURCE/rel;text=path.read_text(encoding='utf8')
        if old in text:path.write_text(text.replace(old,new),encoding='utf8')
        elif new not in text:raise RuntimeError('Harness changed; refusing an uncertain patch: '+rel)
        modified.append({'file':rel,'sha256':hashlib.sha256(path.read_bytes()).hexdigest()})
    STAGE.mkdir(parents=True,exist_ok=True)
    diagnostics=[]
    for rel in ['servers/web/src/gpu/device.ts','servers/web/src/gpu/weights.ts']:
        diagnostics.append(dict(file=rel,sha256=hashlib.sha256((SOURCE/rel).read_bytes()).hexdigest(),purpose='Diagnostic error labels around upload; no tensor/numerical changes'))
    (STAGE/'runtime_installation.json').write_text(json.dumps(dict(source=str(SOURCE),source_revision=SOURCE_REV,weights=str(MODELS),weights_revision=WEIGHTS_REV,compatibility_patches=modified,diagnostic_files=diagnostics,shutdown='Task-owned POST /__task_shutdown in harness/server.mjs',browser='Private headless Chromium shell; extensions disabled; personal browser untouched',backend='WebGPU; hardware proof in hardware/webgpu_isolated.json',license='Model Apache-2.0; runtime MIT',production_published=False),indent=1),encoding='utf8')

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action',choices=['check','serve'])
    parser.add_argument('--port',type=int,default=1927)
    args=parser.parse_args();prepare()
    missing=ready('backbone')+ready('zac')
    if not (MODELS/'voices/voices.json').exists():missing.append('voices/voices.json')
    if missing:print('Weights pending:',', '.join(missing));return
    print('Base weights ready; full-quality decoder:', 'ready' if not ready('zac-full_mr') else 'downloading',flush=True)
    if args.action=='check':return
    env=dict(os.environ,CHROME_PATH='G:/Games For Playstore/tts_local/zonos3-browser/chrome-headless-shell.exe',ZONOS3_MODELS_PATH=str(MODELS))
    # Foreground process managed by the tool session; Chrome itself is headless
    # with a fresh temporary profile. Never attach to a personal browser session.
    result=subprocess.run(['node',str(SOURCE/'servers/web/harness/server.mjs'),'--port',str(args.port)],cwd=SOURCE/'servers/web',env=env)
    raise SystemExit(result.returncode)

if __name__=='__main__':main()
