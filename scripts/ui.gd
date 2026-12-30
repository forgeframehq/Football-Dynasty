extends Node
# Design system: colours, fonts and widget factories shared by every screen.

const BADGE = preload("res://scripts/widgets/badge.gd")
const BAR = preload("res://scripts/widgets/bar.gd")
const FLAG = preload("res://scripts/widgets/flag.gd")

# The default look comes from the Football Dynasty 26 logo: deep purple-navy surfaces, a purple accent,
# gold for highlights. Settings offers other skins; these seven are the colours a skin changes.
var BG: Color = Color("0a0816")
var BG2: Color = Color("110d22")
var CARD: Color = Color("17132b")
var CARD2: Color = Color("201a3b")
var BRAND: Color = Color("9a5cff")
var MUTED: Color = Color("958fb0")
var DIM: Color = Color("625c82")
var RAIL: Color = Color("0b0919")
const SKINS = [
	{"id": "dynasty", "name": "Dynasty", "sub": "Purple, gold", "bg": "0a0816", "bg2": "110d22", "card": "17132b", "card2": "201a3b", "brand": "9a5cff", "muted": "958fb0", "dim": "625c82", "rail": "0b0919"},
	{"id": "midnight", "name": "Midnight", "sub": "Navy and blue", "bg": "070b15", "bg2": "0c1220", "card": "121a2c", "card2": "1b2640", "brand": "4da3ff", "muted": "8c98b0", "dim": "5a657c", "rail": "080d18"},
	{"id": "pitch", "name": "Pitch", "sub": "Dark green", "bg": "06110c", "bg2": "0a1912", "card": "10231a", "card2": "183326", "brand": "2ee59d", "muted": "8aa89a", "dim": "587265", "rail": "07140e"},
	{"id": "crimson", "name": "Crimson", "sub": "Deep red", "bg": "130608", "bg2": "1c0a0e", "card": "271016", "card2": "381720", "brand": "ff5c72", "muted": "b0909a", "dim": "7c5c66", "rail": "16070a"},
	{"id": "graphite", "name": "Graphite", "sub": "Black, gold", "bg": "0b0b0d", "bg2": "121215", "card": "1a1a1f", "card2": "26262d", "brand": "e9c46a", "muted": "9a9aa6", "dim": "66666f", "rail": "0d0d10"},
]
const LINE = Color(1, 1, 1, 0.07)
const TEXT = Color("f3f6fb")
const GOLD = Color("e9c46a")
const GREEN = Color("2ee59d")
const RED = Color("ff5c72")
const AMBER = Color("f6ad3c")
const BLUE = Color("4da3ff")
const LINE_COL = [Color("f6ad3c"), Color("4da3ff"), Color("2ee59d"), Color("ff6b81")]

var accent: Color = Color("9a5cff")
var fonts: Dictionary = {}
var icon_src: Dictionary = {}
var icon_cache: Dictionary = {}
var main = null
var players: Dictionary = {}


func _ready():
	fonts = {
		"body": load("res://assets/fonts/Barlow-Medium.ttf"),
		"semi": load("res://assets/fonts/Barlow-SemiBold.ttf"),
		"bold": load("res://assets/fonts/Barlow-Bold.ttf"),
		"cond": load("res://assets/fonts/BarlowCondensed-SemiBold.ttf"),
		"disp": load("res://assets/fonts/BarlowCondensed-Bold.ttf"),
		"xbold": load("res://assets/fonts/BarlowCondensed-ExtraBold.ttf"),
	}
	var f = FileAccess.open("res://data/icons.json", FileAccess.READ)
	if f != null:
		icon_src = JSON.parse_string(f.get_as_text())
		f.close()


signal song_changed

# The soundtrack. Each entry is [file name in assets/music, title, length].
const SONGS = [
	["golden_hour", "Golden Hour", "4:37"],
	["fever_dream", "Fever Dream", "4:22"],
	["hands_up_tonight", "Hands Up Tonight", "4:04"],
	["running_in_colour", "Running in Colour", "3:48"],
	["after_the_lights", "After the Lights", "4:46"],
	["we_own_the_night", "We Own the Night", "4:40"],
	["no_saints", "No Saints", "4:47"],
]
var music_pl: AudioStreamPlayer = null
var music_i := 0
var song_cache: Array = []
var song_cached := false


func skin() -> Dictionary:
	var id = G.settings.get("skin", "dynasty")
	for k in SKINS:
		if k.id == id:
			return k
	return SKINS[0]


func apply_skin():
	var k = skin()
	BG = Color(k.bg)
	BG2 = Color(k.bg2)
	CARD = Color(k.card)
	CARD2 = Color(k.card2)
	BRAND = Color(k.brand)
	MUTED = Color(k.muted)
	DIM = Color(k.dim)
	RAIL = Color(k.rail)
	apply_accent()


func apply_accent():
	# the accent is the skin's colour, or the club's own colour when that option is on
	accent = BRAND
	if G.settings.get("club_accent", false) and G.active and G.s.has("user"):
		var c = G.uc()
		if c is Dictionary and c.has("c1"):
			var col = Color(c.c1)
			if col.get_luminance() < 0.16 and c.has("c2"):
				col = Color(c.c2)
			if col.get_luminance() < 0.16:
				col = col.lightened(0.45)
			accent = col


var in3d := 0        # how many 3D views are on screen


func apply_perf():
	# Frame rate and idle behaviour, to keep the phone cool. "fps": 0 automatic (60 on menus, 30 while a 3D
	# view is showing), 1 always 30, 2 always 60. Battery saver lets the screen idle when nothing is moving.
	var mode = int(G.settings.get("fps", 0))
	Engine.max_fps = 30 if (mode == 1 or (mode == 0 and in3d > 0)) else 60
	OS.low_processor_usage_mode = bool(G.settings.get("saver", true)) and in3d == 0


func enter3d(on: bool):
	in3d = max(0, in3d + (1 if on else -1))
	apply_perf()


func vol_db(key: String, full_db: float) -> float:
	# sliders run 0-100; the default of 70 sits about 3 dB under full
	var v = float(G.settings.get(key, 70))
	if v <= 0.0:
		return -80.0
	return full_db + linear_to_db(v / 100.0)


func songs() -> Array:
	# every track shipped with the game: the named soundtrack, then any extra track_N.mp3 files
	if song_cached:
		return song_cache
	song_cached = true
	for sg in SONGS:
		var path = "res://assets/music/%s.mp3" % sg[0]
		if ResourceLoader.exists(path):
			song_cache.append({"id": sg[0], "title": sg[1], "len": sg[2], "path": path})
	for i in range(1, 13):
		var p2 = "res://assets/music/track_%d.mp3" % i
		if ResourceLoader.exists(p2):
			song_cache.append({"id": "track_%d" % i, "title": "Track %d" % i, "len": "", "path": p2})
	return song_cache


