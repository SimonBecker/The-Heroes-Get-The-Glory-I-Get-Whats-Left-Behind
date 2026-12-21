extends Node2D
## The dungeon room: debris, broom, helper slimes, the hero's rampage and the goddess.
## Everything is drawn with simple shapes so the prototype needs no art assets.

signal debris_cleaned(world_pos: Vector2, value: float)
signal room_cleared
signal hero_finished
signal goddess_ready

const Data := preload("res://scripts/game_data.gd")
const FloorLayer := preload("res://scripts/floor.gd")

const HERO_SPEED := 430.0

var room := Rect2(24, 96, 892, 600)

# Tuned from outside by main.gd
var broom_radius := 40.0
var broom_power := 1.0
var helper_power := 0.6
var helper_speed := 70.0
var value_mult := 1.0
var floor_num := 1

var state := "idle"  # idle | hero | cleaning | goddess
var debris: Array = []
var helpers: Array = []
var monsters: Array = []
var particles: Array = []
var hero := {}
var goddess := {}
var pending_scatter: Array = []
var orb_target := Vector2(640, 36)
var t := 0.0
var rng := RandomNumberGenerator.new()
var broom_pos := Vector2(-999, -999)
var broom_active := false
var font: Font


func _ready() -> void:
	rng.randomize()
	font = ThemeDB.fallback_font
	var floor_layer := FloorLayer.new()
	floor_layer.room = room
	floor_layer.show_behind_parent = true
	add_child(floor_layer)


# ---------------------------------------------------------------- public API

func set_helper_count(n: int) -> void:
	while helpers.size() < n:
		var p := room.get_center() + Vector2(rng.randf_range(-60, 60), rng.randf_range(-60, 60))
		helpers.append({"pos": p, "target": null, "phase": rng.randf() * TAU, "face": 1.0, "work": 0.0})
		_poof(p, Color(0.6, 0.9, 1.0), 10)


func remaining() -> int:
	return debris.size()


func start_goddess(text_first_time: bool) -> void:
	state = "goddess"
	goddess = {"y": -120.0, "time": 0.0, "spawned": 0, "to_spawn": _monster_count(), "intro": text_first_time, "fading": false, "alpha": 1.0}
	monsters.clear()


func start_hero() -> void:
	if state != "goddess":
		return
	goddess["fading"] = true
	state = "hero"
	# Path: in through the left door, visit every monster from left to right, out the right door.
	var pts: Array = [Vector2(room.position.x - 30, room.get_center().y)]
	var sorted := monsters.duplicate()
	sorted.sort_custom(func(a, b): return a["pos"].x < b["pos"].x)
	for m in sorted:
		pts.append(m["pos"] + Vector2(rng.randf_range(-20, 20), rng.randf_range(-20, 20)))
	pts.append(Vector2(room.end.x + 30, room.get_center().y))
	hero = {"path": pts, "seg": 0, "pos": pts[0], "face": 1.0, "slash": 0.0}
	# Random mess that appears behind the hero as he storms through.
	pending_scatter.clear()
	var n := _scatter_count()
	for i in n:
		pending_scatter.append(_random_room_point(14.0))
	pending_scatter.sort_custom(func(a, b): return a.x < b.x)


# ---------------------------------------------------------------- frame loop

func _process(delta: float) -> void:
	t += delta
	var mouse := get_global_mouse_position()
	broom_active = room.grow(broom_radius * 0.5).has_point(mouse)
	broom_pos = mouse
	match state:
		"goddess":
			_update_goddess(delta)
		"hero":
			_update_hero(delta)
	if state == "cleaning" or state == "hero":
		if broom_active:
			_clean_at(broom_pos, broom_radius, broom_power * delta, true)
		_update_helpers(delta)
		if state == "cleaning" and debris.is_empty():
			state = "idle"
			room_cleared.emit()
	else:
		_update_helpers(delta)
	_update_particles(delta)
	if goddess.get("fading", false):
		goddess["alpha"] = maxf(0.0, goddess["alpha"] - delta * 1.5)
	queue_redraw()


func _clean_at(pos: Vector2, radius: float, amount: float, from_player: bool) -> void:
	for i in range(debris.size() - 1, -1, -1):
		var d: Dictionary = debris[i]
		if d["pos"].distance_to(pos) <= radius + d["size"] * 0.6:
			d["hp"] -= amount
			d["hit"] = 0.12
			if from_player and rng.randf() < 0.08:
				_spark(d["pos"], Color(1, 1, 1, 0.8))
			if d["hp"] <= 0.0:
				_remove_debris(i)


