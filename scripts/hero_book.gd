extends Control
## The hero book: Lumina's file on every hero who storms through the dungeon, one double page each.
## Heroes who have not been here yet only show up as a silhouette.
## Every hero needs two pictures (2:3) in assets/heroes/: <id>.webp and <id>_shadow.webp.

signal closed

const D := preload("res://scripts/dungeon_data.gd")
const BOOK := Rect2(100, 32, 1080, 656)
const INK := Color(0.29, 0.19, 0.24)
const INK_SOFT := Color(0.52, 0.4, 0.42)
const GOLD := Color(0.72, 0.5, 0.16)
const PAPER := Color(0.99, 0.955, 0.87)
const MAX_DOTS := 5

const RATINGS := ["Dreck", "Lärm", "Rücksicht"]
## ratings: 0 to 5 dots in the order of RATINGS. leaves: what Ysabael has to clean up. note: scribbled by Lumina.
## face: where the face is in the picture (0 to 1), for the small bookmarks.
const PAGES := {
	"ruestella": {
		"face": Vector2(0.586, 0.225),
		"ratings": [3, 4, 1], "leaves": "Glitzer, Kuchenkrümel, Rüstungsteile",
		"note": "Hat sich einmal bei einer Tür entschuldigt. Bei uns nie.",
	},
	"haruto": {
		"face": Vector2(0.535, 0.325),
		"ratings": [4, 3, 1], "leaves": "Asche, noch mehr Asche",
		"note": "Sagt immer, er will seine Ruhe. ICH auch, Haruto. ICH AUCH.",
	},
	"schlabbert": {
		"face": Vector2(0.56, 0.4),
		"ratings": [4, 1, 4], "leaves": "Schleim. Einfach nur Schleim.",
		"note": "Hat ein Formular für den Schaden ausgefüllt. In dreifacher Ausführung. Alle drei kleben.",
	},
	"nudoruto": {
		"face": Vector2(0.49, 0.27),
		"ratings": [5, 5, 0], "leaves": "Nudeln. Sogar an der Decke.",
		"note": "Ich habe ihn drei Etagen tiefer noch gehört. Wir haben nur eine Etage.",
	},
	"sasuro": {
		"face": Vector2(0.455, 0.245),
		"ratings": [3, 1, 0], "leaves": "Lila Ruß und schlechte Stimmung",
		"note": "Stand zehn Minuten dramatisch im Gang. Es war der Weg zum Klo.",
	},
	"erdbeero": {
		"face": Vector2(0.555, 0.24),
		"ratings": [5, 4, 1], "leaves": "Schutt, der vorher eine Wand war",
		"note": "Fehlt laut Klassenbuch seit 214 Tagen. Den Schulranzen schleppt er trotzdem überallhin mit.",
	},
	"inuboro": {
		"face": Vector2(0.475, 0.29),
		"ratings": [4, 4, 1], "leaves": "Fellknäuel in jeder einzelnen Ecke",
		"note": "Ich habe ›Sitz!‹ gesagt. Nur zum Spaß. Er saß.",
	},
}

var page := 0
var run := 1  # how many heroes went through so far
var sheet: Control  # the taped-in sheet of paper with the portrait
var portrait: TextureRect
var seal: Label
var name_label: Label
var title_label: Label
var bio_label: Label
var facts: VBoxContainer
var dots: Array = []  # one Array of Panels per rating
var leaves_label: Label
var note_label: Label
var count_label: Label
var tabs: Array = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build()


## Opens the book at the hero of the current run.
func open(current_run: int) -> void:
	run = maxi(1, current_run)
	for i in tabs.size():
		_fill_tab(i)
	visible = true
	_show_page((run - 1) % D.HEROES.size())


func close() -> void:
	visible = false
	closed.emit()


## While the book is open it takes all keys, so nobody walks or swaps tools behind it.
func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey:
		return
	get_viewport().set_input_as_handled()
	if not event.pressed:
		return
	match event.physical_keycode:
		KEY_LEFT, KEY_A:
			_show_page(page - 1)
		KEY_RIGHT, KEY_D:
			_show_page(page + 1)
		KEY_ESCAPE, KEY_E, KEY_F:
			if not event.echo:
				close()


func _met(i: int) -> bool:
	return i < run


