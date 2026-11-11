extends SceneTree
## Native ConfigFile editing preserves all existing Android options.
func _initialize() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("res://export_presets.cfg") != OK:
		quit(1)
		return
	var exclude := "assets/store_assets/*,assets/ui/psx_ui/*,evidence/*,docs/*,tools/*,debug_tools/*,build/*,test_e2e_systems.*,boot_verifier.gd,*.blend,.git/*,.claude/*,.codex/*,.cursor/*,.mcp.json,*.env,*.log,*.zip,*.rar,*.7z,addons/godot_ai/*,addons/godot_mcp/*,addons/godot_mcp_toolkit/*,addons/ziva_agent/*,mods/template/*"
	var include := "data/*.json,assets/licenses/*,assets/ui/fonts/*-OFL.txt,assets/animations/psx_library/LICENSE.txt,assets/animations/psx_library/README.txt,assets/models/vehicles/arrival_sedan/ATTRIBUTION.txt,assets/audio/ui/LICENSE.txt"
	cfg.set_value("preset.0","exclude_filter",exclude)
	cfg.set_value("preset.0","include_filter",include)
	var section := "preset.1"
	var preset := {"name":"Windows Review", "platform":"Windows Desktop", "runnable":true, "advanced_options":false, "dedicated_server":false, "custom_features":"review", "export_filter":"all_resources", "include_filter":include, "exclude_filter":exclude, "export_path":"build/windows-review/TheUncle.exe", "encrypt_pck":false, "encrypt_directory":false, "script_export_mode":2}
	for key: String in preset: cfg.set_value(section,key,preset[key])
	var options := {"binary_format/architecture":"x86_64", "binary_format/embed_pck":false, "codesign/enable":false, "application/modify_resources":true, "application/product_name":"The Uncle - Review Build", "application/company_name":"Lashary Studio", "application/file_description":"The Uncle by Abdul Mueed Lashary", "application/copyright":"ABDUL MUEED LASHARY (Mueed)", "application/file_version":"1.0.0.0", "application/product_version":"1.0.0.0", "debug/export_console_wrapper":1}
	for key: String in options: cfg.set_value(section+".options",key,options[key])
	# Separate installable review package; do not repurpose the owner's store preset.
	var android := "preset.2"
	for key in cfg.get_section_keys("preset.0"):
		cfg.set_value(android,key,cfg.get_value("preset.0",key))
	cfg.set_value(android,"name","Android Review")
	cfg.set_value(android,"custom_features","review")
	cfg.set_value(android,"export_path","build/android-review/TheUncleReview.apk")
	for key in cfg.get_section_keys("preset.0.options"):
		cfg.set_value(android+".options",key,cfg.get_value("preset.0.options",key))
	var review_android := {"gradle_build/use_gradle_build":false,"gradle_build/export_format":0,"package/unique_name":"com.theuncle.review","package/name":"The Uncle Review","keystore/debug":OS.get_user_data_dir()+"/debug.keystore","keystore/debug_user":"androiddebugkey","keystore/debug_password":"android","permissions/vibrate":true}
	for key in review_android: cfg.set_value(android+".options",key,review_android[key])
	# Stock APK template uses its built-in SDK levels; these inherited store
	# overrides and native-library compression require a Gradle build.
	cfg.set_value(android+".options","gradle_build/compress_native_libraries",false)
	cfg.set_value(android+".options","gradle_build/min_sdk","")
	cfg.set_value(android+".options","gradle_build/target_sdk","")
	var error := cfg.save("res://export_presets.cfg")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/licenses"))
	var notice := FileAccess.open("res://assets/licenses/GODOT_LICENSE.txt",FileAccess.WRITE)
	if notice != null: notice.store_string(Engine.get_license_text())
	print("[EXPORT-CONFIG] saved=",error == OK)
	quit(0 if error == OK else 1)