func song_on(id: String) -> bool:
	return not (id in G.settings.get("songs_off", []))


func music_tracks() -> Array:
	return songs()


func music_on() -> bool:
	return G.settings.get("music", true) and float(G.settings.get("vol_music", 70)) > 0.0


func now_playing() -> int:
	# index into songs() of the track playing, or -1
	if music_pl == null or not music_pl.playing or songs().is_empty():
		return -1
	return music_i % songs().size()


func _music_pl() -> AudioStreamPlayer:
	if music_pl == null:
		music_pl = AudioStreamPlayer.new()
		add_child(music_pl)
		music_pl.finished.connect(func(): music_step(1))
	return music_pl


var music_tw: Tween = null
var ducked := false


func _fade_to(db: float, t: float, then := Callable()):
	# glide the music volume; used for every start, stop and the match duck
	if music_pl == null:
		return
	if music_tw != null and music_tw.is_valid():
		music_tw.kill()
	music_tw = create_tween()
	music_tw.tween_property(music_pl, "volume_db", db, t)
	if then.is_valid():
		music_tw.tween_callback(then)


func _start_song(path: String):
	var pl = _music_pl()
	pl.stream = load(path)
	pl.volume_db = -50.0
	pl.stream_paused = false
	pl.play()
	if ducked:
		pl.stream_paused = true
	else:
		_fade_to(vol_db("vol_music", -17.0), 1.6)
	song_changed.emit()


func music_duck(on: bool):
	# matches: the soundtrack fades away at kick-off and returns afterwards
	ducked = on
	if music_pl == null or not music_pl.playing:
		return
	if on:
		_fade_to(-50.0, 1.4, func(): music_pl.stream_paused = true)
	else:
		music_pl.stream_paused = false
		_fade_to(vol_db("vol_music", -17.0), 2.2)


var first_song := true


func _launch_song(tr: Array):
	# each launch opens on a random song (not last launch's opener)
	first_song = false
	var live = []
	for i in tr.size():
		if song_on(tr[i].id):
			live.append(i)
	if live.is_empty():
		return
	var last = str(G.settings.get("last_song", ""))
	var li = -1
	for i in tr.size():
		if tr[i].id == last:
			li = i
	# every launch opens on a random song from the rotation, never the same opener twice running
	randomize()
	var pool = live.filter(func(i): return i != li)
	if pool.is_empty():
		pool = live
	var nxt = pool[randi() % pool.size()]
	music_i = nxt
	G.settings["last_song"] = tr[nxt].id
	G.save_settings()


func music(on: bool):
	var tr = songs()
	if tr.is_empty():
		return
	var pl = _music_pl()
	if on and music_on():
		if not pl.playing:
			if first_song:
				_launch_song(tr)
			music_i = posmod(music_i, tr.size())
			if not song_on(tr[music_i].id):
				music_step(1)
				return
			_start_song(tr[music_i].path)
	elif pl.playing:
		_fade_to(-50.0, 0.8, func():
			pl.stop()
			song_changed.emit())


func music_play(i: int):
	# play one named track now, whether or not it is in the rotation
	var tr = songs()
	if tr.is_empty():
		return
	G.settings["music"] = true
	if float(G.settings.get("vol_music", 70)) <= 0.0:
		G.settings["vol_music"] = 70
	G.save_settings()
	music_i = posmod(i, tr.size())
	_start_song(tr[music_i].path)


func music_step(dir: int):
	# next or previous track in the rotation; shuffle picks any other enabled track
	var tr = songs()
	var live = []
	for i in tr.size():
		if song_on(tr[i].id):
			live.append(i)
	if live.is_empty() or not music_on():
		if music_pl != null:
			music_pl.stop()
		song_changed.emit()
		return
	var cur = posmod(music_i, tr.size())
	var nxt = live[0]
	if G.settings.get("shuffle", true) and live.size() > 1:
		nxt = cur
		while nxt == cur:
			nxt = live[randi() % live.size()]
	else:
		for k in range(1, tr.size() + 1):
			var j = posmod(cur + k * dir, tr.size())
			if j in live:
				nxt = j
				break
	music_i = nxt
	var pl = _music_pl()
	if pl.playing and not ducked:
		_fade_to(-50.0, 0.5, func(): _start_song(tr[nxt].path))
	else:
		_start_song(tr[nxt].path)


func apply_volumes():
	if music_pl != null:
		if not ducked and (music_tw == null or not music_tw.is_running()):
			music_pl.volume_db = vol_db("vol_music", -17.0)
		if not music_on() and music_pl.playing:
			music_pl.stop()
			song_changed.emit()
	if players.has("crowd"):
		players["crowd"].volume_db = vol_db("vol_crowd", -13.0)
		if not G.settings.get("sound", true):
			players["crowd"].stop()


func _stream(nm: String):
	for ext in ["mp3", "wav"]:
		var path = "res://assets/sfx/%s.%s" % [nm, ext]
		if ResourceLoader.exists(path):
			return load(path)
	return null


func sfx(nm: String, db := -6.0):
	if not G.settings.get("sound", true) or nm == "sting_news":
		return
	if nm.begins_with("vo_") and not G.settings.get("voice", true):
		return
	if not players.has(nm):
		var st = _stream(nm)
		if st == null:
			return
		var pl = AudioStreamPlayer.new()
		pl.stream = st
		add_child(pl)
		players[nm] = pl
	var d = vol_db("vol_sfx", db + 3.0)
	if d <= -79.0:
		return
	players[nm].volume_db = d
	players[nm].play()


func ambience(on: bool):
	if not players.has("crowd"):
		var st = _stream("crowd")
		if st == null:
			return
		if st is AudioStreamMP3:
			st.loop = true
		elif st is AudioStreamWAV:
			st.loop_mode = AudioStreamWAV.LOOP_FORWARD
			st.loop_begin = 0
			st.loop_end = int(st.get_length() * st.mix_rate)
		var pl = AudioStreamPlayer.new()
		pl.stream = st
		add_child(pl)
		players["crowd"] = pl
	players["crowd"].volume_db = vol_db("vol_crowd", -13.0)
	if on and G.settings.get("sound", true) and float(G.settings.get("vol_crowd", 70)) > 0.0:
		if not players["crowd"].playing:
			players["crowd"].play()
	else:
		players["crowd"].stop()


func set_accent_from(_c: Dictionary):
	# kept for callers; the accent follows the skin (or the club, if that option is on)
	apply_accent()


func on_color(c: Color) -> Color:
	return Color("0a0e17") if c.get_luminance() > 0.45 else Color.WHITE


# ---------------------------------------------------------------- basic nodes

const TEXT_SIZES = [["Normal", 1.0], ["Large", 1.12], ["Extra large", 1.25]]