func _visits(i: int) -> int:
	return 0 if not _met(i) else (run - 1 - i) / D.HEROES.size() + 1


func _show_page(i: int) -> void:
	page = posmod(i, D.HEROES.size())
	var h: Dictionary = D.HEROES[page]
	var p: Dictionary = PAGES[h["id"]]
	var met := _met(page)
	portrait.texture = _texture(h["id"], met)
	seal.visible = not met
	name_label.text = h["name"] if met else "???"
	title_label.text = h["title"] if met else "noch nicht aufgetaucht"
	facts.visible = met
	if met:
		bio_label.text = h["bio"].trim_prefix("%s, %s. " % [h["name"], h["title"]])
		for r in RATINGS.size():
			for k in MAX_DOTS:
				dots[r][k].modulate = Color.WHITE if k < p["ratings"][r] else Color(1, 1, 1, 0.2)
		leaves_label.text = p["leaves"]
		note_label.text = "Lumina: »%s«" % p["note"]
		count_label.text = "Schon %d× durchgerannt" % _visits(page)
	else:
		bio_label.text = "Diese Seite ist noch leer. Aber die Heldengilde hat schon jemanden angekündigt, und das Putzzeug zittert bereits.\n\nPutz den Dungeon fertig und lass den nächsten Helden rein, dann schreibe ich hier weiter."
	for k in tabs.size():
		tabs[k]["style"].border_color = GOLD if k == page else Color(0.45, 0.33, 0.35, 0.6)
		tabs[k]["style"].set_border_width_all(4 if k == page else 2)
	sheet.scale = Vector2(0.97, 0.97)
	create_tween().tween_property(sheet, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _texture(id: String, met: bool) -> Texture2D:
	return load("res://assets/heroes/%s.webp" % (id if met else id + "_shadow"))


## Bookmark picture: the face of a known hero, the whole silhouette of an unknown one.
func _fill_tab(i: int) -> void:
	var id: String = D.HEROES[i]["id"]
	var met := _met(i)
	var face: TextureRect = tabs[i]["face"]
	var frame: Vector2 = face.get_parent().size
	var w := frame.x * (2.3 if met else 1.0)
	face.texture = _texture(id, met)
	face.size = Vector2(w, w * 1.5)
	var focus: Vector2 = PAGES[id]["face"] if met else Vector2(0.5, 0.5)
	face.position = (frame / 2 - face.size * focus).clamp(frame - face.size, Vector2.ZERO)


# ---------------------------------------------------------------- building the book

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.03, 0.1, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_box(BOOK, Color(0.36, 0.16, 0.24), 18, 5, GOLD)
	var paper := BOOK.grow(-16)
	# a few sheets sticking out below the open pages
	_box(Rect2(paper.position + Vector2(-4, 5), paper.size + Vector2(8, 0)), PAPER.darkened(0.18), 10)
	var half := Vector2(paper.size.x / 2, paper.size.y)
	_box(Rect2(paper.position, half), PAPER, 8)
	_box(Rect2(paper.position + Vector2(half.x, 0), half), PAPER, 8)
	var fold := TextureRect.new()  # soft shadow where the pages meet
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	grad.colors = PackedColorArray([Color(0.4, 0.25, 0.2, 0.0), Color(0.35, 0.2, 0.18, 0.4), Color(0.4, 0.25, 0.2, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	fold.texture = gt
	fold.position = Vector2(paper.get_center().x - 36, paper.position.y)
	fold.size = Vector2(72, paper.size.y)
	fold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fold)

	# left page: the portrait on a sheet of paper, taped in a little crooked
	sheet = Control.new()
	sheet.size = Vector2(388, 582)
	sheet.position = paper.position + (half - sheet.size) / 2
	sheet.pivot_offset = sheet.size / 2
	sheet.rotation_degrees = -1.2
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sheet)
	var edge := Panel.new()
	var es := StyleBoxFlat.new()
	es.bg_color = Color(0.99, 0.92, 0.84)
	es.shadow_color = Color(0.3, 0.16, 0.12, 0.35)
	es.shadow_size = 7
	es.shadow_offset = Vector2(2, 4)
	edge.add_theme_stylebox_override("panel", es)
	edge.size = sheet.size
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_child(edge)
	portrait = _picture(sheet, sheet.size)
	seal = _label("?", 150, Color(0.93, 0.85, 1.0, 0.92))
	seal.size = sheet.size
	seal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	seal.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sheet.add_child(seal)
	for corner in [[Vector2(-34, 2), -38.0], [Vector2(sheet.size.x - 62, 2), 38.0]]:
		var tape := ColorRect.new()
		tape.color = Color(0.96, 0.84, 0.55, 0.72)
		tape.size = Vector2(96, 26)
		tape.pivot_offset = tape.size / 2
		tape.position = corner[0]
		tape.rotation_degrees = corner[1]
		tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sheet.add_child(tape)

	# right page: the file
	var x := paper.get_center().x + 38
	var w := paper.end.x - 30 - x
	var v := VBoxContainer.new()
	v.position = Vector2(x, paper.position.y + 16)
	v.size = Vector2(w, 450)
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	name_label = _label("", 38, GOLD.darkened(0.12))
	v.add_child(name_label)
	title_label = _label("", 19, INK_SOFT)
	v.add_child(title_label)
	v.add_child(_rule())
	bio_label = _label("", 16, INK, w)
	v.add_child(bio_label)
	facts = VBoxContainer.new()
	facts.add_theme_constant_override("separation", 7)
	v.add_child(facts)
	facts.add_child(_rule())
	for r in RATINGS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 7)
		var l := _label(r, 16, INK)
		l.custom_minimum_size = Vector2(110, 0)
		row.add_child(l)
		var list: Array = []
		for k in MAX_DOTS:
			var dot := Panel.new()
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.8, 0.27, 0.35)
			sb.set_corner_radius_all(8)
			dot.add_theme_stylebox_override("panel", sb)
			dot.custom_minimum_size = Vector2(16, 16)
			dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(dot)
			list.append(dot)
		dots.append(list)
		facts.add_child(row)
	var left := HBoxContainer.new()
	left.add_theme_constant_override("separation", 7)
	var ll := _label("Hinterlässt", 16, INK)
	ll.custom_minimum_size = Vector2(110, 0)
	ll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	left.add_child(ll)
	leaves_label = _label("", 16, INK_SOFT, w - 117)
	left.add_child(leaves_label)
	facts.add_child(left)
	count_label = _label("", 16, GOLD.darkened(0.12))
	facts.add_child(count_label)
	facts.add_child(_rule())
	note_label = _label("", 16, Color(0.48, 0.3, 0.62), w)
	facts.add_child(note_label)

	# bookmarks with all heroes, and the way out
	var gap := 7.0
	var tw := (w - gap * (D.HEROES.size() - 1)) / D.HEROES.size()
	for i in D.HEROES.size():
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0)
		sb.set_corner_radius_all(6)
		sb.draw_center = false
		var r := Rect2(x + i * (tw + gap), paper.end.y - 128, tw, tw * 1.2)
		var c := Control.new()
		c.position = r.position
		c.size = r.size
		c.clip_contents = true
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
		var face := _picture(c, r.size)
		var btn := Button.new()
		btn.position = r.position
		btn.size = r.size
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for s in ["normal", "hover", "pressed"]:
			btn.add_theme_stylebox_override(s, sb)
		btn.pressed.connect(_show_page.bind(i))
		add_child(btn)
		tabs.append({"face": face, "style": sb})
	var y := paper.end.y - 48
	_button("‹  Zurück", Rect2(x, y, 120, 36), func(): _show_page(page - 1))
	_button("Weiter  ›", Rect2(x + 128, y, 120, 36), func(): _show_page(page + 1))
	_button("Buch zuklappen", Rect2(x + w - 170, y, 170, 36), close)


func _box(r: Rect2, color: Color, radius: int, border := 0, border_color := Color.TRANSPARENT) -> void:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(border)
	sb.border_color = border_color
	p.add_theme_stylebox_override("panel", sb)
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(p)


func _picture(parent: Control, s: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.size = s
	parent.add_child(t)
	return t


## wrap_width > 0: the text wraps at this width.
func _label(text: String, font_size: int, color: Color, wrap_width := 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if wrap_width > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(wrap_width, 0)
	return l


func _rule() -> ColorRect:
	var c := ColorRect.new()
	c.color = Color(GOLD, 0.45)
	c.custom_minimum_size = Vector2(0, 2)
	return c


func _button(text: String, r: Rect2, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.position = r.position
	b.size = r.size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(cb)
	add_child(b)
