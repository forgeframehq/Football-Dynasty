extends "res://scripts/screens/screen.gd"
# Simple mode Market: players for sale, free agents, the best signings you can afford, and your own sales with
# the offers to answer. Tap a player for his card; signing is one tap there.

const SM = preload("res://scripts/simple.gd")
const SEARCH = preload("res://scripts/screens/search.gd")
const TABS = ["For sale", "Free agents", "Best for you", "Selling"]

var tab := 0
var q := ""


func build():
	var s = G.s
	var c = G.uc()
	if args.has("tab"):
		tab = int(args.tab)
		args.erase("tab")
	UI.main.t_title = "Market"
	UI.main.t_sub = "%s to spend · %s/wk wage room · window %s" % [G.money(c.budget), G.money(max(0, c.wage_budget - G.squad_wages(c))), "open" if G.window_open() else "shut"]
	var top = UI.hb(10)
	var sg = UI.seg(TABS, tab, func(i):
		tab = i
		keep_scroll = false
		refresh(), 19, 8, UI.TOUCH)
	sg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sg.size_flags_stretch_ratio = 2.2
	top.add_child(sg)
	if tab < 3:
		var le = UI.input(q, "Find a player by name", func(t): q = t)
		le.custom_minimum_size = Vector2(0, UI.TOUCH)
		le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		le.text_submitted.connect(func(_t): refresh())
		top.add_child(le)
		top.add_child(UI.btn("Find", refresh, "secondary", "search", UI.TOUCH))
	body.add_child(UI.margin(top, 20, 4, 20, 8))
	var h = panes(14, 20)
	var a = pane(0, 8)
	h.add_child(a[0])
	var v = a[1]
	if tab == 3:
		_selling(v, c)
		return
	var rows = _rows(c)
	if rows.is_empty():
		v.add_child(UI.wrap("Nobody here right now. Try another tab, or check again in a few days: clubs put players up for sale every week." if q == "" else "No player called \"%s\" that you could sign." % q, 19, UI.MUTED))
		if q != "":
			v.add_child(UI.btn("Clear the search", func():
				q = ""
				refresh(), "secondary", "x", UI.TOUCH))
	for p in rows:
		var pr = SM.price_of(p)
		var pp = p
		v.add_child(SM.player_row(p, "Free" if pr == 0 else G.money(pr), func(): SM.card(pp, refresh)))


func _target(c: Dictionary) -> float:
	# the level of your eleven: what a useful signing looks like
	var t = 0.0
	var n = 0
	for pid in c.xi:
		if pid >= 0:
			t += G.s.players[pid].ovr
			n += 1
	return t / max(1, n)


func _rows(c: Dictionary) -> Array:
	var s = G.s
	var tgt = _target(c)
	var ql = q.strip_edges().to_lower()
	var out = []
	for e in SEARCH.pool():
		var p = e[0]
		if e[3]:
			continue      # leagues outside the game
		if ql != "":
			if not G.pfull(p).to_lower().contains(ql):
				continue
		elif tab == 0 and not (p.club >= 0 and p.listed):
			continue
		elif tab == 1 and p.club >= 0:
			continue
		elif tab == 2:
			if p.ovr < tgt - 1 or p.ovr > tgt + 7 or SM.price_of(p) > c.budget or G.age(p) > 31:
				continue
			if not G.TR.willing(p).ok:
				continue
		out.append(p)
	var score = func(p):
		var sc = -absf(p.ovr - tgt)
		if SM.price_of(p) > c.budget:
			sc -= 15.0
		return sc
	if tab == 2 or ql != "":
		out.sort_custom(func(x, y): return x.ovr > y.ovr)
	else:
		out.sort_custom(func(x, y): return score.call(x) > score.call(y))
	if out.size() > 40:
		out.resize(40)
	return out


func _selling(v: VBoxContainer, c: Dictionary):
	var s = G.s
	var any = false
	for o in s.offers.duplicate():
		if not s.players.has(o.pid) or s.players[o.pid].club != c.id:
			continue
		any = true
		var p = s.players[o.pid]
		var r = UI.panel(Color(UI.GOLD, 0.1), 12, 14, 10, Color(UI.GOLD, 0.4))
		var rv = UI.vb(8)
		rv.add_child(UI.wrap("%s offer %s for %s (worth about %s)" % [s.clubs[o.from].name, G.money(o.fee), G.pfull(p), G.money(G.value(p))], 20, UI.TEXT))
		var bh = UI.hb(10)
		var oo = o
		var yes = UI.btn("Sell him", func():
			UI.confirm("Sell %s?" % G.pname(p), "%s pay %s and he leaves today." % [s.clubs[oo.from].name, G.money(oo.fee)], "Sell", func():
				G.TR.accept_offer(oo)
				s.offers.erase(oo)
				refresh()), "primary", "handshake", UI.TOUCH)
		var more = UI.btn("Ask for more", func():
			UI.toast(G.TR.haggle_offer(oo), UI.MUTED)
			refresh(), "secondary", "trending-up", UI.TOUCH)
		var no = UI.btn("Say no", func():
			s.offers.erase(oo)
			refresh(), "ghost", "x", UI.TOUCH)
		for b in [yes, more, no]:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bh.add_child(b)
		rv.add_child(bh)
		r.add_child(rv)
		v.add_child(r)
	var listed = []
	for pid in c.players:
		if s.players[pid].listed:
			listed.append(s.players[pid])
	if listed.size() > 0:
		v.add_child(UI.fill(UI.caps("Up for sale", 18, UI.accent)))
	for p in listed:
		var pp = p
		v.add_child(SM.player_row(p, G.money(G.TR.asking_price(p)), func(): SM.card(pp, refresh)))
	if not any and listed.is_empty():
		v.add_child(UI.wrap("No offers and nobody up for sale. To sell a player, open him on the Team screen and tap \"Put up for sale\". Offers then arrive here and in your inbox.", 19, UI.MUTED))
