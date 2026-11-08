extends RefCounted
class_name TranslationManager

## Static localization utility (NOT autoload).
##
##   TranslationManager.tr("pause_title")     -> "PAUSED"
##   TranslationManager.set_locale("es")      -> switches runtime locale
##
## Locale files live at locales/[locale].json — flat key:value dictionaries.
## Missing keys fall back to English. Missing files keep the English default.
## Supported locales: en (default), es, fr, de, ja, zh.
##
## Lives in scripts/systems/ — not an autoload, so tests + tools can spin up
## their own instance without colliding with the autoload registry.

const DEFAULT_LOCALE := "en"
const SUPPORTED_LOCALES := ["en", "es", "fr", "de", "ja", "zh"]
const LOCALES_DIR := "res://locales"

static var _current_locale: String = DEFAULT_LOCALE
static var _cache: Dictionary = {}            # locale -> Dictionary (loaded strings)
static var _fallback: Dictionary = {}         # English strings (always loaded)

# Returns the active locale code (e.g. "en", "es").
static func get_locale() -> String:
	return _current_locale

# Returns true if the given locale code is supported.
static func is_supported(locale: String) -> bool:
	return SUPPORTED_LOCALES.has(locale)

# Loads locale data from locales/<locale>.json. If the file is missing or
# malformed, the previously loaded locale remains active.
static func set_locale(locale: String) -> void:
	if not is_supported(locale):
		push_warning("Unsupported locale '%s' — staying on '%s'" % [locale, _current_locale])
		return
	if _cache.has(locale):
		_current_locale = locale
		return
	var path := "%s/%s.json" % [LOCALES_DIR, locale]
	if not FileAccess.file_exists(path):
		push_warning("Locale file missing: %s" % path)
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_warning("Could not open locale file: %s" % path)
		return
	var text := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("Malformed locale JSON: %s" % path)
		return
	_cache[locale] = parsed
	_current_locale = locale
	# Always ensure English fallback is loaded so tr() can fall back.
	if not _cache.has(DEFAULT_LOCALE):
		_load_default()

# Localizes `key`. Returns the active-locale string, the English fallback, or
# the key itself (wrapped in [brackets]) if missing in both.
#
# Named t() rather than tr() to avoid colliding with Object.tr() (the
# built-in pseudo-locale translator on the base class).
static func t(key: String) -> String:
	if key == "":
		return ""
	if not _cache.has(DEFAULT_LOCALE):
		_load_default()
	if _cache.has(_current_locale):
		var d: Dictionary = _cache[_current_locale]
		if d.has(key):
			return str(d[key])
	if _cache.has(DEFAULT_LOCALE):
		var fb: Dictionary = _cache[DEFAULT_LOCALE]
		if fb.has(key):
			return str(fb[key])
	return "[%s]" % key

# Convenience: format a localized string with positional args.
static func tf(key: String, args: Array) -> String:
	var s := t(key)
	for i in args.size():
		s = s.replace("{%d}" % i, str(args[i]))
	return s

# Test/debug: how many keys are loaded into the active locale.
static func get_loaded_count() -> int:
	if _cache.has(_current_locale):
		return (_cache[_current_locale] as Dictionary).size()
	return 0

# Force re-load of the active locale (useful after editing locale files).
static func reload() -> void:
	_cache.clear()
	_fallback.clear()
	_load_default()
	if _current_locale != DEFAULT_LOCALE:
		var prev := _current_locale
		_current_locale = DEFAULT_LOCALE
		set_locale(prev)

# --------------------------------------------------------------------------
# Internal: lazy-load the English fallback on first call.
# --------------------------------------------------------------------------
static func _load_default() -> void:
	var path := "%s/%s.json" % [LOCALES_DIR, DEFAULT_LOCALE]
	if not FileAccess.file_exists(path):
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var text := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) == TYPE_DICTIONARY:
		_cache[DEFAULT_LOCALE] = parsed