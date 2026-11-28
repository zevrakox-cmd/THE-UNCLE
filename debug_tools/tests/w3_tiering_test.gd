extends SceneTree
## W3 headless table test (P0-04, P0-05, P0-07). Pure functions only: no window, no scene, no saved settings touched.
##   godot --headless --path . --script res://debug_tools/tests/w3_tiering_test.gd
## Exits 1 on any failure.

const GS := preload("res://scripts/systems/graphics_settings.gd")
const MT := preload("res://scripts/systems/memory_tier.gd")
const GB := 1073741824.0

var _fail := 0
var _pass := 0


func _check(ok: bool, what: String) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
		print("FAIL: ", what)


func _initialize() -> void:
	# --- P0-05: 20+ adapter strings x reported RAM (GB) x cores -> expected start preset (0 Low, 1 Medium, 2 High)
	# [adapter, reported GB, cores, expected gpu class, expected preset, bench preset]
	var rows := [
		["Mali-G52 MC2", 3.7, 8, 1, 1, -1],             # POCO C75 (Helio G81): Medium, mem tier "4 GB"
		["Adreno (TM) 610", 3.7, 8, 1, 1, -1],          # Snapdragon 680
		["Mali-G72 MP3", 3.7, 8, 1, 1, -1],             # Helio P60/P70: was a false "high"
		["Mali-G71 MP2", 5.6, 8, 1, 1, -1],             # 2016 Bifrost: was a false "high"
		["Adreno (TM) 702", 2.8, 8, 0, 0, -1],          # entry Adreno 702: was a false "high"
		["Adreno (TM) 710", 7.5, 8, 2, 2, -1],
		["Adreno (TM) 618", 5.6, 8, 2, 2, -1],          # was matched as budget by "adreno (tm) 61"
		["Adreno (TM) 619", 3.7, 8, 2, 1, -1],          # fast GPU, 4 GB RAM -> memory caps at Medium
		["Mali-G57 MC2", 5.7, 8, 1, 1, -1],
		["Mali-G68 MC4", 7.4, 8, 2, 2, -1],
		["Mali-G610 MC6", 7.6, 8, 2, 2, -1],
		["Immortalis-G715 MC11", 11.2, 8, 3, 2, -1],    # phones never auto-start on Ultra
		["Adreno (TM) 740", 2.9, 8, 3, 0, -1],          # flagship GPU with 3 GB -> Low
		["Samsung Xclipse 920", 7.3, 8, 3, 2, -1],
		["PowerVR Rogue GE8320", 1.9, 8, 0, 0, -1],
		["Mali-T830", 3.0, 4, 0, 0, -1],
		["Mali-G31 MP2", 1.8, 4, 0, 0, -1],
		["Adreno (TM) 506", 2.7, 8, 1, 0, -1],
		["Mali-G76 MC4", 5.6, 4, 2, 1, -1],             # 4 cores cap the GPU at budget
		["Adreno (TM) 642L", 7.5, 8, 2, 2, -1],
		["Mali-450 MP", 0.9, 4, 0, 0, -1],
		["Some Unknown GPU", 0.0, 8, 1, 1, -1],         # no RAM reading -> the 4 GB floor
		["Mali-G52 MC2", 3.7, 8, 1, 0, 0],              # a slow bench result wins
		["Adreno (TM) 830", 11.0, 8, 3, 2, -1],
		["Mali-G615 MC2", 7.5, 8, 2, 2, -1],
	]
	for r in rows:
		var p: Dictionary = GS.profile_for(String(r[0]), int(float(r[1]) * GB), int(r[2]), int(r[5]))
		_check(int(p["gpu_class"]) == int(r[3]), "%s gpu_class %d, want %d" % [r[0], int(p["gpu_class"]), int(r[3])])
		_check(int(p["preset"]) == int(r[4]), "%s @ %.1f GB preset %d, want %d (%s)" % [r[0], float(r[1]), int(p["preset"]), int(r[4]), str(p)])
	var poco: Dictionary = GS.profile_for("Mali-G52 MC2", int(3.7 * GB), 8)
	_check(String(poco["mem_label"]) == "4 GB" and int(poco["preset"]) == 1, "POCO C75 -> Medium / 4 GB: %s" % str(poco))

	# memory tier bounds (research 02 section 4)
	for m in [[0.0, 2], [1.9, 0], [2.59, 0], [2.6, 1], [3.39, 1], [3.4, 2], [3.7, 2], [4.6, 3], [6.79, 3], [6.8, 4], [11.5, 4]]:
		_check(MT.tier_from_gb(float(m[0])) == int(m[1]), "mem tier %.2f GB -> %d, want %d" % [m[0], MT.tier_from_gb(float(m[0])), m[1]])
	_check(MT.PRESET_CAP == [0, 0, 1, 2, 2], "memory preset caps")

	# --- P0-04: no NEAREST at any tier / Texture filtering value
	var nearest := [BaseMaterial3D.TEXTURE_FILTER_NEAREST, BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS,
		BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC]
	for t in range(-1, 5):
		for tex in range(0, 3):
			var mode: int = GS.texture_filter_mode(t, tex)
			_check(not (mode in nearest), "tier %d tex %d -> NEAREST mode %d" % [t, tex, mode])
	_check(GS.texture_filter_mode(1, 1) == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "Medium + Filtered 4x -> LINEAR_WITH_MIPMAPS")
	_check(GS.texture_filter_mode(0, 0) == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "Low -> LINEAR_WITH_MIPMAPS")
	_check(GS.texture_filter_mode(3, 2) == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC, "Ultra 16x -> anisotropic")
	_check(GS.anisotropy_level(2, true, 1) == Viewport.ANISOTROPY_2X, "budget phone GPU: anisotropy held at 2x")
	_check(GS.anisotropy_level(1, true, 0) == Viewport.ANISOTROPY_2X, "entry phone GPU: anisotropy held at 2x")
	_check(GS.anisotropy_level(0, true, 1) == Viewport.ANISOTROPY_DISABLED, "Standard: anisotropy off")
	_check(GS.anisotropy_level(1, true, 2) == Viewport.ANISOTROPY_4X, "mid phone GPU: 4x allowed")
	_check(GS.anisotropy_level(2, false, 3) == Viewport.ANISOTROPY_16X, "PC: 16x")

	# --- P0-07: phone presets have no MSAA, phones default to 30 fps, 40 only on 120 Hz, budgets [2,3,4,4]
	for t in 4:
		_check(int(GS.preset_values(t, true)["aa"]) == 0, "phone preset %d has MSAA" % t)
		_check(int(GS.preset_values(t, false)["aa"]) == int(GS.PRESET_VALUES[t]["aa"]), "PC preset %d MSAA changed" % t)
	_check(GS.PRESET_VALUES[2]["aa"] == 1, "PRESET_VALUES itself untouched by preset_values()")
	_check(GS.default_fps_cap_index(true) == 0 and GS.fps_cap_for(GS.default_fps_cap_index(true), true, 60.0) == 30, "phone default cap 30")
	_check(GS.fps_cap_for(GS.default_fps_cap_index(false), false, 144.0) == 0, "PC default: no cap")
	_check(GS.fps_cap_for(1, true, 60.0) == 60, "60 opt-in")
	_check(GS.fps_cap_for(3, true, 60.0) == 30, "40 on a 60 Hz screen falls back to 30")
	_check(GS.fps_cap_for(3, true, 120.0) == 40, "40 on a 120 Hz screen")
	_check(GS.fps_cap_for(2, true, 120.0) == 120, "Max on a 120 Hz phone")
	var lb := load("res://scripts/systems/light_budget.gd") as GDScript
	_check(lb != null and lb.get_script_constant_map().get("BUDGETS") == [2, 3, 4, 4], "light budgets [2,3,4,4]")
	if lb != null:
		var fade_s := float(lb.get_script_constant_map().get("FADE_S", 0.0))
		_check(is_equal_approx(fade_s, 0.3), "fade 0.3 s")
		var lv := 1.0
		var steps := 0
		while lv > 0.0 and steps < 100:
			lv = lb.call("fade_step", lv, 0.0, 1.0 / 60.0)
			steps += 1
		_check(steps >= 17 and steps <= 19, "fade out takes ~18 frames at 60 fps (got %d)" % steps)
		_check(is_equal_approx(float(lb.call("fade_step", 0.0, 1.0, 0.15)), 0.5), "fade in halfway at 0.15 s")

	print("W3 tiering test: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
