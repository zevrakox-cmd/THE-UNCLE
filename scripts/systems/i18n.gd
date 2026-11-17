extends RefCounted
## I18N: English / Urdu (casual Pakistani Urdu, Urdu script) for written text, spoken lines and subtitles.
## Three independent choices live in A11y: ui_language (menus, objectives, prompts), voice_language (which audio plays) and
## subtitle_language ("en" / "ur" / "off"). English is the source language in code; Urdu comes from data/i18n_ur.json
## (built by tools/build_i18n.py). Anything without an Urdu entry falls back to English.
##   I18N.t("NEW GAME")                        # UI language
##   I18N.sub("Arham", text, stem)             # -> [speaker, text] in the subtitle language (or ["", ""] when off)
##   I18N.voice_path("res://assets/audio/voice/x.wav")   # -> the Urdu voice file when the voice language is Urdu

const DATA := "res://data/i18n_ur.json"
const FONT_UR := "res://assets/ui/fonts/NotoNastaliqUrdu.ttf"
const FONT_UR_UI := "res://assets/ui/fonts/NotoNaskhArabic.ttf"
static var _loaded := false
static var _ur: Dictionary = {}
static var _font_ur: Font = null
static var _font_ur_ui: Font = null
static var _identity_names: RegEx = null


## Presentation-only migration for old save text and compatibility lookup keys.
## Resource paths, audio stems and gameplay identifiers are never rewritten.
static func _canonical_text(text: String) -> String:
	if text.begins_with("res://") or text.begins_with("user://"):
		return text
	if _identity_names == null:
		_identity_names = RegEx.new()
		_identity_names.compile(r"(?i)\b(?:arham|aarav|chacha|ravi)\b")
	var result: String = text
	var matches: Array[RegExMatch] = _identity_names.search_all(text)
	for index: int in range(matches.size() - 1, -1, -1):
		var found: RegExMatch = matches[index]
		var previous: String = found.get_string()
		var replacement: String = "Chachu" if previous.to_lower() == "chacha" else "Noor"
		if previous.to_lower() == "ravi":
			replacement = "Nadeem"
		if previous == previous.to_upper():
			replacement = replacement.to_upper()
		result = result.substr(0, found.get_start()) + replacement + result.substr(found.get_end())
	return result.replace("Uncle Nadeem", "Chachu Nadeem").replace("ارحم", "نور").replace("آرہام", "نور").replace("آراو", "نور").replace("چچا", "چاچو")


static func _a11y() -> Node:
	var loop := Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("A11y") if loop != null else null


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	if FileAccess.file_exists(DATA):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		if typeof(parsed) == TYPE_DICTIONARY:
			_ur = parsed
	# the authored notes carry their own Urdu (data/notes.json title_ur / text_ur): make t() find it
	if FileAccess.file_exists("res://data/notes.json"):
		var notes = JSON.parse_string(FileAccess.get_file_as_string("res://data/notes.json"))
		if typeof(notes) == TYPE_ARRAY:
			if not _ur.has("strings"):
				_ur["strings"] = {}
			var st: Dictionary = _ur["strings"]
			for e in notes:
				if typeof(e) != TYPE_DICTIONARY:
					continue
				for pair in [["title_en", "title_ur"], ["text_en", "text_ur"]]:
					var en := String(e.get(pair[0], ""))
					var ur := String(e.get(pair[1], ""))
					if en != "" and ur != "" and not st.has(en):
						st[en] = ur
	if ResourceLoader.exists(FONT_UR):
		_font_ur = load(FONT_UR) as Font
	if ResourceLoader.exists(FONT_UR_UI):
		_font_ur_ui = load(FONT_UR_UI) as Font


static func _lang(prop: String, default := "en") -> String:
	var a := _a11y()
	if a == null:
		return default
	var v = a.get(prop)
	return String(v) if v != null else default


static func ui_lang() -> String: return _lang("ui_language")
static func voice_lang() -> String: return _lang("voice_language")
## With the voices off the words ARE the dialogue: "off" subtitles fall back to the menu language so nothing goes unsaid.
static func sub_lang() -> String:
	var l := _lang("subtitle_language")
	return ui_lang() if l == "off" and not voices_on() else l
static func voices_on() -> bool:
	var a := _a11y()
	return a == null or bool(a.get("voices_on"))
static func is_ur_ui() -> bool: return ui_lang() == "ur"


static func _strings() -> Dictionary:
	_load()
	return _ur.get("strings", {})


