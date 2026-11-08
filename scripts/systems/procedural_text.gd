extends Node

## Procedural Text — five text generators used by the lore layer.
##
## All five functions are pure (no scene side effects) and take an optional
## `rng: RandomNumberGenerator` so callers can reproduce a run by passing a
## seeded RNG (used by the daily seed / replay log).
##
##   1. generate_whisper()        — short, breath-fragment whispers
##   2. generate_note()           — scribbled notes, Ravi's "handwriting"
##   3. generate_letter()         — letters from Ravi to Aarav
##   4. generate_diary_entry()    — dated diary entries
##   5. generate_tape_transcript()— fake cassette transcripts
##
## These don't load any external resources and don't print to the console.
## They are referenced from the house_builder / story_details / photo_wall
## flows; if no caller asks for one yet, that's fine — the functions are
## self-contained.

# ============================================================================
# 1. WHISPERS
# ============================================================================
# Short, breathy fragments the player can hear in the dark. Grammar rules:
#   - One of four sentence shapes (Subject+Verb, Imperative, Question, Fragment)
#   - Punctuation biased toward ellipses (the breath trails off).
#   - Lowercase by default to feel like a voice in the room, not a title.
#
# Output is one line, <= 60 chars, no trailing newline.

const WHISPER_SUBJECTS: Array[String] = [
	"he", "she", "they", "the house", "the dark", "your name", "the door",
	"the chair", "the stairs", "someone", "a child", "the uncle",
	"the photograph", "the clock", "the hallway", "a hand", "no one",
]

const WHISPER_VERBS: Array[String] = [
	"is waiting", "remembers", "won't let go", "is still here",
	"heard you", "saw you", "left the light on", "left the door open",
	"hid the key", "counted the steps", "wrote it down", "told me",
	"came back", "never left", "is outside", "is in the basement",
	"is breathing", "is pretending to sleep", "forgot to lock it",
]

const WHISPER_IMPERATIVES: Array[String] = [
	"don't open the door", "don't turn around", "don't look at the photo",
	"don't answer", "stay downstairs", "stay in the light", "go back to bed",
	"go check the basement", "leave the key on the table", "put the phone down",
	"say his name", "count to thirteen", "keep the radio on",
	"close your eyes", "open the window", "lock the basement door",
]

const WHISPER_QUESTIONS: Array[String] = [
	"are you still awake", "did you lock the back door", "is that you upstairs",
	"do you remember the funeral", "did you hear the car last night",
	"why did you come back", "is he still in the chair",
	"whose coat is on the hook", "who is in the kitchen",
	"can you see me from there", "is the candle still lit",
	"did you read the note", "do you know what he did",
]

const WHISPER_FRAGMENTS: Array[String] = [
	"behind the curtain", "under the floorboards", "in the second drawer",
	"the spare key", "the brown envelope", "the same dream again",
	"the kitchen at 2:13", "the third step creaks", "the light in the yard",
	"his shoes are still by the door", "her coat is still on the chair",
	"the radio won't stop", "the hum", "the smell of food",
	"a voice like his, but not his",
]

const WHISPER_OPENERS: Array[String] = [
	"psst", "hey", "listen", "be careful", "remember", "you",
	"aarav", "beta", "don't", "wait",
]


func generate_whisper(rng: RandomNumberGenerator = null) -> String:
	var r: RandomNumberGenerator = _rng(rng)
	var shape: int = r.randi_range(0, 3)
	var line: String = ""
	match shape:
		0:
			# Subject + Verb
			line = "%s %s" % [_pick(WHISPER_SUBJECTS, r), _pick(WHISPER_VERBS, r)]
		1:
			# Imperative
			line = _pick(WHISPER_IMPERATIVES, r)
		2:
			# Question
			line = "%s?" % _pick(WHISPER_QUESTIONS, r)
		_:
			# Bare fragment (most unsettling)
			line = _pick(WHISPER_FRAGMENTS, r)
	# 25% of the time, prepend a soft opener ("psst, " / "listen, ").
	if r.randf() < 0.25:
		line = "%s, %s" % [_pick(WHISPER_OPENERS, r), line]
	# Punctuation rule: ~60% ellipsis, ~30% period, ~10% exclamation.
	var p: float = r.randf()
	if p < 0.6:
		line = "%s..." % line
	elif p < 0.9:
		line = "%s." % line
	else:
		line = "%s!" % line
	# Lowercase the first character for a "voice" feel, unless it begins with
	# a proper name (capital "Aarav" / "He" / "She" / "They").
	if line.length() > 0:
		var first: String = line.substr(0, 1)
		if first != first.to_upper() or line.length() < 2:
			pass
		else:
			# Only lowercase if it isn't a proper name in our opener list.
			var is_proper: bool = false
			for opener in WHISPER_OPENERS:
				if opener.length() > 0 and opener.substr(0, 1) == first \
						and line.begins_with("%s," % opener):
					is_proper = true
					break
			if not is_proper and not line.begins_with("Aarav") \
					and not line.begins_with("Someone") \
					and not line.begins_with("The "):
				line = first.to_lower() + line.substr(1)
	return line


