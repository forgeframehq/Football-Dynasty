extends "res://scripts/screens/screen.gd"
# Simple mode new career (UI_RULES): name at the top, then League | Club | the chosen club's details, and one Start
# bar along the bottom that names your choice. Rows are whole-row taps; every list scrolls by finger (touch_scroll).
# The full setup with nations, coaching style and a face is in the full manager game (Settings > Game style).

const SM = preload("res://scripts/simple.gd")

var raw := {}
var lgs := []          # database league indices that can be picked
var lg := 0
var pick := -1
var nm := ""
var strength := {}     # club index -> average of its best 16
var star := {}         # club index -> [name, rating, position]
var count := {}        # club index -> squad size


func _init():
	chrome = false


func build():
	if raw.is_empty():
		_load()
	# header: back, title, manager name (UI_RULES 6: where am I)
	var top = UI.hb(14)
	var b = UI.panel(Color(1, 1, 1, 0.06), 18, 14, 12)
	b.add_child(UI.icon("chevron-left", 30, UI.TEXT))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UI.tap(b, func(): UI.main.back(), true)
	top.add_child(b)
	var t = UI.lbl_fill("NEW CAREER", 36, UI.TEXT, "xbold")
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(t)
	var nv = UI.vb(2)
	nv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nv.add_child(UI.caps("Manager name", 17, UI.MUTED))
	var le = UI.input(nm, "Your name", func(x): nm = x)
	le.custom_minimum_size = Vector2(300, UI.TOUCH)
	le.add_theme_font_size_override("font_size", UI.fs(22))
	nv.add_child(le)
	top.add_child(nv)
	body.add_child(UI.margin(top, 24, 8, 24, 6))
	# League | Club | details
	var h = panes(12, 24)
	var side = not UI.tight(1000)     # room for the details column beside the lists
	var a = pane(250, 6)
	h.add_child(a[0])
	a[0].size_flags_stretch_ratio = 0.25 / 0.45 if side else 0.36 / 0.64
	var v = a[1]
	v.add_child(UI.caps("League", 17, UI.accent))
	for i in lgs.size():
		var l = raw.leagues[lgs[i]]
		var idx = i
		v.add_child(_row(i == lg, func():
			lg = idx
			pick = -1
			keep_scroll = false
			refresh(), func(rh):
				rh.add_child(UI.flag(l.country, 34))
				rh.add_child(UI.lbl_fill(l.name, 20, UI.TEXT, "semi"))))
	var c = pane(0, 6)
	h.add_child(c[0])
	c[0].size_flags_stretch_ratio = 1.0
	v = c[1]
	var hr = UI.hb(8)
	hr.add_child(UI.lbl_fill("CLUB", 17, UI.accent, "bold"))
	hr.add_child(UI.caps("Strength", 17, UI.MUTED))
	v.add_child(hr)
	for ci in _clubs():
		var cl = raw.clubs[ci]
		var cid = ci
		v.add_child(_row(ci == pick, func():
			pick = cid
			refresh(), func(rh):
				rh.add_child(_badge(cid, 38))
				var nl = UI.lbl_fill(cl.name, 21, UI.TEXT, "semi")
				UI.fit(nl, 0.8, str(cl.short), true)
				rh.add_child(nl)
				rh.add_child(UI.ovr(int(round(strength.get(cid, 60.0))), 20))))
	if side:
		var d = pane(0, 10)
		h.add_child(d[0])
		d[0].size_flags_stretch_ratio = 0.30 / 0.45
		_details(d[1])
	# bottom action bar: the choice and the one primary action (UI_RULES 6)
	var bar = UI.hb(14)
	var choice = UI.vb(-2)
	choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choice.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if pick >= 0:
		var cl = raw.clubs[pick]
		var ch = UI.lbl_fill("%s · %s" % [cl.name, raw.leagues[int(cl.lg)].name], 22, UI.TEXT, "semi")
		UI.fit(ch, 0.8, cl.name, false)
		choice.add_child(ch)
		choice.add_child(UI.fill(UI.lbl(_goal(pick) + ("" if side else " · " + _difficulty(pick)), 17, UI.MUTED)))
	else:
		choice.add_child(UI.lbl_fill("Pick a league, then tap a club", 22, UI.MUTED, "semi"))
	bar.add_child(choice)
	var start = UI.btn("Start career", _start, "primary" if pick >= 0 else "secondary", "play", UI.TOUCH + 2)
	start.custom_minimum_size.x = 260
	if pick < 0:
		start.modulate = Color(1, 1, 1, 0.55)     # disabled look; a tap says what is missing
	bar.add_child(start)
	var bp = UI.panel(Color(0, 0, 0, 0.28), 0, 24, 10)
	bp.add_child(bar)
	body.add_child(bp)