func ts() -> float:
	# the player's text size (Settings > Text size)
	var t = float(TEXT_SIZES[clampi(int(G.settings.get("text", 0)), 0, TEXT_SIZES.size() - 1)][1])
	# a short-wide screen (16:9) keeps at least 1000 px of text width, so Extra large stays readable without
	# squeezing every table (1.2 there instead of 1.25)
	if main != null and main.size.x > 0:
		t = min(t, max(1.0, main.size.x / 1000.0))
	return t


func tight(px := 1150.0) -> bool:
	# true when the screen, measured in text widths (Large and Extra large text make it "narrower"), is under px:
	# dense tables drop a column, side-by-side pairs stack
	return main != null and main.size.x / ts() < px


func fs(size) -> int:
	# a font size for this phone: nothing under 14 (it has to read at arm's length), then the player's text size
	return int(round(max(float(size), float(MIN_TEXT)) * ts()))


func lbl(text, size := 24, color := TEXT, font := "body") -> Label:
	var l = Label.new()
	l.text = str(text)
	l.add_theme_font_override("font", fonts[font])
	l.add_theme_font_size_override("font_size", fs(size))
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func lbl_fill(text, size := 24, color := TEXT, font := "body") -> Label:
	# label that takes the remaining row width; a long text first shrinks (down to 72%), only then gets an ellipsis
	var l = lbl(text, size, color, font)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return fit(l, 0.72, short_form(l.text))


const CLUB_WORDS = {"Manchester": "Man", "United": "Utd", "Nottingham": "Nott'm", "Wanderers": "Wand.", "Athletic": "Ath.",
	"Borussia": "", "FC": "", "AFC": "", "CF": "", "SC": "", "AS": "", "RC": "", "OGC": "", "SV": "", "VfB": "", "VfL": "",
	"TSG": "", "1.": "", "Bayer": "", "04": "", "Olympique": "", "Sporting": "Sp.", "Hotspur": "", "Albion": "",
	"& Hove": "", "München": "", "Brighton & Hove Albion": "Brighton", "Atlético Madrid": "Atlético",
	"Borussia Mönchengladbach": "Gladbach", "Eintracht Frankfurt": "Frankfurt", "Olympique de Marseille": "Marseille",
	"Olympique Lyonnais": "Lyon", "Tottenham Hotspur": "Spurs", "Wolverhampton Wanderers": "Wolves", "Paris Saint-Germain": "PSG"}
var club_names := {}


func cshort(name: String) -> String:
	# a club name for tight rows: "Manchester United" -> "Man Utd", "Bayer 04 Leverkusen" -> "Leverkusen" ("" if no shorter)
	if CLUB_WORDS.has(name):
		return CLUB_WORDS[name]
	var out = []
	for w in name.split(" ", false):
		var r = CLUB_WORDS.get(w, w)
		if r != "":
			out.append(r)
	if out.is_empty():
		return ""
	var sh = " ".join(out)
	if sh.length() < name.length():
		return sh
	var w = name.split(" ", false)
	if w.size() >= 2 and w[0].length() > 3:
		return w[0].substr(0, 1) + ". " + " ".join(w.slice(1))     # "Real Sociedad" -> "R. Sociedad"
	return ""


func is_club(text: String) -> bool:
	if club_names.is_empty() and G.s.has("clubs"):
		for c in G.s.clubs:
			club_names[c.name] = str(c.get("short", ""))
	return club_names.has(text)


# short forms for words that come up in narrow cells
const SHORTS = {"Hands-on coach": "Hands-on", "Talent spotter": "Spotter", "Model professional": "Model pro",
	"United Arab Emirates": "UAE", "Against you": "Against", "Against You": "Against",
	"Purple, gold": "Purple", "Terraced house": "Terraced", "City apartments": "Apartments"}


func short_form(text: String) -> String:
	# the short form fit() falls back to: a club's short name, else a person's initial and surname
	# ("|" separates a second, shorter fallback: the club's three-letter code, the surname alone)
	if SHORTS.has(text):
		return SHORTS[text]
	if is_club(text):
		var code = str(club_names[text])
		return cshort(text) + ("|" + code if code != "" else "")
	var ab = abbrev(text)
	if ab != "" and ab.length() > 10:
		return ab + "|" + ab.substr(ab.find(" ") + 1)
	var w = text.split(" ", false)
	if ab == "" and w.size() == 2 and w[0].length() == 2 and w[0].ends_with(".") and w[1].length() > 6:
		return w[1]      # already "G. Donnarumma": the surname alone
	if w.size() == 1 and "-" in text and text.length() > 10 and text[0] == text[0].to_upper():
		return text.split("-")[0]      # "Dewsbury-Hall" -> "Dewsbury"
	return ab


func abbrev(text: String) -> String:
	# a short form for tight cells: "Torbjørn Sandal" -> "T. Sandal", "Nottingham Forest" -> "N. Forest" ("" if none)
	var w = text.strip_edges().split(" ", false)
	if w.size() < 2 or w.size() > 4 or w[0].length() < 3 or w[0].ends_with(".") or text.to_upper() == text:
		return ""
	for x in w:
		# names only: every word starts with a capital (or is a particle like "van", "de") and has no digits
		if x[0] != x[0].to_upper() and not x in ["van", "de", "da", "dos", "der", "di", "le", "el", "von", "den"]:
			return ""
		if x.is_valid_int():
			return ""
	return w[0].substr(0, 1) + ". " + " ".join(w.slice(1))