# ============================================================================
# 2. NOTES
# ============================================================================
# Handwritten-looking notes Ravi scrawled around the house. We emulate
# "handwriting" with:
#   - ALL CAPS run-together words
#   - random mis-capitalisations ("rEMEMber")
#   - crossed-out words using ~~word~~
#   - arrows: "->" / "=>"
#   - coffee-stain line at the bottom (~~~)
#   - one-word title on the first line, indented 0..2 spaces.
#
# Each note is 3..5 lines.

const NOTE_TITLES: Array[String] = [
	"REMINDER", "TO MYSELF", "DO NOT FORGET", "CHECK LIST",
	"KITCHEN", "BASEMENT", "FRONT DOOR", "CALL HER BACK",
	"TONIGHT", "BEFORE BED", "GROCERY", "MEDICINE",
	"THE LIGHT", "HE WROTE", "PHONE NUMBERS",
]

const NOTE_LINE_TEMPLATES: Array[String] = [
	"buy %s for dinner",
	"%s is in the %s drawer",
	"check the %s before bed",
	"don't forget to %s the %s",
	"call %s re: %s",
	"left the %s in the %s",
	"%s -> %s by morning",
	"%s asked about %s again",
	"why is the %s %s",
	"the %s was %s last night",
	"~~%s~~ then %s",
	"see note about %s on page %s",
	"%s: 2:13 again",
	"meds: %s in the %s",
	"aarav: %s",
	"grandma's %s -> %s",
]

const NOTE_NOUNS: Array[String] = [
	"milk", "bread", "rice", "oil", "sugar", "tea", "eggs", "salt",
	"matches", "candles", "batteries", "tape", "the spare key",
	"the brown envelope", "the photograph", "the alarm clock",
	"the gate latch", "the fuse box", "the front step", "the basement",
	"the upstairs hallway", "the kitchen drawer", "the dining chair",
]

const NOTE_PEOPLE: Array[String] = [
	"aarav", "the doctor", "mohan", "priya", "the neighbour", "the lawyer",
	"the bank", "the pharmacy", "the priest", "his sister",
]

const NOTE_VERBS: Array[String] = [
	"lock", "unlock", "check", "open", "close", "move", "count",
	"replace", "throw out", "wash", "wipe down", "cover",
]

const NOTE_DESCRIPTORS: Array[String] = [
	"open again", "wet", "cold", "missing", "loose", "broken",
	"smells wrong", "out of place", "not where I left it", "ticking",
]


func generate_note(rng: RandomNumberGenerator = null) -> String:
	var r: RandomNumberGenerator = _rng(rng)
	var lines: Array[String] = []
	# Title line — 0..2 leading spaces, the title, an exclamation sometimes.
	var indent: String = " ".repeat(r.randi_range(0, 2))
	var title: String = _pick(NOTE_TITLES, r)
	if r.randf() < 0.3:
		title = "%s!" % title
	lines.append("%s%s" % [indent, title])
	# 3..5 body lines.
	var n_lines: int = r.randi_range(3, 5)
	for _i in n_lines:
		var raw: String = _fill_template(_pick(NOTE_LINE_TEMPLATES, r), r)
		# 30% chance: a single letter is mis-capitalised to fake a scribble.
		if r.randf() < 0.3 and raw.length() > 1:
			raw = _scribble_word(raw, r)
		# 20% chance: a "->" arrow gets replaced by a "=>" arrow.
		if "->" in raw and r.randf() < 0.2:
			raw = raw.replace("->", "=>")
		lines.append(raw)
	# Coffee-stain footer ~ 50% of the time.
	if r.randf() < 0.5:
		lines.append("~~~")
	return "\n".join(lines)