func _remove_debris(i: int) -> void:
	var d: Dictionary = debris[i]
	debris.remove_at(i)
	d["dead"] = true
	var value: float = d["value"] * value_mult
	_poof(d["pos"], Color(1.0, 0.95, 0.8), 6)
	particles.append({"kind": "orb", "pos": d["pos"], "start": d["pos"], "life": 0.0, "max": rng.randf_range(0.55, 0.8), "ctrl": d["pos"] + Vector2(rng.randf_range(-120, 120), rng.randf_range(-160, -60))})
	particles.append({"kind": "text", "pos": d["pos"] + Vector2(-6, -10), "vel": Vector2(0, -40), "life": 0.0, "max": 0.8, "text": "+" + _fmt(value), "color": Color(0.75, 0.9, 1.0)})
	debris_cleaned.emit(d["pos"], value)


func _update_helpers(delta: float) -> void:
	for h in helpers:
		h["phase"] += delta * 6.0
		var target = h["target"]
		if target != null and target.get("dead", false):
			target = null
		if target == null and not debris.is_empty():
			target = _nearest_debris(h["pos"])
		h["target"] = target
		if target == null:
			# idle wander near the center
			var home: Vector2 = room.get_center() + Vector2(cos(h["phase"] * 0.1) * 120, sin(h["phase"] * 0.13) * 80)
			h["pos"] = h["pos"].move_toward(home, helper_speed * 0.3 * delta)
			continue
		var tp: Vector2 = target["pos"]
		var dist: float = h["pos"].distance_to(tp)
		if dist > 10.0:
			var step: Vector2 = h["pos"].move_toward(tp, helper_speed * delta)
			h["face"] = signf(tp.x - h["pos"].x) if absf(tp.x - h["pos"].x) > 1 else h["face"]
			h["pos"] = step
		else:
			target["hp"] -= helper_power * delta
			target["hit"] = 0.12
			h["work"] += delta
			if rng.randf() < delta * 6.0:
				_bubble(h["pos"] + Vector2(rng.randf_range(-10, 10), -6))
			if target["hp"] <= 0.0:
				var idx := _index_of(target)
				if idx >= 0:
					_remove_debris(idx)
				h["target"] = null


func _nearest_debris(p: Vector2):
	var best = null
	var best_d := INF
	for d in debris:
		# Avoid every slime swarming the same item: prefer untargeted ones.
		var penalty := 0.0
		for h in helpers:
			if is_same(h["target"], d):
				penalty += 250.0
		var dd: float = p.distance_to(d["pos"]) + penalty
		if dd < best_d:
			best_d = dd
			best = d
	return best


func _index_of(d: Dictionary) -> int:
	for i in debris.size():
		if is_same(debris[i], d):
			return i
	return -1


func _update_hero(delta: float) -> void:
	var path: Array = hero["path"]
	var seg: int = hero["seg"]
	if seg >= path.size() - 1:
		# Hero left the room: drop whatever scatter is left and hand over to the player.
		for p in pending_scatter:
			_add_debris(p, _random_debris_kind())
		pending_scatter.clear()
		state = "cleaning"
		hero = {}
		hero_finished.emit()
		return
	var target: Vector2 = path[seg + 1]
	var pos: Vector2 = hero["pos"]
	if absf(target.x - pos.x) > 2:
		hero["face"] = signf(target.x - pos.x)
	pos = pos.move_toward(target, HERO_SPEED * delta)
	hero["pos"] = pos
	hero["slash"] = maxf(0.0, hero["slash"] - delta * 3.0)
	if pos.distance_to(target) < 1.0:
		hero["seg"] = seg + 1
	# Defeat monsters he runs into.
	for i in range(monsters.size() - 1, -1, -1):
		var m: Dictionary = monsters[i]
		if m["pos"].distance_to(pos) < 46.0:
			monsters.remove_at(i)
			hero["slash"] = 1.0
			_defeat_monster(m)
	# Scatter mess behind him.
	while not pending_scatter.is_empty() and pending_scatter[0].x < pos.x:
		var p: Vector2 = pending_scatter.pop_front()
		_add_debris(p, _random_debris_kind())
	# Dust trail
	if rng.randf() < delta * 30.0:
		particles.append({"kind": "poof", "pos": pos + Vector2(-hero["face"] * 10, 14), "vel": Vector2(-hero["face"] * 30, -10), "life": 0.0, "max": 0.5, "color": Color(0.8, 0.75, 0.7, 0.6), "size": rng.randf_range(4, 8)})


