extends RefCounted
## Optional modal-only focus wiring. Does not change theme, layout, or input mappings.
## Call after visible containers finish layout; rows are supplied from top to bottom.
## Visual left/right follow each button's rendered x position in all languages.
## Tab follows reading order (right to left within a row for Urdu).

static func wire(rows: Array, rtl_reading_order: bool = false) -> int:
	var visual: Array[Array] = []
	var seen := {}
	for source_row: Array in rows:
		var row: Array[BaseButton] = []
		for candidate in source_row:
			if not is_instance_valid(candidate) or not candidate is BaseButton:
				continue
			var button := candidate as BaseButton
			if not button.is_visible_in_tree() or button.disabled or button.focus_mode != Control.FOCUS_ALL:
				continue
			if seen.has(button):
				continue
			seen[button] = true
			row.append(button)
		if row.is_empty():
			continue
		row.sort_custom(func(a: BaseButton, b: BaseButton) -> bool:
			return _center_x(a) < _center_x(b))
		visual.append(row)
	if visual.is_empty():
		return 0
	var tab_order: Array[BaseButton] = []
	for row: Array in visual:
		if rtl_reading_order:
			for j in range(row.size() - 1, -1, -1):
				tab_order.append(row[j])
		else:
			tab_order.append_array(row)
	for i in visual.size():
		var row: Array = visual[i]
		for j in row.size():
			var button := row[j] as BaseButton
			var left := row[maxi(0, j - 1)] as BaseButton
			var right := row[mini(row.size() - 1, j + 1)] as BaseButton
			var top := _nearest(visual[i - 1], button) if i > 0 else button
			var bottom := _nearest(visual[i + 1], button) if i + 1 < visual.size() else button
			var tab_index := tab_order.find(button)
			# Edges deliberately link to self. An empty path triggers Godot's spatial fallback.
			button.focus_neighbor_left = button.get_path_to(left)
			button.focus_neighbor_right = button.get_path_to(right)
			button.focus_neighbor_top = button.get_path_to(top)
			button.focus_neighbor_bottom = button.get_path_to(bottom)
			button.focus_previous = button.get_path_to(tab_order[posmod(tab_index - 1, tab_order.size())])
			button.focus_next = button.get_path_to(tab_order[(tab_index + 1) % tab_order.size()])
	return tab_order.size()


static func _center_x(button: BaseButton) -> float:
	return button.get_global_rect().get_center().x


static func _nearest(row: Array, button: BaseButton) -> BaseButton:
	var x := _center_x(button)
	var closest := row[0] as BaseButton
	var best := absf(_center_x(closest) - x)
	for candidate: BaseButton in row:
		var dx := absf(_center_x(candidate) - x)
		if dx < best:
			best = dx
			closest = candidate
	return closest