# ============================================================================
# 3. LETTERS
# ============================================================================
# A short letter in Ravi's voice — addressed to Aarav, dated, with a
# salutation, 2..4 body paragraphs, a closing. Tone is gentle, slightly
# formal, the way an older Indian uncle writes: "Dear beta," / "Your chacha."

const LETTER_GREETINGS: Array[String] = [
	"Dear Aarav,", "Dear beta,", "My dear boy,", "Aarav beta,",
	"Beta,", "My child,", "Dearest Aarav,",
]

const LETTER_OPENINGS: Array[String] = [
	"I am writing this from the kitchen table.",
	"It is late again and the clock says 2:13.",
	"I sat down with the radio on, low, the way your grandma liked it.",
	"The house is quiet in the way it gets after midnight.",
	"By the time you read this I will have said most of it out loud already.",
	"Your grandmother's chair is still pulled out from dinner.",
]

const LETTER_BODY: Array[String] = [
	"I do not write to make you sad. I write because the words are louder in my head than on the page, and on the page I can at least fold them up and put them in a drawer.",
	"The house is the same. The calendar is still on October. I keep meaning to turn the page, but the month is the only one that feels honest.",
	"I have been thinking about the last time you came home. You did not stay long. That is alright. I only wanted to say that the door was never locked from this side.",
	"Your grandmother keeps asking when you will visit. I tell her soon. I have been telling her soon for a long time. She is patient the way the dead are patient.",
	"I found the brown envelope again. I have not opened it. I think I will leave it for you to open, if you ever want to. If you do not, that is also alright.",
	"There is food in the fridge. I cooked for both of us, as I do, even though it is only me at the table. I will stop doing this when the fridge stops working.",
	"I heard the gate latch again last night. It does that in October. The wind, the wood, the angle of the moon. I am not afraid of it. I am only tired of explaining it to myself.",
	"Take care of yourself, beta. Eat on time. Do not answer the phone after eleven. The uncles who call after eleven are not selling anything good.",
]

const LETTER_CLOSINGS: Array[String] = [
	"With love,", "Your chacha,", "As always,", "With both hands,",
	"From the kitchen table,", "With a long sigh,",
]

const LETTER_SIGNOFFS: Array[String] = [
	"Nadeem", "— Ravi", "Chacha", "Uncle Nadeem", "R.",
]


func generate_letter(rng: RandomNumberGenerator = null) -> String:
	var r: RandomNumberGenerator = _rng(rng)
	var parts: Array[String] = []
	parts.append(_pick(LETTER_GREETINGS, r))
	parts.append("")
	# 2..4 paragraphs, each drawn from OPENINGS + BODY, separated by blank line.
	var n_paras: int = r.randi_range(2, 4)
	var first: bool = true
	for i in n_paras:
		if first:
			parts.append(_pick(LETTER_OPENINGS, r))
			first = false
		else:
			parts.append(_pick(LETTER_BODY, r))
		parts.append("")
	parts.append(_pick(LETTER_CLOSINGS, r))
	parts.append(_pick(LETTER_SIGNOFFS, r))
	return "\n".join(parts)


# ============================================================================
# 4. DIARY ENTRIES
# ============================================================================
# A dated diary entry — header with the date, then 2..3 short paragraphs.
# Voice is third-person clinical ("I did X. Then I did Y."), which fits the
# house's tone: someone who is trying very hard to write the events down
# without feeling them.

const DIARY_TEMPLATES: Array[String] = [
	"up at 5:%02d. made tea. sat in the chair by the window.",
	"the radio said something about rain. it did not rain.",
	"%s came by. did not stay. took a photograph on the way out.",
	"counted the %s again. there are still %d. i keep losing count at %d.",
	"aarav did not call. i did not call him. we are even.",
	"the clock in the %s is still on 2:13. the others, also.",
	"ate dinner alone. the plate on the left was not used.",
	"wrote a letter. did not send it. filed it in the brown envelope.",
	"the gate latch was loose again. tightened it. it was loose again by morning.",
	"grandma asked for %s. i said we were out. we were not out.",
	"stood in the %s for a long time. the light was the same as last october.",
	"the %s is making a sound it should not make.",
	"heard a car at %d:%02d. did not look out.",
	"a moth on the %s. it would not move. i left it alone.",
	"the smell of %s in the %s again. the same as the month he left.",
]

const DIARY_NOUNS: Array[String] = [
	"spoons", "chairs", "photos", "keys", "shoes", "envelopes",
	"drawers", "cups", "matches", "candles", "pages",
]

