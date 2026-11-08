import urllib.request
import os

base_url = "https://raw.githubusercontent.com/Calinou/kenney-interface-sounds/master/addons/kenney_interface_sounds/"
files = [
    "LICENSE.txt",
    "click_001.wav", "click_002.wav", "click_003.wav",
    "confirmation_001.wav", "confirmation_002.wav",
    "back_001.wav", "back_002.wav",
    "switch_001.wav", "switch_002.wav",
    "tick_001.wav", "tick_002.wav",
    "scratch_001.wav", "glitch_001.wav",
    "open_001.wav", "close_001.wav"
]

target_dir = "assets/audio/ui"
os.makedirs(target_dir, exist_ok=True)

for f in files:
    url = base_url + f
    dest = os.path.join(target_dir, f)
    try:
        urllib.request.urlretrieve(url, dest)
        print(f"Downloaded {f}: {os.path.getsize(dest)} bytes")
    except Exception as e:
        print(f"Error downloading {f}: {e}")