func _row(on: bool, cb: Callable, fill: Callable) -> Control:
	# one selection look for both lists: purple tint, purple edge and a check (not colour alone, UI_RULES 9)
	var r = UI.panel(Color(UI.accent, 0.24) if on else Color(1, 1, 1, 0.04), 12, 12, 8, UI.accent if on else Color(0, 0, 0, 0))
	r.custom_minimum_size = Vector2(0, UI.TOUCH)
	var rh = UI.hb(10)
	fill.call(rh)
	if on:
		rh.add_child(UI.icon("check", 22, UI.accent.lightened(0.3)))
	r.add_child(rh)
	UI.tap(r, cb, true)
	return r


func _badge(ci: int, size: int) -> Control:
	var cl = raw.clubs[ci]
	return UI.badge({"c1": cl.c1, "c2": cl.c2, "short": cl.short, "id": ci, "name": cl.name}, size)


func _details(v: VBoxContainer):
	if pick < 0:
		v.add_child(UI.caps("Your club", 17, UI.accent))
		v.add_child(UI.wrap("Tap a club to see its budget, its best player and what the board expects.", 18, UI.MUTED))
		return
	var cl = raw.clubs[pick]
	var top = UI.hb(12)
	top.add_child(_badge(pick, 64))
	var tv = UI.vb(-2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var n = UI.lbl_fill(cl.name, 24, UI.TEXT, "bold")
	UI.fit(n, 0.8, str(cl.short), true)
	tv.add_child(n)
	tv.add_child(UI.fill(UI.lbl(str(cl.get("stadium", "")), 18, UI.MUTED)))
	top.add_child(tv)
	v.add_child(top)
	var rep = float(strength.get(pick, 60.0))
	v.add_child(UI.kv("Strength", str(int(round(rep)))))
	v.add_child(UI.kv("Transfer budget", G.money(G.nice(900000.0 * pow(1.2, rep - 60.0)))))
	v.add_child(UI.kv("Squad", "%d players" % int(count.get(pick, 0))))
	var st = star.get(pick, [])
	if st.size() > 0:
		v.add_child(UI.kv("Best player", "%s (%d)" % [st[0], st[1]]))
	v.add_child(UI.kv("Difficulty", _difficulty(pick)))
	v.add_child(UI.caps("Board expects", 17, UI.MUTED))
	v.add_child(UI.wrap(_goal(pick), 19, UI.TEXT))


func _rank(ci: int) -> float:
	var ids = _clubs()
	return float(ids.find(ci)) / max(1, ids.size() - 1)


func _goal(ci: int) -> String:
	var k = _clubs().find(ci)
	var f = _rank(ci)
	return "Win the league" if k == 0 else ("Finish near the top" if f < 0.3 else ("A mid-table finish" if f < 0.7 else "Stay up"))


func _difficulty(ci: int) -> String:
	var f = _rank(ci)
	return "Easy" if f < 0.15 else ("Normal" if f < 0.5 else ("Hard" if f < 0.8 else "Very hard"))


func _clubs() -> Array:
	var ids = []
	for ci in raw.clubs.size():
		if int(raw.clubs[ci].lg) == lgs[lg]:
			ids.append(ci)
	ids.sort_custom(func(x, y): return strength.get(x, 0.0) > strength.get(y, 0.0))
	return ids


func _load():
	raw = DB.load_db()
	for i in raw.leagues.size():
		var l = raw.leagues[i]
		if not l.get("roe", false) and int(l.tier) <= 2:
			lgs.append(i)
	var by = {}
	for r in raw.players:
		var ci = int(r[4])
		if not by.has(ci):
			by[ci] = []
		by[ci].append(r)
	for ci in by:
		var a: Array = by[ci]
		a.sort_custom(func(x, y): return float(x[11]) > float(y[11]))
		var t = 0.0
		var m = min(16, a.size())
		for k in m:
			t += float(a[k][11])
		strength[ci] = t / max(1, m)
		count[ci] = a.size()
		var s0 = a[0]
		star[ci] = [str(s0[3]) if str(s0[3]) != "" else "%s. %s" % [str(s0[1]).substr(0, 1), s0[2]], int(s0[11]), str(s0[5])]


func _start():
	if pick < 0:
		UI.toast("Pick a club first", UI.AMBER)
		return
	var name = nm.strip_edges()
	G.slot = args.get("slot", 0)
	G.new_game(name if name != "" else "Manager", pick)
	UI.main.root("intro", {"kind": "appoint"})
