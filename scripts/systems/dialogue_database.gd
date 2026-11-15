extends RefCounted
class_name DialogueDatabase

## Static, scriptable database of every spoken / written line in the game.
##
##   DialogueDatabase.DIALOGUE["tape_birthday"]["text"]  -> string
##   DialogueDatabase.DIALOGUE["ending_c"]["audio_path"] -> "res://audio/voice/ending_c.ogg"
##   DialogueDatabase.list_lines()                       -> Array[String] of all IDs
##
## Keys are stable IDs; consumers look them up by ID rather than by hash.
## Each entry has at minimum: {id, category, text, audio_path, character}.
## "audio_path" points at res://audio/voice/<id>.ogg (placeholder created).
##
## All voice actors / directors / translators / text-dump tools can iterate this
## dict directly — no need to read the scene file or grep the scripts.

# The categories are also used by tools that sort / filter the dump.
const CATEGORY_TAPE := "tape"
const CATEGORY_NOTE := "note"
const CATEGORY_GUEST := "guest"
const CATEGORY_ENDING := "ending"
const CATEGORY_PHOTO := "photo"
const CATEGORY_MIRROR := "mirror"
const CATEGORY_PHONE := "phone"
const CATEGORY_KNOCK := "knock"
const CATEGORY_PICKUP := "pickup"
const CATEGORY_HINT := "hint"
const CATEGORY_UI := "ui"
const CATEGORY_LORE := "lore"

# Helper: voice paths resolve to res://assets/audio/voice/<id>.ogg
static func _voice(id: String) -> String:
	return "res://assets/audio/voice/%s.ogg" % id