const DIARY_PEOPLE: Array[String] = [
	"the postman", "priya", "mohan", "the doctor", "the neighbour",
	"the lawyer's clerk",
]

const DIARY_ROOMS: Array[String] = [
	"hallway", "kitchen", "basement", "upstairs landing",
	"grandma's room", "front porch", "dining room",
]

const DIARY_OBJECTS: Array[String] = [
	"ceiling fan", "fridge", "radio", "wall clock", "kitchen tap",
	"front gate", "basement door", "dining chair",
]

const DIARY_FOODS: Array[String] = [
	"dal", "rice", "tea", "papad", "pickle",
]

const DIARY_SMELLS: Array[String] = [
	"ghee", "cardamom", "old paper", "rain on dust", "neem",
]


func generate_diary_entry(date: Dictionary = {}, rng: RandomNumberGenerator = null) -> String:
	var r: RandomNumberGenerator = _rng(rng)
	var parts: Array[String] = []
	# Header — date stamp.
	parts.append(_format_date(date))
	parts.append("---")
	# 2..3 body lines.
	var n_lines: int = r.randi_range(2, 3)
	for i in n_lines:
		var tpl: String = _pick(DIARY_TEMPLATES, r)
		parts.append(_fill_template(tpl, r))
	return "\n".join(parts)


func _format_date(d: Dictionary) -> String:
	# Accepts {y, m, d} or returns today.
	var y: int = int(d.get("y", 0))
	var m: int = int(d.get("m", 0))
	var dd: int = int(d.get("d", 0))
	if y == 0 or m == 0 or dd == 0:
		var now: Dictionary = Time.get_datetime_dict_from_system()
		y = int(now.get("year", 2021))
		m = int(now.get("month", 10))
		dd = int(now.get("day", 23))
	# Format as "23 OCTOBER 2021" (matches the wall calendar style).
	var months: Array[String] = [
		"", "JANUARY", "FEBRUARY", "MARCH", "APRIL", "MAY", "JUNE",
		"JULY", "AUGUST", "SEPTEMBER", "OCTOBER", "NOVEMBER", "DECEMBER",
	]
	var mname: String = "MONTH"
	if m >= 1 and m <= 12:
		mname = months[m]
	return "%02d %s %04d" % [dd, mname, y]


# ============================================================================
# 5. TAPE TRANSCRIPTS
# ============================================================================
# A fake cassette / miniDV transcript. Header block with title, side, date,
# counter. Then a body that mixes bracketed room-tone notes with spoken
# dialogue. The dialogue is in a slightly slowed, formal tone — fits the
# uncle's voice and the medium (old tapes).

const TAPE_TITLES: Array[String] = [
	"SIDE A — FOR THE BOY",
	"SIDE B — OCTOBER",
	"SIDE A — BASEMENT NOTES",
	"SIDE B — KITCHEN, 2:13",
	"MIXDOWN — WHAT I MEANT TO SAY",
	"SIDE A — BEFORE THE CALL",
	"SIDE B — THE GATE",
	"SIDE A — THE PHOTOGRAPHS",
	"SIDE B — FOR HER",
	"SIDE A — THE LAST LETTER",
]

const TAPE_DIALOGUE: Array[String] = [
	"This is Nadeem. The date is on the box. I'm talking because the radio is off and the house is too quiet.",
	"I'm going to say this once and then I'm going to put the tape in the drawer with the others.",
	"Aarav, if you ever play this back, I want you to know the kitchen table is where I sat when your grandmother told me about you.",
	"There is a brown envelope on the second shelf. I'm not going to open it on tape. That would be the wrong kind of honest.",
	"The clock in the hallway stopped at 2:13 in the year you left. I have not had it repaired. I'm not sure I want to.",
	"I'm going to pause here for a second. [pause] Okay. I think I have said what I meant to say.",
	"I have counted the chairs in the dining room. There are still four. I have not removed the fourth one. I'm not ready.",
	"Listen to me, beta. When you come back, do not come at night. Come in the morning. The morning is honest.",
	"There is a sound the house makes in October that I have never been able to record properly. It is just under the radio.",
	"I'm signing off. I'll rewind this myself. Don't ask Mohan to do it, he never threads it right.",
	"The gate latch is a small thing. I have been meaning to fix it. Every time I fix it, it comes loose by morning.",
	"This tape is Side B. There is no Side C. That is also a kind of decision.",
]