func fit(l: Label, least := 0.72, short := "", two_lines := true) -> Label:
	# make the whole text show in the label's width: shrink the font a little, else use the short form ("T. Sandal",
	# "Man Utd") if one is given, else shrink further (never under 14), else run onto a second line; an ellipsis only
	# when even two lines cannot hold it. Calling it again on the same label (lbl_fill already fits) only updates the settings.
	l.set_meta("fit_least", least)
	l.set_meta("fit_short", short)
	l.set_meta("fit_two", two_lines)
	l.set_meta("fit_w", -1.0)
	if l.has_meta("fit_on"):
		return l
	l.set_meta("fit_on", true)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var base = l.get_theme_font_size("font_size")
	l.set_meta("fit_base", base)
	l.set_meta("fit_full", l.text)
	l.set_meta("fit_cap", l.max_lines_visible)   # a line limit set before fitting (news headlines) caps the wrapping
	var f = func():
		if not is_instance_valid(l) or l.size.x < 4:
			return
		# only when the width really changed: a new font size changes the height, which fires resized again
		if absf(float(l.get_meta("fit_w", -1.0)) - l.size.x) < 0.5:
			return
		l.set_meta("fit_w", l.size.x)
		var full = str(l.get_meta("fit_full", l.text))
		if l.text != str(l.get_meta("fit_set", full)):
			full = l.text      # the text was changed since: fit the new one
			l.set_meta("fit_full", full)
		var b = int(l.get_meta("fit_base", base))
		# capitals stand taller than lower case, so a label in capitals may go a little smaller (UI_RULES 5)
		var mn = MIN_CAPS if full.to_upper() == full and full.to_lower() != full else MIN_TEXT
		var lst = float(l.get_meta("fit_least", 0.72))
		var sh = str(l.get_meta("fit_short", ""))
		if sh == "" and SHORTS.has(full):
			sh = SHORTS[full]
		var fn = l.get_theme_font("font")
		var w = fn.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, b).x
		var want = b
		var txt = full
		var lines = 1
		var room = l.size.x - 3.0
		if w > room:
			# a little smaller keeps the full text; much smaller reads worse than the short form at full size
			var near = max(mn, int(b * 0.88))
			if sh != "" and fn.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, near).x > room:
				# the first short form that fits at the smallest size we allow, else the shortest
				var shorts = sh.split("|", false)
				var low0 = max(mn, int(b * float(l.get_meta("fit_least", 0.72))))
				txt = shorts[shorts.size() - 1]
				for cand in shorts:
					if fn.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, low0).x <= room:
						txt = cand
						break
				w = fn.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, b).x
			var low = max(mn, int(b * lst))
			want = b if w <= room else max(low, int(b * room / w))
			# names stay on one line (two-line names break a dense row); sentences of three words or more may wrap
			if w * want / b > room and l.get_meta("fit_two", true) and "\n" not in txt and txt.split(" ", false).size() >= int(l.get_meta("fit_words", 3)):
				# still too long: two lines, at the largest size where every word fits and the text fills under two lines
				var longest = 0.0
				for word in txt.split(" ", false):
					longest = max(longest, fn.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, b).x)
				var w_full = fn.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, b).x
				# two lines, or for a long sentence in a narrow column (news, sackings) up to four, before an ellipsis
				var nwords = txt.split(" ", false).size()
				var cap = int(l.get_meta("fit_cap", -1)) if int(l.get_meta("fit_cap", -1)) > 1 else 4
				for n in [2, 3, 4]:
					if (n > 2 and nwords < 4) or n > cap:
						break
					var sn = int(min(float(b), min(b * room / max(longest, 1.0), b * room * (n - 0.4) / max(w_full, 1.0))))
					if sn >= min(mn, b):
						want = sn
						lines = n
						break
		if lines == 1 and w > room:
			# sizes do not scale exactly with the font size: step down until it really fits, then try the short form
			var lo = max(mn, int(b * lst))
			while want > lo and fn.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, want).x > room:
				want -= 1
			if fn.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, want).x > room and sh != "" and txt == full:
				txt = sh.split("|", false)[0]
				want = b
				while want > lo and fn.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, want).x > room:
					want -= 1
		if l.text != txt:
			l.text = txt
		l.set_meta("fit_set", txt)
		var wrap_mode = TextServer.AUTOWRAP_WORD_SMART if lines > 1 else TextServer.AUTOWRAP_OFF
		if l.autowrap_mode != wrap_mode:
			l.autowrap_mode = wrap_mode
			# no line cap: the size was chosen for the lines wanted, and one line more beats a cut word
			l.max_lines_visible = int(l.get_meta("fit_cap", -1))
			# a clipping label keeps a one-line height: the second line would be cut away
			l.clip_text = lines == 1
		if l.get_theme_font_size("font_size") != want:
			l.add_theme_font_size_override("font_size", want)
		# word wrapping wastes some of each line: if it still needs a third line, step the size down
		while lines > 1 and want > min(mn, b) and l.get_line_count() > lines:
			want -= 1
			l.add_theme_font_size_override("font_size", want)
		# a wrapping label can report a minimum height of 1 px in a row (it showed blank in the news list): hold the
		# height of its lines
		var mh = ceilf((fn.get_height(want) + l.get_theme_constant("line_spacing")) * lines) + 2.0 if lines > 1 else 0.0
		if absf(float(l.get_meta("fit_minh", 0.0)) - mh) > 0.5:
			l.set_meta("fit_minh", mh)
			l.custom_minimum_size.y = mh
	l.resized.connect(f)
	return l


func fill(l: Label, short := "") -> Label:
	# a heading that shares its row: it takes the free width and shrinks (or wraps) instead of pushing the row wider
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return fit(l, 0.75, short)


func wrap(text, size := 24, color := TEXT, font := "body") -> Label:
	var l = lbl(text, size, color, font)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func caps(text, size := 20, color := MUTED) -> Label:
	var l = lbl(str(text).to_upper(), size, color, "cond")
	l.add_theme_constant_override("outline_size", 0)
	return l


func vb(sep := 12) -> VBoxContainer:
	var b = VBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func hb(sep := 12) -> HBoxContainer:
	var b = HBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.alignment = BoxContainer.ALIGNMENT_BEGIN
	return b


func sp(w := 0, h := 0) -> Control:
	var c = Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if w == 0 and h == 0:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		c.custom_minimum_size = Vector2(w, h)
	return c


func sbox(color: Color, radius := 22, border := Color(0, 0, 0, 0), bw := 1) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 10
	sb.anti_aliasing = true
	if border.a > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	return sb


func panel(color: Color, radius := 22, pad_h := 22, pad_v := 20, border := Color(0, 0, 0, 0)) -> PanelContainer:
	var p = PanelContainer.new()
	var sb = sbox(color, radius, border)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func card(pad_h := 22, pad_v := 20) -> PanelContainer:
	return panel(CARD, 24, pad_h, pad_v, LINE)


func margin(node: Control, l := 24, t := 0, r := 24, b := 0) -> MarginContainer:
	var m = MarginContainer.new()
	m.add_theme_constant_override("margin_left", l)
	m.add_theme_constant_override("margin_right", r)
	m.add_theme_constant_override("margin_top", t)
	m.add_theme_constant_override("margin_bottom", b)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(node)
	return m


func center(node: Control) -> CenterContainer:
	var c = CenterContainer.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(node)
	return c


func scroll(inner: Control) -> ScrollContainer:
	var s = ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(inner)
	return s


const MIN_CAPS := 15   # the same for text in capitals: a 15 px capital is as tall as a 17 px lower-case letter plus
const MIN_TEXT := 17   # smallest text in px on the 1200-wide canvas: about 13 sp on a 20:9 phone (UI_RULES 5)
const TOUCH := 64     # canvas px for a 48 dp touch target on a 20:9 phone (UI_RULES 4); rows and buttons in the simple game
var tap_hook = null   # dev/touchtest.gd counts presses through this
var touch_dragged := false   # set by touch_scroll.gd when the finger started scrolling a list: no row is pressed


