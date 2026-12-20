extends Control
# Game controller support (AYN Odin 2 and other Android handhelds, or any pad on a phone or tablet).
#   D-pad / left stick  move between buttons        A  press        B  back / close
#   L1 / R1             previous / next page or tab  Start  Continue  right stick  scroll
# Every pressable made by UI.tap() is focusable; this node draws the highlight around the focused one, keeps focus
# inside an open sheet or menu, scrolls the focused control into view, and finds a new one when a screen rebuilds.
# Touch still works as before: the highlight hides as soon as the screen is touched and comes back on the next pad press.

var active := false          # the pad (or arrow keys) was used last
var last_pos := Vector2(-1, -1)
var last_back := 0
var ring_col := Color.WHITE
var scroll_v := 0.0
var hold := ""               # a direction held down: repeats like a key, so long lists can be run through
var hold_t := 0.0
var last_screen = null


func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 200
	_map()
	get_viewport().gui_focus_changed.connect(_focused)


static func _add(action: String, ev: InputEvent):
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.45)
	for e in InputMap.action_get_events(action):
		if e.is_match(ev, true):
			return
	InputMap.action_add_event(action, ev)


static func _btn(i: int) -> InputEventJoypadButton:
	var e = InputEventJoypadButton.new()
	e.button_index = i
	e.device = -1
	return e


static func _axis(a: int, v: float) -> InputEventJoypadMotion:
	var e = InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	e.device = -1
	return e


func _map():
	# the default ui_* actions already know the D-pad on most builds; make sure of the stick, A and B too
	_add("ui_up", _btn(JOY_BUTTON_DPAD_UP))
	_add("ui_down", _btn(JOY_BUTTON_DPAD_DOWN))
	_add("ui_left", _btn(JOY_BUTTON_DPAD_LEFT))
	_add("ui_right", _btn(JOY_BUTTON_DPAD_RIGHT))
	_add("ui_up", _axis(JOY_AXIS_LEFT_Y, -1.0))
	_add("ui_down", _axis(JOY_AXIS_LEFT_Y, 1.0))
	_add("ui_left", _axis(JOY_AXIS_LEFT_X, -1.0))
	_add("ui_right", _axis(JOY_AXIS_LEFT_X, 1.0))
	_add("ui_accept", _btn(JOY_BUTTON_A))
	_add("pad_back", _btn(JOY_BUTTON_B))
	_add("pad_start", _btn(JOY_BUTTON_START))
	_add("pad_prev", _btn(JOY_BUTTON_LEFT_SHOULDER))
	_add("pad_next", _btn(JOY_BUTTON_RIGHT_SHOULDER))
	var kb_prev = InputEventKey.new()
	kb_prev.keycode = KEY_PAGEUP
	_add("pad_prev", kb_prev)
	var kb_next = InputEventKey.new()
	kb_next.keycode = KEY_PAGEDOWN
	_add("pad_next", kb_next)
	# B must not also count as "cancel" inside text boxes and pop-ups: we handle it ourselves
	for e in InputMap.action_get_events("ui_cancel"):
		if e is InputEventJoypadButton:
			InputMap.action_erase_event("ui_cancel", e)


# ---------------------------------------------------------------- input

func _input(e: InputEvent):
	if e is InputEventScreenTouch or (e is InputEventMouseButton and e.pressed):
		if active:
			active = false
			queue_redraw()
		return
	var from_pad = e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.5) \
		or (e is InputEventKey and e.keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_TAB, KEY_PAGEUP, KEY_PAGEDOWN])
	if e is InputEventJoypadMotion and e.axis == JOY_AXIS_RIGHT_Y:
		scroll_v = e.axis_value if absf(e.axis_value) > 0.2 else 0.0
		return
	if not from_pad:
		return
	if not active:
		active = true
		var f = get_viewport().gui_get_focus_owner()
		if f == null or not _usable(f) or not _in_layer(f):
			# the first press only wakes the highlight; it doesn't also move it
			_refocus()
			if e.is_action_pressed("ui_up") or e.is_action_pressed("ui_down") or e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right"):
				get_viewport().set_input_as_handled()
		queue_redraw()
	for d in DIRS:
		if e.is_action_pressed(d[0]):
			var before = get_viewport().gui_get_focus_owner()
			if before != null:
				_after_move.call_deferred(before, d[1])
	if e.is_action_pressed("pad_back"):
		get_viewport().set_input_as_handled()
		go_back()
	elif e.is_action_pressed("pad_start"):
		get_viewport().set_input_as_handled()
		var m = UI.main
		if G.active and m.sheet_node == null and m.menu_node == null and m.uses_chrome():
			m._continue(false)
	elif e.is_action_pressed("pad_prev") or e.is_action_pressed("pad_next"):
		get_viewport().set_input_as_handled()
		_page(-1 if e.is_action_pressed("pad_prev") else 1)


