extends RefCounted
## Gold through a blue edge. Spray spirals off the heels. The floor carries a
## silver reflection and the same branching spark the two wizards can use.
const Blade := preload("res://scripts/duel/pairs/searing_art.gd")
const WATER := Color("1981c6")
const DEEP := Color("193a5c")
const FOAM := Color("b4efff")
const ARC := Color("ddcaff")
const UP := Vector3.UP


static func flying(t: float, speed: float, turn: float, half_m: float) -> Array:
	var out := Blade.flying(t, speed, turn, half_m)
	_wet_edge(out)
	for i in 16:
		var u := fposmod(t * 3.0 + i / 16.0, 1.0)
		var angle := t * 28.0 - u * 8.0
		var radius := half_m * (0.68 + 1.82 * u)
		var p := Vector3(cos(angle) * radius, sin(angle) * radius - u * u * 0.6, 0.92 * u)
		out.append(VoxelShape.cube(p, 0.052 * (1.0 - u), FOAM if i % 3 == 0 else WATER, 0.45, 1.0, 1.0))
	return out


static func _wet_edge(out: Array) -> void:
	for row: Array in out:
		var color: Color = row[2]
		if color == Blade.GOLD:
			continue
		row[2] = WATER.lerp(FOAM, clampf((color.g - 0.48) * 2.3, 0.0, 1.0)) if color.g > 0.4 else DEEP
		row[3] = float(row[3]) * 0.55
		row[5] = 1.0


## A travelling crest curls forward over the actual cutting line.
## Follow each active post separately so a broken span cannot reappear.
static func _surge(c: Node, out: Array) -> void:
	var dir: Vector3 = c.flat_aim()
	var across := dir.cross(UP)
	var t: float = c.age
	for i in c.posts.size():
		var foot: Vector3 = c.posts[i]
		for reed in 4:
			var origin := foot + across * (reed - 1.5) * 0.158
			var phase: float = t * 5.7 + (i * 4 + reed) * 0.4
			var curl := 0.5 + 0.5 * sin(phase)
			var high := float(c.cfg.wall_high_m) * (0.57 + 0.38 * curl)
			for k in 13:
				var u := k / 12.0
				var bow := 0.32 * sin(u * 4.1) + 0.05 * sin(phase + u * 4.0)
				var p := origin - dir * bow + UP * high * (u + 0.04)
				var line := pow(maxf(0.0, cos(phase * 1.8 - u * 12.0)), 8.0)
				var ink := DEEP.lerp(WATER, 0.27 + 0.62 * u)
				if k >= 11:
					ink = FOAM if k == 12 else WATER.lerp(FOAM, 0.6)
				out.append(VoxelShape.cube(p, 0.173, ink.lerp(FOAM, line * 0.44), u * 0.54, 1.0, 1.0))
			for k in 4:
				var v := fposmod(t * 2.25 + k * 0.25 + i * 0.19, 1.0)
				var spray := origin + dir * (0.26 + 0.29 * v) + UP * (high + 0.11 + v * (0.48 - 1.08 * v))
				out.append(VoxelShape.cube(spray, 0.096 - 0.053 * v, FOAM if k % 2 else Blade.GOLD, 0.83))


static func paint(c: Node, out: Array) -> void:
	Blade.paint(c, out, false)
	_wet_edge(out)
	_surge(c, out)
	var t: float = c.age
	var life := float(c.cfg.wet_s)
	for k: Vector2i in c.trail.cells:
		var cell: Dictionary = c.trail.cells[k]
		var n := int(cell.n)
		var p: Vector3 = c.trail.place(k)
		var fade := clampf((life - float(cell.t)) * 2.0, 0.0, 1.0)
		var glint := pow(maxf(0.0, sin(t * 4.0 - p.x * 2.0 - p.z * 3.3 + (n % 11) * 0.08)), 12.0)
		var color := DEEP.lerp(WATER, 0.12 + 0.29 * glint + float(n % 6) * 0.027)
		out.append(VoxelShape.cube(p - UP * 0.089, 0.205 * fade, color, 0.04, 1.0, 1.0))
		if n % 3 == 0 or glint > 0.64:
			var glimmer := p + Vector3(0.015 * (n % 5 - 2), 0.013, 0.04)
			out.append(VoxelShape.cube(glimmer, 0.036 * fade, WATER.lerp(FOAM, 0.42 + 0.56 * glint), 0.5 * glint, 1.0, 1.0))
		if float(cell.t) < 0.23 and n % 2 == 0:
			var droplet := p + UP * (0.06 + 0.13 * sin(float(cell.t) * 13.6))
			out.append(VoxelShape.cube(droplet, 0.048, FOAM, 0.36, 1.0, 0.8))
		if c.path.has(k):
			var pass_t := t - float(c.flash_at) - float(c.path[k]) / float(c.cfg.arc_mps)
			var pulse := clampf(1.0 - absf(pass_t - 0.055) / 0.095, 0.0, 1.0)
			if pulse > 0.0:
				out.append(VoxelShape.cube(p + UP * 0.09, 0.113 * pulse, ARC, pulse * 3.6))
				out.append(VoxelShape.cube(p + UP * (0.16 + 0.04 * (n % 4)), 0.055 * pulse, FOAM, pulse * 4.2))