func _defeat_monster(m: Dictionary) -> void:
	_poof(m["pos"], Color(1, 1, 1), 16)
	particles.append({"kind": "text", "pos": m["pos"] + Vector2(-20, -30), "vel": Vector2(0, -30), "life": 0.0, "max": 0.9, "text": "BAM!", "color": Color(1, 0.85, 0.3)})
	var drops: Array = Data.MONSTERS[m["kind"]]["drops"]
	var n := rng.randi_range(4, 7) + floor_num / 3
	for i in n:
		var kind: String = drops[rng.randi() % drops.size()]
		if Data.DEBRIS[kind]["min_floor"] > floor_num:
			kind = "dust"
		var p: Vector2 = m["pos"] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(8, 60)
		_add_debris(_clamp_to_room(p, 12.0), kind)


func _update_goddess(delta: float) -> void:
	goddess["time"] += delta
	goddess["y"] = lerpf(goddess["y"], room.position.y + 150.0, minf(1.0, delta * 3.0))
	if goddess["time"] > 1.0 and goddess["spawned"] < goddess["to_spawn"]:
		var interval := 0.18
		if goddess["time"] - 1.0 > goddess["spawned"] * interval:
			_spawn_monster()
			goddess["spawned"] += 1
			if goddess["spawned"] == goddess["to_spawn"]:
				goddess_ready.emit()


func _spawn_monster() -> void:
	var kinds: Array = []
	for k in Data.MONSTERS:
		if Data.MONSTERS[k]["min_floor"] <= floor_num:
			kinds.append(k)
	var p := _random_room_point(50.0)
	# keep the space right under the goddess free
	var tries := 0
	while p.distance_to(Vector2(room.get_center().x, room.position.y + 170)) < 130 and tries < 10:
		p = _random_room_point(50.0)
		tries += 1
	var m := {"kind": kinds[rng.randi() % kinds.size()], "pos": p, "phase": rng.randf() * TAU}
	monsters.append(m)
	_poof(p, Color(1.0, 0.85, 1.0), 14)
	for i in 6:
		_spark(p + Vector2(rng.randf_range(-20, 20), rng.randf_range(-20, 20)), Color(1.0, 0.9, 0.5))


# ---------------------------------------------------------------- helpers

func _monster_count() -> int:
	return mini(5 + floor_num, 16)


func _scatter_count() -> int:
	return mini(30 + floor_num * 14, 320)


func _random_room_point(margin: float) -> Vector2:
	return Vector2(rng.randf_range(room.position.x + margin, room.end.x - margin), rng.randf_range(room.position.y + margin, room.end.y - margin))


func _clamp_to_room(p: Vector2, margin: float) -> Vector2:
	return Vector2(clampf(p.x, room.position.x + margin, room.end.x - margin), clampf(p.y, room.position.y + margin, room.end.y - margin))


func _random_debris_kind() -> String:
	var options: Array = []
	var weights: Array = []
	for k in Data.DEBRIS:
		var info: Dictionary = Data.DEBRIS[k]
		if info["min_floor"] <= floor_num:
			options.append(k)
			# cheap stuff is common, valuable stuff rare
			weights.append(1.0 / sqrt(info["value"]))
	var total := 0.0
	for w in weights:
		total += w
	var r := rng.randf() * total
	for i in options.size():
		r -= weights[i]
		if r <= 0.0:
			return options[i]
	return options[0]


func _add_debris(p: Vector2, kind: String) -> void:
	var info: Dictionary = Data.DEBRIS[kind]
	var hp_mult := 1.0 + 0.22 * (floor_num - 1)
	var val_mult := 1.0 + 0.35 * (floor_num - 1)
	var hp: float = info["hp"] * hp_mult
	debris.append({
		"kind": kind, "pos": p, "rot": rng.randf() * TAU, "size": info["size"] * rng.randf_range(0.85, 1.15),
		"hp": hp, "max_hp": hp, "value": info["value"] * val_mult, "hit": 0.0, "spawn": 0.0,
		"tint": rng.randf_range(-0.06, 0.06),
	})
	_poof(p, Color(0.85, 0.8, 0.75, 0.7), 3)


func _poof(p: Vector2, c: Color, n: int) -> void:
	for i in n:
		var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30, 110)
		particles.append({"kind": "poof", "pos": p, "vel": v, "life": 0.0, "max": rng.randf_range(0.3, 0.6), "color": c, "size": rng.randf_range(3, 7)})


