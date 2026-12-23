extends RefCounted
## Builds one mesh out of many simple curved shapes, for the heroes' paint and ink shaders.
## All shapes of a body part end up in one mesh, so a detailed hero only costs a handful of draw calls.
##
## Colors can be a Color or a function (u, v) -> Color. "flow" (0..1) lets the far end swing like hair or cloth.

enum { CLOTH = 0, ARMOR = 1, HAIR = 2, GLOW = 3, WET = 4, FACE = 5, METAL = 6 }

var xf := Transform3D.IDENTITY  # applied to every shape that is added
var line := 1.0  # 0 = no ink line around the next shapes (for painted details)

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _line := PackedVector3Array()  # direction of the ink line (always smooth, also at hard edges)
var _c := PackedColorArray()
var _m := PackedFloat32Array()
var _i := PackedInt32Array()


func commit() -> ArrayMesh:
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	uv.resize(_v.size())
	uv2.resize(_v.size())
	for k in _v.size():
		uv[k] = Vector2(_line[k].x, _line[k].y)
		uv2[k] = Vector2(_line[k].z, _m[k])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = _i
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return mesh


## Adds a closed shape. The triangles are turned outwards automatically.
func _add(v: PackedVector3Array, c: PackedColorArray, idx: PackedInt32Array, mat: int, hard: bool) -> void:
	for k in v.size():
		v[k] = xf * v[k]
	var mid := Vector3.ZERO
	for p in v:
		mid += p
	mid /= v.size()
	var vol := 0.0
	for k in range(0, idx.size(), 3):
		vol += (v[idx[k]] - mid).dot((v[idx[k + 1]] - mid).cross(v[idx[k + 2]] - mid))
	if vol > 0.0:  # Godot's front faces run clockwise
		for k in range(0, idx.size(), 3):
			var t := idx[k + 1]
			idx[k + 1] = idx[k + 2]
			idx[k + 2] = t
	var n := PackedVector3Array()
	n.resize(v.size())
	for k in range(0, idx.size(), 3):
		var a := idx[k]
		var b := idx[k + 1]
		var d := idx[k + 2]
		var f := (v[d] - v[a]).cross(v[b] - v[a])
		if hard:
			f = f.normalized()
		n[a] += f
		n[b] += f
		n[d] += f
	for k in n.size():
		n[k] = n[k].normalized()
	var base := _v.size()
	if not hard:
		_v.append_array(v)
		_n.append_array(n)
		for q in n:
			_line.append(q * line)
		_c.append_array(c)
		for k in v.size():
			_m.append(mat)
		for k in idx:
			_i.append(base + k)
		return
	for k in range(0, idx.size(), 3):
		var f := (v[idx[k + 2]] - v[idx[k]]).cross(v[idx[k + 1]] - v[idx[k]]).normalized()
		for j in 3:
			var q := idx[k + j]
			_i.append(_v.size())
			_v.append(v[q])
			_n.append(f)
			_line.append(n[q] * line)
			_c.append(c[q])
			_m.append(mat)


static func _col(c: Variant, u: float, v: float, flow: float) -> Color:
	var out: Color = c.call(u, v) if c is Callable else c
	out.a = flow
	return out


## A grid of points f(u, v), closed around u.
func grid(f: Callable, nu: int, nv: int, color: Variant, mat := CLOTH, flow := 0.0, hard := false) -> void:
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	for j in nv + 1:
		var fv := float(j) / nv
		for i in nu:
			var fu := float(i) / nu
			v.append(f.call(fu, fv))
			c.append(_col(color, fu, fv, flow * fv * fv))
	for j in nv:
		for i in nu:
			var i2 := (i + 1) % nu
			idx.append_array([j * nu + i, j * nu + i2, (j + 1) * nu + i, j * nu + i2, (j + 1) * nu + i2, (j + 1) * nu + i])
	_add(v, c, idx, mat, hard)


func ball(at: Vector3, size: Vector3, color: Variant, mat := CLOTH, rot := Vector3.ZERO, detail := 12) -> void:
	var b := Basis.from_euler(rot)
	grid(func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var e := v * PI
		return at + b * (Vector3(sin(a) * sin(e), cos(e), cos(a) * sin(e)) * size * 0.5), detail, maxi(6, detail / 2 + 1), color, mat)


## Round shape along the y axis. profile = [Vector2(radius, y), ...] from top to bottom; folds makes pleats that grow downwards.
func lathe(profile: Array, squash: Vector2, color: Variant, mat := CLOTH, folds := 0, fold_amp := 0.0, flow := 0.0, detail := 18) -> void:
	var pts := [Vector2(0.0, profile[0].y)] + profile + [Vector2(0.0, profile[-1].y)]
	var last := pts.size() - 1
	grid(func(u: float, v: float) -> Vector3:
		var p: Vector2 = pts[roundi(v * last)]
		var a := u * TAU
		var r := p.x * (1.0 + sin(a * folds) * fold_amp * v)
		return Vector3(sin(a) * r * squash.x, p.y, cos(a) * r * squash.y), detail, last, color, mat, flow)


static func _curve(p: Array, t: float) -> Vector3:
	var n := p.size() - 1
	var k := mini(int(t * n), n - 1)
	var a: Vector3 = p[k]
	var b: Vector3 = p[k + 1]
	return a.cubic_interpolate(b, p[k - 1] if k > 0 else a * 2.0 - b, p[k + 2] if k + 2 <= n else b * 2.0 - a, t * n - k)