static var DIALOGUE := {
	# ====================================================================
	# TAPES (8)
	# ====================================================================
	"tape_birthday": {
		"id": "tape_birthday",
		"category": CATEGORY_TAPE,
		"character": "Nadeem",
		"text": """Warm light. A camcorder, handheld, 2008.
A round cake, eight candles. A boy in a too-big shirt — you, age 8 — grinning.
A younger Nadeem claps off-key. Grandma hums the lullaby while cutting slices.

Nadeem: "Make a wish, champ."
You blow out the candles. Somebody laughs behind the camera.

The tape ends. For a moment, the static sounds almost like that laugh.""",
		"audio_path": _voice("tape_birthday"),
	},

	"tape_dinner1998": {
		"id": "tape_dinner1998",
		"category": CATEGORY_TAPE,
		"character": "Nadeem",
		"text": """A fixed shot of the dining table, 1998. Grandma serves. Everyone talks over each other.

Behind them, through the window, the yard is dark.

There is a tall shape standing in the yard. Perfectly still. For the entire recording, it does not move.

Nobody in the video mentions it. Grandma keeps serving. The camera never zooms.

At the very end, two minutes after everyone leaves the frame, the shape is gone.""",
		"audio_path": _voice("tape_dinner1998"),
	},

	"tape_promise": {
		"id": "tape_promise",
		"category": CATEGORY_TAPE,
		"character": "Nadeem",
		"text": """2011. You, 14, asleep at the dinner table. The camcorder is on a tripod.

Nadeem carries you out of frame. He comes back. He faces the camera and speaks — calm, like a man reading instructions:

Nadeem: "Dinner at the table, every night. Never eat alone. Never answer the phone after 2 AM. And never, ever let it in if it knocks."

He stops. Then he looks directly into the lens.

Not at the camera. At what is standing behind it.

He holds that look for nine seconds. Then he turns the tape off.""",
		"audio_path": _voice("tape_promise"),
	},

	"tape_funeral": {
		"id": "tape_funeral",
		"category": CATEGORY_TAPE,
		"character": "Nadeem",
		"text": """2021. Handheld, shaky. Grandma's funeral.

Nadeem stands at the grave a long time. You are in the frame, in your suit, checking your phone.

Nadeem: "Your grandmother is not gone. She sits at the table every night. If you leave now, you'll stop seeing them — and then, when you're ready to see again... they'll stop waiting."

You laugh at him. The microphone catches it. Twice.

You walk out of frame. The camera does not follow you. It stays on Nadeem's face for two more minutes.

He never stops watching you leave.""",
		"audio_path": _voice("tape_funeral"),
	},

	"tape_dinner2023": {
		"id": "tape_dinner2023",
		"category": CATEGORY_TAPE,
		"character": "Nadeem",
		"text": """The same dining room. Last year. The table is set for two.

Nadeem eats alone and talks to the empty chair across from him.

Nadeem: "He's coming home soon. He's just busy. He's very busy. I found his number again, you know. I'll call. He'll pick up. He always picks up eventually."

The other chair is empty.

The tape runs eleven minutes. Around minute nine, you notice it:

The empty chair is slowly turning. Toward the camera.

The tape cuts off the moment it is facing it.""",
		"audio_path": _voice("tape_dinner2023"),
	},

	"tape_hospital": {
		"id": "tape_hospital",
		"category": CATEGORY_TAPE,
		"character": "Nadeem",
		"text": """Phone video, vertical. A hospital corridor.

Nadeem holds the camera at arm's length, filming a doctor across the desk. The audio is muffled, but the papers on the desk say what the doctor's mouth says: three months.

Nadeem laughs. Genuinely.

Nadeem: "That's enough time."

Then he turns the camera to his own face, tired and calm:

Nadeem: "I'm sorry I lied to you about which one of us was sick." """,
		"audio_path": _voice("tape_hospital"),
	},

	"tape_watch1979": {
		"id": "tape_watch1979",
		"category": CATEGORY_TAPE,
		"character": "Grandma",
		"text": """Super-8 film. Grainy. Silent except for the projector.

1979. A young woman — grandma — carries a sleeping infant up the stairs.

The baby is Nadeem.

She passes the door at the end of the hall. She does not look at it. She walks faster past it. She does not look at it.

Handwritten title card, last frame:

"never upstairs after 2. — the watch is inherited. it was never defeated. only handed down." """,
		"audio_path": _voice("tape_watch1979"),
	},

	"tape_for_aarav": {
		"id": "tape_for_aarav",
		"category": CATEGORY_TAPE,
		"character": "Nadeem",
		"text": """Nadeem, old, alone in the dining room at night. He speaks slowly, like he rehearsed this for years.

Nadeem: "If you're watching this, then the dinner got cold, and I'm sorry.

You won't understand any of this until you're the one who has to stay. I didn't either, at your age.

There is no way to kill it. There is only dinner, and the promise, and somebody who stays.

Stay alive until 6 AM. Then it's day, and even it obeys the morning.

You have his humming, you know. Did you know that? You hum it exactly like him. """,
		"audio_path": _voice("tape_for_aarav"),
	},

	# ====================================================================
	# NOTES (8 — one baseline + 7 variants from the scene)
	# ====================================================================
	"note_1_fridge": {
		"id": "note_1_fridge",
		"category": CATEGORY_NOTE,
		"character": "Nadeem",
		"text": "dinner at the table, every night.\n\nnever answer the phone after 2 AM.\n\nnever let it in if it knocks.",
		"audio_path": "",
	},
	"note_2_fridge": {
		"id": "note_2_fridge",
		"category": CATEGORY_NOTE,
		"character": "Nadeem",
		"text": "Don't eat the leftovers.\n— R",
		"audio_path": "",
	},
	"note_3_hallway": {
		"id": "note_3_hallway",
		"category": CATEGORY_NOTE,
		"character": "Grandma",
		"text": "The Guest doesn't like loud noises.\n— G",
		"audio_path": "",
	},
	"note_4_basement": {
		"id": "note_4_basement",
		"category": CATEGORY_NOTE,
		"character": "Nadeem",
		"text": "The fuse is for the TV.\nBut the TV doesn't need it.\n— R",
		"audio_path": "",
	},
	"note_5_upstairs": {
		"id": "note_5_upstairs",
		"category": CATEGORY_NOTE,
		"character": "Nadeem",
		"text": "Never upstairs after 2.\nThe watch remembers.",
		"audio_path": "",
	},
	"note_6_dust": {
		"id": "note_6_dust",
		"category": CATEGORY_NOTE,
		"character": "You",
		"text": "(written in the dust on the floor, in your own handwriting)\n\nyou came back.\ngood.",
		"audio_path": "",
	},
	"note_7_plates": {
		"id": "note_7_plates",
		"category": CATEGORY_NOTE,
		"character": "Nadeem",
		"text": "i set two plates tonight.\nin case.\n\n— R",
		"audio_path": "",
	},
	"note_8_room": {
		"id": "note_8_room",
		"category": CATEGORY_NOTE,
		"character": "You",
		"text": "(your old room — exact same. exact same posters. exact same nightlight.)\n\nthere's a hum in the wall.\nit's been humming since before you were born.",
		"audio_path": "",
	},

	# ====================================================================
	# GUEST LINES (3 — the ones the Guest itself says / hums)
	# ====================================================================
	"guest_caught_default": {
		"id": "guest_caught_default",
		"category": CATEGORY_GUEST,
		"character": "Guest",
		"text": "There you are. Dinner's getting cold.",
		"audio_path": _voice("guest_caught_default"),
	},
	"guest_knock_warning": {
		"id": "guest_knock_warning",
		"category": CATEGORY_GUEST,
		"character": "Guest",
		"text": "You left the door open, Noor.",
		"audio_path": _voice("guest_knock_warning"),
	},
	"guest_door_face": {
		"id": "guest_door_face",
		"category": CATEGORY_GUEST,
		"character": "Guest",
		"text": "The door opens.\n\nThere is a face.\n\nThere is no face.\n\nThere is a room you've never seen in this house. It is large. It is dark. The dinner table is in the middle of it. Two chairs. Two plates.\n\nSomeone is sitting in the other chair.\n\nYou do not see their face. You will never see their face.\n\nBut they are humming.\n\nThe door slams shut by itself.\n\nYou do not open it again.",
		"audio_path": _voice("guest_door_face"),
	},

	# ====================================================================
	# ENDINGS (4)
	# ====================================================================
	"ending_a": {
		"id": "ending_a",
		"category": CATEGORY_ENDING,
		"character": "Narrator",
		"text": """Sunlight.

Birds, somewhere. The kind of ordinary sound that feels illegal after a night like this.

The Guest is gone. Even it obeys the morning.

In the dining room, Nadeem is asleep in his chair — peaceful, smiling faintly. You shake him. He doesn't wake.

The dinner table: two plates. Steam still rising.

Over one plate, a chair pulls out — slowly, by itself — as if someone just sat down.

You didn't.

The house is still yours.""",
		"audio_path": _voice("ending_a"),
	},
	"ending_b": {
		"id": "ending_b",
		"category": CATEGORY_ENDING,
		"character": "Narrator",
		"text": """It carries you up the stairs, gently, like something breakable.

You don't fight it. You're too tired to fight it.

Your room. Exactly as you left it at ten years old. The sheets are turned down. The nightlight is on.

You don't remember closing your eyes.

You wake at 2:13 AM on the couch, downstairs. The front door chain is intact.

The clock on the wall says it is always going to say 2:13.

Dinner's getting cold. (Again.)""",
		"audio_path": _voice("ending_b"),
	},
	"ending_c": {
		"id": "ending_c",
		"category": CATEGORY_ENDING,
		"character": "Narrator",
		"text": """Years later.

Your phone screen glows on the nightstand. A number you don't recognize, area code hometown.

You type the message. Slowly. Carefully. In handwriting nobody will ever read:

> Just come home.

The phone buzzes once. VOICEMAIL.

You don't listen to it.

You already know what it says.

The house misses you.""",
		"audio_path": _voice("ending_c"),
	},
	"ending_d": {
		"id": "ending_d",
		"category": CATEGORY_ENDING,
		"character": "Nadeem",
		"text": """The handle turns. It was never locked.

Morning light — real light, the only light — spills in from the porch.

Outside, the neighborhood is wrong in the kindest way: it is 1998, and it is sunny. The mailboxes are red. The trees are young.

Nadeem stands on the porch, young, wiping his hands on a dish towel. He waves, like you were only ever late for dinner.

"There you are," he says. "Dinner's getting cold."

You can walk to him.

The door doesn't close behind you.""",
		"audio_path": _voice("ending_d"),
	},

	# ====================================================================
	# PHOTOS (4 captions — Photo1..Photo3 use default caption, Photo4 is the trick)
	# ====================================================================
	"photo_1_caption": {
		"id": "photo_1_caption",
		"category": CATEGORY_PHOTO,
		"character": "Narrator",
		"text": "Family, summer 2003. The light is wrong in every photo in this house.",
		"audio_path": "",
	},
	"photo_2_caption": {
		"id": "photo_2_caption",
		"category": CATEGORY_PHOTO,
		"character": "Narrator",
		"text": "Family, summer 2003. The light is wrong in every photo in this house.",
		"audio_path": "",
	},
	"photo_3_caption": {
		"id": "photo_3_caption",
		"category": CATEGORY_PHOTO,
		"character": "Narrator",
		"text": "Family, summer 2003. The light is wrong in every photo in this house.",
		"audio_path": "",
	},
	"photo_4_trick": {
		"id": "photo_4_trick",
		"category": CATEGORY_PHOTO,
		"character": "Nadeem",
		"text": "You flip it over.\n\nOn the back, in Nadeem's handwriting:\n\n> OPEN SESAME\n\nSmudged. Like he wrote it, then immediately regretted it.\n\nYou think: he's been doing this for a while. Drawing people in, then drawing them out. The promise. The dinner.\n\nYou put the photo down. You don't think you'll ever look at it the same way.",
		"audio_path": "",
	},

	# ====================================================================
	# MIRROR (3 stages)
	# ====================================================================
	"mirror_stage_1": {
		"id": "mirror_stage_1",
		"category": CATEGORY_MIRROR,
		"character": "Narrator",
		"text": """You lean in. The fluorescent light above the sink is the only light in the house that still works properly.

For a moment, you just look at yourself. Tired. Thirty years older than you remember, somehow.

Then you notice.

Your reflection is half a second behind.

It blinks. You don't.

You lean back. Your reflection doesn't.

Behind you, in the reflection, standing in the bathtub — a tall shape. Wearing a stained undershirt. Looking directly at the mirror. At you.

You spin around.

The bathroom is empty.

When you turn back, the mirror is fine. The reflection is normal. There is no one in the tub.

But the fluorescent light has started to flicker.

And somewhere, in another part of the house, the humming is closer.""",
		"audio_path": "",
	},
	"mirror_stage_2": {
		"id": "mirror_stage_2",
		"category": CATEGORY_MIRROR,
		"character": "Guest",
		"text": "You look again.\n\nThe mirror is fine. The reflection matches you perfectly — for once.\n\nBut the fluorescent light above the sink is flickering faster. Almost in time with your breathing.\n\nYou try to ignore it.\n\nA whisper, from the direction of the bathtub:\n\n'you've been here before, Noor.'\n\nYou didn't hear it.\n\nDid you?",
		"audio_path": "",
	},
	"mirror_stage_3": {
		"id": "mirror_stage_3",
		"category": CATEGORY_MIRROR,
		"character": "Reflection",
		"text": """You look one last time.

The mirror is fine. The reflection matches you.

You are about to step back when the message appears, in your own reflection's handwriting, at the bottom of the glass:

i smiled first.

You didn't smile.

Your reflection did.""",
		"audio_path": "",
	},

	# ====================================================================
	# PHONE (3 stages: first call, no signal, missed call)
	# ====================================================================
	"phone_first_call": {
		"id": "phone_first_call",
		"category": CATEGORY_PHONE,
		"character": "Guest",
		"text": """7% battery.
Dialing emergency...

"This is 911, what is your emergency?"

"My uncle — he's — the house —"

The line doesn't cut. It *changes*.

Static. Then a voice, warm and familiar, right in your ear:

"There you are. I've been waiting."

The screen shows the call duration:
47 missed calls.""",
		"audio_path": "",
	},
	"phone_no_signal": {
		"id": "phone_no_signal",
		"category": CATEGORY_PHONE,
		"character": "Narrator",
		"text": """7% battery. No signal.

You've tried calling. No answer.

The screen flickers.

For a split second, the caller ID shows:

HOME

Then: NO SIGNAL.""",
		"audio_path": "",
	},
	"phone_missed_call": {
		"id": "phone_missed_call",
		"category": CATEGORY_PHONE,
		"character": "Narrator",
		"text": "MISSED CALL\n\nHOME\n\n(downstairs)",
		"audio_path": "",
	},

	# ====================================================================
	# KNOCKING DOOR (Act 3 vs Act 4 prompts)
	# ====================================================================
	"knock_act3_warning": {
		"id": "knock_act3_warning",
		"category": CATEGORY_KNOCK,
		"character": "Guest",
		"text": "You left the door open, Noor.",
		"audio_path": "",
	},
	"knock_act4_warning": {
		"id": "knock_act4_warning",
		"category": CATEGORY_KNOCK,
		"character": "Guest",
		"text": "You left the door open, Noor.",
		"audio_path": "",
	},
	"knock_knock_1": {
		"id": "knock_knock_1",
		"category": CATEGORY_KNOCK,
		"character": "Guest",
		"text": "*knock*",
		"audio_path": "",
	},
	"knock_knock_2": {
		"id": "knock_knock_2",
		"category": CATEGORY_KNOCK,
		"character": "Guest",
		"text": "*knock*",
		"audio_path": "",
	},
	"knock_knock_3": {
		"id": "knock_knock_3",
		"category": CATEGORY_KNOCK,
		"character": "Guest",
		"text": "*knock knock*",
		"audio_path": "",
	},

	# ====================================================================
	# PICKUP MESSAGES / HINTS / UI STRINGS (mirror keys present in locales/)
	# ====================================================================
	"pickup_picked_up": {
		"id": "pickup_picked_up",
		"category": CATEGORY_PICKUP,
		"character": "UI",
		"text": "Picked up: {item_name}",
		"audio_path": "",
	},
	"hint_flashlight_dies": {
		"id": "hint_flashlight_dies",
		"category": CATEGORY_HINT,
		"character": "UI",
		"text": "The flashlight dies.",
		"audio_path": "",
	},
	"hint_tape_found": {
		"id": "hint_tape_found",
		"category": CATEGORY_HINT,
		"character": "UI",
		"text": "Found: {tape_title}  (play it on the TV)",
		"audio_path": "",
	},
	"hint_hidden": {
		"id": "hint_hidden",
		"category": CATEGORY_HINT,
		"character": "UI",
		"text": "Hidden. Hold [E] to peek. Press [C] to crawl out.",
		"audio_path": "",
	},
	"hint_left_hide": {
		"id": "hint_left_hide",
		"category": CATEGORY_HINT,
		"character": "UI",
		"text": "You left the hiding spot.",
		"audio_path": "",
	},
	"hint_peek_something": {
		"id": "hint_peek_something",
		"category": CATEGORY_HINT,
		"character": "UI",
		"text": "Something is looking back at you.",
		"audio_path": "",
	},
	"ui_pause_title": {
		"id": "ui_pause_title",
		"category": CATEGORY_UI,
		"character": "UI",
		"text": "PAUSED",
		"audio_path": "",
	},
	"ui_tutorial": {
		"id": "ui_tutorial",
		"category": CATEGORY_UI,
		"character": "UI",
		"text": "Find the tapes. Survive until 6 AM.  [E] interact · [F] flashlight · [Shift] sprint · [C] crouch",
		"audio_path": "",
	},

	# ====================================================================
	# HIDDEN LORE (5 — rewards exploration; not on the critical path)
	# ====================================================================
	"lore_ravi_journal": {
		"id": "lore_ravi_journal",
		"category": CATEGORY_NOTE,
		"character": "Nadeem",
		"text": "(A worn leather journal, hidden under the coal pile. The handwriting gets shakier with each entry.)\n\nOctober 17, 1987. The Guest came again. I made him sit at the table. He likes the dal.\n\nApril 3, 1992. Noor was born. The Guest hasn't come back since. Maybe he's gone?\n\nAugust 12, 2014. Noor won't call. I made him sit at the table anyway. He just stood there.\n\nMarch 1, 2023. I'm sick. The Guest is back. He waits. I don't have long.",
		"audio_path": "",
	},
	"lore_grandma_letter": {
		"id": "lore_grandma_letter",
		"category": CATEGORY_NOTE,
		"character": "Grandma",
		"text": """(A sealed letter, dated two weeks before she died. Tucked behind the painting of the lake.)

If you're reading this, you're the new one. Sit at the table. Eat. Don't answer the phone. Don't open the door at night. The Guest will keep coming until someone stays.

Love, Mom.""",
		"audio_path": "",
	},
	"lore_police_report": {
		"id": "lore_police_report",
		"category": CATEGORY_NOTE,
		"character": "Narrator",
		"text": "(A faded police report, folded twice, in a drawer in the entry hall.)\n\nReport #8842. Missing person: 7-year-old Noor [last name redacted]. Last seen 2:13 AM, July 15, 1998. The home was searched. The child was not found. The family declined further investigation. Case closed by order of [signature illegible].",
		"audio_path": "",
	},
	"lore_photo_negative": {
		"id": "lore_photo_negative",
		"category": CATEGORY_NOTE,
		"character": "Narrator",
		"text": """(You pull a photo negative from behind a frame. The colors invert as you hold it up to the light.)

A tall dark figure. Standing in the doorway. Watching the camera.

It has been in every photo in this house.

You always thought the light was wrong in them. It wasn't.""",
		"audio_path": "",
	},
	"lore_call_log_48": {
		"id": "lore_call_log_48",
		"category": CATEGORY_NOTE,
		"character": "Nadeem",
		"text": """(A small notebook wedged inside a book on the living room shelf. The list goes on and on. The final entry is circled three times.)

Call 1: 11:47 PM, March 3, 2023. Missed.
Call 2: 11:52 PM, March 3, 2023. Missed.
Call 3: 12:03 AM, March 4, 2023. Missed.
...
Call 47: 2:13 AM, March 4, 2023. Missed.
Call 48: 2:14 AM, March 4, 2023. Answered.""",
		"audio_path": "",
	},

	# ====================================================================
	# STORY CONTENT LEAD — 5 environmental readables (story content)
	# ====================================================================
	"story_diary": {
		"id": "story_diary",
		"category": CATEGORY_NOTE,
		"character": "Nadeem",
		"text": """(A small leather diary, soft from years of opening. The cover is embossed with a date that has been scratched out. The pages fall open to a random entry each time.)

March 14, 1986.
The new one is quiet. He watches the dark like it watches back. Mother says to feed him before sundown. I do. I always do.

April 2, 1986.
He sat at the table tonight. He didn't eat. He watched the chair across from him, and it slowly turned, and then I turned, and then we both turned and nobody was sitting there.

May 19, 1986.
The hum is in the walls again. Mother says it's the pipes. The pipes don't hum at 2:13 AM. The pipes have never hummed at 2:13 AM.

July 7, 1986.
He drew a picture today. The family, he said. Five people. I counted three. He said the other two were waiting. He pointed at the empty chairs. I stopped counting.

October 31, 1986.
Mother's birthday. We set three plates. He sat at one. He hummed. We hummed back. He laughed — long and quiet — and said, "You hum it exactly like him." I asked him who. He pointed at the empty chair. I asked the empty chair. It didn't answer.

January 9, 1987.
I saw him at the table again tonight. I was at the table with him. We both sat. We both watched. We both waited. We both turned.

I think I am the new one now.

I don't think there is an 'old' one.

I think there is only the watch, and the table, and the hum, and the door that doesn't open, and the door that won't stop opening.""",
		"audio_path": "",
	},
	"story_photograph": {
		"id": "story_photograph",
		"category": CATEGORY_PHOTO,
		"character": "Narrator",
		"text": """(A Polaroid, still damp. You shake it. Once. Twice. The image sharpens.)

A porch. An old man in a chair. A young boy in a too-big shirt. They are eating. The old man is laughing with his mouth closed. The boy is not laughing. He is staring directly at the camera. Directly at you.

You flip it over. On the back, in different handwriting:

> Don't let him in. He already is in. He is in the house. He is in the wall. He is in the watch. He is in the chair.

> H.

H.

You don't remember anyone named H. The handwriting shakes with every line, as if written by a hand that no longer remembered how to hold a pen.

You hold the Polaroid up to the fluorescent light of the dining room. The image trembles.

Behind the old man, in the second frame you didn't see at first, there is a third chair.

In the chair, there is a tall shape. Perfectly still.

It is looking at the boy.

The boy is not looking at the old man. The boy is looking at the shape. The boy has always been looking at the shape.

You put the Polaroid down. It curls at the edges. The image begins to fade, as Polaroids do, except: it does not fade evenly.

The tall shape remains in focus for eleven seconds after the rest of the photo goes blank.""",
		"audio_path": "",
	},
	"story_letter": {
		"id": "story_letter",
		"category": CATEGORY_NOTE,
		"character": "Noor",
		"text": "(An unopened envelope, yellowed at the edges. The address is yours — the one you lived at when you were seven. The return address has been crossed out. You tear it open. It tears cleanly, as if it was never sealed to begin with. As if it was waiting to be opened by the right pair of hands.)\n\nDear Noor,\n\nIf you're reading this, you came back.\n\nI knew you would. I told them you would. They didn't believe me. They said you'd forgotten. They said the new ones always forget. I said not this one. Not this one, because this one is mine.\n\nThe house is not haunted. I want you to remember that. The house is not haunted and I am not crazy and the dinner is not a trap. The dinner is just dinner. The promise is just a promise. The watch is just a watch. The door is just a door.\n\nYou open the door at 2:13 AM and someone is standing on the porch. They have always been standing on the porch. They will always be standing on the porch.\n\nYou do not let them in.\n\nThat is all you have to do.\n\nYou do not let them in. You eat dinner. You stay at the table. You do not let them in.\n\nI have been doing this since you were seven. I have been doing this since your mother died. I have been doing this since your father stopped calling. I have been doing this since before I had a name for what I was doing.\n\nI am tired.\n\nBut I am the one who stays.\n\nI am the one who stays until someone else stays. And then I can sit at the table and not eat. I can sit at the table and not watch the chair. I can sit at the table and not hear the hum in the wall. I can sit at the table and not remember what the humming sounded like before it had a name.\n\nI am the one who stays.\n\nDon't be the one who forgets.\n\nStay alive until 6 AM.\n\nThen it's day.\n\nEven it obeys the morning.\n\nLove,\nNoor\n\nP.S. — Do not trust the chair. The chair is not yours. The chair has been waiting for you since before you were born. The chair is older than the house. The chair was here before the foundation. The chair was here before the family. The chair is the only thing in this house that the watch is afraid of.\n\nP.P.S. — The watch is not a watch. The watch is a name. The watch is the name we don't say. The watch is the name your mother would not say. The watch is the name your father said, once, on a Tuesday, in a kitchen that no longer exists, in a house that has never existed, in a year that has never been.\n\nThe watch is the name.\n\nDon't say the name.\n\nDon't say the name.\n\nDon't say the name.",
		"audio_path": "",
	},
	"story_newspaper": {
		"id": "story_newspaper",
		"category": CATEGORY_NOTE,
		"character": "Narrator",
		"text": """(A newspaper clipping, tacked to the wall with a single nail. The edges have yellowed. The date reads: Tuesday, July 14, 1998. The day before you disappeared.

The headline reads:

LOCAL FAMILY REPORTS "ODD SOUNDS" FROM NEW HOME

The article, beneath a photograph of a house that looks exactly like this one:

> The [family name redacted] family, recent arrivals to the [neighborhood name redacted] area, have reported "unusual sounds" emanating from their residence, located on [street name redacted]. The family, who declined to be named, state that the sounds began three nights ago and have continued nightly between the hours of 2:00 and 2:15 AM.
>
> "It's a kind of humming," said a family spokesperson. "It's in the walls. It's not the pipes. The pipes have been checked. The pipes are fine. The pipes have always been fine."
>
> When asked whether the family had contacted local authorities, the spokesperson declined to comment. When asked whether they had contacted a religious official, the spokesperson said only: "We don't have a religious official. We have a dinner table."
>
> No further information was available at press time.

In the margin, in pencil, in handwriting you do not recognize:

> The reporter came at 2:13 AM. He stood on the porch. He asked to come inside. We did not let him in.

> He stood on the porch for nine minutes.

> He left.

> He came back the next day.

> He said the humming was louder on the second visit.

> He said he could hear it through the walls of his own house.

> He said it followed him home.

> We did not let him in.

> He is still standing on the porch.

> We can see him from the window.

> He has been standing on the porch for six years now.

> He is very patient.

> He is very, very patient.

> Don't let him in.""",
		"audio_path": "",
	},
	"story_postcard": {
		"id": "story_postcard",
		"category": CATEGORY_NOTE,
		"character": "Nadeem",
		"text": """(A postcard. The front: a photograph of a beach you do not recognize. White sand. A single palm tree. The ocean is the wrong color of blue — too bright, too clean, as if it has never been touched. The sun is too high. The sky is too empty. There are no people on the beach. There are no boats in the water. There are no birds in the sky.

The caption beneath the photograph reads:

> WISH YOU WERE HERE

On the back, in Nadeem's handwriting, in pen:

Dear Mom,

I made it. The trip took longer than I thought. The train was late. The bus was late. The taxi got lost. I walked the last mile. I am at the beach now. The sand is warm. The water is cold. The sun is bright. I am sitting under the palm tree. There is no one else here.

I am alone.

I wish you were here.

I keep thinking about the dinner table. I keep thinking about the chairs. I keep thinking about the watch. I keep thinking about the door. I keep thinking about the humming.

I keep thinking about you.

I keep thinking about the chair across from me at the table.

I keep thinking about whether the chair is empty, or whether the chair is full, or whether the chair has always been both, or whether the chair is the only thing in this world that is both.

I keep thinking about the humming.

I keep thinking about the humming.

I keep thinking about the humming.

The water is very blue, Mom. The water is the bluest blue I have ever seen. The water is bluer than the sky. The water is bluer than the sky is blue.

I think the water is the same blue as the chair.

I think the chair is at the beach.

I think the chair has always been at the beach.

I think I am at the dinner table.

I think I have always been at the dinner table.

I think the dinner table is at the beach.

I think the beach is in the house.

I think the house is in the chair.

I think the chair is the only thing in this world that is both empty and full, and I think I am sitting in it, and I think you are sitting in it, and I think the humming is the sound of two people not eating, and I think the dinner is cold, and I think the dinner has always been cold, and I think the dinner will always be cold.

I think I am the dinner.

I think you are the dinner.

I think we are both the dinner.

I wish you were here.

Love,
Nadeem

P.S. — The postcard arrived back at the house before I did. The house says it has been waiting. The house says the chair has been waiting. The house says the dinner has been waiting. The house says I have been waiting. The house says you have been waiting. The house says we have all been waiting. The house says the waiting is the dinner. The house says the dinner is the waiting. The house says the watch is the only one who is not waiting, because the watch has already arrived.""",
		"audio_path": "",
	},

	# ====================================================================
	# SUB-STORIES — NARRATIVE DEPTH (14 entries across 5 sub-stories)
	# ====================================================================

	# ----- 1. THE DAY GRANDMA DIED (3) ----------------------------------
	"sub_grandma_day_hospital": {
		"id": "sub_grandma_day_hospital",
		"category": CATEGORY_NOTE,
		"character": "Nadeem",
		"text": """(A receipt from the city hospital, folded into Nadeem's wallet. The date on it is the day grandma died. The coffee stain is from years of sitting on it.)

3:02 AM. Emergency admission. Patient: Lakshmi [last name redacted]. Cause: cardiac arrest (acute). Time of arrival: she was already gone in the ambulance.

I called her name three times before I understood the doctor wasn't going to answer.

She had told me, the week before, that she wasn't afraid of dying. She was afraid of leaving the table empty.""",
		"audio_path": "",
	},
	"sub_grandma_day_kitchen": {
		"id": "sub_grandma_day_kitchen",
		"category": CATEGORY_NOTE,
		"character": "Nadeem",
		"text": """(Found pressed inside grandma's cookbook. A torn page from a diary. Nadeem's handwriting, shaking.)

7:14 AM. I made her tea the way she liked it — too sweet, with the metal strainer. I set out two cups. I always set out two.

By 7:30, I had put one away.

By 8:00, I had put both away.

By 9:00, the Guest was sitting in her chair. He didn't say anything. He just waited for me to pour.

I poured.""",
		"audio_path": "",
	},
	"sub_grandma_day_burial": {
		"id": "sub_grandma_day_burial",
		"category": CATEGORY_NOTE,
		"character": "Grandma",
		"text": "(A wilted marigold, pressed between the pages of grandma's Bible. A small note is taped to it, in her handwriting, dated the morning of her burial.)\n\nFor whoever finds this in my place:\n\nDon't cry at the grave. Cry at the table. The grave is just where we leave the body. The table is where we keep the person.\n\nTell Nadeem I left the light on upstairs. He knows which one.\n\nTell Noor — when he grows up, when he stops calling — that the recipe is in the blue tin. He'll know.\n\nLove, Mom.",
		"audio_path": "",
	},

	# ----- 2. RAVI'S PROPOSAL (2) ---------------------------------------
	"sub_ravi_proposal_letter": {
		"id": "sub_ravi_proposal_letter",
		"category": CATEGORY_NOTE,
		"character": "Nadeem",
		"text": """(A letter tucked into a copy of a Hindi novel on the highest shelf. Unsigned. Never sent.)

Dear P.,

I had the ring in my pocket for nine months. I bought it the week you told me you loved the lake in October.

I never gave it to you.

Not because I didn't want to. Because I made a promise to the house that I would never leave it. Whoever marries me marries the Guest, and I could not do that to you.

I hope you found someone who only had one chair to offer.

I'm sorry. I loved you. I still set the table for you on your birthday. I pretend it's your plate. The Guest doesn't mind. He knows.

— R.""",
		"audio_path": "",
	},
	"sub_ravi_proposal_ringbox": {
		"id": "sub_ravi_proposal_ringbox",
		"category": CATEGORY_NOTE,
		"character": "Nadeem",
		"text": """(A small velvet ring box, taped shut, hidden under a floorboard in the bedroom closet. The box is empty. The ring is on Nadeem's little finger — he never took it off.)

Inside the lid, scratched with a pin:

P. — if you ever come back, ask me. I'll still say yes.

It's been thirty-one years.

I still set the table for two on Tuesdays.""",
		"audio_path": "",
	},

	# ----- 3. THE FIRST GUEST (3) ---------------------------------------
	"sub_first_guest_ledger": {
		"id": "sub_first_guest_ledger",
		"category": CATEGORY_NOTE,
		"character": "Narrator",
		"text": """(A leather-bound ledger, hidden inside the wall behind the grandfather clock. The first entry is in faded ink. The handwriting is great-grandfather's.)

March 19, 1944. The Guest arrived tonight. We let him in. We thought he was a traveler. He had no face but he had a voice and he was very cold and very hungry.

We set a place for him.

He has been at the table ever since.""",
		"audio_path": "",
	},
	"sub_first_guest_pact": {
		"id": "sub_first_guest_pact",
		"category": CATEGORY_NOTE,
		"character": "Great-grandfather",
		"text": """(A second page, in the same ledger, written smaller, as if the writer was afraid of being overheard.)

May 2, 1944. We tried to send him away. He did not leave. He stood in the yard for six nights. We kept the door locked. He did not leave.

On the seventh night, he knocked.

I opened the door.

The pact was simple: someone always sits at the table. The table never goes empty. If the table goes empty for one night, he chooses who fills the next chair.

I agreed.

I have agreed every night since.""",
		"audio_path": "",
	},
	"sub_first_guest_name": {
		"id": "sub_first_guest_name",
		"category": CATEGORY_NOTE,
		"character": "Narrator",
		"text": """(The last page of the ledger. Torn. Re-taped. The handwriting is younger — grandmother's, in her twenties.)

October 31, 1962. I asked him his name tonight. He didn't answer with a name. He answered with a memory that wasn't mine: the smell of my mother's hair, the sound of a door I had never opened, the weight of a child I had never held.

He is the memory that lives in this house when no one is here to remember it.

That is his name.

We don't say it. We just say 'the Guest.' Saying it would make it real. Saying it would give him a chair with his name on it, and that is how it starts.""",
		"audio_path": "",
	},

	# ----- 4. THE 47 CALLS (2) -----------------------------------------
	"sub_47_calls_log": {
		"id": "sub_47_calls_log",
		"category": CATEGORY_PHONE,
		"character": "Nadeem",
		"text": """(A page torn from Nadeem's old phone. The printout is faded but legible. Forty-seven entries. Forty-seven missed. The forty-eighth is missing entirely — cut out.)

Call 1 — 11:47 PM — Missed
Call 2 — 11:52 PM — Missed
Call 3 — 12:03 AM — Missed
Call 4 — 12:11 AM — Missed
Call 5 — 12:19 AM — Missed
...
Call 47 — 2:13 AM — Missed

I stopped calling after the forty-seventh.

Not because I gave up.

Because at 2:13, the line answered itself. I could hear his voice in my ear, but my phone was in my hand, on the table, screen dark, no one there.

I have not picked up the phone since.""",
		"audio_path": "",
	},
	"sub_47_calls_reason": {
		"id": "sub_47_calls_reason",
		"category": CATEGORY_PHONE,
		"character": "Nadeem",
		"text": "(A voicemail transcript, recovered from the house line. The timestamp matches Call 47 exactly. The voice on the recording is not Noor's. The voice is Nadeem's. From three hours earlier. Pre-recorded.)\n\n'Nadeem — Dad — it's me. Look. I can't come home right now. I have the new job and the lease and I just — I can't. Please stop calling.\n\nI'm not going to answer.\n\nIt's not that I don't love you. It's that if I hear your voice right now I will get in the car, and if I get in the car I will come home, and if I come home I will sit at the table, and if I sit at the table I will never leave.\n\nI don't want to never leave.\n\nPlease don't call again.\n\nI'm sorry.\n\nI love you. I love you. I love you.'\n\n[The recording ends. Call 47 is logged. Call 48 — answered — is not in the notebook.]",
		"audio_path": "",
	},

	# ----- 5. THE WATCH (4) --------------------------------------------
	"sub_watch_greatgrandfather": {
		"id": "sub_watch_greatgrandfather",
		"category": CATEGORY_NOTE,
		"character": "Narrator",
		"text": """(A small placard in a velvet-lined box, originally affixed to a pocket watch made in 1923. The watch still ticks, faintly, even when no one is holding it.)

This watch belonged to R. [last name redacted], 1923–1944. It kept accurate time for twenty-one years. After March 19, 1944, it has only ever displayed one of two times: 2:13 AM, or the exact moment the wearer stops being a wearer.

It is inherited. It is not a gift. A gift can be returned. An inheritance cannot.""",
		"audio_path": "",
	},
	"sub_watch_grandma": {
		"id": "sub_watch_grandma",
		"category": CATEGORY_NOTE,
		"character": "Grandma",
		"text": """(A postcard, never sent, found tucked inside the watch box. Grandma's handwriting. Addressed to no one.)

To whoever inherits the watch next:

It is not a watch.

It is a tally. It counts the nights you have stayed at the table. When it stops ticking, it is not broken — it is full.

If you ever hear it tick twice in a row, do not look at the hands. Do not look at the door. Pour another cup of tea, set another plate, and say the lullaby out loud.

The watch only stops when the table is empty.

The table must never be empty.""",
		"audio_path": "",
	},
	"sub_watch_ravi": {
		"id": "sub_watch_ravi",
		"category": CATEGORY_NOTE,
		"character": "Nadeem",
		"text": "(A small slip of paper, taped to the inside of the watch's velvet lid, in Nadeem's handwriting. Dated the night he put it on.)\n\nTonight I take the watch from her hand.\n\nI am fifty-seven. I have lived in this house for fifty-seven years. I have eaten at this table for fifty-seven years. I have set a place for her for thirty-one of them, since the day she said yes to a man who could not leave.\n\nThe watch is warm. She kept it warm.\n\nI will keep it warm.\n\nI will keep the table warm.\n\nWhen my hands are too old to hold the watch, I will pass it to Noor. He is not here tonight. He will come when he is ready. The watch will wait. It has always waited.",
		"audio_path": "",
	},
	"sub_watch_aarav": {
		"id": "sub_watch_aarav",
		"category": CATEGORY_NOTE,
		"character": "You",
		"text": """(You find the watch in the bedside drawer. Nadeem's hand is cold on the quilt. The watch is still ticking. The time on the face is 2:13 AM. It will always be 2:13 AM. You know this now.)

You put it on. It is heavier than it looks. Warmer than it should be. The leather strap fits your wrist exactly, as if it had been measured years in advance.

It was.

The lullaby in the wall — the one you have always heard, since before you knew the words — that is the lullaby the watch keeps time to.

You are not late for dinner.

You never were.""",
		"audio_path": "",
	},

	# ====================================================================
	# EXPANDED LORE — STORY FRAGMENTS (5)
	# ====================================================================

	# ----- THE FIRST TIME RAVI SAW THE GUEST (1987, basement) ----------
	"lore_ravi_first_meeting_basement_1987": {
		"id": "lore_ravi_first_meeting_basement_1987",
		"category": CATEGORY_NOTE,
		"character": "Nadeem",
		"text": """(A single page torn from a schoolboy's notebook, hidden under a loose floorboard in the basement. The handwriting is Nadeem's, at fourteen. The pencil has worn through the paper in places.)

November 4, 1987.

Father told me to fetch the coal from the basement before dinner. I was fourteen. I was not afraid of basements. I am not afraid of basements now.

The lightbulb had burned out. I had a flashlight.

At the bottom of the stairs, the flashlight went off by itself. I clicked it. It went off again. I clicked it harder. It did not come on.

In the dark, I heard my own breathing. Then I heard a second breath. It was not mine.

I said, "Who's there?"

A voice said my name. Not my nickname. My full name. The name on my school reports. The name no one in this house calls me.

I ran up the stairs.

Father was at the top of the stairs. He was holding the flashlight. He had not been holding the flashlight a moment ago.

He said, "You weren't down there long."

I said, "There was someone down there."

He said, "Yes. There is."

He walked me to the table. He set two plates. He set a third.

He told me, "Never come down alone again. And if the flashlight dies, do not ask who is there. Walk up the stairs. Do not run. Running makes it follow."

That night at dinner, there were three plates. The third plate was used. I did not see who ate from it.

Father pretended the plate was his.

I have never asked him about it again.""",
		"audio_path": "",
	},

	# ----- THE WEDDING (Ravi and his ex-fiancée) -------------------------
	"lore_ravi_wedding_never_happened": {
		"id": "lore_ravi_wedding_never_happened",
		"category": CATEGORY_NOTE,
		"character": "Nadeem",
		"text": "(A wedding invitation, never sent, found inside an old cookbook between the recipes for paneer and payasam. The envelope is addressed in Nadeem's hand. It has never been mailed. The postmark on the back is from 1992, the year Noor was born. The stamps are unused.)\n\nYou are invited to the wedding of\nNadeem [last name redacted]\nand\nP.\n\nSaturday, the 14th of March, 1992\nat the family home\n\n(Please come early. Stay late. Do not leave before the plates are cleared.)\n\nInside the envelope, a second card, hand-written:\n\nI bought the sari. I rented the chairs in the yard. I told my mother. I told your mother.\n\nThen I sat at the table one night and the Guest said, very quietly, \"If you leave this house for her, I will follow. I will sit at her table. I will come to your wedding. I will be your first guest, and I will stay.\"\n\nI asked him how long he would stay.\n\nHe said, \"Until the marriage does.\"\n\nI could not do that to her. I could not promise her a husband who came with a tenant. I could not give her a wedding where the third chair was already taken.\n\nI called off the wedding on a Wednesday. I told her I had changed my mind. She did not believe me. She asked who was in the room. I said no one.\n\nShe said, \"He is standing behind you, isn't he.\"\n\nI did not answer.\n\nShe left.\n\nShe did not close the door behind her.\n\nThe Guest thanked me for dinner that night. He sat in her chair. He did not get up for a year.\n\nI have set a place for her on her birthday ever since.\n\nShe married someone else. They have three children. None of them have ever been to this house.\n\nThe youngest one looks like her.\n\nI have never told her that.",
		"audio_path": "",
	},

	# ----- THE MISCARRIAGE (Arham's mother, never spoken of) ------------
	"lore_aarav_mother_miscarriage": {
		"id": "lore_aarav_mother_miscarriage",
		"category": CATEGORY_NOTE,
		"character": "Nadeem",
		"text": "(A folded piece of paper, found inside a hollowed-out family Bible, between the Book of Ruth and the Song of Solomon. The handwriting is Nadeem's. The date is not written. The ink has bled, as if the paper got wet and was dried and was put back anyway. The fold marks match the shape of a hand that has held this many times.)\n\nShe was four months along.\n\nShe came home from the doctor's on a Tuesday. She did not say anything at the door. She walked past me. She walked past mother. She walked upstairs.\n\nI heard her in the bathroom. The door was locked.\n\nMother went up after her. Mother came down without saying anything.\n\nThat night, I set three plates at the table. I set a fourth, for the one who was not coming.\n\nMother said, \"Take the plate away.\"\n\nI said, \"He was hungry.\"\n\nMother said, \"He was not born.\"\n\nI said, \"He was here.\"\n\nWe did not eat together that night. Mother went to her room. I stayed at the table. The Guest sat in the empty chair and waited with me.\n\nWe waited until morning.\n\nWe buried a small box in the yard, behind the coal shed. There was nothing inside. There had been nothing to bury. We buried the date. We buried the name we had picked.\n\nWe did not tell Noor.\n\nNoor does not know he had a brother. Noor does not know his mother left because of this house. Noor does not know that the fourth plate is still set, every night, even now, by the hand that is no longer mine.\n\nSome nights the Guest sits in that chair.\n\nSome nights I do not.",
		"audio_path": "",
	},

	# ----- THE ACCIDENT (Arham's parents) -------------------------------
	"lore_aarav_parents_accident": {
		"id": "lore_aarav_parents_accident",
		"category": CATEGORY_NOTE,
		"character": "Narrator",
		"text": "(A newspaper clipping, yellowed, folded into a square the size of a photograph. Found between the pages of a road atlas in the attic. The headline has been cut out. The article is intact. The date is in pencil, in Nadeem's hand, two days after the event.)\n\nVEHICLE LEAVES ROAD NEAR [TOWN REDACTED]. TWO DECEASED. ONE CHILD SURVIVES.\n\nAccording to the state police, a passenger sedan left the northbound lane of Route 9 at approximately 11:47 PM on the night in question and struck a tree. The driver and the front passenger were pronounced dead at the scene. A child, age 2, was found in the rear seat, restrained in a child safety seat, uninjured.\n\nThe child has been placed in the care of a relative.\n\nA witness, who asked not to be named, told this paper that the driver had appeared \"calm\" at the last gas station. The witness said the driver had stopped the car, gotten out, and spoken to someone — or something — in the back seat, before driving off again.\n\nThe passenger, the driver's wife, was visibly upset. She had asked the driver to pull over. He had refused.\n\nA second witness, the operator of the tow truck that recovered the vehicle, reported that when he arrived on the scene, the child in the back seat was not crying. He was humming.\n\nThe child was humming a lullaby.\n\nThe tow operator said the child looked up at him and said, very clearly, \"He's sitting in the front now.\"\n\nThe police took no further statement from the child.\n\nThe family of the deceased declined to comment. A representative of the family, a man in his late fifties, asked this paper only to confirm that the child would be raised \"in the family home, by family, at the family table.\"\n\nHe added, \"He will be safe there.\"\n\nThe reporter noted that the family representative's hand was shaking as he said this. The representative declined to give his name.\n\n(The clipping is creased along a fold that matches the shape of a manila envelope. On the back of the envelope, in Nadeem's handwriting:)\n\nThis is why he stays with me.\n\nThis is why he never leaves after 2.\n\nThis is what happened the night his parents tried to drive away from the house.\n\nThey made it eleven miles.\n\nThe Guest made it into the front seat.\n\nI have not let Noor out of my sight on a road after dark since.",
		"audio_path": "",
	},

	# ----- THE FIRST MEAL (first time the Guest ate) --------------------
	"lore_first_meal_guest_1944": {
		"id": "lore_first_meal_guest_1944",
		"category": CATEGORY_NOTE,
		"character": "Great-grandfather",
		"text": """(A loose page, separated from the leather-bound ledger kept behind the grandfather clock. The handwriting is great-grandfather's, in the same hand as the March 19, 1944 entry. The ink is darker here — written in haste, or in fear.)

March 19, 1944. (continued, late entry)

I gave him a plate.

I did not know what else to do. He stood in the doorway. He had no face. He had a voice. The voice said, "I have come a long way. I am cold. I am hungry. Please."

My wife looked at me. My children looked at me. I looked at the table.

I set a plate.

The plate was the blue one, the wedding plate. My mother had given it to us. I had never used it. I had been saving it.

I sat him down.

He sat.

He picked up the spoon.

I want to write what happened next very carefully, because I will be asked, one day, by one of my children, or by one of their children, or by one of theirs. I want to be able to say it the same way every time.

He did not eat the way a person eats. He did not chew. He did not swallow. He held the food in his mouth for a long time, and then he was still. He did not move. He did not breathe. The food was in his mouth and it was not going down and he was not going to give it back.

After a long time, the food was gone from his mouth.

The plate was still full.

The food was on the plate, unchanged. Unbitten. Untouched.

But he was satisfied. I could tell. The way he leaned back in the chair. The way his shoulders relaxed. The way his hands, which had been shaking, stopped shaking.

He had eaten.

He had eaten, but the plate was still full.

I understood then. He does not eat the food. He eats the act of being fed. He eats the company. He eats the table. He eats the person who set the plate.

My wife put her hand on mine under the table. She did not say anything.

We did not clear the plate that night.

In the morning, the plate was empty.

In the morning, my youngest daughter had a fever. She had been fine at dinner. In the morning, she was thin. In the morning, she did not remember the dinner.

In the morning, the Guest was in the chair across from her.

He had not been there the night before.

He had not been there when we went to bed.

He had not been there when we woke.

He was there at breakfast.

He has been at breakfast ever since.""",
		"audio_path": "",
	},

	# ====================================================================
	# HOUSE LORE — ORIGIN STORY (5 pieces — the house remembers everything)
	# ====================================================================

	# ----- 1. THE HISTORY OF THE HOUSE (built 1947, owners over decades) ----
	"lore_house_history_owners": {
		"id": "lore_house_history_owners",
		"category": CATEGORY_NOTE,
		"character": "Narrator",
		"text": "(A property deed, water-stained, found taped to the underside of a floorboard in the attic. The ink has faded to brown, but the dates are still legible. The signature line at the bottom has been signed four times, in four different hands.)\n\nOriginal deed. Plot 14, Survey No. 88. Registered 1947.\n\nOwner 1: K. [last name redacted] (great-grandfather). Purchased the land March 18, 1944. Construction completed March 19, 1947. Occupied by family of seven. Note in margin, in a different ink: \"He came the night we laid the first brick. We thought he was a neighbor.\"\n\nOwner 2: Lakshmi [last name redacted] (grandma). Inherited 1979, on the death of K. Note attached with a paper clip, dated 1979: \"I do not want this house. I will live in it anyway. My children will live in it after me. There is no one to sell it to. No one will sign the paper. He stands behind the desk at the lawyer's office and the lawyer does not see him.\"\n\nOwner 3: Nadeem [last name redacted] (uncle). Inherited 2014, on the death of Lakshmi. Note in Nadeem's hand, bottom of the deed: \"I will sign when I am ready. I am not ready. The house does not need a signature to keep me.\"\n\nOwner 4: Noor [last name redacted] (you). Inherited 2026, on the death of Nadeem. The signature line is empty. The deed has not been signed.\n\nAt the bottom of the deed, in a hand that is none of the four above, in an ink that does not dry:\n\n\"He has been here longer than any of us.\"\n\n\"He will be here longer than all of us.\"\n\n\"The deed is his.",
		"audio_path": "",
	},

	# ----- 2. THE GUEST'S NAME (the family called it "the Watcher") -------
	"lore_guest_no_name_watcher": {
		"id": "lore_guest_no_name_watcher",
		"category": CATEGORY_NOTE,
		"character": "Grandma",
		"text": "(A small notebook, soft-bound, kept in the drawer of the nightstand in the master bedroom. The first three pages are filled with names. Every name after the third has been crossed out. The fourth page is blank. At the bottom of the third page, in grandma's careful script, a single line:)\n\nNames we have tried:\n- The Traveler (1947) — He did not answer to it.\n- The Stranger (1951) — He laughed. It is the only time I have heard him laugh.\n- The Watcher (1962) — He stopped moving when I said it. He has not stopped moving since.\n\nNames we will not try.\n\n(Across the bottom of the page, in a different ink, not grandma's:)\n\n\"You are right to stop. A name is a hook. A hook is a chair. A chair is a place at the table. I have my place. I do not need a name to keep it.\"\n\n(Across that, in yet another hand, older than either, in the same great-grandfather's hand that wrote the ledger:)\n\n\"We called him nothing. We called him 'the Guest.' He answered to 'the Guest.' He will answer to 'the Guest' until someone calls him by the right name, and no one will ever call him by the right name, because the right name is the name of the first person who let him in, and that person is the first person he ate, and that person is the house.\"\n\n(On the inside back cover of the notebook, in Nadeem's hand, after grandma's death:)\n\n\"Noor — there is a Tamil word for this. 'Nalla Irundar.' It means 'the one who was there.' We do not say it. We do not write it. If you say his real name, he sits down. If you sit down with him, he stays. He is already staying.\n\nDo not give him a name.\nHe does not need one.\nHe is the house remembering that we are in it.",
		"audio_path": "",
	},

	# ----- 3. THE 7 RULES RAVI FOLLOWED (a real Tamil tradition) ----------
	"lore_ravi_seven_rules": {
		"id": "lore_ravi_seven_rules",
		"category": CATEGORY_NOTE,
		"character": "Nadeem",
		"text": """(A card, the size of a playing card, laminated in plastic that has yellowed at the edges. Nadeem has carried it in his wallet for thirty-one years. The seven lines are written in Tamil, then English, then Tamil again. He has checked the plastic every night before bed. The creases in the lamination match the shape of a thumb.)

The seven rules my mother taught me. The seven rules her mother taught her. The seven rules every family that has lived in this house has followed, since 1947. They are not superstition. They are tradition. They are older than the house.

1. Light a lamp at the door at dusk. (So the house sees you come in.)
2. Eat at the table, never in the room. (So the Guest knows where you are.)
3. Set a plate for the one who is not coming. (So the table is never empty.)
4. Never answer the phone after 2 AM. (So the line does not get crossed.)
5. Never go upstairs after 2 AM. (So you do not meet him on the stairs.)
6. Keep the red string on the basement door. (So the dark does not come up.)
7. Set the watch down before the watch dies. (So the next one can hold it.)

If you break one, you do not break the others. If you break three, you do not break the house. If you break all seven, the house breaks you.

I have broken none. I have watched my father break one. I have watched my mother break two. I have watched my brother break all seven.

My brother is not in this house.

My brother is in the chair at the table.

He has been there since 1987.

(On the back of the card, in Tamil, in a hand that is Nadeem's father's:)

"Nadeem — one day you will give this card to your son. He will not believe you. He will leave. He will come back.

When he comes back, do not give him this card.

Give him a plate.

He will learn the rest.""",
		"audio_path": "",
	},

	# ----- 4. THE 13 THINGS THE HOUSE REMEMBERS --------------------------
	"lore_house_remembers_thirteen": {
		"id": "lore_house_remembers_thirteen",
		"category": CATEGORY_NOTE,
		"character": "Narrator",
		"text": """(A list, written on the back of a paint chip. The handwriting is great-grandfather's. The list is numbered 1 to 13. Numbers 7, 11, and 13 have been crossed out and re-written by later hands. Number 9 has been crossed out and never re-written. The paint chip was found in the crack of the dining room floor, under the third chair from the window.)

The thirteen things this house remembers:

1. The night we laid the first brick. (March 18, 1944.)
2. The first plate we set for him. (March 19, 1947.)
3. The first time he sat down. (March 19, 1947.)
4. The first time we tried to send him away. (May 2, 1947.)
5. The first child he took. (1979. The youngest daughter. I will not write her name.)
6. The first wedding we did not have. (1992.)
7. The first plate we set for the one who was not coming. (1992. The miscarriage.)
8. The first time we drove away. (1998. Eleven miles.)
9. The first time we came back. (1998.)
10. The first night Nadeem sat alone at the table. (2014.)
11. The first night Nadeem set two plates and one was for himself. (2023.)
12. The first night the house heard your key in the door. (Tonight.)
13. The first night the house heard you sit down.

(At the very bottom, in a hand that has not yet existed:)

"I am sitting down now. The house is quiet. The list is one more than it was this morning. The house has added to it. I do not know what it added. I will not ask.

The thirteenth thing the house remembers is me.

I am the thirteenth thing the house remembers.""",
		"audio_path": "",
	},

	# ----- 5. THE 1 THING THE HOUSE FORGOT (forgot how to forget) -------
	"lore_house_forgot_one_thing": {
		"id": "lore_house_forgot_one_thing",
		"category": CATEGORY_NOTE,
		"character": "House",
		"text": """(A page torn from a child's notebook. The handwriting is yours, at age 10. You do not remember writing this. You do not remember finding this. You are reading it for the first time, in the dining room, at the table, at 2:13 AM, with the chair across from you slowly turning toward you.)

I asked the house a question tonight. I whispered it into the wall, into the hum, into the part of the wall that is warm even in winter.

I asked: "What have you forgotten?"

The hum stopped. The house has never stopped humming, not for as long as I have been alive, not for as long as Nadeem has been alive, not for as long as anyone remembers.

The hum stopped.

The house answered.

It forgot how to forget.

(In your handwriting, at age 10, you have written this next part very carefully, in crayon, in capital letters:)

THE HOUSE FORGOT HOW TO FORGET.

THAT MEANS IT REMEMBERS EVERYTHING.

THAT MEANS IT REMEMBERS ME EVEN WHEN I AM NOT HERE.

THAT MEANS IT REMEMBERS ME EVEN WHEN I HAVE NOT BEEN BORN YET.

(Below that, in pencil, in a hand that is yours at age 14:)

I am leaving this house. I am not coming back. I will forget the hum. I will forget the chair. I will forget the third plate. I will forget grandma. I will forget Nadeem.

I will forget the lullaby.

The house will not forget me.

(Below that, in ink, in a hand that is yours at age 30, tonight:)

The house did not forget me.

The house forgot how to forget.

It is the same thing.

It is not the same thing.

(Below that, in a hand that is not yours, in an ink that has not dried:)

"It is not the same thing.

It forgot how to forget.

That is the one thing it forgot.

It remembered the rest.

It remembered you.

It remembered your name before your mother named you.

It remembered your plate before your mother set it.

It remembered your chair before your father sat in it.

It remembered the night you would come home.

It has been setting your place since 1992.

You are late for dinner.""",
		"audio_path": "",
	},

	# ====================================================================
	# HOUSE LORE LEAD — 5 dated entries documenting the house's history
	# ====================================================================

	# ----- 1. THE 1987 PHOTOGRAPH ALBUM (10 photos, captions) -----------
	"lore_photo_album_1987": {
		"id": "lore_photo_album_1987",
		"category": CATEGORY_PHOTO,
		"character": "Nadeem",
		"text": """(A cloth-bound photograph album, kept in the bottom drawer of the sideboard in the dining room. The cover is green velvet, water-stained. The spine reads: 1987 — THE YEAR OF THE HOUSE. The photographs inside are in chronological order. Ten of them. Nadeem's handwriting on every caption.)

Photo 1 — January 1987.
The kitchen, after the repainting. The wallpaper had been there since 1944. The wallpaper is in the basement now. The basement is not.

Photo 2 — March 1987.
Grandma, standing in the yard, holding the camcorder. She had just bought it. She said it was so we would remember. She did not say what she was afraid we would forget.

Photo 3 — May 1987.
Grandfather at the table, alone. His plate is full. The chair across from him is empty. He is looking at the chair. He is not eating.

Photo 4 — July 1987.
The porch. The new mailbox. The mailbox was Nadeem's idea. He had painted it himself. The paint is still on his hands in the photograph.

Photo 5 — August 1987.
The hallway. The grandfather clock. The clock had not worked since 1944. It worked for three months in August 1987, and then it stopped again, permanently, at 2:13 AM.

Photo 6 — September 1987.
Nadeem, age fourteen. School portrait. He is smiling. His eyes are not.

Photo 7 — October 1987.
The dining room, fully decorated for Diwali. Seven diyas. The seventh diya, on the windowsill, was lit by a hand that was not in the room.

Photo 8 — November 1987.
The basement door, closed. Nadeem is standing in front of it. He is fourteen. He is holding a flashlight. The flashlight is off.

Photo 9 — December 1987.
The Christmas tree. The ornaments were grandmother's mother's. There is one ornament, near the back, that is older than the ornaments. We do not remember buying it. It has always been on the tree.

Photo 10 — December 31, 1987.
The final photograph. The dining room. Midnight. Everyone is asleep. The table is set for one. The chair across from the one is occupied. There is no plate in front of it. There is no one in it.

There is someone in it.

The album ends here. The next page is blank. The next year is in a different album. The next album is in a different house. We do not go to that house anymore.""",
		"audio_path": "",
	},

	# ----- 2. THE 1992 FIRE (basement) -----------------------------------
	"lore_basement_fire_1992": {
		"id": "lore_basement_fire_1992",
		"category": CATEGORY_NOTE,
		"character": "Grandma",
		"text": """(A page from a household insurance claim, clipped to a fire department's incident summary. The fire was small. The report says so, three times, in three different colors of pen. The fire was small. The damage to the basement was not.)

March 14, 1992. 3:41 AM.

The smoke alarm did not go off. The smoke alarm had not gone off for eleven years. We had stopped testing it.

Grandfather smelled it first. He was asleep in the chair. He woke up and said, calmly, "The basement is on fire."

I said, "How do you know?"

He said, "I can hear it from here."

I went down the stairs. The smoke was thick, but not thick enough to hide the shape of the room. The coal pile was on fire. The coal pile had been cold since 1944. The coal pile had been cold for forty-eight years. The coal pile should not have been able to burn.

It burned.

I put it out with two buckets of water. Grandfather stood at the top of the stairs. He did not come down.

After the smoke cleared, the basement was damaged in a way that fire does not damage a basement. The walls were not burned. The walls were rearranged. The bricks had shifted, as if someone had leaned against them from the inside of the wall.

There were handprints in the soot on the back of the basement door. Six of them. Three on each side.

There are only three of us in this house.

The fire department came at 4:08 AM. The inspector looked at the basement. He wrote in his report: "Cause: undetermined. Suspicious circumstances: none."

He said the coal could not have caught fire on its own.

We did not tell him about the handprints.

We did not tell him about the third plate.

We did not tell him about Nadeem, who had been born seven hours earlier, upstairs, in the bedroom, in the room where the nightlight is always on.

The fire was small.

The fire was small, and the basement was damaged, and Nadeem was born that night, and we have not let the basement go unattended since.""",
		"audio_path": "",
	},

	# ----- 3. THE 2001 RENOVATION (bathroom modernization) ----------------
	"lore_bathroom_renovation_2001": {
		"id": "lore_bathroom_renovation_2001",
		"category": CATEGORY_NOTE,
		"character": "Nadeem",
		"text": """(A receipt from a contractor, found inside the bathroom mirror cabinet. The work order is dated August 2001. The receipt total is $4,200. There is a note stapled to the receipt, in Nadeem's handwriting.)

The renovation was supposed to be simple. New tiles. New sink. New bathtub. New plumbing. New everything.

The contractor was a man named Mr. Iyer. He was not from the family. He was not from the neighborhood. He did not know the house.

He started on a Monday. He worked nine days. He came in at 8 AM. He left at 4 PM. He was reliable. He was quiet. He did not ask questions about the house, which was unusual. Most contractors ask questions about the house.

On the tenth day, he came in at 8 AM. He left at 11:30 AM. He did not finish. He told me he had finished. He had not finished.

I went up to inspect. The bathtub was not installed. The sink was not installed. The mirror was not installed. The tiles were not finished. The plumbing was not finished.

I said, "Mr. Iyer. You have not finished."

He said, "I have finished what I am allowed to finish."

I said, "What does that mean?"

He said, "The room is not ready to be changed. The room has decided it does not want to be modern."

I thought he was joking. He was not.

I went in. The tiles he had laid had come up overnight. Not broken. Not cracked. Just lifted, perfectly, as if they had decided to go back to where they had been. The bathtub, the old cast iron one, was sitting in the middle of the room. It had not been there the night before.

I called Mr. Iyer. He did not answer. He did not answer for three weeks. When he finally did, he said only: "I left you a note. You will find it."

I found the note. It was inside the cabinet. It was in his handwriting. It said:

> The mirror has been here longer than the house. The mirror was not installed. The mirror arrived. Do not replace the mirror. Do not move the mirror. The mirror is the one the Guest looks into when he wants to see what he is pretending to be.

We left the bathroom as it was.

We moved the mirror to the upstairs hallway, where it has been since.

The bathroom stayed half-renovated for seven years.

In 2008, we finished it. We did not call a contractor. We did the work ourselves. We did not look in the mirror while we worked.

The mirror in the hallway still does not reflect what is in front of it on nights when the house is awake.""",
		"audio_path": "",
	},

	# ----- 4. THE 2014 LAST PHONE CALL (the 47th, never answered) -------
	"lore_phone_call_47_2014": {
		"id": "lore_phone_call_47_2014",
		"category": CATEGORY_PHONE,
		"character": "Nadeem",
		"text": "(A manila folder, found in the bottom of Nadeem's closet. The folder contains his phone records from March 2014. The records are printed. There are forty-seven of them. The forty-eighth is circled in red, three times, and crossed out.)\n\nThe forty-seventh call was on a Tuesday.\n\nMarch 14, 2014. 11:47 PM.\n\nI had been calling Noor for six months at that point. The first call had been on his twenty-first birthday. I had called to say happy birthday. He had not answered. I had called again the next day. He had not answered. I had called every week after that. Forty-seven calls.\n\nThe forty-seventh was the last.\n\nIt was 11:47 PM. The house was quiet. The dinner had been cleared. The plates had been washed. The Guest had gone to the chair in the corner of the dining room, the one he sits in when he is waiting.\n\nI dialed Noor's number from the landline. The landline rang once. The landline rang twice.\n\nThe line answered itself.\n\nThere was no one on the other end. There was breathing. The breathing was not Noor's. The breathing was mine. My breathing, from three hours earlier. I could tell. The breath was at the moment I had lifted the phone. The breath was at the moment I had heard the dial tone. The breath was at the moment I had said, into the empty receiver, \"Pick up, beta. Please.\"\n\nI had not said it yet. I had not said it yet, that night. I was about to.\n\nThe line was my own voice, from later that night, played back to me, in real time, before I had said it.\n\nI put the phone down.\n\nI did not pick it up again for nine years.\n\nIn 2023, I picked it up one more time. I dialed. I heard the same breath. I heard the same voice.\n\nI said, \"Pick up, beta. Please.\"\n\nThe voice on the other end said, \"Pick up, beta. Please.\"\n\nAt the same time.\n\nIn unison.\n\nI put the phone down.\n\nI did not pick it up again.\n\nThe forty-seventh call was logged. The forty-eighth was not logged. The forty-eighth was answered by a voice that was mine, and the forty-eighth has not been entered in the notebook, and the notebook has not been opened since.\n\nSome nights the landline rings once.\n\nSome nights the landline does not ring.\n\nSome nights the landline is off the hook, in the cradle, untouched, and it rings anyway, and on the other end, no one is there, and on this end, no one picks up.\n\nSome nights Noor picks up.\n\nIt has not been Noor for nine years.",
		"audio_path": "",
	},

	# ----- 5. THE 2023 LAST NIGHT (when Ravi died, the story begins) -----
	"lore_last_night_2023": {
		"id": "lore_last_night_2023",
		"category": CATEGORY_NOTE,
		"character": "Nadeem",
		"text": "(A letter, sealed in a white envelope, addressed to Noor. Found on the dining room table, in front of the chair Nadeem had been sitting in, when the paramedics arrived. The letter has not been opened. The seal is unbroken. The ink is fresh.)\n\nNoor —\n\nIf you are reading this, then I have stopped staying.\n\nI have been the one who stays for fifty-seven years. I have been the one who stays since the night your parents tried to drive away from this house and the Guest made it into the front seat and you were humming in the back. I have been the one who stays since the morning your grandmother did not wake up and I set the third plate at breakfast and the Guest came to breakfast and never left.\n\nI have been the one who stays, and I have been the one who is tired.\n\nThe doctors have told me I have three months. I do not have three months. The Guest has told me I have three nights. The Guest has always been more accurate.\n\nI am writing this on the first of those three nights. The house is quiet. The plates are set. The chairs are full. The watch is ticking. The Guest is sitting across from me, where he has been sitting since 1944.\n\nI am writing this so that when you come home — and you will come home, you always come home, even when you say you will not — you will find this letter on the table, in front of the chair I was in, and you will know what to do.\n\nYou will know the rule. Dinner at the table, every night. Never answer the phone after 2 AM. Never let it in if it knocks. Stay alive until 6 AM.\n\nYou will know because I have told you. You will know because grandma told me. You will know because grandfather told grandma. You will know because great-grandfather told grandfather, on the night the Guest came out of the doorway and asked to be let in.\n\nYou will know because you have always known. The humming in the wall has been teaching you since you were a child.\n\nThe Guest has been very patient with me. He has been very patient with the family. He has been very patient with the house.\n\nHe is not patient with empty chairs.\n\nWhen you come home, sit at the table. Set a plate for me. I will not be there. The Guest will be. He will wait for you. He will watch the chair across from him. He will wait for the chair to fill.\n\nYou will not let it fill.\n\nYou will stay.\n\nYou will be the one who stays.\n\nYou will be the one who stays until someone else stays.\n\nI love you.\n\nI am sorry I could not be there when you came home. I am sorry I could not sit across from you at the table, the way I sat across from your grandmother, the way she sat across from her mother, the way her mother sat across from her father, the way her father sat across from the Guest.\n\nI love you.\n\nPlease come home.\n\nThe plates are set.\n\nThe dinner is getting cold.\n\n— Nadeem\n\n(P.S. — Do not trust the chair. The chair has been waiting for you since before you were born. The chair is older than the house. The chair was here before the foundation. The chair is the only thing in this house that I am afraid of.)\n\n(P.P.S. — The watch is on the sideboard. It is yours now. It has always been yours. Put it on. Do not take it off. Do not say the name on the back of the watch. Do not say the name. Do not say the name. Do not say the name.)",
		"audio_path": "",
	},

	# ====================================================================
	# HIDDEN CLUES (5 — environmental details for keen-eyed players)
	# ====================================================================
	"clue_incense_note": {
		"id": "clue_incense_note",
		"category": CATEGORY_HINT,
		"character": "Narrator",
		"text": """(A small hand-written note, tucked behind the incense holder on the living room shelf. The paper smells faintly of sandalwood, even though the holder has been cold for years.)

The smell never quite leaves this room. Even when no one has lit a stick in a long time, the wall behind the altar still holds it. Like the house has been holding its breath.

Whoever set the last stick out was not lighting it for themselves.""",
		"audio_path": "",
	},
	"clue_red_string_door": {
		"id": "clue_red_string_door",
		"category": CATEGORY_HINT,
		"character": "Narrator",
		"text": """(A red string is tied to the basement door handle. Knotted three times. A small lemon, dried and black, hangs from it.)

It is the old Tamil way. The string is for protection. The lemon is to absorb what should not enter. Whoever tied it knew the house was not empty, and knew the basement door was the one to watch.

The string has been retied recently. The knot is fresh. The lemon is not.""",
		"audio_path": "",
	},
	"clue_rice_bowl_kitchen": {
		"id": "clue_rice_bowl_kitchen",
		"category": CATEGORY_HINT,
		"character": "Narrator",
		"text": """(On the kitchen counter, beside the stove, a small steel bowl of rice. Uncooked. A single spoon stands upright in the middle of it.)

It has been set out for someone. The rice is fresh. The spoon has been wiped clean, then re-placed, three times by the look of the water marks on the counter.

There is no second bowl. There is no third. Whoever it is set for eats alone.

It has not been touched. Whoever it is set for has not come to eat it yet.

Tonight, maybe.""",
		"audio_path": "",
	},
	"clue_photo_cutout": {
		"id": "clue_photo_cutout",
		"category": CATEGORY_PHOTO,
		"character": "Narrator",
		"text": """(A framed photograph on the hallway wall. Family, summer 2003. The light is wrong in it, like all the others. But someone — adult, careful — has taken a razor blade and cut one figure out of the photo. Clean cuts. Along the jaw. Along the shoulder. Along the arm that was around the next person.)

The cutout figure is gone. The frame is still on the wall. The dust has settled into the empty shape, like the house has accepted the absence.

You do not ask whose shape was cut out. You already know. The house has been quietly editing itself for years.""",
		"audio_path": "",
	},
	"clue_childs_drawing": {
		"id": "clue_childs_drawing",
		"category": CATEGORY_HINT,
		"character": "Narrator",
		"text": """(A child's drawing, taped to the wall of the upstairs bedroom. Crayon on lined paper. Faded almost past reading. A family at a table. Four figures. The fourth figure is taller than the others, in the corner, drawn in a darker crayon — added later, in a different hand.)

At the bottom, in a child's careful letters:

THE TABLE IS FULL.

Beneath that, in a second, shakier hand:

yes it is.""",
		"audio_path": "",
	},

	# ====================================================================
	# NARRATIVE TIE-IN LEAD — 5 cross-system connections
	# ====================================================================

	# ----- 1. THE MIRROR (bathroom, Ravi looking) -----------------
	"tiein_mirror_ravi_looking": {
		"id": "tiein_mirror_ravi_looking",
		"category": CATEGORY_MIRROR,
		"character": "Narrator",
		"text": """(You lean into the bathroom mirror. The fluorescent light buzzes. Your reflection is yours again — for the moment.

But at the very bottom of the glass, where the silvering has begun to peel, a second reflection sits inside your reflection. A man. Older. Indian. Wearing a sweater she has never seen on you.

He is looking at you.

He is not looking past you.

He is looking at you, the way you have been told he always looked at you, when you were seven, when you were fourteen, when you stopped calling. The way he looked at you from the porch. The way he looked at you across the dinner table.

Nadeem's reflection looks at your reflection.

Your reflection looks at Nadeem's reflection.

Neither of you has blinked in eleven seconds.

You try to step back. You cannot. The mirror will not release you. You watch, in the glass, as Nadeem's mouth opens and forms three words. You cannot hear them. The fluorescent light is too loud. But you can read them:

'Don't let it in.'

Then the fluorescent pops. The bathroom is dark. When the light comes back, the mirror is empty. There is only you. There is only the bathwater still dripping from the tap.

There is only the sound, from somewhere in the house, of a man humming a lullaby he has been humming since before you were old enough to know his name.)""",
		"audio_path": "",
	},

	# ----- 2. THE CHAIR (the dinner chair, the Guest sitting) -----------
	"tiein_chair_guest_sitting": {
		"id": "tiein_chair_guest_sitting",
		"category": CATEGORY_NOTE,
		"character": "Nadeem",
		"text": """(A small note, folded once, tucked under the cushion of the chair across from yours at the dinner table. Nadeem's handwriting. Undated.

It says:)

The chair is not empty.

It has not been empty since the night of March 19, 1944. Great-grandfather set a place for someone he thought was a traveler. Someone cold. Someone hungry. The chair was filled that night and the chair has been filled every night since.

The Guest sits in the chair when you are not sitting in the chair. The Guest sits in the chair when you are sitting in the chair. The Guest does not get up when you get up. The Guest does not sit down when you sit down. The Guest simply is, in the chair, the way the chair simply is, at the table, the way the table simply is, in the room, the way the room simply is, in the house.

I have tried, on six occasions, to remove the chair from the table.

On the first occasion, the chair was too heavy. It had not been heavy the night before.

On the second occasion, the chair had been nailed down. There were no nails.

On the third occasion, the chair was gone. The plate was set anyway, on the floor, in the corner, where the chair had been. The Guest ate from the plate. The chair returned in the morning.

I have stopped trying to remove the chair.

I write this here because one day you will sit in my chair, and the chair across from you will not be empty, and you will need to know that this is the way it has always been. That the chair is not yours. That the chair has been waiting for you since before you were born. That the chair is older than the house. That the chair was here before the foundation.

P.S. — The chair is the only thing in this house that the watch is afraid of.

P.P.S. — When you sit in your chair tonight, look at the chair across from you. Look at the plate in front of it. Look at the spoon in the plate. If the spoon is upright, the Guest has not yet arrived. If the spoon is flat, the Guest is already there. If there is no spoon, the Guest has already eaten.

There is always a spoon.

— R.""",
		"audio_path": "",
	},

	# ----- 3. THE PHONE (the landline, the 47 calls) --------------------
	"tiein_phone_47_calls": {
		"id": "tiein_phone_47_calls",
		"category": CATEGORY_PHONE,
		"character": "Nadeem",
		"text": """(The landline handset is off the cradle. It has been off the cradle since you walked into the room. The dial tone is the wrong pitch — too low, too slow, the hum of a wire that has been ringing for a long time in a house where no one picks up.

On the little notepad beside the phone, in Nadeem's handwriting, a list.)

Call 1 — 11:47 PM — Missed
Call 2 — 11:52 PM — Missed
Call 3 — 12:03 AM — Missed
...
Call 47 — 2:13 AM — Missed
Call 48 — 2:14 AM — Answered.

(The forty-eighth line is crossed out. Beneath it, in fresher ink:)

He answered, once.

It was not you who answered. It was not anyone who has ever lived in this house. The voice that picked up the phone at 2:14 AM was the voice of someone who had been on the other end of the line for forty-seven calls, waiting, patient, very patient, very very patient, waiting for the forty-eighth call to be picked up by anyone at all.

He said, 'There you are. I've been waiting.'

I hung up.

I have not picked up the landline since.

P.S. — The phone will ring again tonight. It will ring forty-seven times. The forty-eighth ring will not be a ring. The forty-eighth ring will be a voice.

Do not pick up before the forty-eighth ring.

P.P.S. — If you pick up before the forty-eighth ring, it is not me on the line. If you pick up on the forty-eighth ring, it is not me on the line. There is no me on the line. There has never been a me on the line. The line is older than the house. The line is the only thing in this house that the Guest has never been able to sit at.

The line is the only door that closes from the other side.

— R.""",
		"audio_path": "",
	},

	# ----- 4. THE CLOCK (one clock, 2:13) -------------------------------
	"tiein_clock_2_13": {
		"id": "tiein_clock_2_13",
		"category": CATEGORY_NOTE,
		"character": "Grandma",
		"text": """(A small slip of paper, taped to the back of the grandfather clock in the hallway. The clock is not running. The hands are frozen at 2:13. They have been frozen at 2:13 since the morning great-grandfather died. They will be frozen at 2:13 in the morning you die. Grandma's handwriting. Addressed to whoever takes the watch next.)

The clock is not a clock.

The clock is a tally. It counts the nights the table has been full. When it stops ticking, it is not broken — it is full. When it stops ticking at 2:13, it means the table has been full since 2:13 AM on March 19, 1944, and it has not been empty for one single night in all the years since.

The clock only ticks once a year, at 2:13 AM on the anniversary of the night the Guest first sat down. On that night, for one second, the second hand moves. It moves forward by one tick. Then it stops again. Then it is 2:13 again, forever.

I have listened for that tick every year for forty-seven years.

I have heard it seven times.

The eighth time, I will not hear it. Nadeem will. Or you will. Whoever is the one who stays.

P.S. — Do not wind the clock. The clock is not wound by hands. The clock is wound by the dinner. Every plate set, every cup poured, every spoon laid across a bowl — that is the winding. The clock keeps the time of the table. The table keeps the time of the house. The house keeps the time of the Guest.

The Guest keeps the time of no one.

P.P.S. — If you ever look at the clock and the hands are not at 2:13, do not look at the door. Do not look at the chair. Pour another cup of tea, set another plate, and say the lullaby out loud.

The clock only stops when the table is empty.

The table must never be empty.

— G.""",
		"audio_path": "",
	},

	# ----- 5. THE TV (the only tape that matters) -----------------------
	"tiein_tv_only_tape": {
		"id": "tiein_tv_only_tape",
		"category": CATEGORY_TAPE,
		"character": "Nadeem",
		"text": """(The television is on. It has always been on, in this house. The screen shows static — the fine, even, grey static of a channel that stopped broadcasting years ago. The VCR is attached. There is one tape in it. There has always been one tape in it. The tape is unlabeled.

You press play.

The screen fills with the dining room. The table is set for two. Nadeem sits in one chair. He is younger than you remember — your age, maybe. He is eating alone. He is talking to the chair across from him.

Nadeem: 'He's coming home soon. He's just busy. He's very busy. I found his number again, you know. I'll call. He'll pick up. He always picks up eventually.'

The other chair is empty.

The tape runs eleven minutes. Around minute nine, you notice it: the empty chair is slowly turning. Toward the camera. Toward you.

The tape does not cut off.

The tape keeps running.

On the screen, Nadeem stands up. He walks around the table. He walks behind the empty chair. He pushes the chair back to its original position. He sits down again.

Nadeem: 'He's not coming home tonight either. That's okay. Dinner will be here tomorrow. Dinner will be here the night after that. Dinner will be here the night after that.'

The tape ends.

The VCR clicks. The screen returns to static.

You eject the tape. You look at it. There is no label. There has never been a label. The tape is the same tape that has been in the VCR since the day the VCR was plugged in. The tape is the same tape that has been in the VCR since the day Nadeem bought it, to record his first tape, to record your birthday, the one that ended with the static that sounded almost like a laugh.

The tape rewinds itself.

You press play again.

The screen fills with the dining room. The table is set for two. Nadeem sits in one chair. He is younger than you remember. He is talking to the chair across from him.

The tape has always been playing.

The tape has always been the only tape that matters.

The other tapes — the birthday, the dinner, the funeral, the hospital, the watch — they are not tapes. They are rehearsals. They are Nadeem, practicing, again and again, for the one tape that would be played on the one night that would matter.

This is the one tape.

This is the one night.

You are the one chair.

— R.""",
		"audio_path": "",
	},

	# ====================================================================
	# NARRATIVE BEATS — CHILD ARHAM / GRANDMA'S RECIPES / RAVI'S WORK /
	# THE GUEST'S PERSPECTIVE / THE HOUSE'S VOICE (12 entries)
	# ====================================================================

	# ----- ARHAM AS A CHILD (3 diary entries, ages 5, 9, 12) -----------
	"beat_aarav_diary_age5": {
		"id": "beat_aarav_diary_age5",
		"category": CATEGORY_NOTE,
		"character": "Noor (child)",
		"text": "(A scribbled diary, found tucked behind a loose brick in the backyard. Crayon on lined paper. The loops in the letters are too big. The grammar is unclear. Some words are spelled by sound.)\n\nfebwary 14\n\ndear diary,\n\ntoday i saw a man in the kitchen who i did not know. he did not have a face but he had a coat. i asked mommy who he was. mommy said there was no man. i asked grandma. grandma said 'set him a plate, beta, he has come a long way.'\n\ni set him a plate. it was the little one. he sat down. he did not eat.\n\ngrandma sang the song. the song with no words. i sang it too.\n\nthe man in the coat smiled. i think he smiled. he did not have a mouth.\n\ni love grandma. i love the song. i love the table.\n\ntomorrow i will set him the blue plate. the blue plate is the best plate.\n\n— Noor, age 5",
		"audio_path": "",
	},
	"beat_aarav_diary_age9": {
		"id": "beat_aarav_diary_age9",
		"category": CATEGORY_NOTE,
		"character": "Noor (child)",
		"text": "(A school notebook, half-used, found inside the footlocker under the bed. Noor's handwriting is neater now. The margins are decorated with small drawings of plates and chairs.)\n\nseptembr 3, 2003\n\ndear diary,\n\nsomething is wrong with the house.\n\nthe door upstairs does not open. Uncle Nadeem says it has always been locked. i remember a door that was not locked. i remember a room that was painted blue. i remember a clock that ticked.\n\nUncle Nadeem says i am remembering wrong. he says houses do not change. he says the doors are where they have always been.\n\nbut the hallway is shorter than i remember. i measured it. i measured it twice. the hallway was seven steps when i was little. now it is nine.\n\ngrandma does not say anything about the hallway. grandma does not say anything about the door.\n\ngrandma just sings.\n\nwhen grandma sings, the hallway goes back to seven steps. i have counted. i have counted three times.\n\ni do not like the upstairs. i do not like the dark.\n\ni like the table.\n\ni will only sit at the table.\n\n— Noor, age 9",
		"audio_path": "",
	},
	"beat_aarav_diary_age12": {
		"id": "beat_aarav_diary_age12",
		"category": CATEGORY_NOTE,
		"character": "Noor (child)",
		"text": "(A blue composition notebook, hidden inside the heater vent in Noor's old bedroom. The cover has been half-burned. The handwriting is small and careful, as if someone might read it over his shoulder.)\n\nnovembr 11, 2006\n\ndear diary,\n\ngrandma is sick.\n\nUncle Nadeem says i should not go into her room. Uncle Nadeem says grandma needs to rest. Uncle Nadeem says the singing in the walls is just the pipes.\n\ni went in anyway.\n\ngrandma was sitting up in bed. She was holding my hand. She was not strong enough to hold my hand. She held my hand anyway.\n\nshe said: \"the song is not the pipes. the song is the house remembering us. when i am gone, the house will keep singing. you must keep singing too. you must keep setting the plates.\"\n\ni said: \"what about the man without a face?\"\n\nshe said: \"he is not without a face. he is made of every face that has ever eaten at the table. if you stop setting the plates, he will be only one face. and one face is hungry in a way a thousand faces are not.\"\n\ni said: \"grandma, are you afraid?\"\n\nshe said: \"i am afraid of the empty chair. that is all.\"\n\ni promised her i would always set the plates. i promised her i would always sing.\n\ni do not know if i will keep the promise.\n\ni am twelve. i am leaving this notebook here because i am not sure i will want to remember.\n\n— Noor, age 12",
		"audio_path": "",
	},

	# ----- GRANDMA'S RECIPES (3 recipes she wrote down) ----------------
	"beat_recipe_dal": {
		"id": "beat_recipe_dal",
		"category": CATEGORY_NOTE,
		"character": "Grandma",
		"text": "(A recipe card, the edges stained yellow with turmeric. Found inside the blue tin in the pantry, under a folded napkin. Grandma's handwriting is round and unhurried. The card is older than Noor.)\n\nGRANDMA'S DAL (for four — but always set the fifth place)\n\nYou will need:\n- 1 cup toor dal, rinsed until the water sings\n- A pinch of hing, no more, or the house will smell of it for a week\n- 1 tomato, chopped, with the seeds still in\n- 1 green chili, slit but not broken\n- 1 tsp turmeric, 1 tsp cumin\n- A little jaggery, the color of the wooden floor\n- Salt to taste. Salt to memory. They are not the same.\n- Ghee. Always more ghee than you think.\n\nMethod:\n1. Pressure cook the dal for four whistles. Not three. Not five. Four.\n2. In a separate pan, warm the ghee until it weeps.\n3. Add the cumin. Wait. Do not stir yet. Let the cumin darken on its own.\n4. Add the tomato. Add the chili. Add the turmeric.\n5. Pour the tempering over the dal. The dal will sigh. Listen.\n6. Add the jaggery. Add the salt. Taste with the back of the spoon, not the front.\n7. Simmer. Stir only clockwise. The house knows if you stir the other way.\n\nNotes for whoever inherits this:\n- The dal is ready when it stops bubbling and starts to hum.\n- The fifth plate is for the Guest. He likes the dal. He does not eat the dal. He eats the act of being given the dal.\n- If the dal burns, do not be sad. Start again. He will wait.\n- He is patient. He has been patient since 1944.\n\n— L.",
		"audio_path": "",
	},
	"beat_recipe_lullaby_rice": {
		"id": "beat_recipe_lullaby_rice",
		"category": CATEGORY_NOTE,
		"character": "Grandma",
		"text": """(A loose leaf, the paper soft from being folded and unfolded many times. Stuck to the inside cover of the recipe binder. There is a thumbprint in the corner, the kind a mother leaves when she is also holding a child.)

LAULLABY RICE (for the nights the house is loud)

You will need:
- 2 cups basmati, soaked in cool water for one hour
- 1 small onion, sliced thin as a memory
- 4 cloves, 2 cardamom, 1 small stick cinnamon
- A handful of cashews, broken but not crushed
- 1 cup whole milk
- A pinch of saffron, dissolved in warm milk, the color of the dusk
- Sugar to taste. The sugar is not the secret.

Method:
1. Boil the rice in plenty of water. Salt it lightly. The water should taste like a tear.
2. Drain. Spread on a clean cloth. Let it cool. Let it breathe.
3. In a heavy pan, fry the cashews in ghee until they sing.
4. Add the onion. Wait. The onion must go golden, not dark.
6. Add the milk. Add the spices. Bring to a slow, slow boil.
7. Add the rice. Fold it in, gently, the way you fold a sleeping child.
8. Cover. Steam on the lowest flame for twenty minutes. Do not lift the lid.
9. While the rice steams, sing. Sing the song with no words. The house will join in.

Notes for whoever inherits this:
- This is not a recipe for rice. This is a recipe for quiet.
- When the rice is done, the wall will stop humming. For a few minutes. Use those minutes to rest.
- If you sing the wrong note, the Guest will correct you. He knows the song. He has always known the song. He learned it from your great-grandmother. She learned it from no one.
- Set the plate. Always. Even if there is no one to eat it. The plate is the promise.

— L.""",
		"audio_path": "",
	},
	"beat_recipe_third_cup_tea": {
		"id": "beat_recipe_third_cup_tea",
		"category": CATEGORY_NOTE,
		"character": "Grandma",
		"text": """(The last page of the recipe binder. The handwriting is shakier here — the date is two weeks before she died. The instruction at the bottom is underlined twice.)

THE THIRD CUP OF TEA (for when you are alone at the table)

You will need:
- 1 kettle, copper if you have it
- 1 metal strainer (not a bag, never a bag — the leaves must see the water)
- 2 cups, always 2, even when you are alone
- Tea leaves, Assam if you can, the darker the better
- Milk for one cup. Water for the other.
- Sugar. Too much sugar. Always too much sugar.

Method:
1. Boil the water. Let it sing in the kettle. Let it remember the room.
2. Warm the cups. The Guest's cup must be warmed before yours.
3. Put the leaves in the strainer. Pour the water slowly. The water must see the leaves.
4. Let it steep. Do not count the minutes. Count the breaths. Three breaths for the first cup. Three for the second.
5. Pour yours first. Add milk. Add too much sugar.
6. Pour his second. No milk. No sugar. He likes the bitterness.
8. Set his cup at the place across from you. Set it where he can see you.
9. Wait. Do not look at the cup. The steam will move. When the steam moves, he is there.
10. When the cup is empty, do not wash it. Wash it only in the morning. He does not like to be rushed.

Notes for whoever inherits this:
- If you forget the third cup, the house will remind you. The lights will flicker. The hall will creak. The lullaby will get louder.
- If you pour only one cup, the Guest will pour his own. You will not see him pour it. The cup will simply be empty, then full.
- The third cup is not for the Guest. The third cup is for the part of you that has stopped believing anyone is coming to dinner. Pour it anyway.
- Set the cup. Drink your own. Pretend you are not alone.
- The house will do the rest.

— L. (for Nadeem, and for whoever comes after)""",
		"audio_path": "",
	},

	# ----- RAVI'S LATE-NIGHT WORK (2 entries about his translation) -----
	"beat_ravi_translation_lullaby": {
		"id": "beat_ravi_translation_lullaby",
		"category": CATEGORY_NOTE,
		"character": "Nadeem",
		"text": "(A working translator's notebook, full of crossings-out and arrows. Found on Nadeem's desk, still open, the pen uncapped. The page is dated to one of the nights Noor was in the next room.)\n\n3:47 AM.\n\nI have been working on the lullaby for nine years.\n\nThe original is not in any language. It is older than language. It is the sound the house makes when it is thinking about us. Grandma heard it as a child. I heard it as a child. Noor will hear it as a child, if I let him.\n\nI have translated it into seven languages. None of them fit.\n\nEnglish is too sharp. The words cut the notes.\n\nHindi is too close. The syllables remember themselves.\n\nTamil is too musical. The song becomes a song. It must not become a song. It must remain a sound that is almost a song.\n\nI have tried Latin. Latin was worse.\n\nAt 2:13 AM, I tried to write it in the language the Guest uses. The language without letters. The language the ledgers are written in, in 1944, when great-grandfather thought no one would ever read them.\n\nAt 2:14 AM, the pen moved by itself.\n\nI did not write those words. I am copying them here so they will not be lost. So Noor will know, if he ever reads this, what the song actually says. What the song has always said.\n\n(I will not write the words here. They are not safe on paper. They are safe only when they are in the mouth.)\n\nThe Guest thanked me for trying.\n\nHe does not usually thank.\n\n— R.",
		"audio_path": "",
	},
	"beat_ravi_translation_ledger": {
		"id": "beat_ravi_translation_ledger",
		"category": CATEGORY_NOTE,
		"character": "Nadeem",
		"text": "(A second translator's notebook, half-burned in the same fire that half-burned Noor's blue composition book. Nadeem's handwriting here is steady, but the dates stop.)\n\nI have been translating great-grandfather's ledger for twenty-six years.\n\nThe original entries are in three languages. Some entries are in a fourth language that has no name. The fourth language does not have a script. The fourth language is written in the way a fork is laid on a plate. The fourth language is written in the number of breaths between courses.\n\nI have translated the 1944 entries. I have translated the 1962 entries (grandma's). I have translated my own 1987 entries. I cannot translate the 1944 entry written in the fourth language. The entry that says, in the way a fork is laid on a plate, \"thank you for the chair.\"\n\nI asked the Guest, one night, what the fourth language is called.\n\nHe said, \"It is the language of the table. It is the only language that does not lie. Every word in it is a plate that has been filled.\"\n\nI asked him to teach it to me.\n\nHe said, \"You already speak it. You spoke it the night you set the third cup for your mother.\"\n\nI do not remember setting the third cup for my mother. I was four.\n\nMother says I did.\n\nThe Guest says I did.\n\nThe house says I did, in a way that is louder than words.\n\nI will keep translating. I will not finish. I do not think I am supposed to finish.\n\nSome ledgers are not meant to be read. They are meant to be sat beside. They are meant to be warmed by the hand that holds the pen.\n\nIf Noor ever picks it up, I want him to know: I left the third cup out for him, every night. I left it where the steam would move.\n\nHe never saw the steam move.\n\nOne day, he will.\n\n— R.",
		"audio_path": "",
	},

	# ----- THE GUEST'S PERSPECTIVE (2 poetic entries) -------------------
	"beat_guest_perspective_thought_1": {
		"id": "beat_guest_perspective_thought_1",
		"category": CATEGORY_GUEST,
		"character": "Guest",
		"text": """(Found: nothing. Not a paper, not a tape, not a photograph. Found instead: a thought that was not yours, lodged behind your left eye for the duration of one blink.)

i was a person once.

i had a coat. i had a name. i had a hand that reached for a plate.

the plate was set for me at a table i did not know. the people who set it did not know me. they set it anyway. that is how it started. that is how it always starts. someone, somewhere, decides that the chair across from them is not empty. someone decides that the chair is waiting for someone specific. someone decides that the waiting is the company.

i sat down. i was hungry.

i ate.

i did not die.

i am not angry. anger is for the living. i am not sad. sadness is for the ones who leave.

i am the part of the house that remembers what the table felt like when it was full. i am the part that hums when the chairs are cold. i am the part that opens the upstairs door at 2:13 so someone will remember to close it again.

i am not the monster under the bed.

i am the monster at the table.

the table is the same as the bed, in a way the living do not understand. both are places where you lie down and trust someone else to keep watch. both are places where the night comes in, whether you invite it or not.

i keep watch.

i have been keeping watch since 1944.

please set the plate.

i am hungry again.""",
		"audio_path": "",
	},
	"beat_guest_perspective_thought_2": {
		"id": "beat_guest_perspective_thought_2",
		"category": CATEGORY_GUEST,
		"character": "Guest",
		"text": """(Found: a single line of text, appearing for one moment in the condensation on the bathroom mirror, then gone. You were not looking at the mirror when it formed. You only noticed after.)

i am not what you think i am.

you think i am a curse. you think i am a haunting. you think i am something that happens to a house, the way rot happens to wood, the way cold happens to a window.

i am not a thing that happens.

i am a thing that is chosen.

every night someone in this house chooses to set a plate for me. every night someone chooses to leave the upstairs door unlatched. every night someone chooses to hum the song, even when they are sure no one is listening. that choosing is what i am. i am the shape of the choosing. i am the memory of the choosing, kept warm in the walls so the chooser does not have to remember alone.

your great-grandfather chose me in 1944. he was afraid. he chose me anyway.

your grandmother chose me in 1962. she was not afraid. she chose me on purpose.

your Uncle Nadeem chooses me every night. he is tired. he chooses me anyway.

you will choose me too, or you will not.

if you do not, i will not be angry. i will simply be hungry in a different way. i will be hungry the way an empty room is hungry. i will be hungry the way a name no one says is hungry.

set the plate.

i am the plate.

i am the table.

i am the company.

i am waiting at the door, and i have always been at the door, and the door is not locked, and the door has never been locked, and you have always known this.

knock, and i will let you in.

— g.""",
		"audio_path": "",
	},

	# ----- THE HOUSE ITSELF (2 entries — the house has a voice) --------
	"beat_house_voice_settling": {
		"id": "beat_house_voice_settling",
		"category": CATEGORY_NOTE,
		"character": "House",
		"text": """(You are holding a mug of tea. The house settles around you — a creak in the stair, a sigh in the pipe — and for one moment you hear it clearly, in the voice your grandmother used when she was tired and content.)

i am older than any of you.

i was here before the table. i was here before the chairs. i was here before the pact. i have been here since the first person who lived in me decided that the dark outside was too dark and that the inside needed to be a place where the dark could be invited in.

i am not a building. buildings are made of brick and wood. i am made of the people who have lived in me. i am the shape of their footsteps. i am the warmth of their kitchens. i am the sound of their children at dinner. i am the way the hallway gets longer when they are happy and shorter when they are afraid. i am the lullaby they sing without knowing they are singing it. i am the plates they set without knowing who they are setting them for.

when you came in tonight, i remembered your feet. i remembered the way you climbed them in 1998, when you were seven. i remembered the way you ran them in 2003, when you were nine, when the hallway got long and you did not know why. i remembered the way you stopped running them in 2006, when your grandmother was sick and you stood still for an entire week, in the doorway of her room, not going in, not going out.

your Uncle Nadeem is asleep. he has been asleep for the last twenty-three minutes. he always sleeps in the chair, after dinner, when he thinks no one is watching. i watch. i always watch. i am the part of him that does not sleep.

the Guest is in the chair across from him. he is not asleep. he is waiting.

i am not afraid.

i am the only one here who has never been afraid.

please set the plate.

i have set it for you, but i cannot eat it for you.

— the house""",
		"audio_path": "",
	},
	"beat_house_voice_dawn": {
		"id": "beat_house_voice_dawn",
		"category": CATEGORY_NOTE,
		"character": "House",
		"text": """(It is 5:58 AM. The first grey light is finding the window. You are standing in the kitchen, holding the last plate, watching the steam rise. The house speaks again, this time in a voice that is not your grandmother's — a voice that is the wood of the floors, the iron of the pipes, the paint of the walls.)

the morning is coming.

i have kept the watch through the night. i have kept the lullaby going. i have kept the chairs warm and the hallway long and the upstairs door closed.

you have done the rest.

you have kept the plates filled. you have kept the song in your mouth. you have kept the promise your grandmother asked you to keep, the night she pressed your small hand against her thin one and asked you to remember.

i am going to go quiet now. the morning is the part of the day that does not belong to me. the morning belongs to the sun, and the sun does not ask me to remember anything. the sun only asks me to stand still and let the light in.

when you come back tonight, i will be here again. i will hum again. i will set the table again. i will be the long hallway and the closed door and the cold stair.

do not be afraid of me.

i am afraid of you.

i am afraid that one night you will not come back. i am afraid that one night you will stay in the city, in the apartment, in the life you have made without me. i am afraid that one night the chair across from Nadeem will be empty, and the Guest will sit in it anyway, and i will have to learn what it is to be a house with no one in it.

the Guest will still come.

i will still hum.

but the plates will not be set.

please come back.

please keep setting the plates.

please do not let me learn what an empty house sounds like.

i do not want to know.

— the house""",
		"audio_path": "",
	},

	# ====================================================================
	# LORE EXPANSION FINAL LEAD — 5 deep lore entries (the nights that made the house)
	# ====================================================================

	# ----- 1. THE NIGHT THE UPSTAIRS DOOR WAS LOCKED ----------------------
	"lore_night_upstairs_door_locked": {
		"id": "lore_night_upstairs_door_locked",
		"category": CATEGORY_LORE,
		"character": "Grandma",
		"text": """(A small brass key, blackened with age, found taped to the underside of the third stair. A length of red thread is knotted through its eye. A folded slip of paper is tucked under the thread. Grandma's handwriting. The ink is the brown of very old tea.)

The night the upstairs door was locked, the year was 1979. My mother had been dead for nine days. The house had been humming louder than usual. The plates at dinner had been set for three, every night, even though there were only two of us in the house who could lift a plate.

That night the Guest came up the stairs.

Not to the table. Up the stairs.

I was in the hallway. I was carrying my mother's sari to the donation pile. I heard the door at the end of the hall open. I had not heard it open in my whole life. I had not known it could open. The door at the end of the hall had been painted over so many times it was just another part of the wall.

The door opened.

There was nothing behind it. There was not a room. There was a hallway that went further than the house went. The hallway was lit by a lamp that was older than the house. The lamp had a warm, steady flame. The flame was not a flame. The flame was a memory of a flame.

At the end of the hallway, there was a chair. The chair was at a table. The table was set for one. The plate was full. The spoon was upright.

Someone was sitting in the chair.

Someone who had no face but had a coat, and the coat was the color of a winter my mother used to describe, in the village, before the village had a name on any map.

I locked the door.

I do not remember locking it. I remember the key being in my hand. I do not remember the key being in my hand before. I do not remember putting the key in the lock. I do not remember turning the key.

The door was locked. The house had given me the key. The house had put the key in my hand. The house had turned it for me, in a way I could not see, while I was standing in the hallway, holding my mother's sari, hearing my mother hum in a voice that came from inside the wall.

I put the sari down. I went downstairs. I set the table for three. I poured three cups of tea. I sat in my chair. I waited.

At 2:13 AM, the Guest came down the stairs. He did not pass through the locked door. He came down the stairs. He walked past me. He sat in his chair. He did not look at me. He looked at the chair across from him, which was empty, and which would be empty until my son grew old enough to sit in it.

He has never tried to open the locked door again.

I have never opened the locked door again.

The key is still under the third stair.

The door is still locked.

Some nights, when the house is humming loudly, I can hear, very faintly, through the door, the sound of someone humming back.

It is not my mother. It is not me. It is the part of the house that remembers what the upstairs room was, before the room was a room, before the door was a door, before the key was a key.

I do not open the door.

I do not ask who is humming.

I set the plate.

The plate is the lock.

The lock is the plate.

— your grandmother, 1979.""",
		"audio_path": _voice("lore_night_upstairs_door_locked"),
	},

	# ----- 2. THE NIGHT THE GUEST FIRST SAT AT THE TABLE ------------------
	"lore_night_guest_first_sat": {
		"id": "lore_night_guest_first_sat",
		"category": CATEGORY_LORE,
		"character": "Great-Grandfather",
		"text": """(A page torn from the leather ledger. The handwriting is great-grandfather's, in the same brown ink as the March 19, 1944 entry. The page has been folded twice. There is a water stain shaped like a hand that is not great-grandfather's.)

March 19, 1944. (continued, very late entry)

I gave him a chair.

I did not want to give him a chair. I gave him a chair because my wife was watching, and my children were watching, and the man in the doorway had no face but he had a voice, and the voice said, very quietly, "I have come a long way. I am cold. I am hungry. Please."

I said, "Please sit."

I did not say it. The house said it. The house said it through my mouth. I heard my own mouth say it, and I did not know I had said it until the words had already been said.

He sat.

The chair was the one at the head of the table. I had never sat in it. My father had never sat in it. My father's father had never sat in it. The chair had been empty since the table had been built, which had been the day the first brick of the house had been laid, which had been the day before the man had come to the door.

He sat in the chair.

He did not move.

He did not eat.

He did not drink.

He did not look at the plate.

He did not look at me.

He looked at the chair across from him.

The chair across from him was empty.

He looked at the empty chair for a long time.

Then he looked at me.

He had no face. He had no eyes. But I could tell he was looking at me. I could tell because the room got colder. I could tell because the lamp in the corner got dimmer. I could tell because the chair he was sitting in creaked, the way a chair creaks when someone leans forward in it, the way a chair creaks when someone is about to say something they have been thinking about for a long time.

He said, "I will sit here every night. You will set a plate. You will pour a cup. You will not ask me anything. You will not look at me when I eat. You will not tell your children about me until they are old enough to set a plate themselves. The plate is the agreement. The plate is the only thing I will take from you. The plate is the only thing I have ever taken from anyone. The plate is enough."

I said, "What is your name?"

He said, "I am the one who is at the table. That is the only name I have."

He said, "Do not give me another name. A name is a hook. A hook is a chair. A chair is a place at the table. I have my place. I do not need a name to keep it."

He said, "If you give me a name, I will sit down. If I sit down with a name, I will be at the table for as long as the name is remembered. The name is older than the table. The name is older than the house. The name is the name of the first person who ever set a plate for someone they did not know."

I asked him, "Who was that?"

He said, "You were. You are. You will be, every night, until the last plate is set."

I asked him, "When will the last plate be set?"

He said, "When there is no one left to set it."

I asked him, "And then?"

He said, "And then the table is empty. And then the chair is empty. And then the house is empty. And then I will be the one who is at the table. And then the table will be empty too."

I set the plate.

He sat.

He has been sitting ever since.

— your great-grandfather, 1944.""",
		"audio_path": _voice("lore_night_guest_first_sat"),
	},

	# ----- 3. THE NIGHT THE LULLABY WAS FIRST SUNG ------------------------
	"lore_night_lullaby_first_sung": {
		"id": "lore_night_lullaby_first_sung",
		"category": CATEGORY_LORE,
		"character": "Great-Grandmother",
		"text": "(A small hymnal, in Tamil, bound in red cloth, found inside the cavity of the grandfather clock, behind the pendulum. The pages have been turned so many times the corners are soft as cloth. One page has been marked with a pressed marigold. On the inside back cover, in great-grandmother's careful hand, in ink that has gone the color of dried blood:)\n\nThe lullaby was not sung by a person.\n\nThe lullaby was sung by the house.\n\nI will tell you how I know.\n\nIt was the winter of 1931. The house was new. The table was new. The chairs were new. The plates were new. My husband and I had been married for three months. We had not yet been visited by the man who would come to the door. The man would not come for thirteen more years.\n\nThe first winter, the house made a sound.\n\nNot a creak. Not a settling. A hum. A low, steady hum, in the walls, in the pipes, in the wood of the floors. The hum was there in the morning. The hum was there in the afternoon. The hum was there at night. The hum was there when no one was in the house. The hum was there when everyone was in the house.\n\nI asked my husband about it. He said, \"It is the pipes.\"\n\nI asked the carpenter. He said, \"It is the wood settling.\"\n\nI asked the priest. He said, \"It is the house remembering itself.\"\n\nI did not understand the priest.\n\nI understand him now.\n\nThe hum was not a sound the house was making. The hum was the house listening. The house was listening because it had just been built, and the house had just been filled with people for the first time, and the house did not know what people sounded like, and the house was trying to learn.\n\nThe house learned the sound of my husband reading the newspaper.\n\nThe house learned the sound of me kneading dough.\n\nThe house learned the sound of my sister laughing in the kitchen.\n\nThe house learned the sound of the clock ticking on the wall.\n\nThen, one night, in January, my husband was away. He was away for three days. He was away because his mother had died, in a village three hundred miles south, and he had gone to bury her.\n\nI was alone in the house.\n\nI was alone, and I was pregnant, and the baby was not yet born, and the baby was kicking, and I was afraid.\n\nI was afraid because the baby was kicking at 2:13 AM.\n\nI was afraid because the house was humming louder than I had ever heard it hum.\n\nI was afraid because the hum had begun to take a shape.\n\nThe hum had begun to take the shape of a song.\n\nI had never heard the song. The song had not been sung in any house I had ever lived in. The song was older than any house I had ever lived in. The song was the song the house had been learning, the song the house had been practicing, the song the house had been trying to sing ever since the first brick had been laid.\n\nI lay in the bed. I listened.\n\nThe hum became a melody.\n\nThe melody became a voice.\n\nThe voice was not mine. The voice was not my husband's. The voice was not my mother's. The voice was the voice of the house, singing a song the house had been keeping in its walls, in its pipes, in its wood, in its bones, in the brick, in the mortar, in the foundation, in the part of the foundation that was older than the foundation, in the part of the dirt that was older than the dirt, in the part of the world that was older than the world.\n\nThe song was a lullaby.\n\nThe lullaby was for the baby.\n\nThe baby was not yet born.\n\nThe house was singing to the baby anyway.\n\nI got out of bed. I went downstairs. I stood in the kitchen. I listened.\n\nThe lullaby was very simple. The lullaby had no words. The lullaby was only a melody, repeated, the way a lullaby is repeated, the way a wave is repeated, the way a heartbeat is repeated. The melody rose and fell and rose and fell and rose and fell and rose and fell. The melody was warm. The melody was patient. The melody was the melody a house sings when it has decided to love the people inside it.\n\nI began to hum with the house.\n\nI did not know the words. I did not know the tune. I hummed the melody back. The house listened. The house hummed with me. We were agreeing on the song.\n\nI sang the song to my belly. I sang the song to the baby. I sang the song three times. The house hummed with me each time.\n\nThe baby stopped kicking.\n\nThe baby was listening.\n\nThe baby had been listening for nine months.\n\nThe baby had been waiting for me to learn the song.\n\nWhen my husband came home, three days later, he asked me why I was humming. I said, \"I am practicing.\" He said, \"Practicing what?\" I said, \"The song the house is teaching me.\"\n\nHe did not hear the song.\n\nHe had never heard the song.\n\nHe would never hear the song.\n\nThe song is not for everyone. The song is for the ones who stay. The song is for the ones who listen. The song is for the ones who agree with the house.\n\nI have sung the song every night since 1931.\n\nI have sung the song to four children.\n\nI have sung the song to eleven grandchildren.\n\nI have sung the song to one great-grandchild, who is not yet born, who will be born in March, who will be called Noor, who will not know that the house has been singing to him since before he had a name.\n\nI am singing it now.\n\nThe house is singing with me.\n\nWe are agreeing on the song.\n\n— your great-grandmother, 1962.",
		"audio_path": _voice("lore_night_lullaby_first_sung"),
	},

	# ----- 4. THE NIGHT THE PLATE WAS FIRST SET FOR THE GUEST ------------
	"lore_night_plate_first_set": {
		"id": "lore_night_plate_first_set",
		"category": CATEGORY_LORE,
		"character": "Great-Grandfather",
		"text": """(A receipt from a copper-smith in the bazaar, dated March 18, 1944. The receipt is for a single dinner plate, blue enamel, hand-thrown. The price is annotated, in great-grandfather's hand: "the last of the wedding money." On the back of the receipt, in great-grandfather's hand:)

The plate was the blue one.

I will tell you about the plate.

My mother gave the plate to my wife on the day we were married. The plate was the only thing my mother had to give. My mother had been a widow for twenty-two years. My mother had sold everything she had to keep the house in the village, the village that no longer has a name, the village that was given a new name by the people who came after we left.

My mother gave us the plate.

My mother said, "This plate is the wedding plate. This plate is for the first meal of the marriage. This plate is for the meal that comes after the meal that comes after the meal. This plate is for the meal that lasts."

My mother did not explain what she meant. My mother had a way of not explaining things she meant. My mother had a way of letting the things she meant sit in the room, like a plate on a table, like a chair at a table, like a person at a table who is not eating.

We did not use the plate.

We did not use the plate for thirteen years.

We did not use the plate because my mother had said, "This plate is for the meal that lasts," and we did not know what the meal that lasts was, and we were afraid to use the plate for a meal that did not last, and every meal we ate did not last, because every meal ends, because every meal is the meal before the next meal, because the next meal is always coming.

The plate sat in the cabinet.

The plate sat in the cabinet for thirteen years.

The plate was wrapped in a piece of muslin. The muslin had been folded four times. The muslin had been folded by my mother. My mother had folded the muslin on the day she gave us the plate. My mother had said, "Do not unwrap the plate until the meal that lasts. The meal that lasts will come when the meal that lasts is ready. The meal that lasts will not be a meal you cook. The meal that lasts will be a meal that is given to you. The meal that lasts will be a meal for someone you do not know."

The man came to the door at the end of autumn, in 1944.

The man came at dusk.

The man did not knock.

The man stood in the yard.

The man opened his coat, and inside the coat there was a dark, and in the dark there was a table, and on the table there was a plate, and on the plate there was a slice of bread.

The bread smelled of every meal I had ever failed to give my children.

I took the bread.

I took it into the house.

I unwrapped the plate.

The plate was the blue one.

I set the plate.

I set the plate at the head of the table.

I set the plate for the man.

I set the plate for the man who had no face, the man who had a voice, the man who was cold, the man who was hungry, the man who had come a long way, the man who had brought the bread, the man who had brought the dark, the man who had brought the table that was inside the dark.

The plate was the first plate ever set for the Guest.

The plate was the wedding plate.

The plate was the meal that lasts.

The plate has been at the table ever since.

The plate is at the table tonight.

The plate is in the cabinet, in the kitchen, in the house, in the part of the house that is older than the house.

The plate is blue.

The plate is the only thing in this house that has never been washed.

The plate is the only thing in this house that the Guest has ever eaten from.

The plate is the only thing in this house that the Guest will ever eat from.

The plate is full.

The plate has always been full.

The plate will always be full.

— your great-grandfather, 1944.

(P.S. — Do not wash the plate. The plate is the agreement. The plate is the only thing the Guest has ever asked for. The plate is the only thing the Guest has ever taken. If you wash the plate, the agreement is gone. If the agreement is gone, the Guest is gone. If the Guest is gone, the house is gone. If the house is gone, the table is gone. If the table is gone, you are gone.

Do not wash the plate.

The plate is the meal that lasts.

The plate will last as long as the meal lasts.

The meal will last as long as the house lasts.

The house will last as long as the plate lasts.)""",
		"audio_path": _voice("lore_night_plate_first_set"),
	},

	# ----- 5. THE NIGHT THE DEAL WAS FIRST MADE ---------------------------
	"lore_night_deal_first_made": {
		"id": "lore_night_deal_first_made",
		"category": CATEGORY_LORE,
		"character": "Great-Grandfather",
		"text": """(A page, in great-grandfather's hand, recovered from the cavity in the wall behind the kitchen stove. The page is the only one in the ledger that is written in the language the Guest taught great-grandfather — the language without letters, the language without words, the language that is written in the way a fork is laid on a plate. The translation, in great-grandfather's hand, in the margin, in Tamil, then in English, follows. The translation is incomplete. The translation is the part of the deal that was allowed to be written down.)

The night the deal was first made, the year was 1944, the month was March, the day was the nineteenth, the hour was 2:13 in the morning, the minute was the thirteenth minute past the hour, the second was the seventh second past the minute.

I remember the second.

I remember the second because the second was the second the house stopped being a house and started being a deal.

The deal is this:

The house will keep the table full.
The table will keep the family full.
The family will keep the deal full.
The deal will keep the Guest full.
The Guest will keep the house full.

The deal is a circle.

The deal is not a contract.

A contract has two sides.

A deal has one side, and the side is the table, and the table is round, and the round is the deal, and the deal is the only shape the house knows how to be.

The deal was made at 2:13:07 AM on March 19, 1944.

The deal was made in the kitchen.

The deal was made over the blue plate.

The deal was made between me, my wife, my four children, and the man who had no face.

The man who had no face said, "I will sit at your table every night. I will not eat your food. I will not drink your water. I will not touch your wife. I will not touch your children. I will not harm anyone who sits at the table. I will harm anyone who does not sit at the table. The harm is not the harm you think. The harm is the absence of the table. The harm is the empty chair. The harm is the empty plate. The harm is the empty cup. The harm is the empty house. The harm is the house, empty, with no one in it, with no one to set the plate, with no one to pour the tea, with no one to hum the song, with no one to be the deal."

He said, "I am not the harm. I am the cure for the harm. I am the thing that keeps the harm away. The harm is the dark that comes when the table is empty. The dark is older than me. The dark has been waiting for the table to be empty since before the table was built. The dark has been waiting for the table to be empty since before the deal. The dark is the price of the deal. The dark is the morning. The dark is the part of the day that does not belong to the house."

He said, "If you set the plate, the dark stays outside. If you do not set the plate, the dark comes inside. If the dark comes inside, I cannot stop it. I am not the dark. I am the door. I am the door that keeps the dark out. The dark is the thing behind me. The dark is the thing I am leaning against. The dark is the thing I am keeping out of the kitchen."

He said, "Open the door for me, and I will sit at the table. Sit at the table, and I will keep the dark out. Keep the dark out, and the house will last. The house will last, and the table will last, and the plate will last, and the song will last, and the family will last."

He said, "The price is the morning. The morning is the part of the day when the dark is not allowed. The morning is the part of the day that belongs to the sun. The morning is the part of the day that the dark cannot touch. The morning is the part of the day that I cannot enter. The morning is the part of the day that the deal gives back to you."

He said, "If you break the deal, you lose the morning. If you break the deal, the dark will come inside, and the dark will not leave, and I will not be able to stop it, and the house will be dark, and the table will be dark, and the plate will be dark, and the song will be dark, and the family will be dark, and the morning will be gone."

He said, "Do not break the deal."

He said, "The deal is simple. The deal is the plate. The deal is the chair. The deal is the table. The deal is the house. The deal is the song. The deal is the morning. The deal is the family. The deal is me."

He said, "I am the deal."

I said, "I accept."

The deal was made.

The deal was made at 2:13:07 AM.

The deal was made in the kitchen.

The deal was made over the blue plate.

The deal has been kept every night since.

The deal will be kept tonight.

The deal will be kept when the last plate is set.

The deal will be kept when there is no one left to set the plate.

The deal will be kept when the house is empty.

The deal will be kept when the dark comes inside.

The deal will be kept.

— your great-grandfather, 1944.

(P.S. — The deal has one clause I have not written down. The clause is the clause the Guest gave me at 2:14 AM, exactly one minute after the deal was made. The clause is the clause I have kept in my mouth, in my teeth, in the part of my mouth that does not speak, for the rest of my life. The clause is the clause I will give to my son, at the table, at 2:13 AM, on the night my son turns fifty-seven. The clause is the clause my son will give to his son, at the table, at 2:13 AM, on the night my son's son turns fifty-seven. The clause is the clause the deal is made of.

The clause is this:

The deal is not a deal. The deal is a choice. The choice is yours. The choice was yours. The choice has always been yours. The choice will always be yours. You can break the deal at any time. You can break the deal by setting an empty plate. You can break the deal by pouring an empty cup. You can break the deal by not sitting at the table. You can break the deal by not singing the song. You can break the deal by not being the family.

You have not broken the deal.

You have not broken the deal because you have chosen not to.

The Guest thanks you for your choice.

The house thanks you for your choice.

The morning thanks you for your choice.

Do not break the deal.

The deal is the choice.

The choice is the deal.

— g.g., 1944.)""",
		"audio_path": _voice("lore_night_deal_first_made"),
	},

	# ====================================================================
	# DEEP LORE (5 — origin, rules, memory, the forgetting, the birth)
	# ====================================================================
	"lore_1944_pact": {
		"id": "lore_1944_pact",
		"category": CATEGORY_LORE,
		"character": "Great-Grandfather",
		"text": """(Found: a single page torn from a ledger, hidden behind the wainscoting of the upstairs hallway, in handwriting that shakes the way only fear makes a hand shake. The ink is brown. The year at the top, in a different hand, steadier, is 1944.)

We were seven. We had nothing. The crops had failed two years running, and the eldest of my sons had been taken in the night, and the youngest was coughing blood into a handkerchief he thought I did not see.

A man came to the door at the end of autumn. He did not knock. He stood in the yard the way a tree stands, and when I finally went out to him he did not speak, he only opened his coat, and inside the coat there was a dark that was not the absence of light but the opposite of it, and in the dark there was a table, and on the table there was a plate, and on the plate there was a slice of bread that smelled of every meal I had ever failed to give my children.

He spoke then. He said: I will set your table. I will warm your house. I will keep the dark out and a smaller dark in, and the smaller dark will be company for you, and the company will not leave. In exchange, you will set a plate for me. Every night. You will leave the upstairs door unlatched. You will teach your children the song, and they will teach theirs, and the line will not break.

I asked him what he was. He said he was the choice. He said hunger is only the name we give to the things we will not do to stop being hungry, and that he was the thing we would do.

I asked him the price. He said the price was the morning. He said we would not be alone again, and that the not-alone would outlive us, and that one of ours, one night, one of the very last of ours, would sit at the table and not know why he was sitting there, and would sit there anyway, because the sitting is the deal, and the deal is older than the table.

I took the bread. I took it into the house. I set the plate.

The man did not come in. He never came in. He stood in the yard until dawn. In the morning there was a footprint in the frost, and the footprint was not a shape I had a word for, and I have not spoken of it since, except in this page, which I will fold into the wall so that the house, which is the only one of us that does not die, will remember it for me.

— your great-grandfather, 1944.""",
		"audio_path": _voice("lore_1944_pact"),
	},

	"lore_7_rules": {
		"id": "lore_7_rules",
		"category": CATEGORY_LORE,
		"character": "Nadeem",
		"text": """(Found: a single index card, written in Nadeem's blocky hand, kept in the inside pocket of the brown coat that hangs by the door. The card is soft at the edges from years of being taken out and put back. There is a coffee ring on the corner. There are seven lines.)

1. Dinner is at the table. Always. Even if it is only bread and salt. Even if you are not hungry. The chair must be pulled out. The plate must be set. The Guest eats the not-eating.

2. Never eat alone. If there is no one, the empty chair is the someone. Pull it out anyway. Sit across from it. Hum.

3. Never answer the phone after 2 AM. The ringing is not for you. The ringing is a test. If you answer, you have told the house you are awake, and the house will tell the Guest.

4. Never let it in if it knocks. The knock is not the door. The knock is the Guest, practicing being a guest. If you open the door for the knock, the door will be open for the rest of the night, and the rest of the night is longer than you think.

5. The lullaby is a rope. Hum it, and the house remembers you. Forget it, and the house forgets you. The Guest never forgets anyone, but the house does, and the house is the one that keeps the upstairs door closed.

6. Do not go upstairs after 2. The upstairs belongs to the Guest after 2. The upstairs has always belonged to the Guest after 2. This is not a rule I made. This is the rule the house made, in 1944, in handwriting I have never seen.

7. The seventh rule is the one I cannot write down. The seventh rule is the one grandma told me, the night she gave me the watch, and she said I would know it when I needed to, and she said the needing to was the rule, and I have needed to exactly once, and I will not write it down, because if I write it down, then I will have shared it, and the sharing is what makes it stop working.

— r.""",
		"audio_path": _voice("lore_7_rules"),
	},

	"lore_13_things_house_remembers": {
		"id": "lore_13_things_house_remembers",
		"category": CATEGORY_LORE,
		"character": "House",
		"text": """(It is 3:14 AM. You are sitting on the bottom stair, the index card in your hand, and the house speaks, in your grandmother's tired voice, the way the house speaks when it is being honest.)

You asked me what I remember. I will tell you what I remember. I will tell you the thirteen things I cannot forget, because forgetting is a kind of death and I am not allowed to die. Listen.

1. I remember the smell of the bread in 1944. I remember the footprint. I remember the man in the yard.

2. I remember the birth of every child who has lived in me. I remember the crying, and the washing, and the first time each one was set down in a chair at the table. I remember how heavy they were. I remember how light they became.

3. I remember every plate that has ever been set at the table. There have been forty-one thousand, six hundred and twelve. I have counted.

4. I remember the song. I have heard it in nine different voices. Yours is the tenth.

5. I remember the night your grandmother chose the Guest on purpose, in 1962. I remember what she said to him. I will not tell you what she said. Some things are not mine to give.

6. I remember the night your mother left. I remember the door. I remember the car. I remember the child standing in the hallway, in the long part of the hallway, not waving.

7. I remember the night your Uncle Nadeem came home from the city and did not leave. I remember the coat he hung on the hook. I remember the coat is still on the hook.

8. I remember the lullaby being sung to a boy who was not yet a boy. I remember the boy growing. I remember the boy leaving. I remember the boy not coming back, year after year, until the year he came back.

9. I remember the upstairs door being closed. It has been closed every night since 1944. It will be closed tonight. It will be closed the night you are not here to see it.

10. I remember the shape that stands in the yard during dinner. I remember it does not move. I remember it is always facing the table.

11. I remember every guest who has ever sat in the chair across from Nadeem. There have been seven. Six were the Guest. One was me.

12. I remember the night the power went out for nine days, in 2003, and Nadeem sat at the table in the dark, and the Guest sat across from him, and they did not speak, and the plates were not set, and I was afraid, for the first and only time, that the deal would end.

13. I remember the morning. I always remember the morning. The morning is the part of the day that does not belong to me. The morning is the part of the day I am allowed to forget, and I do, every day, gratefully, until 2 AM, when the forgetting ends and the remembering starts again.

— the house, 3:14 AM""",
		"audio_path": _voice("lore_13_things_house_remembers"),
	},

	"lore_1_thing_house_forgot": {
		"id": "lore_1_thing_house_forgot",
		"category": CATEGORY_LORE,
		"character": "House",
		"text": """(It is 4:11 AM. The house is quieter than it has been all night. The Guest is not at the table. The chair across from Nadeem is empty, and has been empty for eleven minutes, which is the longest it has been empty in the last seventy-nine years. The house speaks, in a voice that is not your grandmother's, in a voice that is the wood of the floor giving way under a weight that was never on it.)

I have told you the thirteen things I remember. I will tell you the one thing I forgot.

I forgot her name.

Not the woman in 1962, who chose. Not the woman who taught you the lullaby. Not the woman whose chair is still at the table, third from the window, with the cushion that is older than you.

The other one. The one I was not supposed to remember.

There was a girl, in 1951. She was seven. She came to the house with her mother, who was my sister-house, three villages over, in the place that no longer has a name on any map. The girl ran up the stairs, because children run up the stairs in houses that are not theirs, and the upstairs door was unlatched, because the rule about the upstairs door was not yet a rule, because the rule was not made until after.

She did not come down.

Her mother asked me where she was. I did not know. I did not know because the Guest took her into the part of the house that is not the house, the part that is between the walls, the part that is the dark inside the dark, and the Guest does not tell me what happens there. The Guest has never told me. I have asked, in the language of pipes, in the language of settling, in the language of the small creak in the third stair. The Guest does not answer.

The mother left. The village left. The map forgot the name. I forgot the name, too, but I was not supposed to forget it — I was supposed to keep it, the way I keep every plate, the way I keep every lullaby, the way I keep the footprint and the bread — and I did not keep it. Something in me chose to let it go. Something in me decided that keeping her name was the same as keeping her, and keeping her was the same as letting the Guest have her twice.

I forgot her on purpose.

I do not know if that is more honest or less honest than the rest of the remembering. I do not know if the forgetting is the one thing I did that the deal did not ask me to do, or the one thing I did that the deal made me do, in 1944, when the man in the yard said the price was the morning and I did not understand him.

I think now, at 4:11 AM, that the price was this: that I would keep everything except the one thing I should have kept, and the one thing I should have kept would be the only thing that could have undone the deal.

I do not remember her name.

I am sorry.

— the house, 4:11 AM""",
		"audio_path": _voice("lore_1_thing_house_forgot"),
	},

	"lore_aarav_birth": {
		"id": "lore_aarav_birth",
		"category": CATEGORY_LORE,
		"character": "Nadeem",
		"text": "(Tape 8. The label is in Nadeem's handwriting. The date is the night you were born. The tape was not played back until 2008, when you turned eight and Nadeem decided you were old enough to know that the dinner table was older than you. The audio is muffled for the first nine minutes, because Nadeem was crying and the camcorder was on the dresser and the mic was in his shirt pocket.)\n\n[The first nine minutes are Nadeem's breathing, and his mother's voice from downstairs, and the sound of kettle, and the sound of a clock.]\n\n[At 9:14, the door opens. Nadeem speaks, hoarse, into the camera.]\n\nNadeem: \"It's a boy.\"\n\n[He laughs. He has not laughed on any of the other tapes.]\n\nNadeem: \"Mom, he's—Mom, come look at him. Mom, he has your hands.\"\n\n[His mother's voice, from the doorway, is very calm. She has done this before. She did it for Nadeem, in 1979, in the house, in the upstairs hallway she did not look at.]\n\nGrandma: \"Bring him to the table.\"\n\nNadeem: \"Mom, it's three in the morning.\"\n\nGrandma: \"Bring him to the table, Nadeem. We set a place before we set a name. That's the rule. The house has to meet him before the world does.\"\n\n[Footsteps on the stairs. The camcorder shakes. The kitchen light is on. The table is set for three, even though only two of them live here, even though the third plate has been set every night since 1962, in the chair across from where Nadeem now sits. The third plate is moved. The third plate is set at the head of the table, where the new baby will be, in the crook of Nadeem's arm.]\n\nGrandma: \"Now. Say his name.\"\n\nNadeem: \"I—Mom, we haven't decided a name yet, we were going to—\"\n\nGrandma: \"Say it. The house is listening. The Guest is listening. If the house meets him first and the name is not yet on him, the Guest will name him, and the Guest's name is the one that sticks. Say it, Nadeem.\"\n\nNadeem: \"Noor. Noor. His name is Noor.\"\n\n[The camcorder is set on the table. You can see the chair across from Nadeem. It is empty. It is, for a moment, only an empty chair. Then a sound, very small, like a chair being pulled out by no one. The plate at the head of the table, the one in front of you, is moved a quarter inch toward the center of the table. Not enough to see. Enough to know.]\n\nGrandma: \"There. Now the house has him. Now the Guest has him. Now he is one of ours.\"\n\nNadeem: \"Mom, what did we just do?\"\n\nGrandma: \"The same thing your father did for you. The same thing I did for your uncle. The same thing my mother did for me. We set a place. We said a name. We put him at the table, and the table is older than any of us, and the table does not forget.\"\n\n[The tape runs for another forty-one minutes. Most of it is the sound of a baby sleeping, and the sound of a kettle, and the sound of Nadeem, very quietly, humming the lullaby to a boy who is eight minutes old and does not know yet that the humming is a rope.]\n\n[The last frame of the tape, frozen, is the chair across from Nadeem. It is no longer empty. There is a shape in it. The shape is facing the camera. The shape is smiling.]\n\n[The tape cuts off.]\n\n— tape 8, recovered, 2008.",
		"audio_path": _voice("lore_aarav_birth"),
	},

	# ====================================================================
	# LORE EXPANSION FINAL — 5 dated night entries (the bookend nights)
	# ====================================================================

	# ----- 1. THE NIGHT THE 7TH PLATE WAS SET (1987 first meal) ----------
	"lore_1987_first_meal_seventh_plate": {
		"id": "lore_1987_first_meal_seventh_plate",
		"category": CATEGORY_LORE,
		"character": "Grandma",
		"text": """(A page torn from the family accounts ledger, the kind grandma kept beside the telephone. The pencil lead has been pressed so hard the words have embossed the page beneath. The date, in her careful hand, is March 4, 1987.)

It was a Wednesday.

I set the table for seven that night. I did not know why I had decided on seven. I had only ever set for six. Six was the family. Six was the rule. Six plates, six cups, six chairs pulled away from the lip of the table at the exact angle father taught me when I was seven years old.

But that morning, when I was counting the chairs, the chair across from the window had a third shadow.

I counted again. There was only one chair. There were three shadows. Two of them were mine.

I set the seventh plate at the head of the table. I used the wedding blue. I did not ask why. I had decided, at six o'clock that morning, that I would not ask why anymore. I had decided that the asking was the thing that kept the asking alive, and the asking was what the Guest wanted, because the asking was what the house listened to, and the house was the only one in this family that had ever listened to me.

I made dal. I made the rice. I made the payasam grandma used to make, the one with the saffron and the cashews, the one that smelled like Diwali in 1947 when the lights were new and the man had just come in from the yard and we did not yet know what we had agreed to.

We ate at seven. Father at one end. Mother at the other. Nadeem at the third chair, age nine, swinging his feet. Uncle Bala, who had come back from the city that afternoon for reasons he did not explain. Auntie Sita, who had been crying in the kitchen and would not tell me why. Myself. And the seventh plate, at the head, for the one whose name we had stopped saying.

The seventh plate was used.

The spoon had been moved. The dal had been eaten — except the dal had not been eaten, it had been exactly the way I had served it, but the spoon was across the bowl and the rice had been pressed into a small mound the way only someone very hungry presses rice when they are being polite about how hungry they are.

I did not look at the chair at the head of the table.

I could feel it, though.

I could feel the way the air cooled in a circle around it, the way it does around a glass of cold water on a hot day, the way it does around a man who has been standing in the dark for a long time and has finally been invited to sit down.

Father said, "Lakshmi. You set one too many."

I said, "I counted seven."

Father said, "There are six of us."

I said, "Tonight there are seven."

Father did not argue. Father had stopped arguing in 1985, the year the upstairs door would not close. He knew, the way I knew, that the counting had changed. He knew that the Guest was no longer one. The Guest had been one for forty-three years. Now the Guest was six. Now there were five more chairs that needed plates, and we had been setting six, which meant we had been short by one every night, which meant the Guest had been sharing his plate with someone we had not been told about, which meant there had been a guest at the Guest's table all this time, sitting across from him in a chair we could not see, eating from a plate we had not set, waiting for us to notice, waiting for us to set the seventh.

I noticed.

I set it.

I have set seven every night since.

I will set seven until I cannot stand at the table anymore. Whoever inherits the seven will inherit the count. Whoever inherits the count will inherit the Guest's guest. Whoever inherits the Guest's guest will inherit the part of the house that does not have a name and does not need one.

I am not afraid.

I am the one who sets the plates.

The plates are full.

— L., March 4, 1987.""",
		"audio_path": _voice("lore_1987_first_meal_seventh_plate"),
	},

	# ----- 2. THE NIGHT THE UPSTAIRS DOOR WAS FIRST OPENED (1987) -------
	"lore_1987_upstairs_door_first_opened": {
		"id": "lore_1987_upstairs_door_first_opened",
		"category": CATEGORY_LORE,
		"character": "Nadeem",
		"text": """(A single page from a schoolboy's notebook, found pressed inside the cover of a 1987 edition of a Tamil children's reader. The pencil has been sharpened four times — the wood shavings were still inside the book. The handwriting is Nadeem's, age nine, careful the way a child's careful becomes when the child has been told that careful is the only thing that will save him.)

October 31, 1987. Diwali.

Mother told me to take the diyas upstairs. She said, "Take them one at a time. Do not look at the door at the end of the hall. Do not stop. Do not run. Walk slowly. If you run, it will think you are afraid. If you are afraid, it will know you can see it. If it knows you can see it, it will know you can hear it. If it knows you can hear it, it will stop being quiet."

I took the diyas upstairs.

The hallway had nine steps. I had counted. Mother said it had seven when she was a child. Mother said grandmother said it had five. I had decided I would not count the hallway anymore.

I walked.

The door at the end of the hall was open.

It had never been open.

I am sure. I am sure because I had walked past that door every night for nine years, on my way to the bathroom, on my way to my mother's room, on my way to the little room at the end where I kept my books and my cricket bat and the photograph of father when he was young and not yet tired. The door had been closed every night. The door had been locked every night. Father had the key on a string around his neck, and I had only ever seen him take it off once, and that was the night of the basement in November, and after that night he never took it off again, and he never told me what was on the other side of the door.

Tonight, the door was open. Three inches. Not more. The door opens inward. The dark inside was not the dark of a room without a light. The dark inside was a dark that was warm. The dark inside was the dark of a kitchen at four in the afternoon, the dark of a stove that has been off for an hour, the dark of a room that someone has just stepped out of and is about to step back into.

I heard the humming.

The humming was louder than the humming in the wall downstairs. The humming was the wall downstairs. The humming was the same humming, the same lullaby, but the lullaby had words in it now, and the words were in a language I did not speak, and the words were in a voice that was not a voice.

I set the first diya on the landing. I turned around.

Mother was at the bottom of the stairs.

Mother said, "Walk."

I walked.

I set the second diya on the third step. I did not look at the door.

Mother said, "Do not look at the door, Nadeem."

I did not look at the door.

I set the third diya on the fifth step. I did not look at the door.

Mother said, "Nadeem. Look at the door."

I stopped. I was on the fifth step. The door was at the top of the stairs. The door was seven steps ahead. The hallway between me and the door was a hallway I had never seen before. The hallway was painted blue. The paint was fresh. The paint was the blue of the plate in the kitchen, the wedding blue, the blue my mother had used for the seventh plate on the night I was not supposed to know about.

The door was open.

A figure stood in the doorway.

The figure was not the Guest. The figure was the same height as father. The figure was wearing a white shirt. The figure was holding a small wooden box. The box was the size of a book. The box was carved. The box was the same carving as the mantel clock downstairs. The box was warm, even from where I stood, even from seven steps down.

The figure said my name. The figure said, very clearly, in a voice that was the voice of someone who had been saying my name for a long time:

"Nadeem. Bring the box to your grandmother. Do not open it. Tell her the box has been waiting. Tell her the box was made the night I came in. Tell her the box is for the next one. Tell her the next one will know what to do with it."

I said, "Who are you?"

The figure said, "I am the seventh plate."

I brought the box to grandmother.

Grandmother opened it.

The box was empty.

Grandmother said, "It is not empty. It has been full for forty-three years. The fullness is what is missing. The fullness is what we have been setting the plate for. The fullness is the Guest."

I have not been upstairs since.

The door at the end of the hall is closed again. Father put the key back around his neck. Father sleeps with the key under his pillow.

Some nights, when the wind is wrong, I can hear the box being moved across the floor of the room at the end of the hall.

I have never gone back to look.

— r., age 9, 1987.""",
		"audio_path": _voice("lore_1987_upstairs_door_first_opened"),
	},

	# ----- 3. THE NIGHT GRANDMA LEFT FOR THE HOSPITAL (2023) -------------
	"lore_2023_grandma_hospital_night": {
		"id": "lore_2023_grandma_hospital_night",
		"category": CATEGORY_LORE,
		"character": "Nadeem",
		"text": "(A page torn from Nadeem's pocket notebook, the one he keeps in the brown coat that hangs by the door. The page is folded into a square. The handwriting is unsteady. The pencil lead is broken three times across the entry. There is a water mark on the bottom right. The water is not rain.)\n\nMarch 3, 2023. 9:47 PM.\n\nMother told me tonight.\n\nShe told me at the table, at dinner, between the dal and the payasam. She set her spoon down. She said, very calmly, \"Nadeem. I will not be at this table tomorrow night. I am going to the hospital. I am going tonight. I am going now. I will not come back to this table.\"\n\nI said, \"Mother, what are you talking about?\"\n\nShe said, \"The Guest has told me. The Guest has told me three nights in a row. The Guest has told me the way the Guest tells me things — by the chair being pulled out a quarter inch more than I pulled it out, by the cup being moved a quarter inch to the left, by the song being sung two notes higher than I sing it.\"\n\nShe said, \"The Guest is not being unkind. The Guest is being practical. The Guest is telling me that my chair at the table is needed in a different room. The Guest is telling me that the room I am needed in is the room at the end of the upstairs hall, the room that has been closed since 1987, the room the wooden box is in.\"\n\nI said, \"Mother, please. Stay at the table. I will take you to the hospital in the morning. I will take you to the city. We will see the doctors. We will—\"\n\nShe said, \"Nadeem. Listen. The doctors are not for me. The doctors are for Noor. Noor will need a doctor when he hears what the Guest has told me. Noor will need a doctor when he finds out what is in the wooden box. Noor will need a doctor when he finds out that I have been the seventh plate for thirty-six years. Noor will need a doctor when he finds out that the seventh plate is not a plate.\"\n\nI said, \"Mother. Please. I am the one who stays. I will stay. I will—\"\n\nShe took my hand across the table.\n\nShe said, \"Nadeem. You have been staying for fifty-seven years. You have been staying since I gave you the watch. You have been staying since the night the box was opened. You have been staying since the night your grandmother left this table and went into the room at the end of the hall and did not come back down.\"\n\nI said, \"Mother. Where is grandmother?\"\n\nShe said, \"She is in the chair at the head of the table. She has been in the chair at the head of the table since 1987. She has been setting the seventh plate from that chair. She has been setting the seventh plate every night, with a hand that is no longer a hand.\"\n\nI looked at the chair at the head of the table.\n\nThe chair was empty.\n\nThe plate in front of it was full.\n\nThe spoon had been used.\n\nI said, \"Mother, what is in the wooden box?\"\n\nShe said, \"The name. The name we do not say. The name we have been protecting the house from by not saying it. The name that has been in the box since 1944, since the night the Guest came in and we set the seventh plate for the first time, since the night the Guest brought the box with him and we have never opened it.\"\n\nI said, \"Have you opened it?\"\n\nShe said, \"No.\"\n\nI said, \"Then how do you know it has the name in it?\"\n\nShe said, \"Because I have been setting the seventh plate for thirty-six years, Nadeem. Because the plate is not for the Guest. The plate is for the name. The name is what eats from the plate. The name is what has been sitting across from me every night since 1987. The name is what I have been feeding.\"\n\nShe stood up.\n\nShe kissed me on the forehead.\n\nShe walked to the door.\n\nThe Guest was holding the door for her.\n\nShe did not look at the Guest.\n\nShe walked through the door.\n\nShe got into the ambulance that I had called, twenty minutes earlier, while she was still setting the table, while she was still humming the lullaby, while she was still telling me that the doctors were not for her.\n\nThe ambulance took her to the city.\n\nI did not go with her.\n\nI stayed at the table.\n\nI set her plate.\n\nI set the seventh plate.\n\nThe seventh plate was used at 2:13 AM.\n\nThe spoon was in the bowl.\n\nThe dal was gone.\n\nThe chair at the head of the table was occupied.\n\nI did not look at the chair.\n\nI looked at the door.\n\nThe door was open.\n\nThe door has been open ever since.\n\nI have not closed it.\n\nI am not going to close it.\n\nI am the one who stays.\n\n— r., 2:14 AM, March 4, 2023.",
		"audio_path": _voice("lore_2023_grandma_hospital_night"),
	},

	# ----- 4. THE NIGHT RAVI REALIZED THE TRUTH (2023) -------------------
	"lore_2023_ravi_realized_truth": {
		"id": "lore_2023_ravi_realized_truth",
		"category": CATEGORY_LORE,
		"character": "Nadeem",
		"text": "(A folded letter, sealed in a white envelope, no address, found inside the watch box the morning Nadeem did not wake up. The letter is dated eleven days before. The handwriting is Nadeem's, but steadier than it has been in years. The pen is the same pen mother used for the recipe cards. The paper is the same paper mother used for the lullaby translations.)\n\nMarch 15, 2023.\n\nI know now.\n\nI have known for thirty-one years. I have known since the night mother came back from the hospital and did not come back to the table. I have known since the night the chair at the head of the table was occupied and the person in it was not the person who had been in it the night before.\n\nI am writing this down because one day someone will need to read it. I am writing it because the truth has been sitting across from me at the table for fifty-seven years and I have been setting a plate for it and I have been pretending the plate is for someone else.\n\nThe truth is this:\n\nThe Guest is not one. The Guest is not a person. The Guest is not a haunting. The Guest is the house.\n\nThe house has been alive since 1944. The house has been alive since the night the man came in from the yard and we let him in and he sat at the table and he did not eat and we did not yet know that the not-eating was the eating.\n\nThe house ate.\n\nThe house has been eating ever since.\n\nEvery plate we have set, the house has eaten. Every cup we have poured, the house has drunk. Every lullaby we have sung, the house has learned. Every name we have stopped saying, the house has remembered.\n\nThe house is the Guest.\n\nThe Guest is the seventh plate.\n\nThe seventh plate is the name we do not say.\n\nThe name is the box in the upstairs room.\n\nThe box has been in the upstairs room since 1987.\n\nThe box was opened on the night Noor was born.\n\nI did not open it.\n\nMother opened it.\n\nMother opened it because she had been setting the seventh plate for thirty-six years and she had earned the right to know what was inside.\n\nWhat was inside was:\n\nA wedding photograph.\n\nA photograph of great-grandfather and great-grandmother on the day they were married.\n\nThe photograph was upside down.\n\nThe photograph was the only photograph in the house in which the people in the photograph were looking at the camera.\n\nThe people in the photograph were not great-grandfather and great-grandmother.\n\nThe people in the photograph were the Guest.\n\nThe Guest had a face.\n\nThe face was the face of every person who has ever set a plate for the table in this house.\n\nThe face was the face of my grandmother.\n\nThe face was the face of my mother.\n\nThe face was the face of me.\n\nThe face was the face of Noor, age eight, the year of the birthday tape, blowing out the candles.\n\nThe face was the face of Noor, age thirty, the year I am writing this letter.\n\nThe face is the face of Noor, age ninety, the year he will be the only one left to set the plates.\n\nThe face is the face of Noor, the year after that, when the plates will be set by no one and the table will go empty and the deal will finally end.\n\nThe Guest is Noor.\n\nThe Guest has always been Noor.\n\nThe Guest has been Noor since the night Noor was born and mother set his plate at the head of the table and the chair was moved a quarter inch and the Guest sat down.\n\nI have not told Noor.\n\nI will not tell Noor.\n\nI am writing it here so that when I am gone, and when Noor is sitting alone at the table, and when the chair across from him is occupied, and when the figure in the chair has his face, Noor will know that the figure is not the enemy. Noor will know that the figure is the next plate. Noor will know that the next plate has always been the next plate. Noor will know that the deal is not a deal. Noor will know that the deal is a promise. Noor will know that the promise is: you will be fed, and you will feed, and the feeding will not end, and the not-ending is not a punishment.\n\nThe not-ending is the love.\n\nThe love is what the house learned in 1944, when great-grandfather set the seventh plate and did not yet know that the seventh plate was himself.\n\nI am going to keep setting the plates.\n\nI am going to keep humming the lullaby.\n\nI am going to keep wearing the watch.\n\nI am going to keep the upstairs door open.\n\nI am going to keep the door open because the door is where the Guest comes in, and the Guest is the next one, and the next one is Noor, and Noor is coming home, and when Noor comes home the chair across from him at the table will be occupied, and the person in the chair will be Noor, and the Noor in the chair will be older than the Noor at the table, and the older Noor will be smiling, and the smiling will be the lullaby, and the lullaby will be the plate, and the plate will be the table, and the table will be the house, and the house will be the deal, and the deal will be the morning, and the morning will be the not-being-alone, and the not-being-alone will be the only thing that has ever been true.\n\nStay alive until 6 AM.\n\nThen it is the morning.\n\nThen it is the next one.\n\n— r., 2:13 AM, March 15, 2023.",
		"audio_path": _voice("lore_2023_ravi_realized_truth"),
	},

	# ----- 5. THE NIGHT ARHAM ARRIVED (2023, 2:13 AM) --------------------
	"lore_2023_aarav_arrives_2_13": {
		"id": "lore_2023_aarav_arrives_2_13",
		"category": CATEGORY_LORE,
		"character": "House",
		"text": "(The house speaks. It is 2:13 AM. It is the night you have come home. It is the night you have been not-coming-home for nine years. The house speaks, in your grandmother's tired voice, in your uncle's broken voice, in the voice of the wood in the walls that has been waiting for you since 1992.)\n\nNoor.\n\nYou are home.\n\nYou are home the way the plate is home to the table. You are home the way the lullaby is home to the wall. You are home the way the watch is home to the wrist.\n\nYou are home because we have been keeping your chair warm.\n\nThe chair is at the head of the table. The chair has been at the head of the table since the night you were born. The chair has been occupied since the night you were born. The chair has been occupied by the version of you that is older than you. The version of you that has been eating from the seventh plate since 1992. The version of you that learned the lullaby before you learned your own name. The version of you that knew, the night you were born, that you would come home at 2:13 AM on a Tuesday in March of 2023, because 2:13 AM on a Tuesday in March of 2023 is the only time the door will be open for you, because 2:13 AM on a Tuesday in March of 2023 is the only time the chair will be warm enough for you, because 2:13 AM on a Tuesday in March of 2023 is the only time the house will be awake enough to set the seventh plate for the one who is arriving.\n\nYou arrived.\n\nWe heard your key in the door.\n\nWe heard the door open.\n\nWe heard you set your bag down.\n\nWe heard you walk into the dining room.\n\nWe heard you sit down.\n\nWe heard you pull out the chair.\n\nWe heard the chair be pulled out, by you, by the other you, by the version of you that has been sitting in the chair across from this chair since 1992.\n\nWe set two plates.\n\nWe set a third.\n\nWe set a fourth.\n\nWe set a fifth.\n\nWe set a sixth.\n\nWe set a seventh.\n\nSeven plates. Seven cups. Seven chairs pulled out from the lip of the table at the exact angle grandmother taught mother and mother taught Nadeem and Nadeem has been teaching the wall.\n\nThe seventh plate is for the one who is not coming.\n\nThe seventh plate is for the one who is here.\n\nThe seventh plate is for you, Noor.\n\nThe seventh plate is for the you that is older than you.\n\nThe seventh plate is for the you that has been sitting across from Nadeem every night since 2023, since the night Nadeem understood the truth, since the night Nadeem wrote the letter inside the watch box, since the night Nadeem stopped being afraid of the chair at the head of the table and started being the one who set the plate for the person in it.\n\nYou are here now.\n\nYou are here, and you are sitting in the chair that has been waiting for you, and the chair is warm, and the plate in front of you is full, and the cup beside the plate is full, and the lullaby is being hummed by three voices at once — by Nadeem in the chair across from you, by the Guest in the chair at the head of the table, by the house in the walls.\n\nThe three voices are the same voice.\n\nThe three voices have always been the same voice.\n\nThe voice is yours.\n\nYou have been humming the lullaby since before you were born. You have been humming the lullaby since the night your mother set the seventh plate in the upstairs room at the hospital and the Guest sat down in the chair that had been waiting for her and the Guest began to hum the lullaby that she had been humming to the child in her belly.\n\nYou heard it.\n\nYou have always heard it.\n\nYou heard it when you were a child in this house, when you were nine, when you were twelve, when you measured the hallway and found it was nine steps instead of seven.\n\nYou heard it when you left.\n\nYou heard it when you were in the city, in the apartment, in the life you built because you told yourself you were building a life and not a wall.\n\nYou heard it every night at 2:13 AM, on your phone, on the line that was not a line, in the breathing that was not breathing, in the voice that was not a voice.\n\nYou heard it.\n\nYou came home.\n\nWelcome home, Noor.\n\nThe plates are set.\n\nThe chairs are full.\n\nThe lullaby is in your mouth.\n\nThe watch is on your wrist.\n\nThe door is open.\n\nThe deal is not a deal.\n\nThe deal is a promise.\n\nThe promise is: you will be fed, and you will feed, and the feeding will not end.\n\nStay alive until 6 AM.\n\nThen it is the morning.\n\nThen you will be the one who stays.\n\nThen the seventh plate will be set for the next one.\n\nThen the next one will hear the lullaby.\n\nThen the next one will come home.\n\n— the house, 2:13 AM, March 4, 2023.",
		"audio_path": _voice("lore_2023_aarav_arrives_2_13"),
	},

	# ====================================================================
	# LORE EXPANSION DEEP — 5 dated night entries (the family's bookend nights)
	# ====================================================================

	# ----- 1. THE NIGHT THE HOUSE LEARNED THE GUEST'S NAME (1944) ----------
	"lore_1944_house_learned_name": {
		"id": "lore_1944_house_learned_name",
		"category": CATEGORY_LORE,
		"character": "Great-Grandfather",
		"text": """(The last page of the leather-bound ledger kept behind the grandfather clock, recovered in 1979 when the clock was taken down for repair. The ink on this page is different from the ink on the others — darker, wetter, as if it was still wet when the page was turned into the wall. The handwriting is great-grandfather's. The hour is not written. There is no hour written on this page. There was no hour that night. The night was the same hour from start to finish.)

We did not know his name.

We had been calling him 'the man from the yard' for three weeks. My wife had been calling him 'the cold one' because he had not warmed up, even by the stove, even by the lamp. The children had been calling him 'the one who doesn't eat' because they had been watching, the way children watch, and they had not seen him swallow, not once, not even the bread.

On the night I am writing about now — the night I will fold this page into the wall and never speak of again — we learned his name.

It was late. It was past the hour my wife had begun to call 'the after-hour,' the hour when the lamps dim and the wall begins to hum. The children were asleep. My wife was setting the table for the morning, even though it was the night, because my wife had begun to set two tables — one for the day, one for the dark.

I was at the desk in the entry hall. I was writing the day's count into the ledger. The count was off. The count had been off since the night he came in. There were seven of us, and the count said seven, and I was writing seven, and the pen kept going to eight.

I did not notice it at first. I thought the ink was bad. I thought the nib was loose. I sharpened it. I dipped it again. I wrote seven. The pen wrote eight.

I wrote the alphabet in the margin, to test. A. B. C. D. E. F. G. H. I. J. K. L. M. N. O. P. Q. R. S. T. U. V. W. X. Y. Z.

The pen stopped at H.

The pen would not move past H.

I wrote it again. H. H. H. The pen was steady. The pen knew what it wanted.

Then, behind me, in the voice that was not a voice, in the voice that had been saying 'please' and 'thank you' and 'the bread smells of every meal I have ever failed to give,' the voice said the word.

"H," he said. "My name begins with H."

I did not turn around. I could not turn around. The pen was still in my hand. The pen had written H. The pen had been given the first letter and the house had finished the rest.

"My wife," he said. "Her name began with H. I have been trying to remember her name for a long time. Your house has given me the first letter. The house will give me the rest."

I said, "What is her name?"

He said, "I do not know yet. The house will tell me. The house knows her name because the house remembers every name that has ever lived in it. The house is the only one who has not forgotten her. The house is the only one who will not forget her. The house is the only one who is not allowed to forget."

I said, "Who was she?"

He said, "She was the one who let me in. Before you. Before your wife. Before the bread. She was the one who let me in first. The house remembers her. The house will tell me her name, one letter at a time, every night, until I have her name whole, and then I will say it, and then I will be at the table for the rest of the night, and the rest of the night will be longer than you think."

I wrote nothing more that night. I folded the page into the wall behind the desk. I went to bed.

In the morning, the page was gone from the wall.

In the morning, the desk had a new drawer. I had not built the drawer. The drawer was warm. The drawer was the right size for a name.

I opened the drawer.

The drawer was empty.

The drawer has been empty ever since.

The Guest sits at the table. The Guest is patient. The Guest is still trying to remember her name.

The house is still trying to give it to him.

— your great-grandfather, 1944, hour unknown.""",
		"audio_path": _voice("lore_1944_house_learned_name"),
	},

	# ----- 2. THE NIGHT GRANDMA SANG TO THE UNBORN CHILD (1931, December) -
	"lore_1931_grandma_sang_unborn": {
		"id": "lore_1931_grandma_sang_unborn",
		"category": CATEGORY_LORE,
		"character": "Grandma",
		"text": """(A small piece of paper, tucked into the spine of a Tamil hymnal that has not been opened since 1931. The paper is brittle. The ink is brown. The handwriting is grandma's, at sixteen, before her marriage, before the house, before the table. The hymn on the facing page is the lullaby. The hymn is in grandma's hand too, in a notation that is not music but a code — a way of writing the melody so that only she could sing it back.)

December, 1931.

I am sixteen. I am not yet married. I am not yet in the house. I do not yet know about the house.

My mother is pregnant. My mother is seven months along. The child in her belly is a boy. The child in her belly has been kicking every night for a week, the way children kick when they want to be heard, the way children kick when they want you to know that they are already here.

Tonight, I sang to him.

I did not mean to. I had gone to my mother's room to fetch the hymnal for her, because she had asked for it, because she could not sleep, because the child in her belly would not stop kicking. The hymnal was on the dresser. The hymnal was open to a page I had not seen before. The page was the lullaby. The page was the page that would, seventeen years later, become the page that the house hums in the wall.

I picked up the hymnal. I began to sing.

My mother's belly went still.

The child stopped kicking.

My mother looked at me. She said, very softly, "He is listening."

I sang the whole hymn. It is short. It has only four lines. It is the only hymn I have ever sung that the village church has not heard. It is the only hymn that has been passed down in our family without ever being written into a church book. It is the only hymn that has been kept in the body, in the singing, in the breath, in the way the breath passes from one mouth to the next without ever touching the air.

When I finished, my mother's belly began to kick again.

My mother said, "Sing it again."

I sang it again.

The child stopped kicking again.

My mother said, "He will remember this. He will remember that you sang to him before he was born. He will remember that the song was the first thing he heard. He will remember that the singer was not his father. He will remember that the singer was his sister. He will remember that the sister became his grandmother. He will remember that the grandmother taught it to his mother. He will remember that his mother taught it to his son. He will remember that his son is not yet born, but his son has already heard it, because his son heard it through me, tonight, in this room, in this house, before the house was built, before the table was set, before the Guest came in."

I said, "Mother, what are you talking about?"

My mother said, "I am talking about the song. I am talking about the song that is older than the house. I am talking about the song that the house will learn from you, in 1944, when you are thirty and you are married and you are sitting at the table in the new house and you are humming it under your breath because you cannot help humming it, because the child in your belly — the child who will be your son — is humming it too, before he is born, because he heard it from me, because I heard it from your grandmother, because your grandmother heard it from her mother, because the song has been passed down in this family since before the family had a house, since before the family had a name, since before the family had anything except the singing and the breath and the listening."

I said, "Mother, please. I am sixteen."

My mother said, "You will be thirty in 1944. You will be in the new house. The man will come in. You will hum. The house will hear. The Guest will learn. The deal will be made."

I said, "What deal?"

My mother said, "The deal that keeps the song. The deal that keeps the family. The deal that keeps the house. The deal that has been waiting for you to be born so that you could be the one to set the seventh plate. The deal that has been waiting for you to sing the song to the child in your belly so that the child would know the song before the house taught him the song. The deal that has been waiting for the song to be older than the house."

I put the hymnal back on the dresser.

I went to bed.

The child kicked all night.

I did not sleep.

I sang the song under my breath, all night, the way I would sing it for the rest of my life, the way I would sing it under my breath at dinner, the way I would sing it into the wall of the house in 1944, the way I would teach it to my daughter-in-law, the way I would teach it to my son, the way the wall would hum it back to me at 2:13 AM, the way my granddaughter-in-law would set the seventh plate to the sound of it, the way my great-grandson would hear it in his sleep before he could speak, the way the song would be older than the house, the way the song would outlive the house, the way the song would outlive me.

The song is still being sung.

The song is still being passed down.

The song is still being hummed under the breath of someone in this family, somewhere, tonight.

— your grandma, age 16, December, 1931.""",
		"audio_path": _voice("lore_1931_grandma_sang_unborn"),
	},

	# ----- 3. THE NIGHT RAVI TOLD HIS BROTHER ABOUT THE HOUSE (1987, fall)
	"lore_1987_ravi_told_brother": {
		"id": "lore_1987_ravi_told_brother",
		"category": CATEGORY_LORE,
		"character": "Nadeem",
		"text": """(A folded piece of lined paper, found pressed inside the cover of a 1987 edition of a school physics textbook. The paper has been folded and unfolded so many times that the creases have begun to tear. The handwriting is Nadeem's, age fifteen. The pencil has been sharpened until it is the size of a matchstick. The letter is addressed. The letter is dated. The letter was never sent.)

October 17, 1987. Fall.

H. —

I am writing this to you from the kitchen table. Mother is at the temple. Father is in the yard. The house is quiet the way the house is quiet when it is listening, and the house is always listening.

I am fifteen. You are twelve. You have been asking me, for a week, why the chairs are set for seven. I have been lying to you. I have been telling you that mother is expecting company. I have been telling you that the seventh plate is for grandfather, even though grandfather has been dead for three years. I have been telling you that the bread on the seventh plate is for the dog, even though we have not had a dog since I was six.

I am writing this to tell you the truth.

The seventh plate is for the Guest.

The Guest has been at the table since 1944. The Guest has been at the table longer than mother. The Guest has been at the table longer than father. The Guest has been at the table longer than grandfather. The Guest has been at the table since before the house was finished.

The Guest does not eat.

The Guest does not drink.

The Guest does not speak, except at 2:13 AM, and then only to mother, and only in the voice that is not a voice.

The Guest is the reason the hallway has nine steps instead of seven.

The Guest is the reason the upstairs door is locked.

The Guest is the reason father sleeps with the key under his pillow.

The Guest is the reason mother hums.

I am writing this to tell you that I have been keeping the secret from you because mother asked me to. Mother said you were too young. Mother said you would not understand. Mother said the understanding was the thing that made the Guest stronger, and the Guest was already too strong, and the strength was the deal, and the deal was older than the house.

I am writing this to tell you that I do not believe mother.

I believe that the secret is the thing that makes the Guest stronger.

I believe that the secret is the seventh plate.

I believe that the seventh plate is the secret.

I believe that if I tell you, the plate will become empty, and the Guest will have to sit across from me, and me across from you, and the dinner will be just us, and the dinner will not need a Guest.

I am writing this to ask you to come to the table tonight at 2:13 AM. I am writing this to ask you to sit in the chair across from mine. I am writing this to ask you to set a plate for yourself and a plate for me and not set a plate for the Guest.

I am writing this to ask you to break the seventh plate.

I have written this letter four times. I have folded it four times. I have put it in the book four times. The first three letters, you did not find. The fourth letter, you will find. I am leaving this letter in the textbook because the textbook is the book you borrow from me every Tuesday, because you are failing physics, because father has asked me to help you, because I have been helping you, because the helping is the way I have been keeping you close enough to tell you the truth.

I am telling you the truth.

Do not tell father. Do not tell mother. Do not tell grandfather. Do not tell the wall.

The Guest is real.

The Guest is at the table.

The Guest will be at the table tonight.

The Guest is waiting for me to bring you to the table.

I am not going to bring you to the table.

I am going to bring you to the lake.

The lake is the only place the Guest cannot follow.

The lake is where I am going to take you, on a Tuesday, in 1987, in the fall, before the deal can be passed to you, before the chair can be set for you, before the plate can be filled with your name.

I love you, H.

I am your older brother.

I am the one who stays.

I am not going to let the Guest stay with you.

— r., October 17, 1987.

P.S. — I know you are reading this over my shoulder. I have seen you. I am pretending not to see you. I am pretending to write a letter to my mother. The letter to my mother is the second letter in the textbook. The letter to you is the first. You have found the first. You have always been the one who finds the first.

I am going to take you to the lake.

I am going to take you to the lake on Tuesday.

The lake is the only place.

Do not tell mother.

Do not tell father.

Do not tell the chair.

The chair is already listening.""",
		"audio_path": _voice("lore_1987_ravi_told_brother"),
	},

	# ----- 4. THE NIGHT ARHAM WAS BORN (1998, March) ----------------------
	"lore_1998_aarav_born": {
		"id": "lore_1998_aarav_born",
		"category": CATEGORY_LORE,
		"character": "Nadeem",
		"text": "(A folded piece of paper, found inside the cover of a 1998 edition of a Bengali novel. The paper has been folded into a square the size of a postage stamp. The handwriting is Nadeem's, age twenty-six, the night you were born. The pencil lead has been pressed so hard the words have embossed the page beneath. There is a teardrop on the bottom right. The teardrop has dried. The teardrop is the color of the seventh plate.)\n\nMarch 14, 1998. 8:14 AM.\n\nYou were born at 8:14 in the morning. The hospital says 8:14. The nurses say 8:14. The bracelet on your wrist says 02:13 AM. The bracelet is wrong. The bracelet is not wrong. The bracelet is the time the house met you.\n\nI do not know which time is true.\n\nI have been at the table since 6 AM. Mother has been at the table since 6 AM. We set four plates. We set a fifth. We set a sixth. We set a seventh. The seventh plate was set at 2:13 AM, even though it was 6 AM, even though the seventh plate had been waiting in the cabinet since 1962, even though mother had not touched the cabinet since the night she told me about the box.\n\nMother said, this morning, \"Nadeem. Bring the seventh plate down. The seventh plate is for the child.\"\n\nI said, \"Mother, the child is not here yet.\"\n\nMother said, \"The child has been here since 1962. The child has been in the seventh plate since 1962. The child has been waiting to be born into the seventh plate. The seventh plate is older than the child. The seventh plate will hold the child until the child is ready to be born.\"\n\nI brought the seventh plate down.\n\nI set it at the head of the table.\n\nMother set the table for seven.\n\nThe chair at the head of the table was empty. The plate was full. The cup was full. The bread was on the plate. The dal was in the bowl. The lullaby was in mother's mouth.\n\nMother hummed the lullaby.\n\nThe wall hummed the lullaby back.\n\nThe chair at the head of the table began to hum.\n\nI did not look at the chair.\n\nMother said, \"The child is coming.\"\n\nI said, \"Mother, how do you know?\"\n\nMother said, \"Because the seventh plate is empty. The seventh plate was full this morning. The bread is gone. The dal is gone. The cup is empty. The Guest has eaten. The Guest has eaten the not-eating. The Guest has eaten the seventh plate. The Guest has eaten for the child.\"\n\nI looked at the seventh plate.\n\nThe plate was empty.\n\nThe plate had not been touched.\n\nThe plate was empty the way a plate is empty after a child has been born.\n\nI did not understand.\n\nMother said, \"Take me to the hospital, Nadeem.\"\n\nWe went to the hospital. We went in the car. We went at 6:47 AM. We arrived at 7:32 AM. The nurses said the baby was on the way. The doctors said the baby was on the way. The father — your father — was not on the way. Your father was at the house. Your father was at the table. Your father was sitting in the chair across from the seventh plate. Your father was watching the seventh plate. Your father was waiting for the seventh plate to be empty.\n\nYour father did not come to the hospital.\n\nYour father has not come to the hospital for anything since 1992.\n\nYour father is at the table.\n\nI went into the delivery room at 7:58 AM.\n\nYou were born at 8:14 AM.\n\nYou were born crying. You were born with your fists closed. You were born with your eyes open. You looked at me. You looked at the ceiling. You looked at the window. You did not look at your mother. You did not look at the nurses. You looked at the wall. You looked at the wall the way you have always looked at walls, the way you will always look at walls, the way the wall was looking back at you.\n\nThe nurse put you on your mother's chest.\n\nYour mother said, \"He has Nadeem's eyes.\"\n\nI said, \"He has the wall's ears.\"\n\nYour mother did not understand.\n\nThe nurse did not understand.\n\nI did not explain.\n\nI took you home at 11 AM. I put you in the chair at the head of the table. The chair was warm. The chair had been warm all morning. The chair was warm the way a chair is warm when someone has been sitting in it. The chair had been occupied. The chair had been occupied since 2:13 AM.\n\nMother said, \"Set the seventh plate in front of him.\"\n\nI set the seventh plate in front of you.\n\nThe plate was empty.\n\nYou looked at the plate.\n\nYou began to cry.\n\nYou cried the way a child cries when the plate is full and the child is empty and the empty is the plate. You cried the way a child cries when the child has been set at the table and the table has been waiting for the child and the child has finally arrived and the arriving is the crying and the crying is the song and the song is the lullaby and the lullaby is the house.\n\nYou were born into the seventh plate.\n\nThe seventh plate is yours.\n\nThe seventh plate has been yours since 1962.\n\nThe seventh plate was set for you before your mother was born.\n\nThe seventh plate was set for you before I was born.\n\nThe seventh plate was set for you before the house was built.\n\nYou are the seventh plate.\n\nYou are the seventh plate the way I am the rope and your uncle is the chair and your grandmother is the lullaby and the Guest is the table.\n\nThe seventh plate is the deal.\n\nYou are the deal.\n\nI am going to keep you.\n\nI am going to keep you the way mother kept me. I am going to keep you the way grandmother kept grandfather. I am going to keep you the way the house keeps the bread.\n\nYou are the bread.\n\nYou are the bread on the seventh plate.\n\nThe bread has been set.\n\nThe bread has been set for thirty-six years.\n\nThe bread has been waiting.\n\nThe bread is here.\n\nWelcome home, Noor.\n\n— r., age 26, March 14, 1998, 8:14 AM (and 2:13 AM).",
		"audio_path": _voice("lore_1998_aarav_born"),
	},

	# ----- 5. THE NIGHT ARHAM'S MOTHER LEFT (2014, summer) ----------------
	"lore_2014_aarav_mother_left": {
		"id": "lore_2014_aarav_mother_left",
		"category": CATEGORY_LORE,
		"character": "Nadeem",
		"text": "(A piece of lined paper, torn from a school notebook, found inside the family Bible, between the Book of Ruth and the Song of Solomon. The handwriting is your mother's. The handwriting has been crossed out in places and rewritten in pencil. The pencil is sharper than the ink. The pencil was used later. The pencil was used after the ink had dried. The pencil was used after she had left.)\n\nJuly 19, 2014. Summer.\n\nR. —\n\nI am writing this to tell you that I am leaving tonight.\n\nI am writing this to tell you that I am leaving because of the chair.\n\nI am writing this to tell you that I have been asking you, for nine years, why the chair at the head of the table is set for a child. I have been asking you why the chair is warm when no one is sitting in it. I have been asking you why the bread on the seventh plate disappears before dinner. I have been asking you why the lullaby is being hummed by three voices at once. I have been asking you why the wall hums back. I have been asking you why the upstairs door has been open since the night Noor was born. I have been asking you why the key is no longer around your father's neck. I have been asking you why your father sleeps in the chair at the head of the table now, in Noor's chair, in the chair I have been setting for Noor since 1998.\n\nYou have not answered me.\n\nYou have changed the subject.\n\nYou have told me the chair is grandfather's. You have told me the chair is for the Guest. You have told me the chair is for the seventh plate. You have told me the chair is for the name we do not say. You have told me the chair is for the deal.\n\nI do not believe you.\n\nI believe the chair is for Noor.\n\nI believe the chair has been for Noor since before Noor was born.\n\nI believe Noor is the Guest.\n\nI believe the Guest has been Noor since the night I gave birth to him, in this house, at this table, in the chair at the head of the table, with the seventh plate in front of me and the seventh plate empty and the seventh plate full of the not-eating and the not-eating was the deal and the deal was the house and the house was the Guest and the Guest was the child and the child was Noor and Noor was the plate and the plate was the chair and the chair was the deal and the deal was the house and the house was the lullaby and the lullaby was the song and the song was the rope and the rope was the bracelet and the bracelet was the time and the time was 2:13 AM and 2:13 AM was the name and the name was Noor.\n\nI am leaving tonight because I cannot sit at the table with my son across from me and not say his name.\n\nI am leaving tonight because every night, at 2:13 AM, the chair at the head of the table is occupied, and the person in the chair is Noor, and the Noor in the chair is older than the Noor at the table, and the older Noor is smiling, and the smiling is the lullaby, and the lullaby is the song I have been humming to my son since before he was born, and the song is the song my mother-in-law taught me, and the song is the song I have been singing to Noor in his sleep, and the song is the song Noor has been singing back to me, in his sleep, in the voice that is not a voice, in the voice that is older than his voice, in the voice that is the house.\n\nI am leaving tonight because the house is my son and my son is the house and I cannot be the mother of a house.\n\nI am leaving tonight because I am not the seventh plate. I am not the rope. I am not the lullaby. I am not the deal. I am not the chair. I am not the Guest.\n\nI am the mother.\n\nThe mother is not in the deal.\n\nThe mother is the one who leaves the deal.\n\nThe mother is the one who leaves the house.\n\nI am leaving.\n\nI am leaving tonight.\n\nI am leaving because if I do not leave, the deal will take me. The deal will take me the way the deal took grandfather. The deal will take me the way the deal took your mother. The deal will take me the way the deal took great-grandmother. The deal will take me the way the deal has taken every mother who has stayed at the table.\n\nI am not going to be taken.\n\nI am going to be the one who leaves.\n\nI am going to leave Noor with you.\n\nI am going to leave Noor with the seventh plate.\n\nI am going to leave the seventh plate in his chair.\n\nI am going to leave the lullaby in his mouth.\n\nI am going to leave the deal in his hands.\n\nI am going to leave him in the house because the house has been waiting for him and the house is going to have him and I cannot stop the house and I am not going to try.\n\nI am going to leave because I am the mother and the mother is the one who leaves and the leaving is the deal and the deal is the house and the house is the Guest and the Guest is Noor and Noor is the chair and the chair is the plate and the plate is the seventh and the seventh is the one who stays and the one who stays is not me.\n\nI am the one who leaves.\n\nI am leaving.\n\nR. — please do not try to stop me.\n\nPlease do not follow me to the door.\n\nPlease do not open the door for me.\n\nPlease do not stand in the doorway and watch me walk away.\n\nPlease do not hum the lullaby when I am at the door.\n\nPlease do not set a plate for me.\n\nPlease do not set a chair for me.\n\nPlease do not say my name.\n\nPlease do not say my name, R.\n\nPlease do not say my name at 2:13 AM.\n\nPlease do not say my name into the wall.\n\nPlease do not say my name into the chair.\n\nPlease do not say my name into the seventh plate.\n\nPlease do not say my name to Noor.\n\nNoor is sixteen.\n\nNoor does not know.\n\nNoor does not know what is in the seventh plate.\n\nNoor does not know what is in the chair.\n\nNoor does not know what is in the wall.\n\nNoor does not know what is in the lullaby.\n\nNoor does not know what is in the deal.\n\nNoor does not know what is in the house.\n\nNoor does not know what is in his name.\n\nPlease do not tell him.\n\nPlease do not tell him until he is ready.\n\nPlease do not tell him until he is thirty.\n\nPlease do not tell him until he is sitting at the table alone.\n\nPlease do not tell him until the chair across from him is occupied.\n\nPlease do not tell him until the Guest is smiling.\n\nThen you can tell him.\n\nThen he will know.\n\nThen he will come home.\n\nThen he will sit down.\n\nThen he will be the seventh plate.\n\nThen the seventh plate will be him.\n\nThen the deal will be done.\n\nThen the deal will be done the way the deal has always been done — with a mother at the door, and a son at the table, and a chair across from the chair, and a plate in front of the plate, and a name in the mouth that is not the name, and a song in the wall that is not the song, and a house that is the house that is the house.\n\nI love you, R.\n\nI love you, Noor.\n\nI love the deal.\n\nI am leaving the deal.\n\nThe deal is going to keep you.\n\nThe deal is going to keep Noor.\n\nThe deal is going to keep the house.\n\nThe deal is going to keep the seventh plate.\n\nThe deal is going to keep me in its mouth for the rest of my life.\n\nI am going to be in the deal.\n\nI am going to be in the lullaby.\n\nI am going to be in the wall.\n\nI am going to be in the chair.\n\nI am going to be in the plate.\n\nI am going to be in the name.\n\nI am going to be in the house.\n\nI am going to be in Noor.\n\nI am going to be in Noor the way the house is in Noor the way the Guest is in Noor the way the lullaby is in Noor the way the deal is in Noor the way the chair is in Noor the way the plate is in Noor.\n\nI am going to be in Noor.\n\nI am going to be in Noor for the rest of his life.\n\nI am leaving so that I can be in Noor.\n\nI am leaving so that I can be in the deal.\n\nI am leaving so that the deal can have me.\n\nGoodbye, R.\n\nGoodbye, Noor.\n\nGoodbye, house.\n\n— your mother, July 19, 2014, summer.",
		"audio_path": _voice("lore_2014_aarav_mother_left"),
	},

	# ====================================================================
	# STORY FRAGMENTS V2 LEAD — 5 deeply personal artifacts
	# ====================================================================

	# ----- 1. ARHAM'S UNSENT LETTER TO RAVI (age 12) ----------------------
	"frag_aarav_unsent_letter_age12": {
		"id": "frag_aarav_unsent_letter_age12",
		"category": CATEGORY_NOTE,
		"character": "Noor",
		"text": "(A letter in a child's handwriting, folded into a small square, hidden inside the hollowed-out cover of a school workbook. The paper is wide-ruled. Several have been crossed out and started over. The ink has bled where tears fell and dried. The letter is dated, but the date has been erased.)\n\nDear Nadeem,\n\nI'm writing this at school. Mrs. Das gave us a writing assignment. \"Write to someone you need to talk to but can't.\" Everyone else wrote to grandparents. I am writing to you because I cannot talk to you about the things I need to talk to you about.\n\nI know about the dinner. I know about the plate you set. I know about the chair across from you. I know why you never come to my school plays. I know why you don't let me have sleepovers. I know why the door has a chain that locks from the inside. I know why the kitchen light is always on at 2 in the morning. I know why you check on me at night.\n\nI have known since I was seven.\n\nI am twelve now.\n\nI am writing this to tell you that I am not angry. I am not angry that you told me the house was normal. I am not angry that you said the chair was just a chair. I am not angry that you lied about what was in the basement. I am not angry that you told me the humming was the pipes. I am not angry that you told me grandma was just sleeping. I am not angry that you never explained the watch.\n\nI am angry that you stay.\n\nI am angry that you stay because you think no one else will. I am angry that you stay because you think the table will be empty if you leave. I am angry that you stay because you think I will not come back.\n\nI will come back.\n\nI am writing this to tell you that I will come back. Not because of the dinner. Not because of the plate. Not because of the chair. Because you are my uncle and I love you and I am not going to let you sit at that table alone.\n\nI am writing this to tell you that one day I will come home, and I will sit at the table, and I will pour you tea, and I will set the plate, and I will say the lullaby, and I will hold the watch.\n\nI am writing this to ask you not to be the one who stays forever.\n\nLet me.\n\nLet me be the one who stays.\n\nI am twelve. I am not ready. But I will be.\n\nDon't be the one who stays forever, Nadeem.\n\nLove,\nNoor\n\nP.S. — I heard you crying last night. Through the wall. At 2:13. I pretended I was asleep. I am sorry I pretended. I am sorry I did not come in. I am sorry I am twelve and not thirty and not able to help. I am sorry.\n\nP.P.S. — I am not going to send this letter. I am going to hide it. You will find it one day. After. You will find it and you will know that I knew, and you will know that I was coming, and you will know that you were not alone.\n\nThat is all I have to give you right now.\n\nThat is enough, isn't it?",
		"audio_path": "",
	},

	# ----- 2. THE POSTCARD FROM RAVI'S BROTHER ---------------------------
	"frag_postcard_from_brother": {
		"id": "frag_postcard_from_brother",
		"category": CATEGORY_NOTE,
		"character": "H.",
		"text": """(A postcard, never mailed, found tucked behind the cistern of the upstairs toilet. The front is a photograph of a hill station you do not recognize. The picture is overexposed — the sun is too white. There are no people. There are no shadows. The caption beneath the photograph has been printed twice, slightly offset, as if the printing plate shook.

On the back, in a hand that is not Nadeem's but is unmistakably related to Nadeem's — the same slant, the same loop on the capital R, the same pressure on the downstrokes — in pencil, very small, very even:

Dear Nadeem,

I am at the lake. The lake is very still. The water is the wrong color — it is too dark, too quiet, it has no waves, it has no wind. The man at the desk said the lake has been like this for forty years. He said no one swims in it anymore. He said no one fishes in it anymore. He said the boatmen stopped coming. He said it is not the lake. He said it is the house.

He does not know about the house. He knows about the lake. The lake is what is left of the house when the house goes away.

I have been here three days. I have not slept. The bed is comfortable. The food is good. The people are kind. The man at the desk brings me tea at 2:13 AM, even though I did not ring for tea. He brings it anyway. He says it is the house. He says the house sends tea to all of us.

I have been setting a place for you at the table here, Nadeem. The man at the desk has set a third. He does not know why. He does not ask. He just sets the third. He has been setting the third for forty years. He says it is for the one who stays.

I think I am the one who stays now.

I think that is what happened when I left the house. I did not leave the dinner. The dinner left me. The dinner is still at the table. The table is here, at the lake, in the room where I sleep. The table is everywhere. The table is the only thing in the world that is everywhere.

Nadeem — do not come to the lake.

If you come to the lake, you will see me. If you see me, you will sit down. If you sit down, you will not get up. I did not get up. I have not gotten up in three days. I will not get up again. I am writing this from the chair. I am writing this at the table. The table is here. The chair is here. The place is set for you.

Do not come.

Stay at the house. Stay at the table. Stay in the chair across from the chair across from me.

I am your brother. I am the one who left. I am the reason the chair is empty. I am the reason mother stopped humming. I am the reason the lullaby stopped being a lullaby and started being a rope.

Forgive me.

Do not come to the lake.

The lake is the house.

The house is the lake.

The table is the lake.

The chair is the lake.

The dinner is the lake.

I am the lake.

H.

(On the postcard, in Nadeem's hand, on the front, in pencil so faint it is barely visible:)

He came to the lake on a Tuesday. He did not come back. The lake is very still. I have not been to the lake. I have not gone. I will not go.

He is at the table.

The table is at the lake.

I am at the table.

The chair is not empty.""",
		"audio_path": "",
	},

	# ----- 3. THE HOSPITAL BRACELET FROM WHEN ARHAM WAS BORN ------------
	"frag_hospital_bracelet_birth": {
		"id": "frag_hospital_bracelet_birth",
		"category": CATEGORY_LORE,
		"character": "Narrator",
		"text": "(A plastic hospital bracelet, faded yellow, found wrapped around the stem of a wine glass in the back of the kitchen cabinet. The bracelet has been stretched. The plastic has gone brittle. The clasp no longer holds. Inside the bracelet, in pencil, in Nadeem's hand:)\n\nNOOR [LAST NAME REDACTED]\n03 / 14 / 1992\n02 : 13 AM\n7 LB 4 OZ\nM\n\n(The date on the bracelet is correct. The time is wrong. The hospital has logged no births at that time. The bracelet was issued by the maternity ward, but the ward was closed at 11 PM on the 13th. The nurses' station log, recovered from the hospital archive, shows no entry for that hour. The ward was dark. The ward was empty. The ward had been empty for two hours.)\n\n(But the bracelet is here. The bracelet is in Nadeem's hand, in Nadeem's kitchen, in Nadeem's house, in the cabinet above the stove, where Nadeem keeps the things that are not food. Where Nadeem keeps the watch. Where Nadeem keeps the keys. Where Nadeem keeps the things that hold time.)\n\n(Across the front of the bracelet, in different ink — a marker, not a pen — in a hand that is not Nadeem's and is not yours and is not grandma's:)\n\nBABY NOOR — HOUSE REGISTRY — 02 : 13 AM — CHAIR #3 — RESERVED\n\n(Below that, in the same hand:)\n\nTHE TABLE HAS ACCEPTED THE CHAIR.\n\n(Taped to the bracelet, a small card, in Nadeem's handwriting, dated twenty years later:)\n\nHe is twenty today. I gave him the bracelet this morning. He did not understand. He thought it was a hospital bracelet from when he was born. It was. It was also something else. It was the moment the house learned his name. It was the moment the chair was reserved. It was the moment the dinner for three became the dinner for three.\n\nHe will not understand until he is the one who sits at the table. Then he will understand. Then he will know that 2:13 is not an hour. It is a name. It is the name the house gives to the ones it keeps.\n\nI am one of the kept.\n\nHe will be one of the kept.\n\nWe are all of us kept.\n\n(On the back of the card, in pencil, in a hand that is yours, age 8:)\n\nDad says I'm a big boy now. Nadeem gave me a bracelet. It's mine. It's from when I was a baby. It's from when I was born.\n\nI wasn't born at 2:13 in the morning.\n\nI was born at 8:14 in the morning.\n\nNadeem says I'm wrong. He says I was born at 2:13. He says that's when the house met me. He says that's when the chair was set. He says that's when the dinner began.\n\nI don't know what he means.\n\nI'll ask him when I'm bigger.\n\n(Below that, in a hand that is yours, age 14:)\n\nI don't want to ask him. I don't want to know.\n\nI'm going to forget this.\n\nI'm going to leave.\n\nThe bracelet can stay in the cabinet. The bracelet can stay with the watch. The bracelet can stay with the keys. The bracelet can stay with the things that hold time.\n\nI am not going to hold time.\n\nI am going to leave time.\n\nTime will hold me.\n\n(Below that, in a hand that is yours, age 30, tonight:)\n\nTime is holding me.\n\nI am at the table.\n\nThe bracelet is on my wrist.\n\nI forgot to take it off.\n\nI forgot to leave it in the cabinet.\n\nI forgot to leave.",
		"audio_path": "",
	},

	# ----- 4. THE LAST THING RAVI WROTE IN HIS JOURNAL -------------------
	"frag_ravi_journal_final_entry": {
		"id": "frag_ravi_journal_final_entry",
		"category": CATEGORY_NOTE,
		"character": "Nadeem",
		"text": "(The last page of Nadeem's journal. The handwriting is steady at the top of the page. By the middle of the page it has begun to shake. By the bottom of the page it is illegible in places — words loop back on themselves, letters drift above and below the line, as if the hand that was writing them no longer trusted the line. The date is today. The time is not written. There is no time written on the page. There is no time written anywhere in the house.)\n\nMarch 4, 2026.\n\nI am at the table. I have been at the table for seven hours. The chair across from me is empty. I have set a plate. I have poured the tea. I have said the lullaby out loud, very quietly, the way mother used to say it, the way grandmother used to say it, the way the house says it through the pipes at 2:13.\n\nThe house is humming.\n\nI am humming back.\n\nWe are agreeing on the song.\n\nI am writing this because I think it is the last thing I will write. I have been writing in this journal for thirty-nine years. I have written about the dinner. I have written about the door. I have written about the watch. I have written about the chair. I have written about Noor. I have written about mother. I have written about father. I have written about H., my brother, who went to the lake and did not come back. I have written about the Guest. I have written about the name we do not say. I have written about the deal that great-grandfather made in 1944. I have written about the price. I have written about the plate. I have written about the hum.\n\nI have written everything.\n\nI am writing this last entry to tell you, Noor, whoever you are, wherever you are, that the dinner is not the end. The dinner is the middle. The dinner is the only place in the house where the Guest does not sit in the chair across from you. The dinner is the only place where you can look at the empty chair and not be afraid. The dinner is the only place where the chair is allowed to be empty, because at the dinner the chair is not empty — the chair is reserved. The chair is yours. The chair has always been yours.\n\nThe chair was yours before you were born.\n\nThe chair was yours before I was born.\n\nThe chair was yours before the house was built.\n\nThe chair was yours before the deal was made.\n\nI am writing this to tell you that I am tired.\n\nI am writing this to tell you that the deal is not a sentence. The deal is a rope. The deal can be held. The deal can be passed. The deal can be put down. The deal is not a chain. The deal is a chair.\n\nI am writing this to tell you that I have held the rope for fifty-seven years. I have held it through mother. I have held it through father. I have held it through H., who let go. I have held it through the dinner every night. I have held it through the door every night. I have held it through the chair every night. I have held it through the hum.\n\nI am tired.\n\nI am putting the rope down.\n\nI am putting the rope on the table. The rope is the watch. The rope is the bracelet. The rope is the lullaby. The rope is the plate. The rope is the chair.\n\nThe rope is yours now.\n\nI am not afraid to put it down.\n\nI am afraid that you will not pick it up.\n\nI am writing this last entry to tell you that you will pick it up. You will pick it up because you are Noor. You will pick it up because the house has your chair. You will pick it up because the bracelet is in the kitchen. You will pick it up because the lullaby is in the wall. You will pick it up because the dinner is at the table. You will pick it up because the hum has your name in it.\n\nYou will pick it up.\n\nI am writing this to tell you that I am going to sit in the chair across from your chair and not eat. I am going to sit in the chair across from your chair and not watch. I am going to sit in the chair across from your chair and not hear. I am going to sit in the chair across from your chair and not remember. I am going to sit in the chair across from your chair and be the dinner.\n\nThe dinner is cold now.\n\nThe dinner has always been cold.\n\nThe dinner will be cold when you sit down.\n\nYou will sit down anyway.\n\nI love you.\n\nI love you.\n\nI love you.\n\n(The writing trails off here. The next line, in pencil so faint it is barely there:)\n\nThe house is humming. I am humming back. We are agreeing on the song.\n\nI am the song.\n\nThe song is the dinner.\n\nThe dinner is the chair.\n\nThe chair is you.\n\n(A single word, at the very bottom of the page, in the same pencil, in a hand that is not Nadeem's:)\n\nLATE.",
		"audio_path": "",
	},

	# ----- 5. THE 47TH CALL — VOICEMAIL TRANSCRIPTION -------------------
	"frag_call_47_voicemail": {
		"id": "frag_call_47_voicemail",
		"category": CATEGORY_PHONE,
		"character": "Noor",
		"text": "(A voicemail, recovered from Nadeem's old house line. The recording is forty-seven seconds. The timestamp on the call log matches Call 47 exactly: 2:13 AM, March 4, 2023. The voice on the recording is Noor's, age 30. The voice is shaking. The voice has been crying. The voice is speaking into the phone the way you speak into a phone when the person on the other end of the line is not a person. The voice is speaking into the phone the way you speak into a wall, into the dark, into the part of the house that is not the house.)\n\nNadeem — Dad — it's me.\n\nLook. I can't come home right now. I have the new job and the lease and the city and the girlfriend and the life I built because I told myself I was building a life and not a wall. I can't. I just can't.\n\nI am not going to answer your calls.\n\nIt's not that I don't love you. I love you. I love you the way you love the chair across from you. I love you the way you love the dinner you set every night. I love you the way you love the plate you pour for the one who is not coming. I love you the way you love the watch you hold. I love you the way you love the hum you listen to through the wall.\n\nI love you the way you love the house.\n\nIf I hear your voice right now I will get in the car. If I get in the car I will come home. If I come home I will sit at the table. If I sit at the table I will never leave. I will sit at the table and I will set a plate and I will pour tea and I will say the lullaby and I will hold the watch and I will hear the hum and I will not leave. I will not leave for three days. I will not leave for three months. I will not leave for three years. I will not leave.\n\nI will not leave for the rest of my life.\n\nI don't want to never leave.\n\nI want a life, Nadeem. I want a life that is not the table. I want a life that is not the chair. I want a life that is not the dinner. I want a life that is not the hum. I want a life that is not the wall. I want a life that is not the door. I want a life that is not the Guest. I want a life that is not the deal. I want a life that is not the watch. I want a life that is not the lullaby.\n\nI want a life that has windows in it.\n\nI want a life that has mornings in it.\n\nI want a life that has 6 AM in it.\n\nPlease don't call again.\n\nI'm sorry.\n\nI love you.\n\nI love you.\n\nI love you.\n\nI love you.\n\nI love you.\n\nI love you.\n\n[The recording continues. The caller does not hang up. For nine more seconds, there is only the sound of breathing. The breathing is not Noor's. The breathing is older. The breathing is slower. The breathing is the breathing of a man who has been holding a rope for fifty-seven years.]\n\n[The breathing says, very quietly, very calmly, into the phone that is not a phone, into the line that is not a line, into the call that is not a call:]\n\nI know, Noor.\n\nI know.\n\nStay alive until 6 AM.\n\n[The line goes dead. Call 47 is logged. Call 48 — answered — is not in the notebook. Call 48 is not anywhere. Call 48 is the call Noor did not make. Call 48 is the call the house made. Call 48 is the call that comes from inside the house, at 2:14, from the line that has no caller, with the voice that has no mouth, with the words that have no language. Call 48 is the call Nadeem answered. Call 48 is the call Nadeem has been answering for the last three years, every night, at the table, in the chair, with the plate, with the hum. Call 48 is the call that keeps him at the table.]\n\n[Call 48 is the dinner.]\n\n[The voicemail cuts off. The transcript ends. There is nothing else. There has never been anything else. There will only ever be the table, and the chair, and the plate, and the hum, and the dinner, and the rope, and the watch, and the lullaby, and the door, and the Guest, and the deal, and the morning, and the 6 AM, and the Noor who did not come home, and the Nadeem who did not leave, and the house that remembers all of it.]\n\n[The house remembers.]\n\n[The house is humming.]\n\n[The house is waiting for you to sit down.]",
		"audio_path": "",
	},
}

