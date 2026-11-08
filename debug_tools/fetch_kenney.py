import urllib.request
import re
import os
import zipfile
import io

headers = {'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)'}

# Search itch.io or kenney direct link
# Kenney asset packs on itch.io or kenney.nl are free CC0
# Kenney direct download links are https://kenney.nl/media/pages/assets/interface-sounds/...
url = 'https://kenney.nl/assets/interface-sounds'
req = urllib.request.Request(url, headers=headers)
try:
    with urllib.request.urlopen(req) as resp:
        html = resp.read().decode('utf-8', errors='ignore')
        matches = re.findall(r'https?://[^\s\"\'<>]+\.zip', html)
        print("Zip matches:", matches)
        if matches:
            zip_url = matches[0]
            print("Downloading from:", zip_url)
            zreq = urllib.request.Request(zip_url, headers=headers)
            with urllib.request.urlopen(zreq) as zresp:
                zdata = zresp.read()
                print("Downloaded", len(zdata), "bytes")
                with zipfile.ZipFile(io.BytesIO(zdata)) as zf:
                    for name in zf.namelist():
                        if name.endswith('.ogg') or name.endswith('.wav'):
                            # Extract clean short interface sounds
                            target = os.path.join('assets/audio/ui', os.path.basename(name))
                            with open(target, 'wb') as out_f:
                                out_f.write(zf.read(name))
            print("Extracted Kenney interface sounds to assets/audio/ui")
except Exception as e:
    print("Fetch error:", e)
