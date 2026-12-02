extends SceneTree
## P2-07 headless test of scroll_screen.gd bounds, auto-roll, input pause, fast and Reduce Motion. No saved settings touched.
##   godot --headless --path . --script res://debug_tools/tests/scroll_screen_test.gd
## Exits 1 on any failure.

const SCROLL := preload("res://scripts/ui/scroll_screen.gd")

var _fail := 0
var _pass := 0


func _check(ok: bool, what: String) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
		print("FAIL: ", what)


func _make(rows: int, row_h: float):
	var s = SCROLL.new()
	s.custom_minimum_size = Vector2(400, 300)
	s.size = Vector2(400, 300)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	for i in rows:
		var l := Label.new()
		l.custom_minimum_size = Vector2(0, row_h)
		l.text = "row %d" % i
		col.add_child(l)
	s.set_body(col)
	root.add_child(s)
	return s


func _initialize() -> void:
	await process_frame
	# --- bounds: 30 rows x 50 px = 1500 px body in a 300 px page -> max 1200
	var s = _make(30, 50.0)
	await process_frame
	await process_frame
	_check(absi(s.max_scroll() - 1200) <= 2, "max_scroll is body minus page (got %d)" % s.max_scroll())
	s.scroll_to(5000.0)
	_check(s.scroll_vertical == s.max_scroll(), "scroll_to clamps to the bottom")
	s.scroll_to(-50.0)
	_check(s.scroll_vertical == 0, "scroll_to clamps to the top")
	s.scroll_to(300.0)
	_check(s.scroll_vertical == 300, "scroll_to inside bounds is exact")
	# stick past the bottom cannot leave the bounds either
	s.scroll_to(float(s.max_scroll()) - 1.0)
	s.step(10.0, 1.0)
	_check(s.scroll_vertical == s.max_scroll(), "stick past the bottom is clamped")
	s.step(10.0, -1.0)
	_check(s.scroll_vertical < s.max_scroll() and s.scroll_vertical >= 0, "stick up moves back inside bounds")
	s.queue_free()

	# --- a page that fits: no scroll at all
	var small = _make(2, 20.0)
	await process_frame
	await process_frame
	_check(small.max_scroll() == 0, "content that fits has max_scroll 0")
	small.scroll_to(100.0)
	_check(small.scroll_vertical == 0, "a fitting page never scrolls")
	small.queue_free()

	# --- auto-roll: speed 100 px/s at 1080p; the test page is 648 px tall so the scale comes from the viewport height
	var a = _make(30, 50.0)
	await process_frame
	await process_frame
	a.process_mode = Node.PROCESS_MODE_DISABLED   # drive it by hand
	a.auto_speed = 100.0
	a.input_pause = 0.0
	a.use_stick = false
	a.motion_scale_override = 0.0
	a.scroll_to(0.0)
	a.step(1.0)
	var want: float = 100.0 * a.px_scale()
	_check(absf(a.scroll_vertical - want) <= 2.0, "auto-roll moves at the scaled speed (got %d, want %.0f)" % [a.scroll_vertical, want])
	var ends := [0]
	a.reached_end.connect(func() -> void: ends[0] += 1)
	a.step(100.0)
	_check(a.scroll_vertical == a.max_scroll(), "auto-roll stops at the bottom")
	_check(ends[0] == 1, "reached_end fires exactly once")
	a.step(5.0)
	_check(a.scroll_vertical == a.max_scroll() and ends[0] == 1, "no movement or second signal after the end")
	a.queue_free()

	# --- input pause: input rests the roll for input_pause seconds
	var p = _make(30, 50.0)
	await process_frame
	await process_frame
	p.process_mode = Node.PROCESS_MODE_DISABLED
	p.auto_speed = 100.0
	p.input_pause = 2.0
	p.use_stick = false
	p.motion_scale_override = 0.0
	p.scroll_to(0.0)
	p.note_input()
	p.step(1.0)
	_check(p.scroll_vertical == 0, "input pauses the auto-roll")
	p.step(1.5)
	_check(p.scroll_vertical > 0, "auto-roll resumes after the pause")
	p.queue_free()

	# --- fast (5x) and Reduce Motion
	var f = _make(30, 50.0)
	await process_frame
	await process_frame
	f.process_mode = Node.PROCESS_MODE_DISABLED
	f.auto_speed = 100.0
	f.input_pause = 0.0
	f.use_stick = false
	f.motion_scale_override = 0.0
	f.scroll_to(0.0)
	f.set_fast(true)
	f.step(0.5)
	var fast_px: int = f.scroll_vertical
	f.scroll_to(0.0)
	f.set_fast(false)
	f.step(0.5)
	var slow_px: int = f.scroll_vertical
	_check(fast_px >= slow_px * 4 and fast_px <= slow_px * 6 and slow_px > 0, "fast is about 5x (%d vs %d)" % [fast_px, slow_px])
	f.motion_scale_override = 1.0
	f.scroll_to(0.0)
	f.step(5.0)
	_check(f.scroll_vertical == 0, "full Reduce Motion turns the auto-roll off")
	f.motion_scale_override = 0.5
	f.scroll_to(0.0)
	f.step(0.5)
	var half_px: int = f.scroll_vertical
	_check(half_px > 0 and half_px < slow_px, "half Reduce Motion slows the auto-roll (%d vs %d)" % [half_px, slow_px])
	# manual scrolling still works under full Reduce Motion
	f.motion_scale_override = 1.0
	f.scroll_to(200.0)
	_check(f.scroll_vertical == 200, "manual scroll works with Reduce Motion on")
	f.queue_free()

	# --- full Reduce Motion: nothing moves, but the page reports its end once after the hold (no stranded credits)
	var r = _make(30, 50.0)
	await process_frame
	await process_frame
	r.process_mode = Node.PROCESS_MODE_DISABLED
	r.auto_speed = 100.0
	r.input_pause = 0.0
	r.use_stick = false
	r.motion_scale_override = 1.0
	r.scroll_to(0.0)
	var rm_ends := [0]
	r.reached_end.connect(func() -> void: rm_ends[0] += 1)
	r.step(3.0)
	_check(r.scroll_vertical == 0 and rm_ends[0] == 0, "full Reduce Motion holds before the end (no movement, no signal yet)")
	r.step(5.0)
	_check(r.scroll_vertical == 0 and rm_ends[0] == 1, "full Reduce Motion reports reached_end after the hold (got %d)" % rm_ends[0])
	r.step(5.0)
	_check(rm_ends[0] == 1, "reached_end fires once under full Reduce Motion too")
	r.queue_free()

	print("Results: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
