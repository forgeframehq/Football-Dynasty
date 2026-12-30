extends Control
# Finger scrolling for every list in the game (UI_RULES lesson 3). Godot's own ScrollContainer drag only works when
# the press lands on something that lets the event through; a row made tappable stops it, so dragging over rows,
# names, badges and buttons did nothing. This node watches every press before the screen does: once the finger has
# moved more than a few pixels mostly along a list's direction, the list under it scrolls with the finger (and
# coasts on after release), and the row the finger started on is not pressed (UI.tap checks UI.touch_dragged).
# It also draws a thin bar on the right of any list that has more below or above (lesson 3: visible indicators).
# A control that drags by itself (tactics tokens, sliders kept horizontal, the 3D views) carries meta "own_drag".

const START := 12.0          # pixels the finger moves before it is a drag, not a tap
const FRICTION := 4.5        # coasting slows by this factor a second
var press_pos := Vector2.ZERO
var pressing := false
var target: ScrollContainer = null
var horiz := false
var active := false
var last_pos := Vector2.ZERO
var vel := 0.0
var last_t := 0
var coast: ScrollContainer = null
var coast_v := 0.0
var bars := []               # visible lists that overflow, refreshed a few times a second
var bars_t := 0.0
var fade := {}               # ScrollContainer id -> seconds since it last moved (bars fade out when still)
var last_scroll := {}


func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 90


func _input(e: InputEvent):
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			pressing = true
			active = false
			UI.touch_dragged = false
			press_pos = e.global_position
			last_pos = press_pos
			target = null
			coast = null
			last_t = Time.get_ticks_msec()
			vel = 0.0
		else:
			pressing = false
			if active and target != null and is_instance_valid(target):
				# coast on with the finger's speed
				coast = target
				coast_v = vel
				_release_rows()     # the release still reaches the row; UI.touch_dragged keeps it from pressing
			active = false
			target = null
	elif e is InputEventMouseMotion and pressing and (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		var p: Vector2 = e.global_position
		if not active:
			var d = p - press_pos
			if d.length() < START:
				return
			var sc = _list_at(press_pos, absf(d.y) >= absf(d.x))
			if sc == null:
				pressing = false     # not over a list, or a sideways drag (pagers, tactics): leave it to the screen
				return
			target = sc
			horiz = sc.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED
			active = true
			UI.touch_dragged = true
			_release_rows()
		if target == null or not is_instance_valid(target):
			active = false
			return
		var step = (last_pos.x - p.x) if horiz else (last_pos.y - p.y)
		if horiz:
			target.scroll_horizontal += int(round(step))
		else:
			target.scroll_vertical += int(round(step))
		var now = Time.get_ticks_msec()
		var dt = max(1, now - last_t) / 1000.0
		vel = lerpf(vel, step / dt, 0.5)
		last_t = now
		last_pos = p
		get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag and active:
		# Godot's own touch scrolling would move the list a second time
		get_viewport().set_input_as_handled()


func _release_rows():
	# a row pressed at the start of the drag goes back to its normal look
	var h = get_viewport().gui_get_hovered_control()
	var n = h
	while n != null and n is Control:
		if n.has_meta("tap"):
			n.modulate = Color.WHITE
			n.set_meta("tp", null)
		n = n.get_parent()


func _list_at(pos: Vector2, vertical: bool) -> ScrollContainer:
	var hit = _hit(_front(), pos)
	var n = hit
	while n != null and n is Control:
		if n.has_meta("own_drag"):
			return null
		if n is ScrollContainer:
			var c = n.get_child(0) if n.get_child_count() > 0 else null
			if c is Control:
				if vertical and n.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED and c.size.y > n.size.y + 1:
					return n
				if not vertical and n.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED and c.size.x > n.size.x + 1:
					return n
		n = n.get_parent()
	return null


func _front() -> Node:
	# what the finger can reach: an open sheet or menu covers the screen below it
	var m = UI.main
	if m == null:
		return get_parent()
	if m.sheet_node != null and is_instance_valid(m.sheet_node):
		return m.sheet_node
	if m.menu_node != null and is_instance_valid(m.menu_node):
		return m.menu_node
	return m


func _hit(n: Node, pos: Vector2) -> Control:
	# the front-most control under the point that takes touches (later children are drawn on top)
	if n == self:
		return null
	if n is CanvasItem and not n.visible:
		return null
	if n is Control and n.clip_contents and not n.get_global_rect().has_point(pos):
		return null
	for i in range(n.get_child_count() - 1, -1, -1):
		var r = _hit(n.get_child(i), pos)
		if r != null:
			return r
	if n is Control and n.mouse_filter != Control.MOUSE_FILTER_IGNORE and n.get_global_rect().has_point(pos):
		return n
	return null


func _process(delta: float):
	if coast != null:
		if not is_instance_valid(coast) or not coast.is_visible_in_tree() or absf(coast_v) < 30.0:
			coast = null
		else:
			var before = coast.scroll_horizontal if horiz else coast.scroll_vertical
			if horiz:
				coast.scroll_horizontal += int(round(coast_v * delta))
			else:
				coast.scroll_vertical += int(round(coast_v * delta))
			var after = coast.scroll_horizontal if horiz else coast.scroll_vertical
			coast_v *= exp(-FRICTION * delta)
			if after == before:
				coast = null       # reached the end
	bars_t -= delta
	if bars_t <= 0.0:
		bars_t = 0.25
		bars = []
		_collect(_front(), bars)
	for sc in bars:
		if not is_instance_valid(sc):
			continue
		var id = sc.get_instance_id()
		var y = sc.scroll_vertical
		if last_scroll.get(id, -1) != y:
			fade[id] = 0.0
			last_scroll[id] = y
		else:
			fade[id] = fade.get(id, 0.0) + delta
	queue_redraw()


func _collect(n: Node, out: Array):
	if n is CanvasItem and not n.visible:
		return
	if n is ScrollContainer and n.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED and n.get_child_count() > 0:
		var c = n.get_child(0)
		if c is Control and c.size.y > n.size.y + 8 and n.size.y > 60:
			out.append(n)
	for k in n.get_children():
		_collect(k, out)


func _draw():
	# thin bar along the right edge of each list that scrolls: always faintly there, brighter while it moves
	for sc in bars:
		if not is_instance_valid(sc) or not sc.is_visible_in_tree():
			continue
		var c: Control = sc.get_child(0)
		var r = sc.get_global_rect()
		var inv = get_global_transform().affine_inverse()
		var total = max(1.0, c.size.y)
		var h = max(28.0, r.size.y * r.size.y / total)
		var top = r.position.y + (r.size.y - h) * clampf(float(sc.scroll_vertical) / max(1.0, total - r.size.y), 0.0, 1.0)
		var a = lerpf(0.75, 0.35, clampf(float(fade.get(sc.get_instance_id(), 9.0)) - 0.6, 0.0, 1.0))
		# in the panel's padding just right of the list, so it never sits on a row's edge or a number
		var x = r.end.x + 7.0
		var p0 = inv * Vector2(x, top + 3)
		var p1 = inv * Vector2(x, top + h - 3)
		draw_line(p0, p1, Color(UI.accent.lightened(0.25), a), 4.0, true)
