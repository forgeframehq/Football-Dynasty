extends RefCounted
# Dev tool: drives the game with pretend game-controller presses and checks focus, A, B, L1/R1 and Start.
#   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --audio-driver Dummy --rendering-driver opengl3 --resolution 1920x1080 -- --padtest

var main
var fails := 0
var n := 0


func press(btn: int):
	var e = InputEventJoypadButton.new()
	e.button_index = btn
	e.pressed = true
	e.device = 0
	Input.parse_input_event(e)
	await main.get_tree().process_frame
	var u = InputEventJoypadButton.new()
	u.button_index = btn
	u.pressed = false
	u.device = 0
	Input.parse_input_event(u)
	for i in 3:
		await main.get_tree().process_frame


func focus_name() -> String:
	var f = main.get_viewport().gui_get_focus_owner()
	if f == null:
		return "<none>"
	return _desc(f)


func _desc(n: Node) -> String:
	if n is Label and n.text.strip_edges() != "":
		return n.text.replace("\n", " ").substr(0, 40)
	for c in n.get_children():
		var d = _desc(c)
		if d != "":
			return d
	return n.get_class()


func check(ok: bool, what: String):
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func snap(tag: String):
	await main.get_tree().create_timer(0.3).timeout
	var img = main.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("/tmp/padtest")
	img.save_png("/tmp/padtest/%02d_%s.png" % [n, tag])
	n += 1


func top() -> String:
	return main.stack[-1].sname if main.stack.size() > 0 else ""


func run(m):
	main = m
	await main.get_tree().create_timer(0.5).timeout
	# title menu: first press wakes the highlight on the first button
	await press(JOY_BUTTON_DPAD_DOWN)
	check(main.gpad.active, "pad wakes on first press")
	check(main.get_viewport().gui_get_focus_owner() != null, "something has focus on the title screen: " + focus_name())
	await snap("menu")
	G.new_game("Pad", 1)
	G.s.user["tac_set"] = true
	await _simple()
	G.settings["simple"] = false
	main.root("home")
	await main.get_tree().create_timer(0.4).timeout
	await press(JOY_BUTTON_DPAD_DOWN)
	var f0 = focus_name()
	check(main.get_viewport().gui_get_focus_owner() != null, "home has focus: " + f0)
	await snap("home_focus")
	await press(JOY_BUTTON_DPAD_RIGHT)
	var f1 = focus_name()
	check(f1 != f0, "D-pad right moves focus: %s -> %s" % [f0, f1])
	await snap("home_moved")
	# A opens what is focused
	var depth = main.stack.size()
	var before = top()
	await press(JOY_BUTTON_A)
	await main.get_tree().create_timer(0.3).timeout
	check(top() != before or main.stack.size() != depth or main.sheet_node != null, "A pressed the focused card (now on %s)" % top())
	await snap("after_a")
	# B goes back / closes
	await press(JOY_BUTTON_B)
	await main.get_tree().create_timer(0.3).timeout
	check(main.sheet_node == null, "B closes a sheet or goes back (on %s)" % top())
	# a sheet keeps focus inside it
	UI.confirm("Test", "Pad test pop-up", "OK", func(): pass)
	await main.get_tree().create_timer(0.2).timeout
	await press(JOY_BUTTON_DPAD_DOWN)
	var fo = main.get_viewport().gui_get_focus_owner()
	check(fo != null and main.sheet_node != null and main.sheet_node.is_ancestor_of(fo), "focus stays inside the open sheet: " + focus_name())
	await snap("sheet")
	await press(JOY_BUTTON_B)
	check(main.sheet_node == null, "B closes the sheet")
	# L1 / R1 change tabs on tactics
	main.root("tactics")
	await main.get_tree().create_timer(0.4).timeout
	var t0 = main.stack[-1].tab
	await press(JOY_BUTTON_RIGHT_SHOULDER)
	await main.get_tree().create_timer(0.2).timeout
	check(main.stack[-1].tab == t0 + 1, "R1 moves to the next tactics tab (%d -> %d)" % [t0, main.stack[-1].tab])
	await snap("tactics_r1")
	await press(JOY_BUTTON_LEFT_SHOULDER)
	await main.get_tree().create_timer(0.2).timeout
	check(main.stack[-1].tab == t0, "L1 moves back")
	# player profile pages
	main.open("player", {"pid": G.uc().xi[9]})
	await main.get_tree().create_timer(0.4).timeout
	var p0 = main.stack[-1].page
	await press(JOY_BUTTON_RIGHT_SHOULDER)
	check(main.stack[-1].page == p0 + 1, "R1 turns the player profile page")
	await press(JOY_BUTTON_B)
	await main.get_tree().create_timer(0.2).timeout
	check(top() == "tactics", "B goes back to tactics from the player (on %s)" % top())
	# a long list: hold down runs through it and the list scrolls
	main.root("squad")
	await main.get_tree().create_timer(0.4).timeout
	await press(JOY_BUTTON_DPAD_DOWN)
	var e = InputEventJoypadButton.new()
	e.button_index = JOY_BUTTON_DPAD_DOWN
	e.pressed = true
	e.device = 0
	Input.parse_input_event(e)
	await main.get_tree().create_timer(4.0).timeout
	var u = InputEventJoypadButton.new()
	u.button_index = JOY_BUTTON_DPAD_DOWN
	u.pressed = false
	u.device = 0
	Input.parse_input_event(u)
	await main.get_tree().process_frame
	var sc = main.stack[-1].find_children("*", "ScrollContainer", true, false)
	var scrolled = false
	for s in sc:
		if s.scroll_vertical > 0:
			scrolled = true
	check(scrolled, "holding down scrolls the squad list (focus on %s)" % focus_name())
	await snap("squad_scrolled")
	# Start = Continue
	main.root("home")
	await main.get_tree().create_timer(0.3).timeout
	var d0 = G.s.day
	await press(JOY_BUTTON_START)
	await main.get_tree().create_timer(1.0).timeout
	check(G.s.day != d0 or top() in ["match", "intro"], "Start presses Continue (day %d -> %d, on %s)" % [d0, G.s.day, top()])
	# touch hides the highlight
	var t = InputEventMouseButton.new()
	t.button_index = MOUSE_BUTTON_LEFT
	t.pressed = true
	t.position = Vector2(5, 5)
	Input.parse_input_event(t)
	await main.get_tree().process_frame
	check(not main.gpad.active, "a touch hides the highlight")
	G.settings["simple"] = true
	print("PADTEST %s, %d failed" % ["OK" if fails == 0 else "FAILED", fails])
	main.get_tree().quit()