func _spark(p: Vector2, c: Color) -> void:
	particles.append({"kind": "spark", "pos": p, "vel": Vector2(rng.randf_range(-20, 20), rng.randf_range(-60, -20)), "life": 0.0, "max": rng.randf_range(0.4, 0.8), "color": c, "size": rng.randf_range(3, 6)})


func _bubble(p: Vector2) -> void:
	particles.append({"kind": "bubble", "pos": p, "vel": Vector2(rng.randf_range(-10, 10), rng.randf_range(-40, -20)), "life": 0.0, "max": rng.randf_range(0.5, 0.9), "color": Color(0.8, 0.95, 1.0, 0.8), "size": rng.randf_range(2, 5)})


func _update_particles(delta: float) -> void:
	for i in range(particles.size() - 1, -1, -1):
		var p: Dictionary = particles[i]
		p["life"] += delta
		if p["life"] >= p["max"]:
			particles.remove_at(i)
			continue
		if p["kind"] == "orb":
			var k: float = p["life"] / p["max"]
			k = k * k
			var a: Vector2 = p["start"].lerp(p["ctrl"], k)
			var b: Vector2 = p["ctrl"].lerp(orb_target, k)
			p["pos"] = a.lerp(b, k)
		else:
			p["pos"] += p["vel"] * delta
			p["vel"] *= 0.92
	for d in debris:
		d["hit"] = maxf(0.0, d["hit"] - delta)
		d["spawn"] = minf(1.0, d["spawn"] + delta * 5.0)
	if particles.size() > 900:
		particles = particles.slice(particles.size() - 900)


static func _fmt(v: float) -> String:
	if v < 10.0 and not is_equal_approx(v, roundf(v)):
		return "%.1f" % v
	if v < 1000.0:
		return str(int(v))
	var units := ["K", "M", "B", "T", "Qa", "Qi"]
	var i := -1
	while v >= 1000.0 and i < units.size() - 1:
		v /= 1000.0
		i += 1
	return str(snappedf(v, 0.1)) + units[i]


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	_draw_torches()
	for d in debris:
		_draw_debris(d)
	if debris.size() > 0 and debris.size() <= 6 and state == "cleaning":
		# Help find the last stragglers.
		for d in debris:
			var r: float = d["size"] + 10.0 + sin(t * 5.0) * 4.0
			draw_arc(d["pos"], r, 0, TAU, 28, Color(1, 0.9, 0.4, 0.75), 2.5)
	for m in monsters:
		_draw_monster(m)
	for h in helpers:
		_draw_helper(h)
	if not hero.is_empty():
		_draw_hero()
	if not goddess.is_empty() and goddess["alpha"] > 0.0:
		_draw_goddess()
	for p in particles:
		_draw_particle(p)
	if broom_active and (state == "cleaning" or state == "hero"):
		_draw_broom()


func _draw_torches() -> void:
	for x: float in [room.position.x + 120, room.get_center().x, room.end.x - 120]:
		var p := Vector2(x, room.position.y - 9)
		var flick := 0.85 + 0.15 * sin(t * 9.0 + x) * sin(t * 5.3 + x * 0.3)
		for i in 5:
			draw_circle(p + Vector2(0, 30), (110.0 - i * 18.0) * flick, Color(1.0, 0.6, 0.25, 0.035))
		draw_rect(Rect2(p.x - 3, p.y - 4, 6, 14), Color(0.35, 0.22, 0.12))
		draw_circle(p + Vector2(0, -8), 7.0 * flick, Color(1.0, 0.55, 0.15))
		draw_circle(p + Vector2(0, -9), 4.0 * flick, Color(1.0, 0.9, 0.5))


