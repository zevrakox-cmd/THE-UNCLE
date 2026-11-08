import asyncio
import os
import edge_tts
import subprocess

VOICE_DIR = "G:/Games For Playstore/the-uncle/assets/audio/voice"
os.makedirs(VOICE_DIR, exist_ok=True)

lines = [
    ("uncle_tv_line1", "en-IN-PrabhatNeural", "-4%", "-3Hz", "Let's see what's on the television before we turn in."),
    ("tv_news_bulletin", "en-IN-PrabhatNeural", "+0%", "-1Hz", "City Police have issued an advisory for Shanti Enclave after two residents were reported missing earlier this week. Residents are urged to lock all doors and avoid isolated streets after dark."),
    ("uncle_tv_react", "en-IN-PrabhatNeural", "-5%", "-3Hz", "Pah! Sensationalism. Probably ran off or had family squabbles. People always look for panic where there is none."),
    ("uncle_bedtime", "en-IN-PrabhatNeural", "-5%", "-3Hz", "I'm heading up to bed, Aarav. My knees ache in this cold. If you get hungry later, check the fridge. Lock the front door before you sleep."),
    ("aarav_hungry", "en-IN-PrabhatNeural", "+2%", "+4Hz", "11:30 PM already... Actually, I'm starving. Let me check the kitchen fridge."),
    ("police_farhan_greet", "en-IN-PrabhatNeural", "-3%", "-6Hz", "Good evening. Sub-Inspector Farhan Ali, Colony Patrol. Sorry to disturb you so late."),
    ("police_farhan_ask", "en-IN-PrabhatNeural", "-2%", "-6Hz", "We are checking every house along Briar Lane. Have you seen anyone lurking outside or heard anything unusual tonight?"),
    ("aarav_police_reply", "en-IN-PrabhatNeural", "+2%", "+4Hz", "No, officer. I just arrived from out of town to visit my uncle, Ravi."),
    ("police_farhan_warn", "en-IN-PrabhatNeural", "-2%", "-6Hz", "Keep your doors deadbolted and don't open for strangers. If you notice anything out of place, call the precinct immediately."),
    ("aarav_police_thanks", "en-IN-PrabhatNeural", "+2%", "+4Hz", "Understood, officer. Thank you."),
    ("police_farhan_farewell", "en-IN-PrabhatNeural", "-3%", "-6Hz", "Stay safe, son."),
    ("aarav_hallway_startle", "en-IN-PrabhatNeural", "+4%", "+5Hz", "Chacha? You startled me... I thought you were asleep."),
    ("uncle_hallway_reply", "en-IN-PrabhatNeural", "-6%", "-4Hz", "Could not sleep. House makes sounds when the weather turns. Go to bed, Aarav. Don't wander in the dark.")
]

async def run():
    for fid, voice, rate, pitch, text in lines:
        mp3 = os.path.join(VOICE_DIR, f"{fid}.mp3")
        wav = os.path.join(VOICE_DIR, f"{fid}.wav")
        print(f"Generating {fid}...")
        comm = edge_tts.Communicate(text, voice, rate=rate, pitch=pitch)
        await comm.save(mp3)
        if fid == "tv_news_bulletin":
            cmd = f'ffmpeg -y -i "{mp3}" -af "highpass=f=250,lowpass=f=3500,volume=1.2" "{wav}"'
        else:
            cmd = f'ffmpeg -y -i "{mp3}" -af "loudnorm=I=-14:LRA=7:tp=-1.5" "{wav}"'
        subprocess.run(cmd, shell=True, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        print(f"  -> {fid} done")

if __name__ == "__main__":
    asyncio.run(run())
