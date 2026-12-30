extends RefCounted
# Simple mode (the default since 1.6): a phone-first game with five places (Home, Team, Market, League, Inbox),
# big taps and six ratings per player. The full manager game is still there behind Settings > Game style.
# Shared pieces of the simple screens: the player card, buying and selling in one tap, and the jobs the
# assistant does for you (shirt sponsor, contract talks) so nothing waits on a screen the simple game hides.

const STAT_NAMES = ["Pace", "Shooting", "Passing", "Dribbling", "Defending", "Physical"]
const GK_NAMES = ["Diving", "Handling", "Kicking", "Reflexes", "Speed", "Positioning"]
const MENT = ["Defend", "Balanced", "Attack"]
const FORMS = ["4-3-3", "4-2-3-1", "4-4-2", "3-5-2", "5-3-2", "4-1-2-1-2"]
# screen names the rest of the game opens, and the simple screen that stands in for each
const MAP = {"home": "s_home", "squad": "s_team", "tactics": "s_team", "search": "s_market", "transfers": "s_market",
	"table": "s_league", "fixtures": "s_league", "new_career": "s_new", "player": "s_player", "nego": "s_player"}


static func on() -> bool:
	return bool(G.settings.get("simple", true))


static func screen_for(sname: String, args: Dictionary) -> String:
	# during a live match the full tactics screen stays (substitutions); a slot pick in the new-career flow too
	if not on() or not MAP.has(sname):
		return sname
	if (sname == "tactics" or sname == "squad") and G.live != null:
		return sname
	if sname == "new_career" and args.get("full", false):
		return sname
	return MAP[sname]


static func tick():
	# once a day in simple mode: the assistant signs the balanced shirt deal when none is signed
	if not on() or not G.active:
		return
	if G.OPS.sponsor_now() == null:
		var offers = G.OPS.sponsor_offers()
		if offers.size() > 0:
			var deal = offers[min(1, offers.size() - 1)]
			G.s.user["sponsor"] = deal
			G.msg("%s are your shirt sponsor" % deal.name, "Your assistant signed this season's shirt deal: %s a week%s." % [G.money(deal.weekly), " plus %s for every win" % G.money(deal.win) if deal.win > 0 else ""], "info")


# ---------------------------------------------------------------- rows and bits

static func stat_names(p: Dictionary) -> Array:
	return GK_NAMES if p.pos == "GK" else STAT_NAMES


static func fit_dot(p: Dictionary) -> Control:
	# fitness as a coloured dot (red when injured or suspended)
	var col = UI.GREEN
	if not G.available(p):
		col = UI.RED
	elif p.cond < 70:
		col = UI.RED
	elif p.cond < 85:
		col = UI.AMBER
	var d = UI.panel(col, 7, 0, 0)
	d.custom_minimum_size = Vector2(14, 14)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return d


static func status_text(p: Dictionary) -> String:
	if p.inj > 0:
		return "Injured, %d days" % p.inj
	if p.susp > 0:
		return "Suspended, %d match%s" % [p.susp, "" if p.susp == 1 else "es"]
	if int(p.get("away", 0)) > G.s.day:
		return "Away with his country"
	return "Fit %d%%" % int(p.cond)


static func player_row(p: Dictionary, right: String, cb: Callable, hi := false) -> PanelContainer:
	# one big row: position, name (club and age under it), rating and a figure on the right
	var r = UI.panel(Color(UI.accent, 0.2) if hi else Color(1, 1, 1, 0.045), 12, 12, 8, UI.accent if hi else Color(0, 0, 0, 0))
	r.custom_minimum_size = Vector2(0, UI.TOUCH + 2)
	var h = UI.hb(10)
	h.add_child(UI.pos(p.pos, 18))
	var tv = UI.vb(-2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UI.lbl_fill(G.pfull(p), 21, UI.TEXT, "semi"))
	var club = G.s.clubs[p.club].name if p.club >= 0 else "Free agent"
	tv.add_child(UI.lbl_fill("%s · %d" % [club, G.age(p)], 18, UI.MUTED))
	h.add_child(tv)
	if right != "":
		var rl = UI.lbl(right, 19, UI.TEXT, "semi")
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(rl)
	h.add_child(UI.ovr(p.ovr, 22))
	r.add_child(h)
	UI.tap(r, cb, true)
	return r


static func price_of(p: Dictionary) -> int:
	return 0 if p.club < 0 else G.TR.asking_price(p)


# ---------------------------------------------------------------- the player card

static func card(p: Dictionary, on_change := Callable()):
	# a sheet with everything a simple game needs: six ratings, money, and the one action that fits
	UI.sheet(G.pname(p), func(v: VBoxContainer): fill_card(v, p, on_change))


