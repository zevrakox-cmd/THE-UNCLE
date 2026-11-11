import re

with open("debug_tools/record_master_gameplay_opening.gd", "r", encoding="utf-8") as f:
    code = f.read()

# Replace block from Phase 4 spawn to Phase 8
old_block = """			if _player:
					# Spawn on driveway outside car
					_player.global_position = Vector3(0.0, 0.40, 5.0)
					if _player.head:
						_player.head.rotation = Vector3(deg_to_rad(-2.0), deg_to_rad(180.0), 0.0)
				_phase = 5
				_timer = 0.0

		5:
			# Walk from driveway to porch steps (0.40m -> 0.744m), framed clear of door swing
			var walk_k: float = clampf(_timer / 4.0, 0.0, 1.0)
			if _player:
				var px: float = lerpf(0.0, 2.30, walk_k)
				var pz: float = lerpf(5.0, 0.9, walk_k)
				var py: float = lerpf(0.40, 0.744, clampf(walk_k * 1.5 - 0.2, 0.0, 1.0))
				_player.global_position = Vector3(px, py, pz)
				if _player.head:
					var cam_tilt: float = lerpf(-2.0, -3.0, walk_k)
					var cam_pan: float = lerpf(180.0, 172.0, walk_k)
					_player.head.rotation = Vector3(deg_to_rad(cam_tilt), deg_to_rad(cam_pan), 0.0)
					if "_pitch" in _player:
						_player.set("_pitch", deg_to_rad(cam_tilt))

			if _timer >= 4.5:
				print("[Record 5] On front porch. Knocking on Uncle's front door...")
				if _sqd:
					_sqd.interact_front_door_knock()
				_phase = 6
				_timer = 0.0

		6:
			# Waiting for Uncle's voice response, door unlock, and door open
			# Uncle greets Aarav, Aarav replies, Uncle invites him in and steps aside (~15.0s)
			if _timer >= 15.5:
				print("[Record 6] Uncle stepped aside. Entering foyer...")
				_phase = 7
				_timer = 0.0

		7:
			# Player walks forward through open front door into foyer with full clearance (0.744m -> 0.678m)
			var enter_k: float = clampf(_timer / 2.5, 0.0, 1.0)
			if _player:
				var px: float = lerpf(2.30, 2.20, enter_k)
				var pz: float = lerpf(0.9, -2.4, enter_k)
				var py: float = lerpf(0.744, 0.678, enter_k)
				_player.global_position = Vector3(px, py, pz)
				if _player.head:
					var pan: float = lerpf(172.0, 160.0, enter_k)
					_player.head.rotation = Vector3(deg_to_rad(-3.0), deg_to_rad(pan), 0.0)
					if "_pitch" in _player:
						_player.set("_pitch", deg_to_rad(-3.0))

			if _timer >= 2.6:
				print("[Record 7] Inside foyer. Triggering _on_player_entered_foyer (front door closes, Uncle leads to dining)...")
				if _sqd:
					_sqd._on_player_entered_foyer()
				_phase = 8
				_timer = 0.0

		8:
			# Following Uncle down hallway (0.678m -> 0.642m -> 0.6114m)
			var follow_k: float = clampf(_timer / 5.5, 0.0, 1.0)
			if _player:
				var px: float = 2.20
				var pz: float = -2.4
				var py: float = 0.678
				if follow_k < 0.4:
					var k0: float = follow_k / 0.4
					px = lerpf(2.20, 3.2, k0)
					pz = lerpf(-2.4, -4.5, k0)
					py = lerpf(0.678, 0.642, k0)
				elif follow_k < 0.8:
					var k1: float = (follow_k - 0.4) / 0.4
					px = lerpf(3.2, 5.5, k1)
					pz = lerpf(-4.5, -6.89, k1)
					py = lerpf(0.642, 0.6114, k1)
				else:
					var k2: float = (follow_k - 0.8) / 0.2
					px = lerpf(5.5, 8.5, k2)
					pz = -6.89
					py = 0.6114
				_player.global_position = Vector3(px, py, pz)
				if _player.head:
					_player.head.rotation = Vector3(deg_to_rad(-4.0), deg_to_rad(-90.0), 0.0)
					if "_pitch" in _player:
						_player.set("_pitch", deg_to_rad(-4.0))"""