const TAPE_BRACKETS: Array[String] = [
	"[room tone — fridge hum]",
	"[radio — low, classical]",
	"[a car passes outside, no headlights]",
	"[long pause]",
	"[the gate latch clicks twice]",
	"[a match is struck, then a long breath out]",
	"[a moth hits the lamp]",
	"[paper shuffled]",
	"[the kitchen tap, briefly]",
	"[a clock, faintly, two streets over]",
	"[someone walks up the stairs, then stops]",
	"[the radio is turned up for a moment, then back down]",
]


func generate_tape_transcript(rng: RandomNumberGenerator = null) -> String:
	var r: RandomNumberGenerator = _rng(rng)
	var parts: Array[String] = []
	# Header block.
	var title: String = _pick(TAPE_TITLES, r)
	parts.append(title)
	parts.append("recorded: %s" % _format_date({}))
	parts.append("counter: %05d" % r.randi_range(0, 99999))
	parts.append("---")
	# 4..7 alternating lines: dialogue, bracket, dialogue, bracket, ...
	var n: int = r.randi_range(4, 7)
	for i in n:
		if i % 2 == 0:
			parts.append(_pick(TAPE_DIALOGUE, r))
		else:
			parts.append(_pick(TAPE_BRACKETS, r))
	# Footer.
	parts.append("[end of side]")
	return "\n".join(parts)


# ============================================================================
# Helpers
# ============================================================================

func _rng(rng: RandomNumberGenerator) -> RandomNumberGenerator:
	if rng != null:
		return rng
	return RandomNumberGenerator.new()


func _pick(arr: Array, r: RandomNumberGenerator) -> String:
	if arr.is_empty():
		return ""
	return String(arr[r.randi() % arr.size()])


# Replace %s and %d tokens in a template with values drawn from the
# appropriate source lists. Always supplies enough substitutions.
func _fill_template(tpl: String, r: RandomNumberGenerator) -> String:
	# First, count how many %s and %d tokens the template has.
	var n_s: int = tpl.count("%s")
	var n_d: int = tpl.count("%d")
	# Build the substitution args list in template order.
	var out: String = tpl
	for _i in n_s:
		var word: String = _pick_random_word(r)
		# Replace the FIRST remaining %s with this word.
		var idx: int = out.find("%s")
		if idx == -1:
			break
		out = out.substr(0, idx) + word + out.substr(idx + 2)
	for _i in n_d:
		var num: int = r.randi_range(1, 13)
		var idx2: int = out.find("%d")
		if idx2 == -1:
			break
		# Check if it's %02d (two-digit zero-padded).
		var back2: String = ""
		if idx2 >= 2:
			back2 = out.substr(idx2 - 2, 4)
		if back2 == "%02d":
			out = out.substr(0, idx2 - 2) + "%02d" % num + out.substr(idx2 + 4)
		else:
			out = out.substr(0, idx2) + str(num) + out.substr(idx2 + 2)
	return out


# Pick a random word from the union of note noun/person/verb/etc. lists.
func _pick_random_word(r: RandomNumberGenerator) -> String:
	var pool: Array = []
	pool.append_array(NOTE_NOUNS)
	pool.append_array(NOTE_PEOPLE)
	pool.append_array(NOTE_VERBS)
	pool.append_array(NOTE_DESCRIPTORS)
	pool.append_array(DIARY_NOUNS)
	pool.append_array(DIARY_PEOPLE)
	pool.append_array(DIARY_ROOMS)
	pool.append_array(DIARY_OBJECTS)
	pool.append_array(DIARY_FOODS)
	pool.append_array(DIARY_SMELLS)
	if pool.is_empty():
		return "something"
	return String(pool[r.randi() % pool.size()])


# Make one word in `line` look hand-scribbled. Picks a random word boundary
# and mis-capitalises a letter inside it, e.g. "remember" -> "rEMEMber".
func _scribble_word(line: String, r: RandomNumberGenerator) -> String:
	var words: PackedStringArray = line.split(" ", false)
	if words.size() == 0:
		return line
	var wi: int = r.randi() % words.size()
	var w: String = String(words[wi])
	if w.length() < 2:
		return line
	var ci: int = r.randi_range(1, w.length() - 1)
	var c: String = w.substr(ci, 1)
	# 50/50 uppercase or lowercase flip.
	if r.randf() < 0.5:
		w = w.substr(0, ci) + c.to_upper() + w.substr(ci + 1)
	else:
		w = w.substr(0, ci) + c.to_lower() + w.substr(ci + 1)
	words[wi] = w
	return " ".join(words)