static func _mix(r: Array, t: float) -> float:
	var n := r.size() - 1
	var k := mini(int(t * n), n - 1)
	return lerpf(r[k], r[k + 1], t * n - k)


## A bent tube through some points. radii are spread evenly along it; flat < 1 presses it flat against "out".
func tube(points: Array, radii: Array, color: Variant, mat := CLOTH, flow := 0.0, flat := 1.0, out := Vector3.ZERO, sides := 8, steps := 0) -> void:
	if steps == 0:
		steps = maxi(3, (points.size() - 1) * 3)
	# closed ends: the first and last ring shrink to a point
	grid(func(u: float, v: float) -> Vector3:
		var t := clampf((v * (steps + 2) - 1.0) / steps, 0.0, 1.0)
		var at := _curve(points, t)
		var dir := (_curve(points, minf(t + 0.02, 1.0)) - _curve(points, maxf(t - 0.02, 0.0))).normalized()
		var o := out - dir * out.dot(dir)
		if o.length() < 0.05:
			o = dir.cross(Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.UP)
		o = o.normalized()
		var side := dir.cross(o)
		var r := _mix(radii, t)
		if v < 0.001 or v > 0.999:
			return at + dir * r * 0.35 * (-1.0 if v < 0.5 else 1.0)
		return at + (side * sin(u * TAU) + o * cos(u * TAU) * flat) * r, sides, steps + 2, color, mat, flow)


## Thin cloth: f(u, v) with v running down. The inside is darker. closed = goes all the way around (skirts).
func cloth(f: Callable, nu: int, nv: int, color: Variant, flow := 0.0, closed := false, thick := 0.012, mat := CLOTH) -> void:
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var cols := nu if closed else nu + 1
	for side in 2:
		for j in nv + 1:
			for i in cols:
				var fu := float(i) / nu
				var fv := float(j) / nv
				var p: Vector3 = f.call(fu, fv)
				if side == 1:
					var du: Vector3 = f.call(fu + 0.01, fv) - f.call(fu - 0.01, fv)
					var dv: Vector3 = f.call(fu, minf(fv + 0.01, 1.0)) - f.call(fu, maxf(fv - 0.01, 0.0))
					p += du.cross(dv).normalized() * thick
				v.append(p)
				var k := _col(color, fu, fv, flow * fv * fv)
				if side == 1:
					k = Color(k.r * 0.62, k.g * 0.62, k.b * 0.66, k.a)
				c.append(k)
	var off := cols * (nv + 1)
	for j in nv:
		for i in nu:
			var a := j * cols + i
			var b := j * cols + (i + 1) % cols
			var d := a + cols
			var e := b + cols
			idx.append_array([a, b, d, b, e, d])
			idx.append_array([off + a, off + d, off + b, off + b, off + d, off + e])
	# seams around the border
	for i in nu:
		for j: int in [0, nv]:
			var a := j * cols + i
			var b := j * cols + (i + 1) % cols
			if j == 0:
				idx.append_array([a, off + a, b, b, off + a, off + b])
			else:
				idx.append_array([a, b, off + a, b, off + b, off + a])
	if not closed:
		for j in nv:
			for i: int in [0, nu]:
				var a := j * cols + i
				var d := a + cols
				if i == 0:
					idx.append_array([a, d, off + a, d, off + d, off + a])
				else:
					idx.append_array([a, off + a, d, d, off + a, off + d])
	_add(v, c, idx, mat, false)


## Flat shape cut out of a board: points in the x/y plane, thickness along z.
func plate(poly: Array, thick: float, color: Variant, mat := CLOTH) -> void:
	var pts := PackedVector2Array(poly)
	var tri := Geometry2D.triangulate_polygon(pts)
	var n := pts.size()
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	for z: float in [thick * 0.5, -thick * 0.5]:
		for p in pts:
			v.append(Vector3(p.x, p.y, z))
			c.append(_col(color, p.x, p.y, 0.0))
	for k in range(0, tri.size(), 3):
		idx.append_array([tri[k], tri[k + 1], tri[k + 2], n + tri[k], n + tri[k + 2], n + tri[k + 1]])
	# side walls, wound to match the front
	var ccw := not Geometry2D.is_polygon_clockwise(pts)
	var a0 := pts[tri[0]]
	var front_ccw := (pts[tri[1]] - a0).cross(pts[tri[2]] - a0) > 0.0
	for k in n:
		var a := k if ccw == front_ccw else (k + 1) % n
		var b := (k + 1) % n if ccw == front_ccw else k
		idx.append_array([a, n + a, b, b, n + a, n + b])
	_add(v, c, idx, mat, true)


func box(at: Vector3, size: Vector3, color: Variant, mat := CLOTH, rot := Vector3.ZERO) -> void:
	var keep := xf
	xf = xf * Transform3D(Basis.from_euler(rot), at)
	var h := size * 0.5
	plate([Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)], size.z, color, mat)
	xf = keep


## Flat ring or band around the y axis (belts, trims, headbands).
func ring(at: Vector3, r: Vector2, height: float, thick: float, color: Variant, mat := CLOTH, rot := Vector3.ZERO) -> void:
	var b := Basis.from_euler(rot)
	grid(func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var k: Vector2 = [Vector2(0, 0.5), Vector2(1, 0.35), Vector2(1, -0.35), Vector2(0, -0.5), Vector2(0, 0.5)][roundi(v * 4)]
		return at + b * Vector3(sin(a) * (r.x + k.x * thick), k.y * height, cos(a) * (r.y + k.x * thick)), 20, 4, color, mat)
