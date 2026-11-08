import asyncio
import os
import edge_tts
import subprocess

VOICE_DIR = "G:/Games For Playstore/the-uncle/assets/audio/voice"
os.makedirs(VOICE_DIR, exist_ok=True)

manifest = [
    # Scene 1: Prologue / Car Arrival
    ("radio_bulletin", "en-IN-PrabhatNeural", "+0%", "-2Hz", "Police continue searching for two residents who went missing near Shanti Enclave earlier this week. Residents are advised to avoid isolated roads after dark."),
    ("aarav_comforting", "en-IN-PrabhatNeural", "+4%", "+4Hz", "That's comforting."),
    
    # Scene 2: Uncle Welcoming at Front Door
    ("uncle_knock_response", "en-IN-PrabhatNeural", "-5%", "-3Hz", "Aray, Aarav? Just a moment, beta... Coming!"),
    ("uncle_door_greeting", "en-IN-PrabhatNeural", "-4%", "-2Hz", "Aray, Aarav! You made it. Look at you. Come in, beta. Leave your bag in the foyer."),
    ("aarav_door_reply", "en-IN-PrabhatNeural", "+2%", "+4Hz", "Finally. I almost missed the turn onto Briar Lane. These streets all look the same at night."),
    ("uncle_dinner_ready", "en-IN-PrabhatNeural", "-4%", "-3Hz", "Come inside, dinner is ready. Leave your shoes by the mat. I just put the plates on the table."),
    
    # Scene 3: Dinner with Uncle Ravi
    ("uncle_dinner_line1", "en-IN-PrabhatNeural", "-5%", "-3Hz", "Eat, eat beta. It's late. How is your mother? She sounded tired when she called last Sunday."),
    ("aarav_dinner_line1", "en-IN-PrabhatNeural", "+2%", "+4Hz", "She's doing well, Chacha. Just busy with work."),
    ("uncle_dinner_line2", "en-IN-PrabhatNeural", "-4%", "-3Hz", "Good. You need good food. Long drive from the station. Try the mutton salan, made with Dadi's spice blend."),
    ("uncle_dinner_line3", "en-IN-PrabhatNeural", "-6%", "-4Hz", "It's quiet here on Briar Lane. People mind their own business. I like things where they belong."),
    ("uncle_dinner_finish", "en-IN-PrabhatNeural", "-5%", "-3Hz", "Take your time. When you're ready, stand up. I have your old room prepared upstairs.")
]

async def generate_all():
    print("Generating voice audio clips...")
    for file_id, voice, rate, pitch, text in manifest:
        mp3_path = os.path.join(VOICE_DIR, f"{file_id}.mp3")
        wav_path = os.path.join(VOICE_DIR, f"{file_id}.wav")
        print(f"Generating {file_id}: '{text}'")
        comm = edge_tts.Communicate(text, voice, rate=rate, pitch=pitch)
        await comm.save(mp3_path)
        
        # If radio bulletin, apply an AM radio bandpass/distortion filter
        if file_id == "radio_bulletin":
            # highpass=300, lowpass=3400, slight saturation
            cmd = f'ffmpeg -y -i "{mp3_path}" -af "highpass=f=350,lowpass=f=3200,volume=1.2" "{wav_path}"'
        else:
            cmd = f'ffmpeg -y -i "{mp3_path}" -af "loudnorm=I=-14:LRA=7:tp=-1.5" "{wav_path}"'
        subprocess.run(cmd, shell=True, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        print(f"  -> Converted to normalized broadcast WAV: {wav_path}")

    print("All voice clips successfully generated and normalized!")

if __name__ == "__main__":
    asyncio.run(generate_all())