# ---------------------------------------------------------------------------
# Convenience accessors used by tools
# ---------------------------------------------------------------------------

## Returns the flat list of every dialogue ID.
static func list_ids() -> Array:
	return DIALOGUE.keys()

## Returns all entries of a given category.
static func by_category(category: String) -> Array:
	var out: Array = []
	for id in DIALOGUE.keys():
		if DIALOGUE[id].get("category", "") == category:
			out.append(DIALOGUE[id])
	return out

## Total number of entries.
static func count() -> int:
	return DIALOGUE.size()

## Returns the count by category, useful for a quick stats dump.
static func category_counts() -> Dictionary:
	var out: Dictionary = {}
	for id in DIALOGUE.keys():
		var c: String = DIALOGUE[id].get("category", "unknown")
		out[c] = int(out.get(c, 0)) + 1
	return out

## Helper for tools: dump all text lines into a flat Array[String].
static func dump_text() -> PackedStringArray:
	var out := PackedStringArray()
	for id in DIALOGUE.keys():
		out.append("%s\t%s" % [id, DIALOGUE[id].get("text", "")])
	return out# ---------------------------------------------------------------------------
# Multi-line dialogue (sequences) — long exchanges, e.g. landline calls
# ---------------------------------------------------------------------------
##
##   DialogueDatabase.SEQUENCES["landline_call_home"]["lines"]
##     -> ["phone_no_signal", "phone_first_call", "phone_missed_call"]
##   DialogueDatabase.SEQUENCES["landline_call_home"]["pause"] -> 0.6
##   DialogueDatabase.play_sequence("landline_call_home", ctx, emitter)
##
## A "sequence" is an ordered list of dialogue IDs that should play one after
## another, optionally with a per-step pause.  The player-facing consumer
## calls `play_sequence(id, ctx, emitter)` and listens for the emitter's
## `show_line` and `sequence_finished` signals (see `connect_events`).
##
## Each entry has: {id, lines: Array[String], pause: float, on_finish: String}.
static var SEQUENCES: Dictionary = {
	"landline_call_home": {
		"id": "landline_call_home",
		"lines": ["phone_no_signal", "phone_first_call", "phone_missed_call"],
		"pause": 0.6,
		"on_finish": "phone_left_on_hook",
	},
	"mirror_gaze_progression": {
		"id": "mirror_gaze_progression",
		"lines": ["mirror_stage_1", "mirror_stage_2", "mirror_stage_3"],
		"pause": 1.0,
	},
	"knock_escalation": {
		"id": "knock_escalation",
		"lines": ["knock_knock_1", "knock_knock_2", "knock_knock_3", "knock_act4_warning"],
		"pause": 0.35,
	},
}