func _draw_debris(d: Dictionary) -> void:
	var s: float = d["size"]
	var hp_ratio: float = clampf(d["hp"] / d["max_hp"], 0.0, 1.0)
	var sc: float = (0.55 + 0.45 * hp_ratio) * (0.4 + 0.6 * d["spawn"])
	var off := Vector2.ZERO
	if d["hit"] > 0.0:
		off = Vector2(sin(t * 70.0) * 2.0, cos(t * 55.0) * 1.5)
	draw_set_transform(d["pos"] + off, d["rot"], Vector2(sc, sc))
	var tint: float = d["tint"]
	match d["kind"]:
		"dust":
			var c := Color(0.62 + tint, 0.58 + tint, 0.55 + tint, 0.85)
			draw_circle(Vector2(-4, 0), s * 0.45, c)
			draw_circle(Vector2(4, 2), s * 0.38, c.darkened(0.1))
			draw_circle(Vector2(0, -4), s * 0.3, c.lightened(0.1))
		"bone":
			var c := Color(0.95 + tint, 0.92 + tint, 0.82 + tint)
			draw_rect(Rect2(-s * 0.7, -s * 0.16, s * 1.4, s * 0.32), c)
			for sx in [-1.0, 1.0]:
				draw_circle(Vector2(sx * s * 0.75, -s * 0.2), s * 0.24, c)
				draw_circle(Vector2(sx * s * 0.75, s * 0.2), s * 0.24, c)
			draw_line(Vector2(-s * 0.5, s * 0.16), Vector2(s * 0.5, s * 0.16), c.darkened(0.2), 1.5)
		"slime":
			draw_set_transform(d["pos"] + off, 0.0, Vector2(sc * 1.4, sc * 0.85))
			var c := Color(0.45 + tint, 0.85, 0.45 + tint, 0.75)
			draw_circle(Vector2.ZERO, s * 0.8, c)
			draw_circle(Vector2(s * 0.6, s * 0.3), s * 0.35, c)
			draw_circle(Vector2(-s * 0.55, s * 0.25), s * 0.3, c)
			draw_circle(Vector2(-s * 0.25, -s * 0.3), s * 0.22, Color(1, 1, 1, 0.45))
		"arrow":
			draw_line(Vector2(-s, 0), Vector2(s * 0.8, 0), Color(0.55, 0.38, 0.22), 2.5)
			draw_colored_polygon(PackedVector2Array([Vector2(s * 0.8, -4), Vector2(s * 1.15, 0), Vector2(s * 0.8, 4)]), Color(0.75, 0.75, 0.8))
			draw_colored_polygon(PackedVector2Array([Vector2(-s, 0), Vector2(-s * 0.75, -5), Vector2(-s * 0.6, -5), Vector2(-s * 0.8, 0)]), Color(0.9, 0.3, 0.35))
			draw_colored_polygon(PackedVector2Array([Vector2(-s, 0), Vector2(-s * 0.75, 5), Vector2(-s * 0.6, 5), Vector2(-s * 0.8, 0)]), Color(0.9, 0.3, 0.35))
		"sword":
			var blade := Color(0.78 + tint, 0.8 + tint, 0.86 + tint)
			draw_colored_polygon(PackedVector2Array([Vector2(-s * 0.3, -3), Vector2(s * 0.75, -4), Vector2(s * 0.95, 1), Vector2(s * 0.7, 2), Vector2(s * 0.6, 4), Vector2(-s * 0.3, 3)]), blade)
			draw_line(Vector2(-s * 0.3, 0), Vector2(s * 0.6, 0), blade.lightened(0.3), 1.0)
			draw_rect(Rect2(-s * 0.4, -s * 0.4, 4, s * 0.8), Color(0.85, 0.7, 0.3))
			draw_rect(Rect2(-s * 0.95, -2.5, s * 0.55, 5), Color(0.45, 0.25, 0.2))
		"potion":
			var glass := Color(0.55 + tint, 0.75, 1.0, 0.85)
			draw_circle(Vector2.ZERO, s * 0.75, glass)
			draw_rect(Rect2(s * 0.5, -s * 0.22, s * 0.6, s * 0.44), glass)
			draw_rect(Rect2(s * 1.05, -s * 0.28, s * 0.3, s * 0.56), Color(0.7, 0.5, 0.3))
			draw_circle(Vector2(-s * 0.25, -s * 0.25), s * 0.2, Color(1, 1, 1, 0.6))
			draw_circle(Vector2(-s * 1.2, s * 0.4), s * 0.45, Color(0.9, 0.35, 0.6, 0.5))
		"scorch":
			var c := Color(0.08, 0.06, 0.07, 0.55)
			draw_circle(Vector2.ZERO, s * 0.8, c)
			for i in 6:
				var a := i * TAU / 6.0
				draw_circle(Vector2.from_angle(a) * s * 0.7, s * 0.35, c)
			draw_circle(Vector2(2, -2), s * 0.3, Color(0.5, 0.2, 0.1, 0.35))
		"chest":
			var wood := Color(0.55 + tint, 0.35, 0.18)
			draw_rect(Rect2(-s, -s * 0.6, s * 2, s * 1.2), wood)
			draw_rect(Rect2(-s, -s * 0.6, s * 2, s * 1.2), wood.darkened(0.4), false, 2.0)
			draw_line(Vector2(-s, -s * 0.1), Vector2(s, -s * 0.1), wood.darkened(0.4), 2.0)
			draw_line(Vector2(-s * 0.3, -s * 0.6), Vector2(s * 0.1, s * 0.6), Color(0.15, 0.1, 0.05), 2.0)
			draw_rect(Rect2(-4, -s * 0.2, 8, 9), Color(0.95, 0.8, 0.3))
			draw_circle(Vector2(s * 1.2, s * 0.5), 4, Color(1, 0.85, 0.3))
			draw_circle(Vector2(s * 1.0, s * 0.85), 3.5, Color(1, 0.85, 0.3))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_eyes(c: Vector2, spacing: float, r: float, look: float) -> void:
	for sx in [-1.0, 1.0]:
		var e := c + Vector2(sx * spacing, 0)
		draw_circle(e, r, Color.WHITE)
		draw_circle(e + Vector2(look * r * 0.35, r * 0.1), r * 0.55, Color(0.1, 0.08, 0.12))
		draw_circle(e + Vector2(look * r * 0.35 - r * 0.2, -r * 0.25), r * 0.2, Color.WHITE)