const DIRS = [["ui_up", SIDE_TOP], ["ui_down", SIDE_BOTTOM], ["ui_left", SIDE_LEFT], ["ui_right", SIDE_RIGHT]]


func _after_move(before: Control, side: int):
	# the focus did not move because the next row is still scrolled out of sight: scroll a step and try again
	if not is_instance_valid(before) or get_viewport().gui_get_focus_owner() != before:
		return
	if side != SIDE_TOP and side != SIDE_BOTTOM:
		return
	var p = before.get_parent()
	while p != null and not (p is ScrollContainer):
		p = p.get_parent()
	if p == null:
		return
	var old = p.scroll_vertical
	p.scroll_vertical += int(before.size.y + 8) * (1 if side == SIDE_BOTTOM else -1)
	if p.scroll_vertical == old:
		return
	await get_tree().process_frame
	if not is_instance_valid(before):
		return
	var nb = before.find_valid_focus_neighbor(side)
	if nb != null and nb != before:
		nb.grab_focus()


func go_back():
	# Android may send its own Back for the B button as well: one press, one step back
	var now = Time.get_ticks_msec()
	if now - last_back < 250:
		return
	last_back = now
	UI.main.back()


func android_back() -> bool:
	# called by main for the system Back; false when the pad's B already did it a moment ago
	var now = Time.get_ticks_msec()
	if now - last_back < 250:
		return false
	last_back = now
	return true


func _page(d: int):
	var m = UI.main
	var scr = m.stack[-1] if m.stack.size() > 0 else null
	if m.sheet_node == null and m.menu_node == null and scr != null and scr.has_method("pad_page"):
		scr.pad_page(d)
		_refocus.call_deferred()
		return
	var sg = _find_seg(layer())
	if sg != null:
		var st = sg.get_meta("seg")
		var ni = clampi(int(st[0]) + d, 0, int(st[1]) - 1)
		if ni != int(st[0]):
			UI.sfx("click", -16.0)
			st[2].call(ni)
			_refocus.call_deferred()
		return
	var pg = _find_pager(layer())
	if pg != null:
		pg.go(pg.page + d)
		_refocus.call_deferred()


func _find_seg(n: Node):
	if n is CanvasItem and not n.visible:
		return null
	if n is Control and n.has_meta("seg") and n.is_visible_in_tree():
		return n
	for c in n.get_children():
		var r = _find_seg(c)
		if r != null:
			return r
	return null


func _find_pager(n: Node):
	if n == null:
		return null
	if n is Control and n.is_visible_in_tree() and "flow" in n and n.has_method("go"):
		return n
	for c in n.get_children():
		var r = _find_pager(c)
		if r != null:
			return r
	return null


# ---------------------------------------------------------------- focus

func layer() -> Control:
	# where focus may go now: an open sheet, else an open menu, else the whole frame (rail, top bar, screen)
	var m = UI.main
	if m.sheet_node != null and is_instance_valid(m.sheet_node):
		return m.sheet_node
	if m.menu_node != null and is_instance_valid(m.menu_node):
		return m.menu_node
	return m


func _in_layer(c: Control) -> bool:
	var l = layer()
	return l == UI.main or l.is_ancestor_of(c)


func _usable(c: Control) -> bool:
	return is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree() and c.focus_mode != Control.FOCUS_NONE \
		and not c.is_queued_for_deletion() and c.size.x > 1


func _collect(n: Node, out: Array):
	if n is CanvasItem and not n.visible:
		return
	if n == self:
		return
	if n is Control and n.focus_mode == Control.FOCUS_ALL and n.size.x > 1 and n.size.y > 1:
		out.append(n)
	for c in n.get_children():
		_collect(c, out)