func tap(c: Control, cb: Callable, stop := false):
	c.set_meta("tap", true)
	c.mouse_filter = Control.MOUSE_FILTER_STOP if stop else Control.MOUSE_FILTER_PASS
	# anything you can tap is at least finger height (UI_RULES 4); controls placed by hand (rail cells) set their own size
	if c.get_parent() == null or c.get_parent() is Container:
		c.custom_minimum_size.y = max(c.custom_minimum_size.y, TOUCH - 8)
	c.set_meta("tp", null)
	c.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				c.set_meta("tp", e.global_position)
				c.modulate = Color(1, 1, 1, 0.65)
			else:
				var st = c.get_meta("tp")
				c.set_meta("tp", null)
				c.modulate = Color.WHITE
				if st != null and st.distance_to(e.global_position) < 22 and not touch_dragged:
					sfx("click", -16.0)
					if tap_hook != null:
						tap_hook.call()
					cb.call()
		elif e.is_action_pressed("ui_accept") and not e.is_echo():
			c.accept_event()
			sfx("click", -16.0)
			cb.call())
	c.mouse_exited.connect(func(): c.modulate = Color.WHITE)
	c.focus_mode = Control.FOCUS_ALL


func pad_accept(c: Control, cb: Callable):
	# a control with its own touch handling (drag and drop): a game controller's A presses it too
	c.focus_mode = Control.FOCUS_ALL
	c.gui_input.connect(func(e):
		if e.is_action_pressed("ui_accept") and not e.is_echo():
			c.accept_event()
			sfx("click", -16.0)
			cb.call())


# Sudhi's gold icon set (assets/icons, ChatGPT): used where an icon stands on its own (rail, menu rows); small
# inline icons stay the tinted line set
const GOLD_ICON = {"mail": "inbox", "house": "home", "user": "manager", "globe": "world", "search": "search", "settings": "settings",
	"shirt": "shirt", "graduation-cap": "youth", "layout-grid": "tactics", "dumbbell": "whistle", "stethoscope": "medical",
	"file-text": "contract", "scroll-text": "contract", "repeat": "transfer", "arrow-left-right": "transfer", "calendar-days": "calendar",
	"calendar": "calendar", "layers": "clipboard", "clipboard-list": "clipboard", "wallet": "coins", "users": "chat", "megaphone": "mic",
	"chart-bar": "chart", "shield": "badge", "trophy": "trophy", "award": "trophy", "crown": "star", "sparkles": "star", "binoculars": "binoculars",
	"briefcase": "briefcase", "building": "stadium", "landmark": "board", "handshake": "handshake", "trending-up": "growth", "flag": "flag",
	"list-ordered": "table", "list": "table", "save": "save", "play": "play", "goal": "ball", "target": "ball", "swords": "flag", "tags": "coins",
	"book-open": "news", "clock": "stopwatch", "sofa": "key", "info": "bell", "circle-question-mark": "bell"}


func gicon(nm: String, size := 28, color := TEXT) -> TextureRect:
	# the gold version when there is one (shown as drawn, dimmed a little when color is dim), else the line icon
	var g = GOLD_ICON.get(nm, "")
	var path = "res://assets/icons/%s.png" % g
	if g == "" or not ResourceLoader.exists(path):
		return icon(nm, size, color)
	var t = TextureRect.new()
	t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(size, size)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.modulate = Color(1, 1, 1, clampf(color.a, 0.35, 1.0) * (0.62 if color.get_luminance() < 0.42 else 1.0))
	return t


func icon(nm: String, size := 28, color := TEXT) -> TextureRect:
	var t = TextureRect.new()
	if not icon_cache.has(nm) and icon_src.has(nm):
		var img = Image.new()
		if img.load_svg_from_string(icon_src[nm], 3.0) == OK:
			icon_cache[nm] = ImageTexture.create_from_image(img)
	t.texture = icon_cache.get(nm, null)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(size, size)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.modulate = color
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


# ---------------------------------------------------------------- composite widgets

func btn(text: String, cb: Callable, kind := "primary", icon_name := "", height := 66) -> PanelContainer:
	height = max(height, TOUCH - 4)       # compact 40-50 px buttons were under the 48 dp target (UI_RULES 4)
	var bg = accent
	var fg = on_color(accent)
	var border = Color(0, 0, 0, 0)
	if kind == "secondary":
		bg = CARD2
		fg = TEXT
		border = Color(1, 1, 1, 0.1)
	elif kind == "ghost":
		bg = Color(1, 1, 1, 0.04)
		fg = MUTED
	elif kind == "danger":
		bg = Color(RED, 0.16)
		fg = RED
		border = Color(RED, 0.4)
	elif kind == "gold":
		bg = GOLD
		fg = Color("0a0e17")
	var p = panel(bg, 20, 14 if tight() else 22, 0, border)
	p.custom_minimum_size = Vector2(0, height)
	var h = hb(10)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	if icon_name != "":
		h.add_child(icon(icon_name, 30, fg))
	var l = lbl(text.to_upper(), 30 if height >= 80 else 24, fg, "disp")
	# the label takes the button's width and shrinks (or runs onto two lines) rather than widening the screen
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if icon_name == "" else HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# a button that is not stretched by its row still needs some width of its own: up to 84 px of its text
	var natural = fonts["disp"].get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
	l.custom_minimum_size = Vector2(min(natural + 4, 84), 0)
	# a squeezed two-word button ("Board request") goes onto two lines before it is cut
	l.set_meta("fit_words", 2)
	fit(l, 0.45)
	h.add_child(l)
	p.add_child(h)
	tap(p, cb, true)
	return p


func chip(text: String, bg: Color, fg: Color, size := 20, minw := 0) -> PanelContainer:
	var p = panel(bg, 10, 10, 3)
	var l = lbl(text, size, fg, "disp")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	if minw > 0:
		p.custom_minimum_size = Vector2(minw, 0)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


func ovr_color(v: int) -> Color:
	if v >= 85: return GOLD
	if v >= 78: return GREEN
	if v >= 70: return Color("b6e354")
	if v >= 62: return AMBER
	return Color("f08a5d")


func ovr(v: int, size := 26) -> PanelContainer:
	var c = ovr_color(v)
	var p = chip(str(v), Color(c, 0.16), c, size, int(size * 2.1))
	p.get_theme_stylebox("panel").border_color = Color(c, 0.45)
	p.get_theme_stylebox("panel").set_border_width_all(1)
	return p


func pos(pos_name: String, size := 20) -> PanelContainer:
	var c = LINE_COL[G.LINE.get(pos_name, 2)]
	return chip(pos_name, Color(c, 0.14), c, size, int(size * 2.9))


func badge(c: Dictionary, size := 64) -> Control:
	var b = BADGE.new()
	b.setup(c, size)
	return b