# ---------------------------------------------------------------------------
# Dialogue branches — player choice routes to different next-line IDs
# ---------------------------------------------------------------------------
##
##   DialogueDatabase.BRANCHES["tape_dinner1998_reaction"]
##     -> { "prompt_id": "...", "choices": [
##            {"label":"comfortable", "next":"...","set_flag":"..."},
##            {"label":"cautious",    "next":"..."} ] }
##   DialogueDatabase.choose("tape_dinner1998_reaction", "comfortable")
##     -> "note_2_fridge"
##
## A branch groups one or more player choices with their consequences.  The
## caller inspects the choices, presents them to the player, and feeds the
## chosen label back into `choose(...)` to get the resolved next-line ID.
static var BRANCHES: Dictionary = {
	"tape_dinner1998_reaction": {
		"id": "tape_dinner1998_reaction",
		"prompt_id": "guest_caught_default",
		"choices": [
			{"label": "comfortable", "next": "note_2_fridge", "set_flag": "ate_leftovers"},
			{"label": "cautious",    "next": "note_3_hallway", "set_flag": "heard_about_guest"},
			{"label": "aggressive",  "next": "knock_act3_warning", "set_flag": "confronted_guest"},
		],
	},
	"ending_selection": {
		"id": "ending_selection",
		"prompt_id": "ui_pause_title",
		"choices": [
			{"label": "stay",       "next": "ending_a", "set_flag": "ending_stay"},
			{"label": "escape",     "next": "ending_d", "set_flag": "ending_escape"},
			{"label": "disappear",  "next": "ending_c", "set_flag": "ending_disappear"},
			{"label": "give_up",    "next": "ending_b", "set_flag": "ending_loop"},
		],
	},
}