func _refocus():
	# a screen or sheet rebuilt itself (or just opened): focus what sits nearest to where the highlight was, or for a new
	# screen its first control (top left of the page, not the rail)
	if not active:
		return
	var l = layer()
	var all = []
	var m = UI.main
	if l == m and m.stack.size() > 0 and is_instance_valid(m.stack[-1]):
		_collect(m.stack[-1], all)
	if all.is_empty():
		_collect(l, all)
	if all.is_empty():
		return
	var best = null
	var bd = INF
	for c in all:
		var r = c.get_global_rect()
		if not get_viewport_rect().intersects(r) and not _scrollable(c):
			continue
		var d = (r.get_center().distance_to(last_pos)) if last_pos.x >= 0 else (r.position.y * 4.0 + r.position.x)
		if d < bd:
			bd = d
			best = c
	if best == null:
		best = all[0]
	best.grab_focus()


func _scrollable(c: Control) -> bool:
	var p = c.get_parent()
	while p != null and p is Control:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false


func _focused(c: Control):
	if not active or c == null:
		return
	if not _in_layer(c):
		# a sheet or menu is open: keep the highlight inside it
		_refocus.call_deferred()
		return
	_show(c)
	queue_redraw()


func _show(c: Control):
	# bring the focused control into view: scroll boxes scroll to it, swipe pagers turn to its page
	var p = c.get_parent()
	while p != null and p is Control:
		if p is ScrollContainer:
			p.ensure_control_visible(c)
		elif "flow" in p and p.has_method("go") and p.flow != null and p.size.x > 1:
			var x = c.get_global_rect().get_center().x - p.flow.global_position.x
			var pg = int(floor(x / p.size.x))
			if pg != p.page:
				p.go(pg)
		p = p.get_parent()


func _repeat(dt):
	var dirs = ["ui_up", "ui_down", "ui_left", "ui_right"]
	var now = ""
	for d in dirs:
		if Input.is_action_pressed(d):
			now = d
	if now != hold:
		hold = now
		hold_t = -0.38
		return
	if hold == "":
		return
	hold_t += dt
	var steps = 0
	while hold_t >= 0.085 and steps < 3:
		hold_t -= 0.085
		steps += 1
		var ev = InputEventAction.new()
		ev.action = hold
		ev.pressed = true
		Input.parse_input_event(ev)
		var up = InputEventAction.new()
		up.action = hold
		up.pressed = false
		Input.parse_input_event(up)
	if hold_t > 0.085:
		hold_t = 0.0


func _process(dt):
	if active:
		_repeat(dt)
	if scroll_v != 0.0:
		# right stick: scroll the list under the highlight (or the screen's main list) for reading long pages
		var f = get_viewport().gui_get_focus_owner()
		var sc = null
		var p = f.get_parent() if f != null else null
		while p != null:
			if p is ScrollContainer:
				sc = p
				break
			p = p.get_parent()
		if sc == null:
			var all = []
			_find_scroll(layer(), all)
			if not all.is_empty():
				sc = all[0]
		if sc != null:
			sc.scroll_vertical += int(scroll_v * 900.0 * dt)
	if not active:
		return
	var scr = UI.main.stack[-1] if UI.main.stack.size() > 0 else null
	if scr != last_screen:
		# a new screen starts at its top left, not near where the last one had the highlight
		last_screen = scr
		last_pos = Vector2(-1, -1)
	var f2 = get_viewport().gui_get_focus_owner()
	if f2 == null or not _usable(f2):
		_refocus()
	else:
		last_pos = f2.get_global_rect().get_center()
	queue_redraw()


func _find_scroll(n: Node, out: Array):
	if n is CanvasItem and not n.visible:
		return
	if n is ScrollContainer and n.size.y > 40:
		out.append(n)
	for c in n.get_children():
		_find_scroll(c, out)


func _draw():
	if not active:
		return
	var f = get_viewport().gui_get_focus_owner()
	if f == null or not _usable(f):
		return
	var r = f.get_global_rect()
	# clip the ring to the scroll box the control sits in, so it never floats over the top bar
	var p = f.get_parent()
	while p != null and p is Control:
		if p.clip_contents:
			r = r.intersection(p.get_global_rect().grow(4))
			break
		p = p.get_parent()
	if r.size.x < 2:
		return
	var sb = StyleBoxFlat.new()
	sb.draw_center = false
	sb.set_border_width_all(4)
	sb.border_color = UI.GOLD
	sb.set_corner_radius_all(12)
	sb.shadow_color = Color(UI.GOLD, 0.35)
	sb.shadow_size = 8
	draw_style_box(sb, r.grow(3))