# competition and league emblems (Sudhi's ChatGPT sheets): assets/comps, assets/leagues/<db index>, assets/leagues/w
const COMP_KEYS = [["AFC Champions", "afc_champions_league"], ["CAF Champions", "caf_champions_league"], ["Asian Cup", "afc_asian_cup"],
	["Champions League", "champions_league"], ["Europa League", "europa_league"], ["Conference League", "conference_league"],
	["Libertadores", "copa_libertadores"], ["CONCACAF", "concacaf_champions_cup"], ["World Cup", "fifa_world_cup"],
	["European Championship", "uefa_european_championship"], ["Euro", "uefa_european_championship"], ["Copa Am", "copa_america"],
	["Africa Cup", "africa_cup_of_nations"], ["AFCON", "africa_cup_of_nations"], ["FA Cup", "fa_cup"], ["League Cup", "league_cup"],
	["Copa del Rey", "copa_del_rey"], ["Coppa Italia", "coppa_italia"], ["DFB-Pokal", "dfb_pokal"], ["Coupe de France", "coupe_de_france"]]
const DB_LEAGUES = ["Premier League", "Championship", "League One", "League Two", "LaLiga", "LaLiga 2", "Serie A", "Serie B", "Bundesliga",
	"2. Bundesliga", "3. Liga", "Ligue 1", "Ligue 2"]
var _emb := {}


func comp_tex(name: String) -> Texture2D:
	# the emblem for a cup, continental or international competition, or a league, by name; null if none
	if _emb.has(name):
		return _emb[name]
	var path = ""
	for k in COMP_KEYS:
		if name.contains(k[0]):
			path = "res://assets/comps/%s.png" % k[1]
			break
	if path == "":
		var i = DB_LEAGUES.find(name)
		if i >= 0:
			path = "res://assets/leagues/%d.png" % i
		else:
			var t = load("res://scripts/screens/new_career.gd").cat_emblem(name)
			_emb[name] = t
			return t
	_emb[name] = load(path) if ResourceLoader.exists(path) else null
	return _emb[name]


func fx_tex(f: Dictionary) -> Texture2D:
	if f.get("fr", false):
		return null
	if f.get("comp", "") != "":
		var cp = G.CP.get_comp(str(f.comp))
		return comp_tex(str(cp.name)) if cp != null else null
	if int(f.get("lg", -1)) >= 0:
		return comp_tex(str(G.s.leagues[f.lg].name))
	return null


func stadium_tex(rep: float) -> Texture2D:
	# five stadium pictures by size (assets/stadiums/tier1..5): non-league ground up to a mega stadium
	var t = 1 if rep < 58 else (2 if rep < 66 else (3 if rep < 74 else (4 if rep < 82 else 5)))
	var p = "res://assets/stadiums/tier%d.jpg" % t
	return load(p) if ResourceLoader.exists(p) else null


func stadium_banner(rep: float, h := 120.0) -> Control:
	# a stadium picture strip with a fade at the bottom, for club headers
	var t = stadium_tex(rep)
	var c = Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.clip_contents = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if t == null:
		return c
	var r = TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(r)
	var g = TextureRect.new()
	var gr = Gradient.new()
	gr.set_color(0, Color(0, 0, 0, 0))
	gr.set_color(1, Color(CARD, 0.95))
	var gt = GradientTexture2D.new()
	gt.gradient = gr
	gt.fill_from = Vector2(0, 0.35)
	gt.fill_to = Vector2(0, 1)
	g.texture = gt
	g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(g)
	return c


func emblem(t: Texture2D, size := 28.0) -> Control:
	var r = TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(size, size)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func with_emblem(t: Texture2D, node: Control, size := 26.0, sep := 8) -> Control:
	# node with the emblem in front of it (or just node when there is no emblem)
	if t == null:
		return node
	var h = hb(sep)
	h.add_child(emblem(t, size))
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(node)
	return h


func trophy(title: String, h := 96.0) -> Control:
	# picture for a trophy, chosen from its name; falls back to the icon
	var n = 5
	# the world's competitions first: several of their names contain "Champions League", "Copa" or "Cup"
	if title.contains("Libertadores"):
		n = 11
	elif title.contains("AFC Champions"):
		n = 12
	elif title.contains("CAF Champions"):
		n = 13
	elif title.contains("CONCACAF"):
		n = 14
	elif title.contains("World Cup"):
		n = 15
	elif title.contains("European Championship"):
		n = 16
	elif title.contains("Copa América"):
		n = 17
	elif title.contains("Africa Cup"):
		n = 18
	elif title.contains("Asian Cup"):
		n = 19
	elif title.contains("Champions League"):
		n = 6
	elif title.contains("Europa"):
		n = 7
	elif title.contains("Conference"):
		n = 3
	elif title.contains("League Cup") or title.contains("EFL"):
		n = 3
	elif title.contains("Cup") or title.contains("Copa") or title.contains("Coppa") or title.contains("Pokal") or title.contains("Coupe"):
		n = 2
	elif title.contains("Golden Boot"):
		n = 8
	elif title.contains("Player of"):
		n = 9
	elif title.contains("Manager of"):
		n = 10
	var path = "res://assets/trophies/trophy_%02d.png" % n
	if not ResourceLoader.exists(path):
		return icon("trophy", int(h * 0.6), GOLD)
	var t = TextureRect.new()
	t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(h, h)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func flag(nat: String, w := 34.0) -> Control:
	var f = FLAG.new()
	f.setup(nat, w)
	return f


func bar(frac: float, color: Color, h := 8, bg := Color(1, 1, 1, 0.08)) -> Control:
	var b = BAR.new()
	b.frac = clamp(frac, 0.0, 1.0)
	b.color = color
	b.bg = bg
	b.custom_minimum_size = Vector2(40, h)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func cond_color(v: float) -> Color:
	if v >= 80: return GREEN
	if v >= 60: return AMBER
	return RED


func seg(options: Array, sel: int, cb: Callable, size := 22, vpad := 9, min_h := 0) -> PanelContainer:
	var p = panel(Color(1, 1, 1, 0.05), 16 if vpad >= 9 else 10, 5 if vpad >= 9 else 3, 5 if vpad >= 9 else 3)
	var h = hb(4)
	for i in options.size():
		var on = i == sel
		var it = panel(accent if on else Color(0, 0, 0, 0), 12 if vpad >= 9 else 8, (8 if vpad >= 9 else 4) if options.size() < 5 else 3, vpad)
		it.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# longer names get more of the bar, so "Talent spotter" is not squeezed as hard as "All"
		it.size_flags_stretch_ratio = 3.0 + str(options[i]).length()
		it.custom_minimum_size.y = max(min_h, TOUCH - 8)      # a finger-sized tab everywhere (UI_RULES 4)
		var l = lbl(str(options[i]).to_upper(), size, on_color(accent) if on else MUTED, "disp")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.set_meta("fit_words", 2)      # "FIRST TEAM" may take two lines rather than shrink
		fit(l)
		it.add_child(l)
		var idx = i
		tap(it, func(): cb.call(idx), true)
		h.add_child(it)
	p.add_child(h)
	# a game controller's L1 / R1 step through the first tab bar on screen
	p.set_meta("seg", [sel, options.size(), cb])
	if options.size() >= 4:
		# five or six tabs in a narrow column: rather than cut the words, the tabs go onto two rows
		p.resized.connect(func(): _seg_rows(p))
	return p


