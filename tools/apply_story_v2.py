#!/usr/bin/env python3
"""Apply the Story V2 dialogue rewrite to story_quest_director.gd (text only; voice file stems stay the same)."""
import re, os
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
P = os.path.join(ROOT, "scripts", "systems", "story_quest_director.gd")

NEW = {
 "uncle_knock_response": "Coming... one moment, beta. Don't go away.",
 "uncle_door_greeting": "Aarav. You came. You look so much like your father. Come in, come in. Leave the bag by the door.",
 "aarav_door_reply": "Sorry I'm late, Chacha. Every street here looks the same in the dark. Even your house was hard to find.",
 "uncle_dinner_ready": "Shoes by the mat. The table is set. I cooked for two... I always cook for two.",
 "uncle_dinner_line1": "Eat. Eat, beta. You're thin. Your mother called last Sunday. She sounded tired. She worries too much.",
 "aarav_dinner_line1": "She's fine, Chacha. Just busy. She sends her love.",
 "uncle_dinner_line2": "Good. Good. The mutton is from the cold room. Dadi's recipe. Nothing is wasted in this house.",
 "uncle_dinner_line3": "It is quiet on Briar Lane. Nobody asks questions here. I like that. People should stay where they belong.",
 "uncle_dinner_finish": "Take your time. When you are done, stand up. Your room is ready upstairs. You will sleep well. Everyone sleeps well here.",
 "uncle_tv_line1": "Sit. Let's see if the world has ended yet.",
 "tv_news_bulletin": "City Police advise residents of Shanti Enclave to lock all doors after dark. Two residents have been missing since Tuesday. A third report was filed this evening. Anyone with information is asked to come forward.",
 "uncle_tv_react": "Missing. People go missing everywhere. They wander off. They always come back... or they don't.",
 "uncle_bedtime": "I'm going up. My knees. Lock the front door before you sleep, Aarav. And whatever you hear tonight... the house is old. It talks.",
 "aarav_hungry": "Eleven thirty. That meal was strange... and I'm still starving. Fridge, then bed.",
 "police_farhan_greet": "Good evening. Sub-Inspector Farhan Ali, Colony Patrol. Sorry for the hour.",
 "police_farhan_ask": "We are going house to house on Briar Lane. Have you seen or heard anything strange tonight? Anything at all?",
 "aarav_police_reply": "No, officer. I only arrived tonight. I'm here to see my uncle. Nadeem.",
 "police_farhan_warn": "Nadeem. Yes. Is he with you right now? ... Never mind. Keep the doors deadbolted. If something feels wrong, you call the precinct. Not your uncle. Us.",
 "aarav_police_thanks": "Okay. Thank you, officer.",
 "police_farhan_farewell": "Lock it, son. Right now.",
 "aarav_hallway_startle": "Chacha?! You scared me. I thought you were asleep.",
 "uncle_hallway_reply": "I don't sleep much. The house makes sounds when the weather turns. When it is hungry. Go to bed, Aarav. Don't wander in the dark.",
 "aarav_blackout_wake": "The power is out. Totally black. My flashlight... it was on the bedside table.",
 "aarav_flashlight_found": "Got it. Okay. Okay.",
 "aarav_light_switch_dead": "Dead. The whole colony must be out.",
 "aarav_window_silhouette": "There is someone standing at the gate. In the rain. Not moving. Just looking at the house.",
 "aarav_uncle_room_empty": "Chacha? The bed is empty... and cold. Like nobody has slept here in years.",
 "aarav_crash_react": "Something just broke downstairs. Something heavy.",
 "aarav_front_door_chained": "Chained. From the outside. Chacha locked me in...",
 "aarav_kitchen_window": "The latch is loose. I can fit through. Quietly. Don't make a sound.",
 "uncle_catch_whisper": "There you are, beta. Where would you go? This is your family's house. Stay.",
 "tape1_audio": "If anyone hears this... Nadeem is not what he says. I watched him carry bags down to the cellar behind the garden. They were heavy. They were not bags. He knows I saw. Whatever he offers you, do not eat it.",
 "tape2_audio": "Colony Patrol log. Case 412. Neighbor Imran Siddiqui, missing from number fourteen. Traces of blood by the drainage canal. A heavy vehicle seen at number twelve. Number twelve is Nadeem's house. Nobody who goes in comes out.",
 "aarav_cellar_key_found": "A brass key. It says Cellar. So that is where he keeps them.",
 "aarav_cutters_found": "Bolt cutters. Heavy. The gate chain... I can break it.",
 "aarav_escape_success": "It's open. Run. Don't look back. Just run.",
}

src = open(P, encoding="utf-8", newline="").read()
changed = 0
for stem, text in NEW.items():
    pat = re.compile(r'(voice/' + re.escape(stem) + r'\.wav"\s*,\s*"[^"]+"\s*,\s*")((?:[^"\\]|\\.)*)(")')
    m = pat.search(src)
    if not m:
        print("NOT FOUND", stem)
        continue
    src = src[:m.start(2)] + text.replace('"', '\\"') + src[m.end(2):]
    changed += 1
open(P, "w", encoding="utf-8", newline="").write(src)
print("rewrote %d lines" % changed)
