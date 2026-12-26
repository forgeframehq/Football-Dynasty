extends RefCounted
# Dev: what the transfer market looks like on a fresh career (free agents, listed, hidden, wage spread).
#   godot --headless --path . -- --probe [days=N]

static func run(node: Node):
	var days = 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("days="):
			days = int(a.substr(5))
	G.new_game("Tester", 1)
	for i in days:
		var f = G.user_fixture_today()
		if f != null:
			G.sim_fixture(f)
		G.advance_day()
	var s = G.s
	var c = G.uc()
	var free = 0
	var free_vis = 0
	var listed = 0
	var hid = 0
	var total = 0
	for p in s.players.values():
		total += 1
		var h = G.WD.hidden(p)
		if h:
			hid += 1
		if p.club < 0:
			free += 1
			if not h:
				free_vis += 1
		if p.club >= 0 and p.listed:
			listed += 1
	print("PROBE day ", s.day, " players ", total, " hidden ", hid, " free ", free, " free visible ", free_vis, " listed ", listed)
	var pool = load("res://scripts/screens/search.gd").pool()
	print("PROBE search pool ", pool.size())
	var rows = []
	for pid in c.players:
		var p = s.players[pid]
		rows.append([p.ovr, p.wage, G.age(p), p.pos])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	for r in rows:
		print("PROBE squad ovr ", r[0], " wage ", r[1], " age ", r[2], " ", r[3])
	node.get_tree().quit()
