extends "res://scripts/screens/screen.gd"
# Simple mode new career: your name, a league, a club, Start. (The full setup with nations, coaching style and a
# face is in the full manager game: Settings > Game style.)

const SM = preload("res://scripts/simple.gd")

var raw := {}
var lgs := []          # database league indices that can be picked
var lg := 0
var pick := -1
var nm := ""
var strength := {}     # club index -> average of its best 16


func _init():
	chrome = false


func build():
	if raw.is_empty():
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
			by[ci].append(float(r[11]))
		for ci in by:
			var a: Array = by[ci]
			a.sort()
			a.reverse()
			var t = 0.0
			for k in min(16, a.size()):
				t += a[k]
			strength[ci] = t / max(1, min(16, a.size()))
	body.add_child(UI.topbar("New career", true))
	var top = UI.hb(10)
	var le = UI.input(nm, "Your name", func(t): nm = t)
	le.custom_minimum_size = Vector2(0, 56)
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(le)
	var start = UI.btn("Start", _start, "primary" if pick >= 0 else "secondary", "play", 56)
	start.custom_minimum_size.x = 200
	top.add_child(start)
	body.add_child(UI.margin(top, 24, 10, 24, 8))
	var h = panes(14, 24)
	# leagues
	var a = pane(300, 8)
	h.add_child(a[0])
	var v = a[1]
	v.add_child(UI.fill(UI.caps("League", 18, UI.accent)))
	for i in lgs.size():
		var l = raw.leagues[lgs[i]]
		var on = i == lg
		var r = UI.panel(Color(UI.accent, 0.22) if on else Color(1, 1, 1, 0.045), 12, 14, 8, UI.accent if on else Color(0, 0, 0, 0))
		r.custom_minimum_size = Vector2(0, 54)
		var rh = UI.hb(10)
		rh.add_child(UI.flag(l.country, 34))
		rh.add_child(UI.lbl_fill(l.name, 21, UI.TEXT, "semi" if on else "body"))
		r.add_child(rh)
		var idx = i
		UI.tap(r, func():
			lg = idx
			pick = -1
			refresh(), true)
		v.add_child(r)
	# clubs, strongest first
	var b = pane(0, 8)
	h.add_child(b[0])
	v = b[1]
	v.add_child(UI.fill(UI.caps("Club · tap one, then Start", 18, UI.accent)))
	var ids = []
	for ci in raw.clubs.size():
		if int(raw.clubs[ci].lg) == lgs[lg]:
			ids.append(ci)
	ids.sort_custom(func(x, y): return strength.get(x, 0.0) > strength.get(y, 0.0))
	for k in ids.size():
		var ci = ids[k]
		var cl = raw.clubs[ci]
		var on = ci == pick
		var r = UI.panel(Color(UI.GOLD, 0.16) if on else Color(1, 1, 1, 0.045), 12, 14, 8, UI.GOLD if on else Color(0, 0, 0, 0))
		r.custom_minimum_size = Vector2(0, 58)
		var rh = UI.hb(12)
		rh.add_child(UI.badge({"c1": cl.c1, "c2": cl.c2, "short": cl.short, "id": ci, "name": cl.name}, 36))
		var tv = UI.vb(-2)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_child(UI.lbl_fill(cl.name, 21, UI.TEXT, "semi"))
		var f = float(k) / max(1, ids.size() - 1)
		var goal = "Expected to win the league" if k == 0 else ("Expected near the top" if f < 0.3 else ("Expected mid-table" if f < 0.7 else "Expected to fight to stay up"))
		tv.add_child(UI.lbl_fill(goal, 16, UI.MUTED))
		rh.add_child(tv)
		rh.add_child(UI.ovr(int(round(strength.get(ci, 60.0))), 20))
		r.add_child(rh)
		UI.tap(r, func():
			pick = ci
			refresh(), true)
		v.add_child(r)


func _start():
	if pick < 0:
		UI.toast("Pick a club first", UI.AMBER)
		return
	var name = nm.strip_edges()
	G.slot = args.get("slot", 0)
	G.new_game(name if name != "" else "Manager", pick)
	UI.main.root("intro", {"kind": "appoint"})