func _simple():
	# the simple game (default): every screen reachable and usable with the pad alone
	G.settings["simple"] = true
	main.root("home")
	await main.get_tree().create_timer(0.4).timeout
	await press(JOY_BUTTON_DPAD_DOWN)
	check(main.get_viewport().gui_get_focus_owner() != null, "simple home has focus: " + focus_name())
	main.root("squad")
	await main.get_tree().create_timer(0.4).timeout
	await press(JOY_BUTTON_DPAD_DOWN)
	var fo = main.get_viewport().gui_get_focus_owner()
	check(fo != null, "simple team has focus: " + focus_name())
	# walk focus to a player token on the pitch and press A twice: select, then the player card
	var token = null
	for i in 40:
		fo = main.get_viewport().gui_get_focus_owner()
		if fo != null and main.stack[-1].get("sel") != null and fo.get_parent() is Control and fo.get_parent().get_class() == "Control" and fo is VBoxContainer:
			token = fo
			break
		await press(JOY_BUTTON_DPAD_LEFT)
	await press(JOY_BUTTON_A)
	var picked = main.stack[-1].sel >= 0
	check(picked or main.sheet_node != null, "A on the team screen picks a player or opens something (sel %d)" % main.stack[-1].sel)
	if main.sheet_node != null:
		await press(JOY_BUTTON_B)
	main.root("search")
	await main.get_tree().create_timer(0.4).timeout
	await press(JOY_BUTTON_DPAD_DOWN)
	var t0 = main.stack[-1].tab
	await press(JOY_BUTTON_RIGHT_SHOULDER)
	check(main.stack[-1].tab == t0 + 1, "R1 moves to the next market tab (%d -> %d)" % [t0, main.stack[-1].tab])
	await press(JOY_BUTTON_LEFT_SHOULDER)
	check(main.stack[-1].tab == t0, "L1 moves the market back")
	main.root("table")
	await main.get_tree().create_timer(0.4).timeout
	await press(JOY_BUTTON_RIGHT_SHOULDER)
	check(main.stack[-1].tab == 1, "R1 switches League to Your matches")
	await press(JOY_BUTTON_B)
	check(top() == "home", "B on a simple screen goes home (on %s)" % top())
	await snap("simple_home")