func _draw_monster(m: Dictionary) -> void:
	var bob := sin(t * 4.0 + m["phase"]) * 3.0
	var p: Vector2 = m["pos"] + Vector2(0, bob)
	draw_set_transform(Vector2(m["pos"].x, m["pos"].y + 18), 0.0, Vector2(1.6, 0.5))
	draw_circle(Vector2.ZERO, 14, Color(0, 0, 0, 0.25))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	match m["kind"]:
		"slime":
			draw_set_transform(p, 0.0, Vector2(1.25 + bob * 0.02, 1.0 - bob * 0.02))
			draw_circle(Vector2.ZERO, 18, Color(0.4, 0.8, 0.45))
			draw_circle(Vector2(-6, -8), 5, Color(1, 1, 1, 0.5))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			_draw_eyes(p + Vector2(0, -2), 6, 4.5, 0.0)
		"skeleton":
			draw_rect(Rect2(p.x - 2, p.y + 6, 4, 16), Color(0.92, 0.9, 0.82))
			draw_line(p + Vector2(-10, 12), p + Vector2(10, 12), Color(0.92, 0.9, 0.82), 3.0)
			draw_circle(p + Vector2(0, -4), 14, Color(0.95, 0.93, 0.86))
			draw_circle(p + Vector2(-5, -5), 4, Color(0.15, 0.1, 0.15))
			draw_circle(p + Vector2(5, -5), 4, Color(0.15, 0.1, 0.15))
			draw_line(p + Vector2(-4, 4), p + Vector2(4, 4), Color(0.4, 0.35, 0.35), 2.0)
		"goblin":
			var g := Color(0.5, 0.7, 0.3)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-12, -6), p + Vector2(-26, -14), p + Vector2(-12, 2)]), g)
			draw_colored_polygon(PackedVector2Array([p + Vector2(12, -6), p + Vector2(26, -14), p + Vector2(12, 2)]), g)
			draw_circle(p, 15, g)
			_draw_eyes(p + Vector2(0, -3), 5.5, 4.0, 0.3)
			draw_line(p + Vector2(14, 4), p + Vector2(24, -12), Color(0.5, 0.33, 0.2), 4.0)
		"dragon":
			var r := Color(0.85, 0.35, 0.35)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-8, -4), p + Vector2(-30, -20 + bob), p + Vector2(-22, 6)]), r.darkened(0.2))
			draw_colored_polygon(PackedVector2Array([p + Vector2(8, -4), p + Vector2(30, -20 + bob), p + Vector2(22, 6)]), r.darkened(0.2))
			draw_circle(p, 16, r)
			draw_circle(p + Vector2(0, 6), 8, Color(1.0, 0.8, 0.6))
			_draw_eyes(p + Vector2(0, -5), 6, 4.0, 0.0)


