extends "res://scripts/screens/screen.gd"
# Simple mode Team: the eleven on a pitch, the rest of the squad beside it. Tap one player, then another, to swap
# them; tap the same player again for his card. Formation, playing style and approach are one tap each.

const SM = preload("res://scripts/simple.gd")

var sel := -1          # selected player id
var view := 0          # 0 = substitutes and reserves, 1 = contracts


class Pitch extends Control:
	func _draw():
		var r = Rect2(Vector2.ZERO, size)
		draw_rect(r, Color("1c5a32"))
		for i in 8:
			if i % 2 == 0:
				draw_rect(Rect2(0, size.y * i / 8.0, size.x, size.y / 8.0), Color("1f6236"))
		var ln = Color(1, 1, 1, 0.35)
		draw_rect(r.grow(-6), ln, false, 2.0)
		draw_line(Vector2(6, size.y / 2), Vector2(size.x - 6, size.y / 2), ln, 2.0)
		draw_arc(size / 2, min(size.x, size.y) * 0.12, 0, TAU, 40, ln, 2.0)
		var bw = size.x * 0.5
		draw_rect(Rect2((size.x - bw) / 2, 6, bw, size.y * 0.14), ln, false, 2.0)
		draw_rect(Rect2((size.x - bw) / 2, size.y - 6 - size.y * 0.14, bw, size.y * 0.14), ln, false, 2.0)


func build():
	var s = G.s
	var c = G.uc()
	if args.has("view"):
		view = int(args.view)
		args.erase("view")
	UI.main.t_title = "Your team"
	UI.main.t_sub = "%s · %s · %s" % [c.formation, G.TC.STYLES[G.TC.style_of(c)].n, SM.MENT[clampi(int(c.ment) - 1, 0, 2)]]
	var h = panes(14, 20)
	# the pitch
	var pp = UI.panel(Color("16482a"), 14, 6, 6, UI.LINE)
	pp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pp.size_flags_stretch_ratio = 1.15
	var pitch = Pitch.new()
	pitch.clip_contents = true
	pitch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pitch.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pp.add_child(pitch)
	h.add_child(pp)
	var tokens = []
	var slots = G.slots_of(c)
	for i in 11:
		var pid = c.xi[i] if i < c.xi.size() else -1
		var t = _token(pid, slots[i][0])
		pitch.add_child(t)
		tokens.append([t, slots[i]])
	var place = func():
		for it in tokens:
			if not is_instance_valid(it[0]) or not is_instance_valid(pitch):
				return
			var t: Control = it[0]
			var sl = it[1]
			t.size = t.get_combined_minimum_size()
			var x = 0.08 + float(sl[1]) * 0.84
			var y = 0.92 - float(sl[2]) * 0.86
			t.position = Vector2(pitch.size.x * x, pitch.size.y * y) - t.size / 2.0
	pitch.resized.connect(place)
	place.call_deferred()
	# the controls and the bench
	var side = UI.panel(UI.CARD, 18, 16, 14, UI.LINE)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v = UI.vb(10)
	side.add_child(UI.scroll(v))
	h.add_child(side)
	var r1 = UI.hb(10)
	r1.add_child(_pick_btn("Formation", c.formation, _formation_sheet))
	r1.add_child(_pick_btn("Style", G.TC.STYLES[G.TC.style_of(c)].n, _style_sheet))
	v.add_child(r1)
	v.add_child(UI.seg(SM.MENT, clampi(int(c.ment) - 1, 0, 2), func(i):
		c.ment = i + 1
		refresh(), 19, 8, UI.TOUCH))
	v.add_child(UI.btn("Pick my best team", func():
		G.auto_pick(c)
		sel = -1
		UI.toast("Best eleven picked", UI.GREEN)
		refresh(), "secondary", "sparkles", UI.TOUCH))
	if sel >= 0:
		v.add_child(UI.wrap("Now tap the player to swap with %s, or tap him again for his card." % G.pname(s.players[sel]), 17, UI.GOLD))
	v.add_child(UI.seg(["Substitutes", "Contracts"], view, func(i):
		view = i
		keep_scroll = false
		refresh(), 18, 7, UI.TOUCH))
	var rest = []
	for pid in c.players:
		if not (pid in c.xi):
			rest.append(s.players[pid])
	if view == 1:
		rest = []
		for pid in c.players:
			rest.append(s.players[pid])
		rest.sort_custom(func(a, b): return a.cend < b.cend or (a.cend == b.cend and a.ovr > b.ovr))
	else:
		rest.sort_custom(func(a, b): return (a.id in c.bench) and not (b.id in c.bench) or ((a.id in c.bench) == (b.id in c.bench) and a.ovr > b.ovr))
	for p in rest:
		var right = ""
		if view == 1:
			right = "June %d" % (int(p.cend) + 1)
		elif not G.available(p):
			right = "Out"
		elif p.id in c.bench:
			right = "Bench"
		var pid2 = p.id
		var row = SM.player_row(p, right, func(): _tap(pid2), p.id == sel)
		row.get_child(0).add_child(SM.fit_dot(p))
		row.get_child(0).move_child(row.get_child(0).get_child(row.get_child(0).get_child_count() - 1), 0)
		v.add_child(row)