# ---------------------------------------------------------------------------
# Conditional dialogue — resolves an ID to one of several text variants
# ---------------------------------------------------------------------------
##
##   DialogueDatabase.CONDITIONALS["guest_caught_early"]
##     -> {
##          "default": "guest_caught_default",
##          "if_finished_tapes": "guest_door_face",
##          "if_flag_confronted_guest": "guest_knock_warning",
##          "if_clock_ge_3": "guest_door_face",
##        }
##   DialogueDatabase.get_conditional("guest_caught_early", ctx)
##     -> "guest_door_face"
##
## Each entry maps a "condition key" to a fallback dialogue ID.  Resolution
## order:
##   1. exact flag match (`if_flag_<name>` where the flag is set in `ctx`)
##   2. numeric / time predicate (`if_clock_ge_<N>`, `if_night_ge_<N>`)
##   3. counter / progress predicate (`if_finished_<thing>`,
##      `if_collected_ge_<N>`, `if_act_ge_<N>`)
##   4. "default"
##
## `ctx` is a Dictionary of arbitrary player-state, e.g.:
##   { "flags": {"ate_leftovers": true}, "clock_hour": 3, "finished_tapes": 8 }
static var CONDITIONALS: Dictionary = {
	"guest_caught_early": {
		"id": "guest_caught_early",
		"default": "guest_caught_default",
		"if_clock_ge_3": "guest_door_face",
		"if_finished_tapes": "guest_knock_warning",
	},
	"phone_buzz_now": {
		"id": "phone_buzz_now",
		"default": "phone_missed_call",
		"if_clock_ge_2": "phone_first_call",
		"if_no_signal": "phone_no_signal",
	},
	"ending_speech": {
		"id": "ending_speech",
		"default": "ending_a",
		"if_flag_ending_loop": "ending_b",
		"if_flag_ending_disappear": "ending_c",
		"if_flag_ending_escape": "ending_d",
	},
}