func _draw_helper(h: Dictionary) -> void:
	var bob := absf(sin(h["phase"])) * 4.0
	var p: Vector2 = h["pos"] - Vector2(0, bob)
	draw_set_transform(Vector2(h["pos"].x, h["pos"].y + 9), 0.0, Vector2(1.5, 0.45))
	draw_circle(Vector2.ZERO, 9, Color(0, 0, 0, 0.22))
	draw_set_transform(p, 0.0, Vector2(1.2 + bob * 0.02, 1.0 - bob * 0.02))
	draw_circle(Vector2.ZERO, 11, Color(0.55, 0.8, 1.0))
	draw_circle(Vector2(-4, -5), 3, Color(1, 1, 1, 0.6))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# maid headband
	draw_rect(Rect2(p.x - 9, p.y - 13, 18, 4), Color.WHITE)
	draw_circle(p + Vector2(-6, -13), 3, Color.WHITE)
	draw_circle(p + Vector2(6, -13), 3, Color.WHITE)
	_draw_eyes(p + Vector2(h["face"] * 2, -1), 4, 2.6, h["face"])
	# tiny duster
	draw_line(p + Vector2(h["face"] * 10, 2), p + Vector2(h["face"] * 17, -6), Color(0.55, 0.38, 0.22), 2.0)
	draw_circle(p + Vector2(h["face"] * 18, -8), 4, Color(1.0, 0.7, 0.8))


func _draw_hero() -> void:
	var p: Vector2 = hero["pos"]
	var f: float = hero["face"]
	var run := sin(t * 25.0) * 3.0
	draw_set_transform(Vector2(p.x, p.y + 22), 0.0, Vector2(1.6, 0.5))
	draw_circle(Vector2.ZERO, 12, Color(0, 0, 0, 0.25))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# speed lines
	for i in 3:
		var y := p.y - 8 + i * 9
		draw_line(Vector2(p.x - f * (22 + i * 4), y), Vector2(p.x - f * (48 + i * 8), y), Color(1, 1, 1, 0.5), 2.0)
	# cape
	draw_colored_polygon(PackedVector2Array([p + Vector2(-6 * f, -6), p + Vector2(-24 * f, 14 + run), p + Vector2(-4 * f, 14)]), Color(0.85, 0.2, 0.3))
	# legs + body
	draw_line(p + Vector2(-3, 10), p + Vector2(-5 + run, 22), Color(0.2, 0.2, 0.3), 4.0)
	draw_line(p + Vector2(3, 10), p + Vector2(5 - run, 22), Color(0.2, 0.2, 0.3), 4.0)
	draw_rect(Rect2(p.x - 8, p.y - 6, 16, 18), Color(0.25, 0.4, 0.8))
	# head + spiky hair
	draw_circle(p + Vector2(0, -14), 10, Color(1.0, 0.85, 0.72))
	var hair := PackedVector2Array([p + Vector2(-11, -14), p + Vector2(-13, -26), p + Vector2(-5, -22), p + Vector2(-2, -31), p + Vector2(3, -23), p + Vector2(10, -29), p + Vector2(11, -14), p + Vector2(0, -20)])
	draw_colored_polygon(hair, Color(0.2, 0.18, 0.25))
	draw_circle(p + Vector2(4 * f, -13), 1.8, Color(0.1, 0.1, 0.15))
	# sword (swings when he hits something)
	var ang: float = -0.8 + hero["slash"] * 2.4
	var hand := p + Vector2(10 * f, 2)
	var tip := hand + Vector2.from_angle(ang) * Vector2(f, 1) * 30
	draw_line(hand, tip, Color(0.85, 0.9, 1.0), 4.0)
	draw_line(hand, hand + (tip - hand).normalized() * 6, Color(0.9, 0.75, 0.3), 5.0)
	if hero["slash"] > 0.3:
		var base_a := 0.0 if f > 0 else PI
		draw_arc(hand, 34, base_a - 1.2, base_a + 1.2, 16, Color(1, 1, 1, hero["slash"] * 0.7), 3.0)