static func _translate(en: String) -> String:
	var d := _strings()
	var canonical: String = _canonical_text(en)
	if d.has(canonical):
		return _canonical_text(String(d[canonical]))
	return _canonical_text(String(d[en])) if d.has(en) else canonical


## Written UI text (menus, objectives, prompts) in the UI language.
static func t(en: String) -> String:
	if en == "" or ui_lang() != "ur":
		return _canonical_text(en)
	return _translate(en)


## Same, with printf-style arguments applied AFTER translating the template.
static func tf(template: String, args: Array) -> String:
	return t(template) % args


static func speaker(en: String, lang: String = "") -> String:
	_load()
	if lang == "":
		lang = sub_lang()
	if lang != "ur":
		return _canonical_text(en)
	var sp: Dictionary = _ur.get("speakers", {})
	return _canonical_text(String(sp[en])) if sp.has(en) else _canonical_text(en)


## Subtitle for a spoken line: [speaker, text]; both empty when subtitles are off. `stem` is the voice-file stem.
static func sub(speaker_en: String, text_en: String, stem: String = "") -> Array:
	var lang := sub_lang()
	if lang == "off":
		return ["", ""]
	if lang != "ur":
		return [_canonical_text(speaker_en), _canonical_text(text_en)]
	_load()
	var dlg: Dictionary = _ur.get("dialogue", {})
	var text := String(dlg[stem]) if stem != "" and dlg.has(stem) else _translate(text_en)
	return [speaker(speaker_en, "ur"), text]


## Subtitle for a plain (non-voiced) line such as "That door... was not there before."
static func sub_text(speaker_en: String, text_en: String) -> Array:
	return sub(speaker_en, text_en, "")


## A plain subtitle string in the subtitle language ("" when off).
static func sub_str(en: String) -> String:
	var l := sub_lang()
	if l == "off":
		return ""
	return _translate(en) if l == "ur" else _canonical_text(en)


## Voice file to play: the Urdu take (assets/audio/voice_ur/<stem>.mp3|.wav) when the voice language is Urdu and the file exists.
static func voice_path(path: String) -> String:
	if voice_lang() == "en" and _lang("voice_set", "original") == "deepgram":
		var dg := "res://assets/audio/voice_final/en_dg/%s.ogg" % stem_of(path)
		if ResourceLoader.exists(dg):
			return dg
	var processed := "res://assets/audio/voice_final/%s/%s.ogg" % [voice_lang(), stem_of(path)]
	if ResourceLoader.exists(processed):
		return processed
	if voice_lang() != "ur":
		return _ogg_if_gone(path)
	var ur := path.replace("/audio/voice/", "/audio/voice_ur/")
	for ext in [".mp3", ".wav", ".ogg"]:
		var cand: String = ur.get_basename() + String(ext)
		if ResourceLoader.exists(cand):
			return cand
	return _ogg_if_gone(path)


## The audio pass (Hydrogen, 16 Nov) turned the .wav voice takes into .ogg beside them: an old .wav path still plays.
static func _ogg_if_gone(path: String) -> String:
	if path.ends_with(".wav") and not ResourceLoader.exists(path):
		var ogg := path.get_basename() + ".ogg"
		if ResourceLoader.exists(ogg):
			return ogg
	return path


static func stem_of(path: String) -> String:
	return path.get_file().get_basename()


## Font to use for text in `lang`; null = keep the theme font.
static func font_for(lang: String, subtitle: bool = false) -> Font:
	if lang != "ur":
		return null
	_load()
	return _font_ur if subtitle else (_font_ur_ui if _font_ur_ui != null else _font_ur)


## Apply the right font (and a size boost: Urdu glyphs are small at the same point size) to a Label/Button for `lang`.
static func style_text(c: Control, lang: String, size: int, subtitle: bool = false) -> void:
	c.layout_direction = Control.LAYOUT_DIRECTION_RTL if lang == "ur" else Control.LAYOUT_DIRECTION_LTR
	if c is Label:
		(c as Label).text_direction = Control.TEXT_DIRECTION_RTL if lang == "ur" else Control.TEXT_DIRECTION_LTR
	elif c is Button:
		(c as Button).text_direction = Control.TEXT_DIRECTION_RTL if lang == "ur" else Control.TEXT_DIRECTION_LTR
	var f := font_for(lang, subtitle)
	if f != null:
		c.add_theme_font_override("font", f)
		c.add_theme_font_size_override("font_size", int(float(size) * (1.25 if subtitle else 1.12)))
	else:
		c.remove_theme_font_override("font")
		c.add_theme_font_size_override("font_size", size)