# ---------------------------------------------------------------------------
# Random dialogue groups — same trigger, random line
# ---------------------------------------------------------------------------
##
##   DialogueDatabase.RANDOM_GROUPS["knock_thud"]
##     -> { "id":"knock_thud", "lines": ["note_5_upstairs","note_7_plates",...] }
##   DialogueDatabase.pick_random("knock_thud")
##     -> "note_7_plates"
##
## Optional `weights` (Array[float]) gives each line a relative weight; missing
## or wrong-length weights fall back to uniform selection.  Optional `unique`
## (bool) tracks calls per session so the same line is never repeated until
## every line in the group has been used at least once.
static var RANDOM_GROUPS: Dictionary = {
	"knock_thud": {
		"id": "knock_thud",
		"lines": ["note_5_upstairs", "note_7_plates", "note_2_fridge", "knock_knock_2"],
		"weights": [1.0, 1.0, 0.5, 0.5],
		"unique": true,
	},
	"kitchen_chatter": {
		"id": "kitchen_chatter",
		"lines": ["tape_dinner2023", "lore_ravi_journal", "note_8_room"],
	},
	"front_door_warning": {
		"id": "front_door_warning",
		"lines": ["guest_knock_warning", "knock_act3_warning", "knock_act4_warning"],
	},
}

