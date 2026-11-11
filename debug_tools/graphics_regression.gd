extends Node3D
const GFX := preload("res://scripts/systems/graphics_settings.gd")
const OUT := "res://evidence/codex_2026_11_11/"
var failures := 0

func _ready() -> void:
	A11y.psx_effects_enabled = false
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(.25,.25,.25)
	world.environment = env
	add_child(world)
	var camera := Camera3D.new()
	add_child(camera)
	camera.make_current()
	var material := StandardMaterial3D.new()
	var mesh := BoxMesh.new()
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = Vector3(100,0,0)
	add_child(instance)
	var mm := MultiMeshInstance3D.new()
	mm.multimesh = MultiMesh.new()
	mm.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	mm.multimesh.mesh = mesh
	mm.multimesh.instance_count = 1
	mm.position = Vector3(100,0,0)
	add_child(mm)
	var light := SpotLight3D.new()
	light.shadow_enabled = true
	add_child(light)
	var overlay := CanvasLayer.new()
	overlay.layer = 50
	var chip := ColorRect.new()
	chip.color = Color(.6,.6,.6)
	chip.position = Vector2(20,20)
	chip.size = Vector2(100,100)
	overlay.add_child(chip)
	add_child(overlay)
	await get_tree().create_timer(1.5).timeout
	for option in 3:
		GFX.set_option("aa",option,get_tree())
		check(get_tree().root.msaa_3d == [Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_4X][option],"Compatibility AA option %d reaches viewport" % option)
		GFX.set_option("tex",option,get_tree())
		var expected := BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS if option == 0 else BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
		check(material.texture_filter == expected,"filter %d reaches ordinary and MultiMesh material" % option)
		check(get_tree().root.anisotropic_filtering_level == [Viewport.ANISOTROPY_DISABLED,Viewport.ANISOTROPY_4X,Viewport.ANISOTROPY_16X][option],"anisotropy %d reaches viewport" % option)
	GFX.set_option("shadows",0,get_tree())
	check(not light.shadow_enabled,"shadow off disables existing light")
	GFX.set_option("shadows",2,get_tree())
	check(light.shadow_enabled,"shadow high restores original caster")
	GFX.set_option("scale",0,get_tree())
	check(is_equal_approx(get_tree().root.scaling_3d_scale,.5),"render scale works without PSX effect")
	A11y.psx_effects_enabled = true
	GFX.apply_scale(get_tree())
	check(is_equal_approx(get_tree().root.scaling_3d_scale,.25),"PSX scale composes with resolution preference")
	A11y.psx_effects_enabled = false
	A11y.brightness = 1.0
	GFX.apply_all(get_tree())
	var before := await capture("graphics_brightness_normal")
	A11y.brightness = 1.5
	GFX.apply_display_look(get_tree())
	var after := await capture("graphics_brightness_high")
	var center := Vector2i(before.get_width()/3,before.get_height()/2)
	check(after.get_pixelv(center).r > before.get_pixelv(center).r+.07,"actual world pixels become brighter in Compatibility")
	check(absf(after.get_pixel(60,60).r-before.get_pixel(60,60).r) < .02,"HUD overlay does not get overexposed by world brightness")
	check(get_tree().root.find_children("WorldBrightness","CanvasLayer",false,false).size() == 1,"repeated setting changes keep one brightness pass")
	print("[GRAPHICS] FINISHED failures=",failures)
	get_tree().quit(0 if failures == 0 else 1)

func capture(name_: String) -> Image:
	for frame in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT+name_+".png")
	return img

func check(ok: bool, label: String) -> void:
	print("[GRAPHICS] ","PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
