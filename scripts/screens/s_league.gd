extends "res://scripts/screens/screen.gd"
# Simple mode League: the table (played, goal difference, points) and your own fixtures and results.

var tab := 0


func build():
	var s = G.s
	var c = G.uc()
	var l = s.leagues[c.lg]
	UI.main.t_title = l.name
	UI.main.t_sub = "%s · %d clubs" % [l.country, l.clubs.size()]
	var top = UI.seg(["Table", "Your matches"], tab, func(i):
		tab = i
		keep_scroll = false
		refresh(), 19, 8, UI.TOUCH)
	body.add_child(UI.margin(top, 20, 4, 20, 8))
	var h = panes(14, 20)
	var a = pane(0, 4)
	h.add_child(a[0])
	var v = a[1]
	if tab == 0:
		_table(v, c)
	else:
		_matches(v, c)


func _table(v: VBoxContainer, c: Dictionary):
	var s = G.s
	var t = G.LG.table(c.lg)
	v.add_child(_row("#", null, "Club", "P", "GD", "Pts", true, false))
	for i in t.size():
		var cl = s.clubs[t[i]]
		v.add_child(_row(str(i + 1), cl, cl.name, str(cl.t.p), "%+d" % (cl.t.gf - cl.t.ga), str(cl.t.pts), false, cl.id == c.id))


func _row(n: String, cl, name: String, p: String, gd: String, pts: String, head: bool, me: bool) -> Control:
	var r = UI.panel(Color(UI.accent, 0.22) if me else Color(1, 1, 1, 0.0 if head else 0.035), 8, 12, 3)
	r.custom_minimum_size = Vector2(0, 30 if head else 46)
	var h = UI.hb(10)
	var sz = 15 if head else 20
	var col = UI.MUTED if head else UI.TEXT
	var nl = UI.lbl(n, sz, UI.MUTED, "bold")
	nl.custom_minimum_size = Vector2(34, 0)
	h.add_child(nl)
	if cl != null:
		h.add_child(UI.badge(cl, 28))
	else:
		h.add_child(UI.sp(28, 0))
	h.add_child(UI.lbl_fill(name, sz, col, "semi" if me else "body"))
	for x in [[p, 44], [gd, 56], [pts, 52]]:
		var l = UI.lbl(x[0], sz, col, "bold" if x[0] == pts and not head else "body")
		l.custom_minimum_size = Vector2(x[1], 0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(l)
	r.add_child(h)
	return r


func _matches(v: VBoxContainer, c: Dictionary):
	var s = G.s
	for f in G.club_fixtures(c.id):
		var home = f.h == c.id
		var opp = s.clubs[f.a if home else f.h]
		var r = UI.panel(Color(1, 1, 1, 0.035), 8, 12, 6)
		r.custom_minimum_size = Vector2(0, 52)
		var h = UI.hb(10)
		var d = UI.lbl(G.fmt_date(f.day).substr(4), 17, UI.MUTED)
		d.custom_minimum_size = Vector2(70, 0)
		h.add_child(d)
		h.add_child(UI.badge(opp, 30))
		var tv = UI.vb(-2)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_child(UI.lbl_fill("%s (%s)" % [opp.name, "H" if home else "A"], 20, UI.TEXT))
		var comp = str(f.get("label", ""))
		if comp != "":
			tv.add_child(UI.lbl_fill(comp, 17, UI.MUTED))
		h.add_child(tv)
		if f.played:
			var us = f.hg if home else f.ag
			var them = f.ag if home else f.hg
			var col = UI.GREEN if us > them else (UI.RED if us < them else UI.AMBER)
			h.add_child(UI.chip("%d-%d" % [us, them], Color(col, 0.18), col, 20, 70))
		r.add_child(h)
		v.add_child(r)
