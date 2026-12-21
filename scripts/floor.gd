extends Node2D
## Static dungeon floor and walls. Drawn once.

const TILE := 44.0
const WALL := 18.0

var room := Rect2()


func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	# Walls (outer frame of bricks)
	var outer := room.grow(WALL)
	draw_rect(outer, Color(0.20, 0.16, 0.24))
	var brick_h := WALL / 2.0
	var y := outer.position.y
	var row := 0
	while y < outer.end.y:
		var x := outer.position.x - (row % 2) * 16.0
		while x < outer.end.x:
			var c := Color(0.30, 0.25, 0.34).lerp(Color(0.36, 0.30, 0.40), rng.randf())
			var r := Rect2(x + 1, y + 1, 30, brick_h - 2).intersection(outer)
			if r.size.x > 0:
				draw_rect(r, c)
			x += 32.0
		y += brick_h
		row += 1

	# Floor tiles
	draw_rect(room, Color(0.16, 0.13, 0.19))
	var ty := room.position.y
	while ty < room.end.y:
		var tx := room.position.x
		while tx < room.end.x:
			var base := Color(0.42, 0.38, 0.47).lerp(Color(0.50, 0.46, 0.53), rng.randf())
			var r := Rect2(tx + 1.5, ty + 1.5, TILE - 3, TILE - 3).intersection(room)
			if r.size.x > 0 and r.size.y > 0:
				draw_rect(r, base)
				# small highlight / crack details
				if rng.randf() < 0.18:
					var p := r.position + Vector2(rng.randf_range(6, TILE - 12), rng.randf_range(6, TILE - 12))
					draw_line(p, p + Vector2(rng.randf_range(-8, 8), rng.randf_range(4, 10)), base.darkened(0.25), 1.5)
				draw_line(r.position, Vector2(r.end.x, r.position.y), base.lightened(0.08), 1.0)
			tx += TILE
		ty += TILE

	# Doors: left (hero enters) and right (hero leaves)
	var mid := room.get_center().y
	for door_x in [room.position.x - WALL, room.end.x - 2.0]:
		var d := Rect2(door_x, mid - 36, WALL + 2.0, 72)
		draw_rect(d, Color(0.08, 0.06, 0.10))
		draw_rect(d.grow(-4), Color(0.05, 0.04, 0.07))

	# Soft vignette in the corners
	for i in 6:
		draw_rect(room.grow(-i * 3.0), Color(0, 0, 0, 0.05), false, 3.0)
