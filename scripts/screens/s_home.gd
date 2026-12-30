extends "res://scripts/screens/screen.gd"
# Simple mode Home: the next match with one big Play button, where you stand in the league, and the club in a
# few lines with at most three things to do. Everything taps through to Team, Market or League.

const SM = preload("res://scripts/simple.gd")


func build():
	var s = G.s
	var c = G.uc()
	UI.main.t_title = c.name
	UI.main.t_sub = "%s · %s" % [s.user.name, s.leagues[c.lg].name]
	var h = panes(14, 20)
	h.add_child(_match(c))
	h.add_child(_league(c))
	h.add_child(_club(c))


func _card(title: String) -> Array:
	var p = UI.panel(UI.CARD, 18, 18, 14, UI.LINE)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v = UI.vb(10)
	v.add_child(UI.fill(UI.caps(title, 20, UI.accent)))
	p.add_child(UI.scroll(v))
	return [p, v]


func _match(c: Dictionary) -> Control:
	var s = G.s
	var k = _card("Next match")
	var v = k[1]
	var f = G.next_user_fixture()
	if f == null:
		v.add_child(UI.wrap("No more matches this season. Press Continue to move on.", 20, UI.MUTED))
		return k[0]
	var home = f.h == c.id
	var opp = s.clubs[f.a if home else f.h]
	var vs = UI.hb(10)
	vs.alignment = BoxContainer.ALIGNMENT_CENTER
	vs.add_child(UI.badge(c, 72))
	var mid = UI.lbl("v", 30, UI.MUTED, "xbold")
	vs.add_child(mid)
	vs.add_child(UI.badge(opp, 72))
	v.add_child(vs)
	var on = UI.lbl_fill(opp.name, 26, UI.TEXT, "xbold")
	on.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(on)
	var d = f.day - s.day
	var when = "Today" if d == 0 else ("Tomorrow" if d == 1 else "In %d days" % d)
	var comp = str(f.label) if str(f.get("label", "")) != "" else s.leagues[c.lg].name
	var info = UI.lbl_fill("%s · %s · %s" % [when, "Home" if home else "Away", comp], 17, UI.MUTED)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(info)
	if opp.t.p > 0:
		var pos = G.LG.table(opp.lg).find(opp.id) + 1
		var ol = UI.lbl_fill("They are %s with %d points" % [G.LG.ordinal(pos), opp.t.pts], 17, UI.MUTED)
		ol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(ol)
	v.add_child(UI.sp(0, 4))
	v.add_child(UI.btn("Play match" if d == 0 else "Go to match day", func(): UI.main._continue(true), "primary", "play", 70))
	v.add_child(UI.btn("Your team", func(): UI.main.root("squad"), "secondary", "layout-grid", UI.TOUCH))
	return k[0]


func _league(c: Dictionary) -> Control:
	var s = G.s
	var k = _card(s.leagues[c.lg].name)
	var v = k[1]
	var t = G.LG.table(c.lg)
	var me = t.find(c.id)
	var a = clampi(me - 3, 0, max(0, t.size() - 7))
	for i in range(a, min(t.size(), a + 7)):
		var cl = s.clubs[t[i]]
		var mine = cl.id == c.id
		var r = UI.panel(Color(UI.accent, 0.22) if mine else Color(1, 1, 1, 0.035), 10, 10, 4)
		r.custom_minimum_size = Vector2(0, 44)
		var rh = UI.hb(10)
		var n = UI.lbl(str(i + 1), 20, UI.MUTED, "bold")
		n.custom_minimum_size = Vector2(30, 0)
		rh.add_child(n)
		rh.add_child(UI.badge(cl, 28))
		rh.add_child(UI.lbl_fill(cl.name, 20, UI.TEXT, "semi" if mine else "body"))
		var pts = UI.lbl(str(cl.t.pts), 21, UI.TEXT, "bold")
		pts.custom_minimum_size = Vector2(36, 0)
		pts.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rh.add_child(pts)
		r.add_child(rh)
		v.add_child(r)
	v.add_child(UI.btn("Full table and results", func(): UI.main.root("table"), "secondary", "list-ordered", UI.TOUCH))
	return k[0]


func _club(c: Dictionary) -> Control:
	var s = G.s
	var k = _card("Your club")
	var v = k[1]
	v.add_child(UI.kv("To spend", G.money(c.budget), UI.GREEN, 21))
	v.add_child(UI.kv("Wage room", "%s/wk" % G.money(max(0, c.wage_budget - G.squad_wages(c))), UI.TEXT, 21))
	var conf = float(s.user.conf)
	var bh = UI.hb(10)
	bh.add_child(UI.lbl("Board", 21, UI.MUTED))
	var b = UI.bar(conf / 100.0, UI.GREEN if conf >= 55 else (UI.AMBER if conf >= 35 else UI.RED), 10)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bh.add_child(b)
	v.add_child(bh)
	v.add_child(UI.wrap("Goal: %s" % s.user.obj.text, 18, UI.MUTED))
	if c.form.size() > 0:
		var fh = UI.hb(10)
		fh.add_child(UI.lbl("Form", 21, UI.MUTED))
		fh.add_child(UI.form_dots(c.form.slice(-5), 16))
		v.add_child(fh)
	var todo = _todo(c)
	if todo.size() > 0:
		v.add_child(UI.sp(0, 2))
	for it in todo.slice(0, 3):
		var r = UI.panel(Color(1, 1, 1, 0.05), 12, 12, 8)
		r.custom_minimum_size = Vector2(0, UI.TOUCH)
		var rh = UI.hb(10)
		rh.add_child(UI.icon(it[0], 24, it[2]))
		rh.add_child(UI.lbl_fill(it[1], 19, UI.TEXT))
		rh.add_child(UI.icon("chevron-right", 20, UI.DIM))
		r.add_child(rh)
		UI.tap(r, it[3], true)
		v.add_child(r)
	return k[0]


func _todo(c: Dictionary) -> Array:
	# only what a simple game needs from you
	var s = G.s
	var a = []
	var out = 0
	for pid in c.xi:
		if pid >= 0 and not G.available(s.players[pid]):
			out += 1
	if out > 0:
		a.append(["bandage", "%d player%s in your team can't play" % [out, "" if out == 1 else "s"], UI.RED, func(): UI.main.root("squad")])
	var offers = 0
	for o in s.offers:
		if s.players.has(o.pid) and s.players[o.pid].club == c.id:
			offers += 1
	if offers > 0:
		a.append(["handshake", "%d offer%s for your players" % [offers, "" if offers == 1 else "s"], UI.AMBER, func(): UI.main.root("search", {"tab": 3})])
	var exp = 0
	for pid in c.players:
		var p = s.players[pid]
		if p.cend <= s.season and p.get("loan", -1) < 0 and p.ovr >= c.rep - 6:
			exp += 1
	if exp > 0:
		a.append(["file-text", "%d contract%s end in June" % [exp, "" if exp == 1 else "s"], UI.AMBER, func(): UI.main.root("squad", {"view": 1})])
	var n = G.unread()
	if n > 0:
		a.append(["mail", "%d unread message%s" % [n, "" if n == 1 else "s"], UI.accent, func(): UI.main.root("inbox")])
	return a
