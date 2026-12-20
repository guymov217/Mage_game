class_name WardFx
extends Node3D
## The Ward's look (bible 6.5; DESIGN "הגנה והתחמקות": a pane of light in front of the camera, durability 100): a curved
## pane of square light tiles (M cubes on a 0.1 m grid) in pale warm white, never a school colour, never a bubble or a
## hexagon, with a brighter 1-tile frame. Hold: one row of tiles brightens and travels down every 0.8 s (stepped). Hit: a
## ripple of tile brightness expands from the hit at 6 m/s, the tiles at the hit flash the attacker's colour for 4 frames.
## Below 66% white cracks run along tile edges from the hits; below 33% cracked tiles flicker and some drop out. Break:
## the pane shatters into its tiles, which fly forward and fall, spinning, for 0.6 s.
## Local frame: the pane faces -Z (toward what comes at its owner), centred on its node.

var durability := 100.0
var tiles: Array = []              # {pos: Vector3, i, j, frame: bool, gone: bool, crack: bool}
var hits: Array = []               # {at: Vector3 (local), t, color}
var t := 0.0
var broken := false
var _shape: VoxelShape
var _frame := -1
var _tile := 0.1
var _color := Color(0.95, 0.92, 0.82)
var _energy := 0.25
var _cols := 11
var _rows := 13
var _look: Dictionary = {}
var _shatter: VoxelEmitter = null
var _stage := 0


func _init() -> void:
	name = "Ward"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # (drawn per rendered frame, not per physics tick)
	_tile = VfxData.f("vfx.ward.tile_m")
	_color = VfxData.col("vfx.ward.color")
	_energy = VfxData.f("vfx.ward.energy")
	_look = VfxData.dict("vfx.ward.look")
	var sz: Array = VfxData.arr("vfx.ward.size_m")
	_cols = int(round(float(sz[0]) / _tile))
	_rows = int(round(float(sz[1]) / _tile))
	var arc := deg_to_rad(VfxData.f("vfx.ward.curve_deg"))
	var radius := float(sz[0]) / arc
	for j in _rows:
		for i in _cols:
			var a := (float(i) - float(_cols - 1) * 0.5) / float(_cols) * arc
			var p := Vector3(sin(a) * radius, (float(j) - float(_rows - 1) * 0.5) * _tile, -(cos(a) * radius - radius))
			var fr := i == 0 or j == 0 or i == _cols - 1 or j == _rows - 1
			tiles.append({"pos": p, "i": i, "j": j, "frame": fr, "gone": false, "crack": false})
	_shape = VoxelShape.new()
	add_child(_shape)
	_rebuild()


## A spell hits the pane at `world_at` (its school's colour flashes there), taking `J` N s off its durability.
func hit(world_at: Vector3, school_color: Color, J: float) -> void:
	if broken:
		return
	var local := to_local(world_at) if is_inside_tree() else world_at - position
	hits.append({"at": local, "t": t, "color": school_color})
	durability = maxf(0.0, durability - J)
	var crack_at: Array = VfxData.arr("vfx.ward.crack_at")
	if durability < float(crack_at[0]) * 100.0:
		# white cracks along tile edges, from the hit outward (stepped)
		var r := RandomNumberGenerator.new()
		r.seed = VfxSeed.fnv("ward|%d" % hits.size())
		var reach: Array = _look.crack_reach_tiles
		var n := r.randi_range(int(reach[0]), int(reach[1]))
		for tl: Dictionary in tiles:
			var d := (tl.pos as Vector3).distance_to(local)
			if d < _tile * float(n) and r.randf() < float(_look.crack_chance):
				tl.crack = true
	if durability < float(crack_at[1]) * 100.0:
		for tl: Dictionary in tiles:
			if tl.crack and not tl.frame and VfxSeed.fnv("drop|%d|%d" % [tl.i, tl.j]) % int(_look.drop_every) == 0:
				tl.gone = true
	if durability <= 0.0:
		_break()


## The duel's durability stages persist across hits, and heal as its
## owner restores the lowered pane. Branches step along the tile grid.
func crack(stage: int) -> void:
	if _stage == stage or broken:
		return
	_stage = stage
	for tl: Dictionary in tiles:
		if stage == 0:
			tl.crack = false
			tl.gone = false
			continue
		var x := int(tl.i) - int(_cols / 2.0)
		var y := int(tl.j) - int(_rows / 2.0)
		if absi(x) == absi(y) and (x >= 0 or stage >= 2) and (y >= 0 or stage >= 3):
			tl.crack = true
	_rebuild()


func _break() -> void:
	broken = true
	var sh := VfxData.dict("vfx.ward.shatter")
	var sp: Array = sh.speed
	var spin: Array = sh.spin
	_shatter = VoxelEmitter.make({"amount": tiles.size(), "life": VfxData.f("vfx.ward.break_s"), "shape": 2,
		"extents": Vector3(float(_cols) * _tile * 0.5, float(_rows) * _tile * 0.5, _tile * 0.2), "direction": Vector3(0, 0, -1),
		"spread": float(sh.spread_deg), "speed": Vector2(float(sp[0]), float(sp[1])), "gravity": Vector3(0, float(sh.gravity), 0),
		"colors": [_color], "energy": float(sh.energy), "mix": Vector3(0, 1, 0), "spin": Vector2(float(spin[0]), float(spin[1])),
		"fade_start": float(sh.fade_start)}, VfxSeed.of(7, "ward_break"))
	add_child(_shatter)
	_shatter.fire()
	_shape.visible = false


func step(dt: float) -> void:
	t += dt
	if _shatter != null:
		_shatter.step(dt)
		if _shatter.finished():
			remove_child(_shatter)
			_shatter.free()
			_shatter = null
	var fr := int(floorf(t * VfxData.f("vfx.texture_step_hz")))
	if fr != _frame:
		_frame = fr
		_rebuild()


func _rebuild() -> void:
	var cubes := []
	var shimmer_row := _rows - 1 - int(floorf(fposmod(t, VfxData.f("vfx.ward.shimmer_s")) / VfxData.f("vfx.ward.shimmer_s") * float(_rows)))
	var low := durability < float(VfxData.arr("vfx.ward.crack_at")[1]) * 100.0
	var hit_s := float(VfxData.i("vfx.ward.hit_frames")) / VfxData.f("vfx.fps_ref")
	var rip := VfxData.f("vfx.ward.ripple_mps")
	for tl: Dictionary in tiles:
		if tl.gone:
			continue
		var c := _color
		var e := _energy * (float(_look.frame_energy) if tl.frame else 1.0)
		if int(tl.j) == shimmer_row:
			e *= float(_look.shimmer_energy)
		for h: Dictionary in hits:
			var age := t - float(h.t)
			var d := (tl.pos as Vector3).distance_to(h.at)
			if age < hit_s and d < _tile * float(_look.hit_radius_tiles):
				c = h.color
				e = float(_look.hit_energy)
			var front := rip * age
			var rs := float(_look.ripple_s)
			if absf(d - front) < _tile * float(_look.ripple_width_tiles) and age < rs:
				e = maxf(e, float(_look.ripple_energy) * (1.0 - age / rs))
		if tl.crack:
			c = Color(1, 1, 1)
			e = maxf(e, float(_look.crack_energy))
			if low and (_frame + int(tl.i)) % int(_look.flicker_every) == 0:
				e *= float(_look.flicker_low)
		cubes.append(VoxelShape.cube(tl.pos, _tile * float(_look.tile_fill), c, e, 0.0))
	_shape.set_cubes(cubes)
	_shape.set_fade(1.0, 1.0)