func _draw_goddess() -> void:
	var a: float = goddess["alpha"]
	var float_y := sin(t * 2.0) * 6.0
	var p := Vector2(room.get_center().x, goddess["y"] + float_y)
	for i in 6:
		draw_circle(p, 90.0 - i * 12.0, Color(1.0, 0.95, 0.7, 0.05 * a))
	# wings
	for sx in [-1.0, 1.0]:
		draw_set_transform(p + Vector2(sx * 26, -6), sx * 0.5, Vector2(0.55, 1.0))
		draw_circle(Vector2.ZERO, 34, Color(1, 1, 1, 0.75 * a))
		draw_circle(Vector2(0, 10), 26, Color(0.92, 0.9, 1.0, 0.8 * a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# long hair behind
	draw_colored_polygon(PackedVector2Array([p + Vector2(-16, -38), p + Vector2(16, -38), p + Vector2(22, 6), p + Vector2(-22, 6)]), Color(1.0, 0.78, 0.86, a))
	# dress
	draw_colored_polygon(PackedVector2Array([p + Vector2(-10, -18), p + Vector2(10, -18), p + Vector2(30, 46), p + Vector2(-30, 46)]), Color(0.95, 0.92, 1.0, a))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-30, 40), p + Vector2(30, 40), p + Vector2(30, 46), p + Vector2(-30, 46)]), Color(0.85, 0.7, 1.0, a))
	draw_line(p + Vector2(-10, -4), p + Vector2(10, -4), Color(1.0, 0.8, 0.35, a), 3.0)
	# head
	draw_circle(p + Vector2(0, -34), 13, Color(1.0, 0.88, 0.8, a))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-14, -36), p + Vector2(-6, -48), p + Vector2(8, -49), p + Vector2(15, -36), p + Vector2(6, -42), p + Vector2(-4, -40)]), Color(1.0, 0.78, 0.86, a))
	# closed happy eyes + blush
	draw_arc(p + Vector2(-5, -33), 3, PI, TAU, 8, Color(0.3, 0.2, 0.3, a), 1.5)
	draw_arc(p + Vector2(5, -33), 3, PI, TAU, 8, Color(0.3, 0.2, 0.3, a), 1.5)
	draw_circle(p + Vector2(-8, -28), 2.5, Color(1.0, 0.6, 0.65, 0.6 * a))
	draw_circle(p + Vector2(8, -28), 2.5, Color(1.0, 0.6, 0.65, 0.6 * a))
	# halo
	draw_set_transform(p + Vector2(0, -56), 0.0, Vector2(1.0, 0.35))
	draw_arc(Vector2.ZERO, 16, 0, TAU, 24, Color(1.0, 0.85, 0.3, a), 5.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# staff
	draw_line(p + Vector2(28, -20), p + Vector2(34, 50), Color(0.8, 0.65, 0.35, a), 3.0)
	draw_circle(p + Vector2(28, -24), 7, Color(0.6, 0.9, 1.0, a))
	draw_circle(p + Vector2(26, -26), 2.5, Color(1, 1, 1, a))
	if rng.randf() < 0.3 and a > 0.5:
		_spark(p + Vector2(rng.randf_range(-50, 50), rng.randf_range(-60, 40)), Color(1.0, 0.95, 0.6))


func _draw_particle(p: Dictionary) -> void:
	var k: float = p["life"] / p["max"]
	match p["kind"]:
		"poof":
			var c: Color = p["color"]
			c.a *= 1.0 - k
			draw_circle(p["pos"], p["size"] * (1.0 + k), c)
		"spark":
			var c: Color = p["color"]
			c.a *= 1.0 - k
			var s: float = p["size"] * (1.0 - k * 0.5)
			var pos: Vector2 = p["pos"]
			draw_line(pos - Vector2(s, 0), pos + Vector2(s, 0), c, 2.0)
			draw_line(pos - Vector2(0, s), pos + Vector2(0, s), c, 2.0)
		"bubble":
			var c: Color = p["color"]
			c.a *= 1.0 - k
			draw_arc(p["pos"], p["size"], 0, TAU, 10, c, 1.2)
		"orb":
			draw_circle(p["pos"], 7.0, Color(0.5, 0.8, 1.0, 0.25))
			draw_circle(p["pos"], 4.0, Color(0.75, 0.92, 1.0))
		"text":
			var c: Color = p["color"]
			c.a = 1.0 - k * k
			draw_string_outline(font, p["pos"], p["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color(0.1, 0.05, 0.15, c.a))
			draw_string(font, p["pos"], p["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, c)


func _draw_broom() -> void:
	var p := broom_pos
	draw_circle(p, broom_radius, Color(1, 1, 1, 0.07))
	var segs := 16
	for i in segs:
		var a0 := t * 1.5 + i * TAU / segs
		draw_arc(p, broom_radius, a0, a0 + TAU / segs * 0.55, 4, Color(1, 1, 1, 0.55), 2.0)
	# little broom icon in the middle
	draw_line(p + Vector2(-2, -14), p + Vector2(4, 6), Color(0.6, 0.42, 0.25), 3.0)
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, 4), p + Vector2(10, 4), p + Vector2(12, 16), p + Vector2(-4, 16)]), Color(0.95, 0.8, 0.45))