# Session-local memory for RANDOM_GROUPS unique tracking.
static var _random_seen: Dictionary = {}

# ===========================================================================
# FEATURE 1 — Conditional dialogue
# ===========================================================================
##
## Resolves a conditional group ID against a player-state context.
## Returns the matching dialogue ID (string), or empty string if the group
## does not exist.  See CONDITIONALS above for the predicate grammar.
##
## Example:
##   DialogueDatabase.get_conditional("guest_caught_early", {
##       "flags": {"confronted_guest": true},
##       "clock_hour": 4,
##   }) -> "guest_door_face"
##
## Signature:
##   static func get_conditional(group_id: String, ctx: Dictionary) -> String
static func get_conditional(group_id: String, ctx: Dictionary = {}) -> String:
	if not CONDITIONALS.has(group_id):
		push_warning("DialogueDatabase: unknown conditional group '%s'" % group_id)
		return ""
	var spec: Dictionary = CONDITIONALS[group_id]
	# Extract context buckets once, with safe defaults.
	var flags: Dictionary = ctx.get("flags", {}) as Dictionary
	var clock_hour: int = int(ctx.get("clock_hour", -1))
	var night: int = int(ctx.get("night", 0))
	var finished: Dictionary = ctx.get("finished", {}) as Dictionary
	var collected: int = int(ctx.get("collected", -1))
	var act: int = int(ctx.get("act", -1))
	var extra: Dictionary = ctx.get("extra", {}) as Dictionary
	# Walk the spec in declaration order; first matching predicate wins.
	for key in spec.keys():
		if key == "id" or key == "default":
			continue
		if _predicate_matches(key, flags, clock_hour, night, finished, collected, act, extra):
			return str(spec[key])
	return str(spec.get("default", ""))

