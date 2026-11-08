import asyncio
import os
import subprocess
import edge_tts

OUTPUT_DIR = r"G:\Games For Playstore\the-uncle\assets\audio\voice"
os.makedirs(OUTPUT_DIR, exist_ok=True)

VOICES = [
    # Milestone 2: Blackout & Disappearance
    {
        "filename": "aarav_blackout_wake",
        "voice": "en-IN-PrabhatNeural",
        "rate": "+2%",
        "pitch": "+3Hz",
        "text": "Power is out... It's completely pitch dark. I left my flashlight on the bedside table."
    },
    {
        "filename": "aarav_flashlight_found",
        "voice": "en-IN-PrabhatNeural",
        "rate": "+2%",
        "pitch": "+3Hz",
        "text": "Found it. Thank God."
    },
    {
        "filename": "aarav_light_switch_dead",
        "voice": "en-IN-PrabhatNeural",
        "rate": "+2%",
        "pitch": "+3Hz",
        "text": "Nothing. The breaker tripped, or the entire colony is in blackout."
    },
    {
        "filename": "aarav_window_silhouette",
        "voice": "en-IN-PrabhatNeural",
        "rate": "+1%",
        "pitch": "+2Hz",
        "text": "Who is standing out in the rain like that... right in front of the gate?"
    },
    {
        "filename": "aarav_uncle_room_empty",
        "voice": "en-IN-PrabhatNeural",
        "rate": "+2%",
        "pitch": "+3Hz",
        "text": "Uncle Ravi? His bed is empty... Where did he go?"
    },
    {
        "filename": "aarav_crash_react",
        "voice": "en-IN-PrabhatNeural",
        "rate": "+6%",
        "pitch": "+6Hz",
        "text": "What was that crash downstairs?!"
    },
    {
        "filename": "aarav_front_door_chained",
        "voice": "en-IN-PrabhatNeural",
        "rate": "+4%",
        "pitch": "+5Hz",
        "text": "What?! The front door is chained from the outside! I'm locked in!"
    },
    {
        "filename": "aarav_kitchen_window",
        "voice": "en-IN-PrabhatNeural",
        "rate": "+2%",
        "pitch": "+3Hz",
        "text": "The latch is loose. I can squeeze through this kitchen window into the backyard."
    },
    # Milestone 3 & 4: Stealth & Exploration
    {
        "filename": "uncle_catch_whisper",
        "voice": "en-IN-PrabhatNeural",
        "rate": "-10%",
        "pitch": "-6Hz",
        "text": "There you are, Aarav. Where did you think you were going?"
    },
    {
        "filename": "tape1_audio",
        "voice": "en-IN-PrabhatNeural",
        "rate": "+4%",
        "pitch": "+2Hz",
        "text": "If anyone finds this cassette... Ravi is not who he claims to be. I saw him dragging heavy bags into the cellar under the garden. God help me, I think he heard me..."
    },
    {
        "filename": "tape2_audio",
        "voice": "en-IN-PrabhatNeural",
        "rate": "-2%",
        "pitch": "-4Hz",
        "text": "Colony Patrol Log. Case 412: Neighbor Imran Siddiqui reported missing from 14 Briar Lane. Blood traces recovered near drainage canal. Suspect vehicle seen near house 12."
    },
    {
        "filename": "aarav_cellar_key_found",
        "voice": "en-IN-PrabhatNeural",
        "rate": "+2%",
        "pitch": "+3Hz",
        "text": "A brass key labeled Cellar. This must open the locked cellar door downstairs."
    },
    {
        "filename": "aarav_cutters_found",
        "voice": "en-IN-PrabhatNeural",
        "rate": "+3%",
        "pitch": "+3Hz",
        "text": "Heavy bolt cutters! I can cut the chains on the outer gate with these!"
    },
    {
        "filename": "aarav_escape_success",
        "voice": "en-IN-PrabhatNeural",
        "rate": "+6%",
        "pitch": "+5Hz",
        "text": "The chain snapped! I'm out... I have to run!"
    }
]

async def generate_file(item):
    base_name = item["filename"]
    mp3_temp = os.path.join(OUTPUT_DIR, f"{base_name}_raw.mp3")
    final_wav = os.path.join(OUTPUT_DIR, f"{base_name}.wav")
    final_mp3 = os.path.join(OUTPUT_DIR, f"{base_name}.mp3")

    communicate = edge_tts.Communicate(
        text=item["text"],
        voice=item["voice"],
        rate=item["rate"],
        pitch=item["pitch"]
    )
    await communicate.save(mp3_temp)

    # Use ffmpeg for broadcast normalization (-16 LUFS, -1.5 dBTP)
    cmd_wav = [
        "ffmpeg", "-y", "-i", mp3_temp,
        "-af", "loudnorm=I=-16:LRA=7:tp=-1.5",
        final_wav
    ]
    subprocess.run(cmd_wav, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    cmd_mp3 = [
        "ffmpeg", "-y", "-i", final_wav,
        final_mp3
    ]
    subprocess.run(cmd_mp3, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    if os.path.exists(mp3_temp):
        os.remove(mp3_temp)
    print(f"[VOICE] Generated: {final_wav}")

async def main():
    print(f"Generating {len(VOICES)} dialogue lines for Milestones 2-4...")
    for v in VOICES:
        await generate_file(v)
    print("All voice files successfully generated and normalized!")

if __name__ == "__main__":
    asyncio.run(main())