new_block = """			if _player:
					# Spawn on driveway outside car, zero body yaw
					_player.global_position = Vector3(0.0, 0.40, 5.0)
					_player.rotation_degrees = Vector3.ZERO
					if _player.head:
						_player.head.rotation = Vector3(deg_to_rad(-2.0), deg_to_rad(-15.0), 0.0)
						if "_pitch" in _player:
							_player.set("_pitch", deg_to_rad(-2.0))
				_phase = 5
				_timer = 0.0

		5:
			# Walk from driveway to porch steps (0.40m -> 1.102m), zero body yaw, centered on front door
			var walk_k: float = clampf(_timer / 4.0, 0.0, 1.0)
			if _player:
				_player.rotation_degrees = Vector3.ZERO
				var px: float = lerpf(0.0, 2.04, walk_k)
				var pz: float = lerpf(5.0, 0.50, walk_k)
				var py: float = lerpf(0.40, 1.102, clampf(walk_k * 1.5 - 0.2, 0.0, 1.0))
				_player.global_position = Vector3(px, py, pz)
				if _player.head:
					var cam_tilt: float = lerpf(-2.0, -5.0, walk_k)
					var cam_pan: float = lerpf(-15.0, 0.0, walk_k)
					_player.head.rotation = Vector3(deg_to_rad(cam_tilt), deg_to_rad(cam_pan), 0.0)
					if "_pitch" in _player:
						_player.set("_pitch", deg_to_rad(cam_tilt))

			if _timer >= 4.5:
				print("[Record 5] On front porch. Knocking on Uncle's front door...")
				if _sqd:
					_sqd.interact_front_door_knock()
				_phase = 6
				_timer = 0.0

		6:
			# Waiting for Uncle's voice response, door unlock, and door open
			# Uncle greets Aarav, Aarav replies, Uncle invites him in and steps aside (~15.0s)
			if _player:
				_player.rotation_degrees = Vector3.ZERO
				_player.global_position = Vector3(2.04, 1.102, 0.50)
				if _player.head:
					_player.head.rotation = Vector3(deg_to_rad(-5.0), 0.0, 0.0)
					if "_pitch" in _player:
						_player.set("_pitch", deg_to_rad(-5.0))

			if _timer >= 15.5:
				print("[Record 6] Uncle stepped aside. Entering foyer...")
				_phase = 7
				_timer = 0.0

		7:
			# Player walks forward through open front door into foyer with full clearance (1.102m -> 0.704m)
			var enter_k: float = clampf(_timer / 2.5, 0.0, 1.0)
			if _player:
				_player.rotation_degrees = Vector3.ZERO
				var px: float = 2.04
				var pz: float = lerpf(0.50, -2.40, enter_k)
				var py: float = lerpf(1.102, 0.704, enter_k)
				_player.global_position = Vector3(px, py, pz)
				if _player.head:
					_player.head.rotation = Vector3(deg_to_rad(-3.0), 0.0, 0.0)
					if "_pitch" in _player:
						_player.set("_pitch", deg_to_rad(-3.0))

			if _timer >= 2.6:
				print("[Record 7] Inside foyer. Triggering _on_player_entered_foyer (front door closes, Uncle leads to dining)...")
				if _sqd:
					_sqd._on_player_entered_foyer()
				_phase = 8
				_timer = 0.0

		8:
			# Following Uncle down hallway (0.704m -> 0.642m -> 0.6114m)
			var follow_k: float = clampf(_timer / 5.5, 0.0, 1.0)
			if _player:
				_player.rotation_degrees = Vector3.ZERO
				var px: float = 2.04
				var pz: float = -2.40
				var py: float = 0.704
				if follow_k < 0.4:
					var k0: float = follow_k / 0.4
					px = lerpf(2.04, 3.2, k0)
					pz = lerpf(-2.40, -4.5, k0)
					py = lerpf(0.704, 0.642, k0)
				elif follow_k < 0.8:
					var k1: float = (follow_k - 0.4) / 0.4
					px = lerpf(3.2, 5.5, k1)
					pz = lerpf(-4.5, -6.89, k1)
					py = lerpf(0.642, 0.6114, k1)
				else:
					var k2: float = (follow_k - 0.8) / 0.2
					px = lerpf(5.5, 8.5, k2)
					pz = -6.89
					py = 0.6114
				_player.global_position = Vector3(px, py, pz)
				if _player.head:
					var pan: float = lerpf(0.0, -90.0, follow_k)
					_player.head.rotation = Vector3(deg_to_rad(-4.0), deg_to_rad(pan), 0.0)
					if "_pitch" in _player:
						_player.set("_pitch", deg_to_rad(-4.0))"""

# Normalize line endings to LF for matching
code_normalized = code.replace("\r\n", "\n")
old_block_normalized = old_block.replace("\r\n", "\n")
new_block_normalized = new_block.replace("\r\n", "\n")

if old_block_normalized in code_normalized:
    updated = code_normalized.replace(old_block_normalized, new_block_normalized, 1)
    with open("debug_tools/record_master_gameplay_opening.gd", "w", encoding="utf-8", newline="\r\n") as f:
        f.write(updated)
    print("SUCCESS: record_master_gameplay_opening.gd updated successfully!")
else:
    print("ERROR: old_block not found in code!")
