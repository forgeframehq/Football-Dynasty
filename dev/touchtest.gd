extends RefCounted
# Dev tool (UI_RULES lesson 3): on every screen with a list, a finger drag that starts ON a row (a button, a name, a
# badge) must scroll the list and must not press the row; a clean tap must still press it.
#   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --audio-driver Dummy --rendering-driver opengl3 --resolution 1920x1080 -- --touchtest

var main
var fails := 0
var pressed := 0     # taps that reached a row's callback (counted through UI.tap_hook)


func scr(p: Vector2) -> Vector2:
	# layout positions are in the scaled canvas; touches arrive in window pixels
	return main.get_viewport().get_final_transform() * p


func touch(pos: Vector2, down: bool):
	var e = InputEventScreenTouch.new()
	e.index = 0
	e.position = scr(pos)
	e.pressed = down
	Input.parse_input_event(e)


func drag(from: Vector2, to: Vector2):
	touch(from, true)
	await main.get_tree().process_frame
	for i in 12:
		var e = InputEventScreenDrag.new()
		e.index = 0
		e.position = scr(from.lerp(to, (i + 1) / 12.0))
		e.relative = (scr(to) - scr(from)) / 12.0
		e.velocity = (scr(to) - scr(from)) * 5.0
		Input.parse_input_event(e)
		await main.get_tree().process_frame
	touch(to, false)
	for i in 4:
		await main.get_tree().process_frame


func tap(pos: Vector2):
	touch(pos, true)
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	touch(pos, false)
	for i in 4:
		await main.get_tree().process_frame


func check(ok: bool, what: String):
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _scrolls(n: Node, out: Array):
	if n is ScrollContainer and n.is_visible_in_tree():
		var c = n.get_child(0) if n.get_child_count() > 0 else null
		if c is Control and c.size.y > n.size.y + 20 and n.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
			out.append(n)
	for k in n.get_children():
		_scrolls(k, out)


func _row_in(sc: ScrollContainer) -> Control:
	# a tappable control well inside the visible part of the list, the kind a finger lands on
	var vis = sc.get_global_rect()
	var best: Control = null
	var stack = [sc]
	while stack.size() > 0:
		var n = stack.pop_back()
		for k in n.get_children():
			stack.append(k)
		if n is Control and n.has_meta("tap") and n.is_visible_in_tree():
			var r = n.get_global_rect()
			if r.position.y > vis.position.y + 10 and r.end.y < vis.end.y - 10 and r.get_center().y > vis.get_center().y - vis.size.y * 0.25:
				if best == null or r.position.y < best.get_global_rect().position.y:
					best = n
	return best


func screen(label: String):
	# every scrolling list on the screen: drag up starting on a row, the list moves and nothing is pressed
	for i in 6:
		await main.get_tree().process_frame
	var lists = []
	_scrolls(main.tscroll._front() if main.tscroll != null else main, lists)   # an open sheet covers the screen below
	if lists.is_empty():
		print("SKIP %s: nothing long enough to scroll" % label)
		return
	var n = 0
	for sc in lists:
		if not is_instance_valid(sc) or not sc.is_visible_in_tree():
			continue
		var row = _row_in(sc)
		var r = sc.get_global_rect()
		var start = row.get_global_rect().get_center() if row != null else r.get_center()
		var dist = min(r.size.y * 0.5, 260.0)
		var before = sc.scroll_vertical
		if OS.get_environment("TTDBG") != "" and main.tscroll != null:
			var hit = main.tscroll._hit(main.tscroll._front(), start)
			var chain = []
			var q = hit
			while q != null and q is Control and chain.size() < 12:
				chain.append("%s%s" % [q.get_class(), "*" if q == sc else ""])
				q = q.get_parent()
			print("   DBG start ", start, " list rect ", sc.get_global_rect(), " content ", sc.get_child(0).size, " hit chain ", " < ".join(chain), " found ", main.tscroll._list_at(start, true) == sc)
		var p0 = pressed
		var depth = main.stack.size()
		var room = sc.get_child(0).size.y - sc.size.y
		var up = before < room * 0.5      # near the end already: drag the other way
		await drag(start, start - Vector2(0, dist if up else -dist))
		await main.get_tree().create_timer(0.25).timeout
		if not is_instance_valid(sc):
			check(false, "%s list %d: the screen rebuilt during the drag (a row was pressed)" % [label, n])
			return
		var moved = absf(sc.scroll_vertical - before)
		check(moved >= min(20.0, absf(room) * 0.8) and pressed == p0 and main.stack.size() == depth and main.sheet_node == null,
			"%s list %d: drag on %s scrolls %d -> %d, presses %d" % [label, n, "a row" if row != null else "the list", before, sc.scroll_vertical, pressed - p0])
		if main.sheet_node != null:
			UI.close_sheet()
		n += 1


func run(m):
	main = m
	UI.tap_hook = func(): pressed += 1
	await main.get_tree().create_timer(0.5).timeout
	G.settings["simple"] = true
	main.open("new_career", {"slot": 0})
	await screen("new career")
	# a clean tap on a club still picks it
	var nc = main.stack[-1]
	var lists = []
	_scrolls(main, lists)
	var p0 = pressed
	var row = _row_in(lists[-1]) if lists.size() > 0 else null
	if row != null:
		await tap(row.get_global_rect().get_center())
	check(row == null or pressed > p0, "new career: a tap on a club still picks it")
	main.back()
	G.new_game("Touch", 1)
	G.s.user["tac_set"] = true
	for i in 3:
		G.advance()
	var c = G.uc()
	for sn in ["home", "squad", "search", "table", "inbox", "settings"]:
		main.root(sn)
		await screen("simple " + sn)
	main.root("search")
	for t in 4:
		main.stack[-1].tab = t
		main.stack[-1].refresh()
		await screen("simple market tab %d" % t)
	main.root("table")
	main.stack[-1].tab = 1
	main.stack[-1].refresh()
	await screen("simple league matches")
	main.root("squad")
	main.stack[-1].view = 1
	main.stack[-1].refresh()
	await screen("simple team contracts")
	SM_card(c)
	await screen("simple player card sheet")
	UI.close_sheet()
	G.settings["simple"] = false
	for sn in ["home", "inbox", "squad", "tactics", "fixtures", "finances", "table", "stats", "transfers", "scouting", "board", "settings"]:
		main.root(sn, {"lg": c.lg} if sn in ["table", "stats"] else {})
		await screen("full " + sn)
	main.root("search", {"list": "bargains", "grp": "search"})
	await screen("full search")
	main.root("player", {"pid": c.xi[9]})
	await screen("full player")
	G.settings["simple"] = true
	print("TOUCHTEST %s, %d failed" % ["OK" if fails == 0 else "FAILED", fails])
	main.get_tree().quit()


func SM_card(c):
	load("res://scripts/simple.gd").card(G.s.players[c.xi[9]])