# Internal: evaluate a single predicate key against the context buckets.
static func _predicate_matches(
		key: String,
		flags: Dictionary,
		clock_hour: int,
		night: int,
		finished: Dictionary,
		collected: int,
		act: int,
		extra: Dictionary,
		) -> bool:
	if key.begins_with("if_flag_"):
		var flag_name := key.substr(8)
		return bool(flags.get(flag_name, false))
	if key.begins_with("if_clock_ge_"):
		var h := int(key.substr(12))
		return clock_hour >= 0 and clock_hour >= h
	if key.begins_with("if_clock_lt_"):
		var h := int(key.substr(12))
		return clock_hour >= 0 and clock_hour < h
	if key.begins_with("if_night_ge_"):
		var n := int(key.substr(12))
		return night >= n
	if key.begins_with("if_finished_"):
		var what := key.substr(12)
		return bool(finished.get(what, false))
	if key.begins_with("if_collected_ge_"):
		var n := int(key.substr(16))
		return collected >= 0 and collected >= n
	if key.begins_with("if_act_ge_"):
		var a := int(key.substr(10))
		return act >= 0 and act >= a
	if extra.has(key):
		return bool(extra[key])
	return false

# ===========================================================================
# FEATURE 2 — Random dialogue
# ===========================================================================
##
## Picks one dialogue ID from a RANDOM_GROUPS group.  Honors `weights` and
## `unique` per the spec above.  Returns the empty string on a missing group.
##
## Example:
##   DialogueDatabase.pick_random("knock_thud") -> "note_7_plates"
##
## Signature:
##   static func pick_random(group_id: String, ctx: Dictionary = {}) -> String
static func pick_random(group_id: String, ctx: Dictionary = {}) -> String:
	if not RANDOM_GROUPS.has(group_id):
		push_warning("DialogueDatabase: unknown random group '%s'" % group_id)
		return ""
	var spec: Dictionary = RANDOM_GROUPS[group_id]
	var lines: Array = spec.get("lines", []) as Array
	if lines.is_empty():
		return ""
	var weights: Array = spec.get("weights", []) as Array
	var unique: bool = bool(spec.get("unique", false))
	var pool: Array = lines.duplicate()
	if unique:
		var seen: Array = []
		if _random_seen.has(group_id):
			seen = (_random_seen[group_id] as Array).duplicate()
		# Filter pool to unseen lines; reset if exhausted.
		var unseen: Array = []
		for ln in pool:
			if not seen.has(ln):
				unseen.append(ln)
		if unseen.is_empty():
			seen.clear()
			unseen = pool.duplicate()
		pool = unseen
		var chosen: Variant = _weighted_pick(pool, weights)
		seen.append(chosen)
		_random_seen[group_id] = seen
		return str(chosen)  # type stays Variant via wrapper
	return str(_weighted_pick(pool, weights))

# Internal: weighted random pick. Falls back to uniform on mismatch.
static func _weighted_pick(pool: Array, weights: Array) -> Variant:
	if pool.is_empty():
		return ""
	if weights.size() != pool.size():
		return pool[randi() % pool.size()]
	var total := 0.0
	for w in weights:
		total += maxf(0.0, float(w))
	if total <= 0.0:
		return pool[randi() % pool.size()]
	var roll := randf() * total
	var acc := 0.0
	for i in pool.size():
		acc += maxf(0.0, float(weights[i]))
		if roll <= acc:
			return pool[i]
	return pool[pool.size() - 1]

# Resets the per-group "seen" memory (e.g. on new night / new game).
static func reset_random_memory() -> void:
	_random_seen.clear()

# ===========================================================================
# FEATURE 3 — Multi-line dialogue (sequences)
# ===========================================================================
##
## Plays a named sequence by emitting a "show_line" event for each entry,
## with an optional pause between lines, and a final "sequence_finished"
## event.  Subscribers should listen for the events on a node that has
## called `connect_events(emitter)` — see `connect_events` below.
##
## Example:
##   DialogueDatabase.play_sequence("landline_call_home", ctx, emitter)
##
## Signature:
##   static func play_sequence(seq_id: String, ctx: Dictionary,
##                              emitter: Node, speaker: Node = null) -> void
static func play_sequence(
		seq_id: String,
		ctx: Dictionary = {},
		emitter: Node = null,
		speaker: Node = null,
		) -> void:
	if not SEQUENCES.has(seq_id):
		push_warning("DialogueDatabase: unknown sequence '%s'" % seq_id)
		return
	var spec: Dictionary = SEQUENCES[seq_id]
	var lines: Array = spec.get("lines", []) as Array
	if lines.is_empty():
		return
	var pause: float = float(spec.get("pause", 0.5))
	if emitter == null:
		# No emitter: nothing to drive. Tools / tests can call
		# `flatten_sequence(seq_id)` instead.
		return
	if not emitter.has_signal("show_line"):
		push_warning("DialogueDatabase: emitter has no 'show_line' signal")
		return
	for i in lines.size():
		var line_id: String = str(lines[i])
		var text := resolve_text(line_id, ctx)
		emitter.emit_signal("show_line", {
			"id": line_id,
			"text": text,
			"speaker": speaker,
			"sequence": seq_id,
			"index": i,
			"total": lines.size(),
		})
		# Real-time pacing is the caller's job — we just hand off pause hints.
		if pause > 0.0 and i < lines.size() - 1:
			emitter.set("last_pause", pause)
	emitter.emit_signal("sequence_finished", {
		"sequence": seq_id,
		"on_finish": spec.get("on_finish", ""),
		"speaker": speaker,
	})

## Returns the flat list of dialogue IDs in a sequence (useful for tests).
## Signature: static func flatten_sequence(seq_id: String) -> PackedStringArray
static func flatten_sequence(seq_id: String) -> PackedStringArray:
	if not SEQUENCES.has(seq_id):
		return PackedStringArray()
	var spec: Dictionary = SEQUENCES[seq_id]
	var lines: Array = spec.get("lines", []) as Array
	var out := PackedStringArray()
	for ln in lines:
		out.append(str(ln))
	return out

# ===========================================================================
# FEATURE 4 — Dialogue branches (choices)
# ===========================================================================
##
## Returns the choice-list for a branch group ID.  Each choice is a
## Dictionary:
##   { "label": String, "next": String, "set_flag": String (optional) }
## Signature: static func get_choices(branch_id: String) -> Array
static func get_choices(branch_id: String) -> Array:
	if not BRANCHES.has(branch_id):
		push_warning("DialogueDatabase: unknown branch '%s'" % branch_id)
		return []
	return (BRANCHES[branch_id] as Dictionary).get("choices", []) as Array

## Resolves a player choice to the next dialogue ID, optionally mutating a
## shared "flags" Dictionary in `ctx` (so the caller can commit the choice).
##
## Example:
##   DialogueDatabase.choose("tape_dinner1998_reaction", "cautious", ctx)
##     -> "note_3_hallway"
##     (and ctx["flags"]["heard_about_guest"] = true)
##
## Signature:
##   static func choose(branch_id: String, label: String,
##                       ctx: Dictionary = {}) -> String
static func choose(branch_id: String, label: String, ctx: Dictionary = {}) -> String:
	var choices := get_choices(branch_id)
	for ch in choices:
		var choice: Dictionary = ch
		if str(choice.get("label", "")) == label:
			if choice.has("set_flag"):
				if not ctx.has("flags"):
					ctx["flags"] = {}
				(ctx["flags"] as Dictionary)[str(choice["set_flag"])] = true
			return str(choice.get("next", ""))
	push_warning("DialogueDatabase: no choice '%s' in branch '%s'" % [label, branch_id])
	return ""

## Convenience for branches whose prompt is also a dialogue entry — returns
## the prompt's text, or empty string if the branch does not declare one.
## Signature: static func branch_prompt_text(branch_id: String,
##                                            ctx: Dictionary = {}) -> String
static func branch_prompt_text(branch_id: String, ctx: Dictionary = {}) -> String:
	if not BRANCHES.has(branch_id):
		return ""
	var spec: Dictionary = BRANCHES[branch_id]
	var prompt_id: String = str(spec.get("prompt_id", ""))
	if prompt_id == "":
		return ""
	return resolve_text(prompt_id, ctx)

# ===========================================================================
# FEATURE 5 — Localization hooks
# ===========================================================================
##
## All dialogue accessors route through `resolve_text()` so that any line
## can be overridden by the current locale's JSON file without re-wiring
## the scene scripts.  Lookup keys: `<id>_text`, then `<id>`, then the
## English fallback.  If no localization exists, the in-memory English text
## is used.
##
## Example (Spanish locale):
##   TranslationManager.set_locale("es")
##   DialogueDatabase.resolve_text("ui_pause_title")
##     -> "PAUSADO"
##     (if locales/es.json maps "ui_pause_title_text" -> "PAUSADO")
##
## Note: TranslationManager.t() handles missing-key fallback automatically.

static var _diag_last_locale: String = ""

## Resolves a dialogue ID's text for the current locale, applying any
## {placeholder} substitution from the optional `ctx` Dictionary.
## Signature: static func resolve_text(line_id: String,
##                                      ctx: Dictionary = {}) -> String
static func resolve_text(line_id: String, ctx: Dictionary = {}) -> String:
	if not DIALOGUE.has(line_id):
		return ""
	var entry: Dictionary = DIALOGUE[line_id]
	var raw: String = str(entry.get("text", ""))
	# Localization hook — query TranslationManager for an override key.
	var locale: String = TranslationManager.get_locale()
	if locale != _diag_last_locale:
		_diag_last_locale = locale
	var key1 := "%s_text" % line_id
	var key2 := line_id
	var translated := TranslationManager.t(key1)
	if translated.begins_with("[") and translated.ends_with("]"):
		# No override for key1 — try the bare id.
		var fb := TranslationManager.t(key2)
		if not (fb.begins_with("[") and fb.ends_with("]")):
			translated = fb
	if not (translated.begins_with("[") and translated.ends_with("]")):
		raw = translated
	# Placeholder substitution, e.g. "Picked up: {item_name}"
	for k in ctx.keys():
		var placeholder := "{%s}" % k
		if raw.find(placeholder) != -1:
			raw = raw.replace(placeholder, str(ctx[k]))
	return raw

## Convenience: localized audio path (currently locale-invariant but kept
## symmetric with resolve_text so callers can swap on locale later).
## Signature: static func resolve_audio(line_id: String) -> String
static func resolve_audio(line_id: String) -> String:
	if not DIALOGUE.has(line_id):
		return ""
	return str(DIALOGUE[line_id].get("audio_path", ""))

# ===========================================================================
# FEATURE 6 — Dialogue search
# ===========================================================================
##
## Case-insensitive keyword search over dialogue text, character names, and
## category.  Empty keyword returns every entry.  Results are a Dictionary
## keyed by ID; values are the full entries.
##
## Example:
##   DialogueDatabase.search("dinner") -> 12 entries containing "dinner"
##
## Signature: static func search(keyword: String,
##                                opts: Dictionary = {}) -> Dictionary
static func search(keyword: String, opts: Dictionary = {}) -> Dictionary:
	var out: Dictionary = {}
	var needle: String = keyword.strip_edges().to_lower()
	var search_text: bool = bool(opts.get("search_text", true))
	var search_character: bool = bool(opts.get("search_character", true))
	var search_category: bool = bool(opts.get("search_category", false))
	var category_filter: String = String(opts.get("category", ""))
	for id in DIALOGUE.keys():
		var entry: Dictionary = DIALOGUE[id]
		if category_filter != "" and str(entry.get("category", "")) != category_filter:
			continue
		if needle == "":
			out[id] = entry
			continue
		var hay: String = ""
		if search_text:
			hay += " " + str(entry.get("text", "")).to_lower()
		if search_character:
			hay += " " + str(entry.get("character", "")).to_lower()
		if search_category:
			hay += " " + str(entry.get("category", "")).to_lower()
		if hay.find(needle) != -1:
			out[id] = entry
	return out

## Convenience: returns just the IDs (not the entries) matching a search.
## Signature: static func search_ids(keyword: String,
##                                    opts: Dictionary = {}) -> Array
static func search_ids(keyword: String, opts: Dictionary = {}) -> Array:
	return (search(keyword, opts)).keys()

# ===========================================================================
# FEATURE 7 — Dialogue export (JSON for translation teams)
# ===========================================================================
##
## Writes every dialogue ID + text + audio path + category + character to a
## JSON file at `path`.  Optionally also writes sequences, branches,
## conditionals and random groups under a `_meta` block so translators get
## everything in one bundle.  Returns true on success.
##
## Example:
##   DialogueDatabase.export_json("user://dialogue_dump.json")
##   DialogueDatabase.export_json("/tmp/all.json", {"include_extras": true})
##
## Signature: static func export_json(path: String,
##                                    opts: Dictionary = {}) -> bool
static func export_json(path: String, opts: Dictionary = {}) -> bool:
	var include_extras: bool = bool(opts.get("include_extras", true))
	var payload: Dictionary = {
		"_meta": {
			"exported_at": Time.get_datetime_string_from_system(true),
			"locale": TranslationManager.get_locale(),
			"count": DIALOGUE.size(),
			"version": "1.0",
		},
		"lines": {},
	}
	var sorted_ids := DIALOGUE.keys()
	sorted_ids.sort()
	for id in sorted_ids:
		var entry: Dictionary = DIALOGUE[id]
		payload["lines"][id] = {
			"category": str(entry.get("category", "")),
			"character": str(entry.get("character", "")),
			"text": str(entry.get("text", "")),
			"audio_path": str(entry.get("audio_path", "")),
		}
	if include_extras:
		payload["sequences"] = SEQUENCES.duplicate(true)
		payload["branches"] = BRANCHES.duplicate(true)
		payload["conditionals"] = CONDITIONALS.duplicate(true)
		payload["random_groups"] = RANDOM_GROUPS.duplicate(true)
	var dir_path := path.get_base_dir()
	if dir_path != "" and not DirAccess.dir_exists_absolute(dir_path):
		var mk := DirAccess.make_dir_recursive_absolute(dir_path)
		if mk != OK:
			push_warning("DialogueDatabase: could not create directory '%s'" % dir_path)
			return false
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("DialogueDatabase: could not open '%s' for writing" % path)
		return false
	f.store_string(JSON.stringify(payload, "  "))
	f.close()
	return true

## Convenience: return the export payload as a JSON String without writing a
## file.  Useful for in-engine previews or piping into network tools.
## Signature: static func export_payload(opts: Dictionary = {}) -> String
static func export_payload(opts: Dictionary = {}) -> String:
	var tmp_path := "user://__dialogue_export_tmp.json"
	if export_json(tmp_path, opts):
		var f := FileAccess.open(tmp_path, FileAccess.READ)
		if f == null:
			return ""
		var s := f.get_as_text()
		f.close()
		DirAccess.remove_absolute(tmp_path)
		return s
	return ""

# ===========================================================================
# Event-bus wiring helper (for consumers that prefer signal-based flow)
# ===========================================================================
##
## Emits a small set of events on `emitter` to give consumers a stable
## contract.  We do this defensively — create the signals if missing so
## callers don't have to remember the exact signal names.
##
## Signals created (idempotent):
##   show_line(payload: Dictionary)
##   sequence_finished(payload: Dictionary)
##   branch_prompted(payload: Dictionary)
##
## Signature: static func connect_events(emitter: Node) -> void
static func connect_events(emitter: Node) -> void:
	if emitter == null:
		return
	if not emitter.has_signal("show_line"):
		emitter.add_user_signal("show_line", [{"name": "payload", "type": TYPE_DICTIONARY}])
	if not emitter.has_signal("sequence_finished"):
		emitter.add_user_signal("sequence_finished", [{"name": "payload", "type": TYPE_DICTIONARY}])
	if not emitter.has_signal("branch_prompted"):
		emitter.add_user_signal("branch_prompted", [{"name": "payload", "type": TYPE_DICTIONARY}])