func _pick_btn(label: String, value: String, cb: Callable) -> Control:
	var p = UI.panel(Color(1, 1, 1, 0.06), 12, 14, 8, UI.LINE)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size = Vector2(0, UI.TOUCH + 4)
	var tv = UI.vb(-2)
	tv.add_child(UI.fill(UI.caps(label, 17, UI.MUTED)))
	var row = UI.hb(6)
	row.add_child(UI.lbl_fill(value, 21, UI.TEXT, "semi"))
	row.add_child(UI.icon("chevron-down", 20, UI.MUTED))
	tv.add_child(row)
	p.add_child(tv)
	UI.tap(p, cb, true)
	return p


func _token(pid: int, slot_pos: String) -> Control:
	var s = G.s
	var t = UI.vb(0)
	t.mouse_filter = Control.MOUSE_FILTER_PASS
	if pid < 0 or not s.players.has(pid):
		var e = UI.chip(slot_pos, Color(0, 0, 0, 0.4), UI.MUTED, 18, 64)
		t.add_child(e)
		return t
	var p = s.players[pid]
	var on = pid == sel
	var col = UI.GOLD if on else (UI.RED if not G.available(p) else Color.WHITE)
	var disc = UI.panel(Color(0.05, 0.08, 0.12, 0.88), 26, 6, 4, col)
	disc.get_theme_stylebox("panel").set_border_width_all(3 if on else 2)
	disc.custom_minimum_size = Vector2(58, 52)
	var dv = UI.vb(-4)
	dv.alignment = BoxContainer.ALIGNMENT_CENTER
	var o = UI.lbl(str(p.ovr), 22, UI.ovr_color(p.ovr), "xbold")
	o.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dv.add_child(o)
	var ps = UI.lbl(slot_pos, 14, UI.MUTED, "bold")
	ps.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dv.add_child(ps)
	disc.add_child(dv)
	var dc = UI.center(disc)
	dc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_child(dc)
	var full = str(p.ln) if str(p.get("ln", "")) != "" else G.pname(p)
	var nm = UI.lbl(full, 17, Color.WHITE, "semi")
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.custom_minimum_size = Vector2(104, 0)
	UI.fit(nm, 0.8, full.split(" ")[-1], false)
	t.add_child(nm)
	UI.tap(t, func(): _tap(pid), true)
	return t


func _tap(pid: int):
	var s = G.s
	var c = G.uc()
	if sel < 0:
		sel = pid
		refresh()
		return
	if sel == pid:
		sel = -1
		refresh()
		SM.card(s.players[pid], refresh)
		return
	_swap(c, sel, pid)
	sel = -1
	refresh()


func _swap(c: Dictionary, a: int, b: int):
	var ia = c.xi.find(a)
	var ib = c.xi.find(b)
	if ia < 0 and ib < 0:
		return      # two players off the pitch: nothing to change
	if ia >= 0 and ib >= 0:
		c.xi[ia] = b
		c.xi[ib] = a
		return
	var on_pitch = a if ia >= 0 else b
	var off = b if ia >= 0 else a
	var i = c.xi.find(on_pitch)
	c.xi[i] = off
	var k = c.bench.find(off)
	if k >= 0:
		c.bench[k] = on_pitch
	elif c.bench.size() < 7:
		c.bench.append(on_pitch)


func _formation_sheet():
	var c = G.uc()
	UI.sheet("Formation", func(v):
		var g = GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 10)
		g.add_theme_constant_override("v_separation", 10)
		for f in SM.FORMS:
			var fn = f
			var b = UI.btn(f, func():
				G.set_formation(c, fn)
				G.auto_pick(c)
				UI.close_sheet()
				refresh(), "primary" if f == c.formation else "secondary", "", 60)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			g.add_child(b)
		v.add_child(g))


func _style_sheet():
	var c = G.uc()
	UI.sheet("Playing style", func(v):
		for i in G.TC.STYLES.size():
			var st = G.TC.STYLES[i]
			var on = i == G.TC.style_of(c)
			var r = UI.panel(Color(UI.accent, 0.22) if on else Color(1, 1, 1, 0.05), 12, 16, 10, UI.accent if on else UI.LINE)
			r.custom_minimum_size = Vector2(0, 64)
			var tv = UI.vb(0)
			tv.add_child(UI.lbl_fill(st.n, 22, UI.TEXT, "semi"))
			tv.add_child(UI.wrap(st.d, 17, UI.MUTED))
			r.add_child(tv)
			var idx = i
			UI.tap(r, func():
				var ment = c.ment
				G.TC.set_style(c, idx)
				c.ment = ment
				UI.close_sheet()
				refresh(), true)
			v.add_child(r))
