extends RefCounted
## Room lighting pass (2026-11-12, roadmap M2). Measured before: 42 lights evenly washing the house (7 "chandelier"
## fills spread through every room, 8 ceiling fills, 8 spotlights at 0.02 energy that only cost draw calls) and a
## 0.26 ambient: every room equally bright, no focal point. Chilla's Art rule: one warm practical lamp is the focal
## point of each room, corners fall off into darkness, ambient never reaches zero so the route stays readable.
##   LightingPass.apply(house_root)   # once, after the director built its lights (before PerfTuner)

const FOCAL := ["FoyerCeilingLight", "DiningChandelierLight", "PorchLampLight", "UpstairsHallLamp",
	"UpstairsLandingLamp", "CellarBulb", "DiningTableBounce", "UncleDiningKeyLight", "DoorGreetingKeyLight"]
const FOCAL_GAIN := 1.3
const FOCAL_WARM := Color(1.0, 0.86, 0.66)
const FILL_GAIN := 0.5
const AMBIENT := Color(0.15, 0.15, 0.19)
const AMBIENT_ENERGY := 0.12


static func apply(root: Node) -> Dictionary:
	var st := {"removed": 0, "focal": 0, "dimmed": 0}
	for n in root.find_children("*", "Light3D", true, false):
		var l := n as Light3D
		if l.has_meta("lighting_pass_done"):
			continue
		if l is DirectionalLight3D:
			l.set_meta("lighting_pass_done", true)
			if String(l.name) == "Sunlight":   # the moon: cool silver-blue, balanced across Forward+ and Compatibility
				var fplus := RenderingServer.get_current_rendering_method() == "forward_plus"
				l.light_energy = 0.25 if fplus else 0.30
				l.light_color = Color(0.56, 0.64, 0.80)
				(l as DirectionalLight3D).directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			continue
		var nm := String(l.name)
		if l is SpotLight3D and l.light_energy < 0.05 and not nm.to_lower().contains("flash"):
			l.visible = false
			l.queue_free()   # 0.02-energy ceiling spots: invisible, but each one costs draw calls
			st.removed += 1
			continue
		l.set_meta("lighting_pass_done", true)
		if nm == "FrontBedroomLamp":
			l.light_energy *= 0.55   # guest bedroom: white walls bounce too much; keep it low and close
			if l is OmniLight3D:
				(l as OmniLight3D).omni_range = minf((l as OmniLight3D).omni_range, 4.0)
			st.dimmed += 1
		elif nm in FOCAL:
			l.light_energy *= FOCAL_GAIN
			if nm == "UncleDiningKeyLight":
				# [21 Nov] with the moon no longer leaking indoors (atmosphere.gd) his face fell from 0.35 to 0.19: he is the
				# focal point of the dinner, the walls behind him are not (measured at the table in the running game)
				l.light_energy *= 1.6
			l.light_color = l.light_color.lerp(FOCAL_WARM, 0.35)
			if l is OmniLight3D:
				(l as OmniLight3D).omni_range = minf((l as OmniLight3D).omni_range, 9.0)
			st.focal += 1
		elif nm.begins_with("@OmniLight3D") and l.light_energy >= 1.0:
			l.light_energy *= 0.3   # the bedroom tube light: on, but the bedside lamp leads
			if l is OmniLight3D:
				(l as OmniLight3D).omni_range = minf((l as OmniLight3D).omni_range, 6.5)
			st.dimmed += 1
		elif (nm.contains("Fill") or nm.begins_with("@OmniLight3D") or nm.begins_with("DiningChandelierLight")) and l.light_energy < 1.0:
			l.light_energy *= FILL_GAIN
			if l is OmniLight3D:
				(l as OmniLight3D).omni_range = minf((l as OmniLight3D).omni_range, 6.5)
			st.dimmed += 1
		elif l is OmniLight3D and not nm.to_lower().contains("street") and not nm.to_lower().contains("sodium"):
			(l as OmniLight3D).omni_range = minf((l as OmniLight3D).omni_range, 8.5)
	for we in root.find_children("*", "WorldEnvironment", true, false):
		var e: Environment = (we as WorldEnvironment).environment
		if e != null and not we.has_meta("lighting_pass_done"):
			we.set_meta("lighting_pass_done", true)
			e.ambient_light_color = AMBIENT
			e.ambient_light_energy = AMBIENT_ENERGY
	return st
