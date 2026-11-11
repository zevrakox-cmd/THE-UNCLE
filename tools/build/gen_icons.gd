@tool
extends SceneTree
## Icon generation script for THE UNCLE.
##
## Loads icon.svg (the master design) and rasterizes it to PNGs at the sizes
## Google Play expects, then updates export_presets.cfg to point at them.
##
## Outputs:
##   assets/icons/main_192x192.png             (legacy launcher icon)
##   assets/icons/main_512x512.png             (Play store hi-res)
##   assets/icons/main_1024x1024.png           (master hi-res)
##   assets/icons/adaptive_foreground_432x432.png
##   assets/icons/adaptive_background_432x432.png
##   assets/icons/adaptive_monochrome_432x432.png
##
## Usage:
##   godot --headless --script tools/build/gen_icons.gd

const ICON_SVG := "res://icon.svg"
const ICON_DIR := "res://assets/icons"
const PRESETS_FILE := "res://export_presets.cfg"

const SIZES := {
	"main_192x192": 192,
	"main_512x512": 512,
	"main_1024x1024": 1024,
	"adaptive_foreground_432x432": 432,
	"adaptive_background_432x432": 432,
	"adaptive_monochrome_432x432": 432,
}

const ADAPTIVE_BG_COLOR := Color(0.10, 0.05, 0.12) # dark plum, matches VHS mood

func _initialize() -> void:
	var svg_path := ICON_SVG
	if not FileAccess.file_exists(svg_path):
		printerr("Missing icon.svg at %s" % svg_path)
		quit(1)
		return

	# Make sure output dir exists
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ICON_DIR))

	for name in SIZES.keys():
		var size: int = SIZES[name]
		var out_path := "%s/%s.png" % [ICON_DIR, name]
		_generate_icon(svg_path, out_path, size, name)
		print("Wrote %s (%dx%d)" % [out_path, size, size])

	_update_preset_paths()
	print("All icons generated and export_presets.cfg updated.")
	quit(0)


func _generate_icon(svg_path: String, out_path: String, size: int, kind: String) -> void:
	var img := Image.new()
	var err := img.load(svg_path)
	if err != OK:
		printerr("Failed to load %s (err=%d)" % [svg_path, err])
		return

	# Render at higher res then downsample for sharpness
	var render_size: int = max(size * 2, 512)
	var src_w: int = img.get_width()
	var src_h: int = img.get_height()
	if src_w <= 0 or src_h <= 0:
		printerr("icon.svg has no size")
		return

	# Build a fresh canvas at the target size
	var canvas := Image.create(render_size, render_size, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0, 0, 0, 0))

	# Fit the SVG into the canvas with letterboxing (preserve aspect ratio)
	var scale: float = min(float(render_size) / float(src_w), float(render_size) / float(src_h))
	var draw_w: int = int(float(src_w) * scale)
	var draw_h: int = int(float(src_h) * scale)
	var ox: int = (render_size - draw_w) / 2
	var oy: int = (render_size - draw_h) / 2

	# For the foreground (icon only) we want transparency around the artwork.
	# For the background tile we want a flat color fill so the launcher has a
	# solid backdrop behind adaptive foregrounds.
	if kind == "adaptive_background_432x432":
		canvas.fill(ADAPTIVE_BG_COLOR)
	elif kind == "adaptive_monochrome_432x432":
		# Render the SVG tinted to white on transparent — for themed icons.
		var mono_src := img
		var tinted := Image.create(src_w, src_h, false, Image.FORMAT_RGBA8)
		for y in range(src_h):
			for x in range(src_w):
				var px := mono_src.get_pixel(x, y)
				var luma: float = 0.299 * px.r + 0.587 * px.g + 0.114 * px.b
				var a: float = px.a * luma
				tinted.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
		canvas.blit_rect(tinted, Rect2i(0, 0, src_w, src_h), Vector2i(ox, oy))
		canvas.resize(size, size, Image.INTERPOLATE_LANCZOS)
		canvas.save_png(out_path)
		return
	else:
		canvas.blit_rect(img, Rect2i(0, 0, src_w, src_h), Vector2i(ox, oy))

	# Downsample to target size with Lanczos for crisp edges
	canvas.resize(size, size, Image.INTERPOLATE_LANCZOS)
	canvas.save_png(out_path)


func _update_preset_paths() -> void:
	if not FileAccess.file_exists(PRESETS_FILE):
		return
	var f := FileAccess.open(PRESETS_FILE, FileAccess.READ)
	var text := f.get_as_text()
	f.close()
	var lines := text.split("\n")
	var in_options := false
	for i in range(lines.size()):
		var line := lines[i]
		if line.begins_with("[preset.") and line.ends_with(".options]"):
			in_options = true
			continue
		if line.begins_with("[") and line.ends_with("]"):
			in_options = false
			continue
		if not in_options:
			continue
		if line.begins_with("launcher_icons/main_192x192="):
			lines[i] = "launcher_icons/main_192x192=\"res://assets/icons/main_192x192.png\""
		elif line.begins_with("launcher_icons/adaptive_foreground_432x432="):
			lines[i] = "launcher_icons/adaptive_foreground_432x432=\"res://assets/icons/adaptive_foreground_432x432.png\""
		elif line.begins_with("launcher_icons/adaptive_background_432x432="):
			lines[i] = "launcher_icons/adaptive_background_432x432=\"res://assets/icons/adaptive_background_432x432.png\""
		elif line.begins_with("launcher_icons/adaptive_monochrome_432x432="):
			lines[i] = "launcher_icons/adaptive_monochrome_432x432=\"res://assets/icons/adaptive_monochrome_432x432.png\""
	var w := FileAccess.open(PRESETS_FILE, FileAccess.WRITE)
	w.store_string("\n".join(lines))
	w.close()