func _seg_rows(p: PanelContainer):
	if p.has_meta("seg_split") or p.size.x < 8 or p.get_child_count() == 0 or not p.get_child(0) is HBoxContainer:
		return
	var h = p.get_child(0) as HBoxContainer
	var need = 0.0
	for it in h.get_children():
		var l = it.get_child(0) as Label
		var txt = str(l.get_meta("fit_full", l.text))
		var fsz = max(MIN_CAPS, int(l.get_meta("fit_base", 18) * 0.72))
		var widest = 0.0
		var words = txt.split(" ", false)
		for wd in (words if words.size() == 2 else [txt]):
			widest = max(widest, l.get_theme_font("font").get_string_size(wd, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x)
		var sb = it.get_theme_stylebox("panel")
		need += widest + 6 + (sb.get_margin(SIDE_LEFT) + sb.get_margin(SIDE_RIGHT) if sb != null else 16)
	need += 4 * (h.get_child_count() - 1) + 12
	if need <= p.size.x:
		return
	p.set_meta("seg_split", true)
	var items = h.get_children()
	var half = int(ceil(items.size() / 2.0))
	var v = vb(4)
	var rows = [hb(4), hb(4)]
	for i in items.size():
		h.remove_child(items[i])
		rows[0 if i < half else 1].add_child(items[i])
	v.add_child(rows[0])
	v.add_child(rows[1])
	p.remove_child(h)
	h.queue_free()
	p.add_child(v)


func section(text: String, right := "") -> HBoxContainer:
	var h = hb(8)
	h.set_meta("glue", true)
	h.add_child(fill(caps(text, 22, MUTED)))
	if right != "":
		h.add_child(caps(right, 20, DIM))
	return h


func stat_tile(label: String, value: String, color := TEXT) -> PanelContainer:
	var p = panel(Color(1, 1, 1, 0.04), 16, 14, 12)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v = vb(0)
	var a = lbl(value, 34, color, "disp")
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# a row of tiles shares the width: the figures shrink rather than push the row off the screen
	fit(a, 0.6, "", false)
	var b = caps(label, 17, MUTED)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fit(b, 0.75)
	v.add_child(a)
	v.add_child(b)
	p.add_child(v)
	return p


func kv(k: String, v: String, vc := TEXT, size := 23) -> HBoxContainer:
	# the name takes the free width and shrinks or wraps; the value keeps its size (callers read child 2 as the value)
	var h = hb(8)
	var kl0 = lbl(k, size, MUTED)
	kl0.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kl0.set_meta("fit_words", 2)      # "Business / income" on two lines before it is cut
	h.add_child(fit(kl0, 0.6))
	if not " " in k:
		# one word cannot wrap: it keeps its width ("Personality" beside a long value)
		kl0.custom_minimum_size.x = kl0.get_theme_font("font").get_string_size(k, HORIZONTAL_ALIGNMENT_LEFT, -1, kl0.get_theme_font_size("font_size")).x + 8
	var gap = Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(gap)
	var vl = lbl(v, size, vc, "semi")
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if v.length() > 12 and v.split(" ", false).size() >= 2:
		# a long value (a board objective) shares the row and wraps; the name keeps its own width
		var kl = h.get_child(0)
		if k.length() <= 18:
			kl.custom_minimum_size.x = kl.get_theme_font("font").get_string_size(kl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, kl.get_theme_font_size("font_size")).x + 8
		kl.size_flags_stretch_ratio = max(4, k.length())
		vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vl.size_flags_stretch_ratio = v.length()
		fit(vl, 0.75, short_form(v))
		vl.set_meta("fit_words", 2)
	h.add_child(vl)
	return h


func divider() -> ColorRect:
	var r = ColorRect.new()
	r.color = LINE
	r.custom_minimum_size = Vector2(0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func form_dots(form: Array, size := 14) -> HBoxContainer:
	var h = hb(5)
	for r in form:
		var c = GREEN if r == "W" else (RED if r == "L" else DIM)
		var d = panel(c, size / 2, 0, 0)
		d.custom_minimum_size = Vector2(size, size)
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(d)
	return h


func player_row(p: Dictionary, cb: Callable, extra := "") -> PanelContainer:
	# standard list row: position, name, meta line, overall
	var row = panel(CARD, 18, 16, 12, LINE)
	var h = hb(14)
	h.add_child(pos(p.pos))
	var v = vb(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var n = hb(8)
	n.add_child(lbl_fill(G.pname(p), 26, TEXT, "semi"))
	v.add_child(n)
	var meta = extra if extra != "" else "%d yrs · %s" % [G.age(p), G.money(G.value(p))]
	v.add_child(lbl_fill(meta, 20, MUTED))
	h.add_child(v)
	if p.inj > 0:
		h.add_child(icon("bandage", 24, RED))
	if p.susp > 0:
		h.add_child(icon("square", 22, RED))
	if p.listed:
		h.add_child(icon("flag", 22, AMBER))
	h.add_child(ovr(p.ovr))
	row.add_child(h)
	tap(row, cb)
	return row


var _tw = {}      # trow: widths as given -> widths after the heading widened them


func trow(cells: Array, widths: Array, opt := {}) -> PanelContainer:
	# compact table row. cells: strings or Controls; widths: px, 0 = stretch, negative = right-aligned px
	var head = opt.get("head", false)
	var hi = opt.get("hi", false)
	# a heading wider than its column ("Age" over two digits) widens that column, and the rows below use the same
	# widths: they are found by the widths they were given (the same numbers as the heading's)
	var wkey = str(widths)
	if head:
		widths = widths.duplicate()
		_tw[wkey] = widths
	elif _tw.has(wkey):
		widths = _tw[wkey]
	var r = panel(Color(accent, 0.16) if hi else Color(1, 1, 1, 0.0 if head else (0.045 if opt.get("alt", false) else 0.02)), 5, 8, opt.get("pad", 4))
	var h = hb(opt.get("sep", 6))
	var size = opt.get("size", 19)
	for i in cells.size():
		var c = cells[i]
		var w = widths[i] if i < widths.size() else 0
		var node: Control
		if c is Control:
			node = c
		else:
			var col = opt.get("cols", {}).get(i, MUTED if head else TEXT)
			var l = lbl(str(c), size - 4 if head else size, col, "semi" if head or (hi and i == opt.get("bold", -1)) else "body")
			if head and w != 0:
				var need = l.get_theme_font("font").get_string_size(str(c), HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x + 4
				if need > abs(w):
					w = int(ceil(need)) * (1 if w > 0 else -1)
					widths[i] = w
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			if w < 0:
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			fit(l, 0.72, short_form(str(c)))
			node = l
		if w == 0:
			node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			node.custom_minimum_size = Vector2(abs(w), node.custom_minimum_size.y)
		h.add_child(node)
	r.add_child(h)
	if opt.has("tap"):
		tap(r, opt.tap)
	return r


func topbar(title: String, back := true, right: Control = null) -> Control:
	if main != null and main.uses_chrome():
		main.set_title(title, "", right)
		var z = Control.new()
		z.mouse_filter = Control.MOUSE_FILTER_IGNORE
		z.custom_minimum_size = Vector2(0, 4)
		return z
	var h = hb(12)
	h.custom_minimum_size = Vector2(0, 76)
	if back:
		var b = panel(Color(1, 1, 1, 0.06), 18, 14, 14)
		b.add_child(icon("chevron-left", 30, TEXT))
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tap(b, func(): main.back(), true)
		h.add_child(b)
	var l = lbl_fill(title.to_upper(), 40, TEXT, "xbold")
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	if right != null:
		right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(right)
	return margin(h, 24, 10, 24, 10)


func toast(text: String, color := TEXT):
	if main != null:
		main.toast(text, color)


func sheet(title: String, build: Callable):
	if main != null:
		main.open_sheet(title, build)


func close_sheet():
	if main != null:
		main.close_sheet()


func confirm(title: String, text: String, yes: String, cb: Callable, danger := false, no := Callable()):
	# no: called when the player backs out, e.g. to reopen the list they were choosing from
	var on_yes = func():
		close_sheet()
		cb.call()
	var on_no = func():
		close_sheet()
		if no.is_valid():
			no.call()
	var build = func(v):
		v.add_child(self.wrap(text, 24, MUTED))   # bare wrap() inside a lambda resolves to the built-in maths function
		v.add_child(sp(0, 8))
		v.add_child(btn(yes, on_yes, "danger" if danger else "primary"))
		v.add_child(btn("Go back" if no.is_valid() else "Cancel", on_no, "ghost", "", 68))
	sheet(title, build)


func stars(rep: float, size := 22) -> HBoxContainer:
	var n = int(round(clamp((rep - 50.0) / 7.0, 0.5, 5.0)))
	var h = hb(2)
	for i in 5:
		h.add_child(icon("star-f", size, GOLD if i < n else Color(1, 1, 1, 0.12)))
	return h


func half_stars(v: float, size := 16, col := Color(-1, 0, 0)) -> HBoxContainer:
	# 0.5-5 stars with halves: a half star is a full star clipped to its left half
	if col.r < 0:
		col = GOLD
	var h = hb(1)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 5:
		var f = clamp(v - i, 0.0, 1.0)
		var cell = Control.new()
		cell.custom_minimum_size = Vector2(size, size)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bg = icon("star-f", size, Color(1, 1, 1, 0.12))
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(bg)
		if f > 0.0:
			var clip = Control.new()
			clip.clip_contents = true
			clip.size = Vector2(size * (0.5 if f < 1.0 else 1.0), size)
			clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var fg = icon("star-f", size, col)
			fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			fg.size = Vector2(size, size)
			clip.add_child(fg)
			cell.add_child(clip)
		h.add_child(cell)
	return h


func input(text: String, placeholder: String, cb: Callable) -> LineEdit:
	var le = LineEdit.new()
	le.text = text
	le.placeholder_text = placeholder
	le.max_length = 24
	le.custom_minimum_size = Vector2(0, 80)
	le.add_theme_font_override("font", fonts["semi"])
	le.add_theme_font_size_override("font_size", 28)
	le.add_theme_color_override("font_color", TEXT)
	le.add_theme_color_override("font_placeholder_color", DIM)
	le.add_theme_color_override("caret_color", accent)
	var sb = sbox(Color(1, 1, 1, 0.05), 18, Color(1, 1, 1, 0.1))
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	le.add_theme_stylebox_override("normal", sb)
	var sf = sbox(Color(1, 1, 1, 0.07), 18, Color(accent, 0.7), 2)
	sf.content_margin_left = 22
	sf.content_margin_right = 22
	le.add_theme_stylebox_override("focus", sf)
	le.text_changed.connect(cb)
	return le


func slider(minv: float, maxv: float, value: float, step: float, cb: Callable, small := false) -> HSlider:
	var sl = HSlider.new()
	sl.min_value = minv
	sl.max_value = maxv
	sl.step = step
	sl.value = value
	sl.custom_minimum_size = Vector2(0, 64)
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var track = sbox(Color(1, 1, 1, 0.1), 6)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	sl.add_theme_stylebox_override("slider", track)
	var fill = sbox(accent, 6)
	sl.add_theme_stylebox_override("grabber_area", fill)
	sl.add_theme_stylebox_override("grabber_area_highlight", fill)
	if not icon_cache.has("_grab"):
		var img = Image.create(56, 56, false, Image.FORMAT_RGBA8)
		for y in 56:
			for x in 56:
				var d = Vector2(x - 27.5, y - 27.5).length()
				var a = clamp(26.0 - d, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a))
		icon_cache["_grab"] = ImageTexture.create_from_image(img)
	if small and not icon_cache.has("_grab_s"):
		# a smaller handle for dense forms, where plus and minus buttons do the fine work
		var im2 = Image.create(38, 38, false, Image.FORMAT_RGBA8)
		for y in 38:
			for x in 38:
				var d2 = Vector2(x - 18.5, y - 18.5).length()
				im2.set_pixel(x, y, Color(1, 1, 1, clamp(17.5 - d2, 0.0, 1.0)))
		icon_cache["_grab_s"] = ImageTexture.create_from_image(im2)
	var gk = "_grab_s" if small else "_grab"
	sl.add_theme_icon_override("grabber", icon_cache[gk])
	sl.add_theme_icon_override("grabber_highlight", icon_cache[gk])
	sl.value_changed.connect(cb)
	return sl


func clubbar(right: Control = null) -> Control:
	var c = G.uc()
	if main != null and main.uses_chrome():
		main.set_title(c.name, "%s · %s" % [G.s.user.name, G.s.leagues[c.lg].name], right)
		var z = Control.new()
		z.mouse_filter = Control.MOUSE_FILTER_IGNORE
		z.custom_minimum_size = Vector2(0, 4)
		return z
	var h = hb(16)
	h.add_child(badge(c, 76))
	var v = vb(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(lbl_fill(c.name.to_upper(), 38, TEXT, "xbold"))
	v.add_child(lbl_fill("%s · %s" % [G.s.user.name, G.s.leagues[c.lg].name], 22, MUTED))
	h.add_child(v)
	if right != null:
		right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(right)
	return margin(h, 24, 8, 24, 12)
