"""Inspect exact-case Android ZIP/UID references without claiming a device run.

Godot 4.7 cache format: core/io/resource_uid.cpp encode_binary_cache/load_from_cache.
https://github.com/godotengine/godot/blob/4.7/core/io/resource_uid.cpp
"""
from pathlib import Path
import hashlib, json, re, struct, zipfile

ROOT=Path(__file__).resolve().parents[1]
APK=ROOT/'build/android-review/TheUncleReview.apk'
OUT=ROOT/'evidence/codex_2026_11_11/android_resource_paths.json'

def uid_number(text):
    value=0
    for char in text.removeprefix('uid://'):
        value=value*34+(ord(char)-ord('a') if char.isalpha() else ord(char)-ord('0')+25)
    return value

def main():
    with zipfile.ZipFile(APK) as pack:
        names=set(pack.namelist())
        forbidden=('assets/.mcp.json','assets/.claude/','assets/.codex/','assets/.git/','assets/tools/','assets/debug_tools/','assets/evidence/')
        forbidden_entries=[name for name in names if name.startswith(forbidden) or name.endswith(('.keystore','.env','.jks'))]
        data=pack.read('assets/.godot/uid_cache.bin')
        count=struct.unpack_from('<I',data)[0]
        offset=4
        cache={}
        for _ in range(count):
            uid,length=struct.unpack_from('<QI',data,offset)
            offset+=12
            cache[uid]=data[offset:offset+length].decode('utf8')
            offset+=length
        failures=[]
        if forbidden_entries: failures.append('Forbidden local configuration/tool/signing entries present.')
        checked=[]
        for path in cache.values():
            if not path.startswith('res://assets/environment/house/Textures/'): continue
            member='assets/'+path.removeprefix('res://')+'.import'
            targets=[]
            if member not in names:
                failures.append('Missing exact-case import: '+member)
            else:
                text=pack.read(member).decode('utf8')
                targets=re.findall(r'^path(?:\.[a-zA-Z0-9_]+)?="(res://[^"]+)"',text,re.MULTILINE)
                if not targets or not any('assets/'+item.removeprefix('res://') in names for item in targets):
                    failures.append('Missing imported texture target: '+path)
            checked.append(path)
        asphalt=cache.get(uid_number('uid://dr8oalkx1y4n0'))
        if asphalt!='res://assets/environment/house/Textures/AsphaltDamaged.jpg':
            failures.append('House AsphaltDamaged dependency UID does not resolve to canonical-case path.')
        if cache.get(uid_number('uid://bhfkshffh5qdv'))!='res://default_bus_layout.tres':
            failures.append('Default audio UID missing from Android package cache.')
        if not checked: failures.append('No house texture UIDs inspected.')
        result={'passed':not failures,'apk_sha256':hashlib.sha256(APK.read_bytes()).hexdigest(),'uid_entries':count,'house_texture_uids_checked':len(checked),
                'asphalt_dependency_canonical_path':asphalt,'errors':failures,'exact_case_zip_checks':True,
                'zip_entries_checked':len(names),'forbidden_local_entries':forbidden_entries,
                'device_execution':False,'note':'Editor filesystem cache contains old lowercase fallback paths; exported dependency UIDs resolve to canonical paths checked here. This does not substitute for Android hardware validation.'}
        OUT.write_text(json.dumps(result,indent=2),encoding='utf8')
        print(json.dumps(result,indent=2))
        if failures: raise SystemExit(1)

if __name__=='__main__': main()