static func fill_card(v: VBoxContainer, p: Dictionary, on_change := Callable()):
	var s = G.s
	var uc = G.uc()
	var mine = p.club == uc.id
	var top = UI.hb(14)
	top.add_child(UI.ovr(p.ovr, 40))
	var tv = UI.vb(0)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UI.lbl_fill(G.pfull(p), 28, UI.TEXT, "xbold"))
	var club = s.clubs[p.club].name if p.club >= 0 else "Free agent"
	tv.add_child(UI.lbl_fill("%s · %s · age %d · %s" % [p.pos, club, G.age(p), p.nat], 18, UI.MUTED))
	top.add_child(tv)
	top.add_child(UI.flag(p.nat, 44))
	v.add_child(top)
	# the six ratings in two columns of bars
	var g = GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 24)
	g.add_theme_constant_override("v_separation", 8)
	var names = stat_names(p)
	for i in 6:
		var val = int(p.st[i])
		var cell = UI.vb(2)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ch = UI.hb(6)
		ch.add_child(UI.lbl_fill(names[i], 18, UI.MUTED))
		ch.add_child(UI.lbl(str(val), 20, UI.ovr_color(val), "bold"))
		cell.add_child(ch)
		cell.add_child(UI.bar(val / 99.0, UI.ovr_color(val), 8))
		g.add_child(cell)
	v.add_child(g)
	v.add_child(UI.kv("Value", G.money(G.value(p)), UI.TEXT, 20))
	v.add_child(UI.kv("Wage", "%s a week" % G.money(p.wage), UI.TEXT, 20))
	if p.club >= 0:
		v.add_child(UI.kv("Contract until", "June %d" % (int(p.cend) + 1), UI.TEXT, 20))
	if mine:
		v.add_child(UI.kv("Status", status_text(p), UI.TEXT if G.available(p) else UI.RED, 20))
		_own_actions(v, p, on_change)
	else:
		_buy_actions(v, p, on_change)


static func _own_actions(v: VBoxContainer, p: Dictionary, on_change: Callable):
	var s = G.s
	var uc = G.uc()
	var row = UI.hb(10)
	if p.listed:
		row.add_child(UI.btn("Take off the list", func():
			p.listed = false
			UI.close_sheet()
			UI.toast("%s is no longer for sale" % G.pname(p), UI.MUTED)
			if on_change.is_valid(): on_change.call(), "secondary", "x", UI.TOUCH))
	else:
		row.add_child(UI.btn("Put up for sale", func():
			p.listed = true
			p["lday"] = s.day
			UI.close_sheet()
			UI.toast("%s is for sale: offers will come to your inbox and the Market" % G.pname(p), UI.GREEN)
			if on_change.is_valid(): on_change.call(), "secondary", "tag", UI.TOUCH))
	if p.cend <= s.season + 1 and p.get("loan", -1) < 0:
		var dem = G.TR.wage_demand(p)
		row.add_child(UI.btn("New deal %s/wk" % G.money(dem), func():
			var r = G.TR.contract_offer(p, dem, 3)
			if r.res == "accept":
				G.TR.renew(p, dem, 3)
				UI.close_sheet()
				UI.toast("%s signs until June %d" % [G.pname(p), s.season + 4], UI.GREEN)
				if on_change.is_valid(): on_change.call()
			else:
				UI.toast(r.text, UI.AMBER), "primary", "file-text", UI.TOUCH))
	for b in row.get_children():
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(row)


static func _buy_actions(v: VBoxContainer, p: Dictionary, on_change: Callable):
	var s = G.s
	var uc = G.uc()
	if p.club >= 0 and s.leagues[s.clubs[p.club].lg].get("roe", false):
		v.add_child(UI.wrap("He plays outside the leagues in this game and cannot be signed.", 18, UI.MUTED))
		return
	var fee = price_of(p)
	var wage = G.TR.wage_demand(p)
	v.add_child(UI.kv("To sign him", ("%s + " % G.money(fee) if fee > 0 else "No fee · ") + "%s/wk" % G.money(wage), UI.GOLD, 20))
	var why = ""
	if not G.window_open():
		why = "The transfer window is shut. It opens again in %s." % ("January" if G.cur.month >= 9 else "the summer")
	elif fee > uc.budget:
		why = "You have %s to spend; he costs %s." % [G.money(uc.budget), G.money(fee)]
	elif G.squad_wages(uc) + wage > uc.wage_budget:
		why = "His wage would take you over your wage budget (%s/wk left)." % G.money(max(0, uc.wage_budget - G.squad_wages(uc)))
	else:
		var w = G.TR.willing(p)
		if not w.ok:
			why = w.why
	if why != "":
		v.add_child(UI.wrap(why, 18, UI.AMBER))
		return
	v.add_child(UI.btn("Sign him", func(): _sign(p, fee, wage, on_change), "primary", "handshake", UI.TOUCH + 2))


static func _sign(p: Dictionary, fee: int, wage: int, on_change: Callable):
	# one tap: the club takes the asking price, the player takes his wage on a three-year deal
	var s = G.s
	var uc = G.uc()
	if p.club == uc.id:
		return      # a second tap while the sheet closes (UI_RULES 15: no duplicate transfers)
	if p.club >= 0:
		var b = G.TR.bid(p, fee)
		if b.res != "accept":
			UI.toast(b.text, UI.AMBER)
			return
	var r = G.TR.contract_offer(p, wage, 3)
	if r.res != "accept":
		UI.toast(r.text, UI.AMBER)
		return
	G.TR.move(p, uc.id, fee, wage, 3)
	G.fix_lineup()
	UI.close_sheet()
	UI.sfx("sign", -4.0)
	UI.toast("%s joins %s!" % [G.pname(p), uc.name], UI.GREEN)
	if on_change.is_valid():
		on_change.call()
