extends "res://scripts/screens/screen.gd"
# Simple mode player page: the same card as the Team and Market sheets, for links from the inbox or a match.

const SM = preload("res://scripts/simple.gd")


func build():
	var s = G.s
	if not s.players.has(int(args.get("pid", -1))):
		body.add_child(UI.topbar("Player", true))
		body.add_child(UI.margin(UI.wrap("This player has retired.", 20, UI.MUTED), 24, 20, 24, 0))
		return
	var p = s.players[int(args.pid)]
	UI.main.t_title = G.pfull(p)
	UI.main.t_sub = "%s · %s" % [p.pos, s.clubs[p.club].name if p.club >= 0 else "Free agent"]
	var h = panes(14, 20)
	var a = pane(0, 10)
	h.add_child(a[0])
	SM.fill_card(a[1], p, refresh)
