class_name RaiseFx
extends SpellFx
## The RAISE form (bible 4.6; data/endings.json "raise": "rises from the ground at the locked point"; reversed = Pit) for
## every MVP school, on the toolkit's layers. Beats (60 fps frames, data/vfx_raise.json raise.frames):
##   charge   the orb at the wand (3.2, SpellFx's own)
##   release  N: the pinpoint, the school's release, the kick; the orb dives to the point (8 frames, as the Rune's)
##   disc     the strike: a ground disc of the school's decal spreads ring by ring (0.3 s), the floor chips, the decal
##   rise     the thing rises one voxel row at a time with dust (spell.raise_speed_mps): solid things (earth, ice,
##            telekinesis) push up out of the floor cap or tip first; fluids (fire, water, air) grow up from it
##              earth  a stone pillar: dark blocks in courses, recessed dark joints, glowing seams in the cracks, a cap
##                     with two crossing seams, the floor heaved round its foot
##              water  a spout column: the dark heavy body (shaded, wet sheen), lit bands rising, a white crest crown
##                     that spills ballistic drops, a foam ring at its foot
##              fire   a column of tongues: white-hot only at the foot, orange body, dark-edged tips, smoke and embers
##                     off its top, heat haze above a great one
##              air    an updraft: a twin spiral of thin dashed lines and rising pressure rings, mostly empty, the floor's
##                     dust drawn in and lifted, a refraction tube
##              ice    a spire: hexagonal two-tone facets, hard dark ridges, star glints, spikes and rime at its foot
##              tk     the lifted slab: the floor itself (its own stone) torn out and lifted smoothly (telekinesis is
##                     smooth, never stepped), a violet rim underneath, a dark socket below, stones hanging under it
##   hold     the school's idle (seams breathe, bands rise, tongues flicker, the spiral turns, glints hang, the slab bobs)
##   end      never a fade-out pop: the pillar sinks back row by row (its seams flash once), the spout collapses into a
##            splash and a puddle, the fire burns down into smoke, the updraft unwinds into expanding rings, the spire
##            cracks with white lines and shatters into crisp shards, the slab drops back into its socket with a thump
## Reversed (the Pit): the disc cracks, the floor inside it sinks row by row (the plug is the floor's own stone; PitFloor
## hides the floor art inside a stepped disc), the well's wall shows darker with depth, a seam of the school's core rings
## the rim, grit trickles in; at the end the floor rises back level and the floor art takes over on the same frame.
## The lab (and P3-2) reads top_y / pit_depth to move the physics (a kinematic column under the dummy, the pit's floor);
## the effect never moves physics itself. Played through RaiseFx.play(director, opts): opts as VfxDirector.play, plus
## "reversed" (bool) and "floor_nodes" (the floor art the Pit hides). The Rising is cover in the game: P3-2 hands the
## risen stone pillar and ice spire to a Breakable (bible 6.11: earth and ice walls are Breakable meshes).

var reversed := false
var height := 1.8                  # the risen thing's height (the Pit: its depth)
var radius := 0.5                  # its radius (the Pit: the hole's)
var row_m := 0.1
var rows_total := 18
var strike_f := 0
var rise_f := 0
var top_f := 0
var hold_end_f := 0
var end_done_f := 0
var floor_nodes: Array = []
var floor_cols: Array = []
var top_y := 0.0                   # the top of the risen thing now (m above the floor); 0 before and after
var pit_depth := 0.0               # the Pit: how far the floor has sunk now (m)
var at := Vector3.ZERO             # the point on the floor
var sh: Dictionary = {}            # the school's shape entry (raise.school.<school>)
var peak_voxels := 0               # measured: the most effect voxels (shapes + emitters) alive on one frame
var peak_emitters := 0
var peak_lights := 0
var cpu_us_max := 0                # measured: the most CPU time one frame's rebuild of the disc and column took (us)
var _col: VoxelShape = null
var _disc: VoxelShape = null
const Ground := preload("res://scripts/ordan/vfx/ground_signature.gd")
var relief: Ground
var _relief_step := -1
var _key := ""
var _disc_key := ""
var _pit: PitFloor = null
var _cracks: Array = []            # earth: per crack, the ring index per object row
var _slab_y := 0.0                 # telekinesis: the slab's lift now
var _dropped_f := -1               # telekinesis: the frame the slab came down
var _shattered := false            # ice

const SEAM_STEP_HZ := 0.5          # (the seams' breathing: one quantised cycle every 2 s, as the rune's wait: bible 4.5)


## Plays a Raise (or, with opts.reversed, a Pit) through `d`, exactly as VfxDirector.play plays the other forms.
static func play(d: VfxDirector, opts: Dictionary) -> RaiseFx:
	var fx := RaiseFx.new()
	var id_ := int(opts.get("id", d._next_id))
	d._next_id = maxi(d._next_id, id_) + 1
	fx.setup(d, id_, opts)
	d.add_child(fx)
	d.effects.append(fx)
	d.played += 1
	return fx


func setup(d: VfxDirector, id_: int, o: Dictionary) -> void:
	var oo := o.duplicate()
	oo["form"] = "raise"
	oo["surface"] = "floor"
	super.setup(d, id_, oo)
	name = "RaiseFx_%d" % id
	reversed = bool(o.get("reversed", false))
	var primary := String(o.get("spell_school", ""))
	var secondary := String(o.get("ground_payload", ""))
	if not reversed and Ground.valid(primary, secondary):
		relief = Ground.new(primary, secondary)
	floor_nodes = o.get("floor_nodes", [])
	sh = RaiseData.school(school)
	if school == "blades":
		sh = {"radius_k": 1.0}
	row_m = RaiseData.f("raise.row_m")
	var sr: Array = Tuning.arr("spell.size_radius")
	var sk := float(sr[size]) / float(sr[1])
	var foot := Tuning.f("spell.radius_m.raise") * sk * pow(charge, Tuning.f("spell.charge_radius_exp"))
	var pit: Dictionary = RaiseData.dict("raise.pit")
	var spd := Tuning.f("spell.raise_speed_mps") * float(sh.get("speed_k", 1.0))
	if reversed:
		radius = foot * float(pit.radius_k)
		height = float((pit.depth_m as Array)[size])
		spd = float(pit.sink_mps)
	else:
		radius = foot * float(sh.radius_k)
		height = RaiseData.at("raise.height_m", size)
		if school == "telekinesis":
			height = float(sh.lift_m) * sk
		elif school == "blades":
			height = Tuning.f("orbit.height_m")
	rows_total = maxi(1, int(round(height / row_m)))
	at = Vector3(to.x, d.floor_y, to.z)
	var fr: Dictionary = RaiseData.dict("raise.frames")
	strike_f = fire_f + int(fr.dive)
	rise_f = strike_f + int(fr.disc)
	top_f = rise_f + maxi(1, int(ceil(height / spd * FPS)))
	hold_end_f = top_f + int(RaiseData.f("raise.hold_s") * FPS)
	end_done_f = hold_end_f + int(fr.end)
	impact_f = rise_f
	if school == "earth" and not reversed:
		_cracks = _crack_paths(id, int(sh.cracks), rows_total, _ring_cells(radius, row_m).size())


# ------------------------------------------------------------------------------------------------ the beats

func _frame(k: int) -> void:
	_charge_frame(k)
	if k == fire_f:
		_release(false)
		phase = "travel"
		if _light > 0:
			director.lights.release(_light)     # (the orb's light on the hand goes with the orb)
			_light = -1
		_body = VoxelShape.new()
		_body.set_cubes(VoxelShape.body(school, orb_m, "orb", VfxSeed.rng(id, "dive"), pal))
		add_child(_body)
		var rb := FxRibbon.make(school, 0.08, id)
		add_child(rb)
		_ribbons = [rb]
	if k == strike_f:
		_strike()
	if k == rise_f:
		_rise()
	if k == top_f:
		_beat("hold")
		phase = "hold"
		var klass := FeelService.klass_of(J, {"charge": charge})
		director.feel.impact_near(klass, director.eye_pos().distance_to(at))
		if school == "earth" or reversed:
			_cue("impact_earth", at)
	if k == hold_end_f:
		_end_begin()
	if school == "telekinesis" and not reversed and _dropped_f < 0 and k > hold_end_f and _slab_y <= 0.0:
		_dropped_f = k
		_thump()
	if school == "ice" and not reversed and not _shattered and k == hold_end_f + int(sh.crack_frames):
		_shatter()
	if k == end_done_f:
		_end_done()


## The orb lands: the ground disc of the school's decal (bible 4.6, 0.3 s), the floor's chips, the decal itself.
func _strike() -> void:
	_beat("disc")
	_beat("impact")
	phase = "impact"
	director.governor.set_kind(id, "impact")
	if _body != null:
		_free(_body)
		_body = null
	for rb: FxRibbon in _ribbons:
		_part(rb, "fade", 0.2, {})
	_ribbons = []
	_cue("impact_floor", at)
	_disc = VoxelShape.new()
	_disc.name = "Disc"
	_disc.position = at
	add_child(_disc)
	if has_meta("party_spring"):
		relief = null  # Keep the spring's own timing and launch cue.
	if relief != null:
		for mm: MultiMesh in [_disc.multimesh, _disc.light.multimesh]:
			mm.instance_count = Ground.CAP
			mm.visible_instance_count = 0
	var pit: Dictionary = RaiseData.dict("raise.pit")
	floor_cols = PitFloor.floor_colors(floor_nodes, at, radius * 1.2, (pit.floor_fallback as Array).map(func(c: String) -> Color: return Color.html(c)))
	_spawn("surface.floor", "disc_chips", at + Vector3.UP * 0.02, Vector3.UP, mult * 0.5, "")
	var kind := "cracks" if reversed else String(VfxData.school(school, "decal"))
	var dk: Dictionary = VfxData.dict("vfx.decal.kinds")
	var dsz := float((dk.get(kind, {"size_m": 1.0}) as Dictionary).size_m)
	director.decals.place(kind, at, Vector3.UP, radius * 2.4 / maxf(dsz, 0.01), id)
	var li: Dictionary = VfxData.school(school, "light")
	if float(li.energy) > 0.0:
		director.lights.request("impact", pal.color(school, "light"), float(li.energy) * light_k, float(li.range), at + Vector3.UP * 0.3,
			{"flicker_hz": float(li.flicker_hz), "flicker_amp": float(li.flicker_amp)})


## The rise (or the Pit's sink) starts: the column, its dust, its streams, its light, its refraction; the physics hook.
func _rise() -> void:
	_beat("rise")
	phase = "rise"
	_col = VoxelShape.new()
	_col.name = "Pit" if reversed else "Column"
	_col.position = at
	if reversed or school in ["earth", "ice", "telekinesis", "water"]:
		_col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_col)
	_cue("wall_rise", at)
	var ext_k := radius / 0.6     # (the dust recipes are authored round a 0.6 m footprint)
	if reversed:
		_pit = PitFloor.new()
		_pit.cut(floor_nodes, at, radius, row_m)
		_spawn_raw("dust", "pit_dust", at + Vector3.UP * 0.02, Vector3.UP, mult * 0.7, "", ext_k)
		_spawn_raw("trickle", "pit_trickle", at + Vector3.UP * 0.02, Vector3.UP, mult, "", ext_k, true)
	else:
		_spawn_raw("dust", "rise_dust", at + Vector3.UP * 0.02, Vector3.UP, mult * (0.5 if school == "air" else 1.0), "", ext_k * 1.15)
		match school:
			"earth":
				_cue("impact_earth", at)
			"water":
				_spawn(school + ".impact", "spout_base", at + Vector3.UP * 0.05, Vector3.UP, mult * 0.5, "")
				_spawn_raw("crown", "crown", at, Vector3.DOWN, mult, "top", radius / 0.3, true)
			"fire":
				_spawn(school + ".tail", "column_top", at, Vector3.UP, mult, "top", true)
			"air":
				_spawn_raw("updraft", "updraft", at + Vector3.UP * 0.03, Vector3.UP, mult, "", ext_k, true)
			"ice":
				_spawn(school + ".impact", "spire_base", at + Vector3.UP * 0.05, Vector3.UP, mult * 0.35, "")
			"telekinesis":
				_spawn_raw("hang", "hang", at + Vector3.UP * 0.05, Vector3.UP, mult, "", radius / 0.45, true)
	var li: Dictionary = VfxData.school(school, "light")
	var lk: Dictionary = RaiseData.dict("raise.light")
	if float(li.energy) > 0.0:
		_light = director.lights.request("travel", pal.color(school, "light"), float(li.energy) * light_k * float(lk.mult), float(li.range),
			_light_pos(), {"flicker_hz": float(li.flicker_hz), "flicker_amp": float(li.flicker_amp)})
	if not reversed:
		if school == "air":
			_lens = FxDistort.make("heat", radius * 1.3, 0.0, Color(0, 0, 0, 0), director.low_graphics)
			add_child(_lens)
		elif school == "telekinesis":
			_lens = FxDistort.make("lens", radius * 0.9, 0.0, pal.color(school, "core"), director.low_graphics)
			add_child(_lens)
		elif school == "fire" and size == 2:
			_lens = FxDistort.make("heat", radius * 1.6, 0.0, Color(0, 0, 0, 0), director.low_graphics)
			add_child(_lens)
	if on_impact.is_valid():
		on_impact.call(self, at, Vector3.UP, J)


func _end_begin() -> void:
	_beat("end")
	phase = "tail"
	director.governor.set_kind(id, "tail")
	_stop_follow("top")
	for p: Dictionary in parts:
		if p.kind == "emitter" and not (p.node as VoxelEmitter).one_shot:
			var e: VoxelEmitter = p.node
			e.emitting = false
			e.span = e.age + e.lifetime
	if reversed:
		_cue("wall_rise", at)
		return
	match school:
		"earth":
			_spawn_raw("dust", "sink_dust", at + Vector3.UP * 0.02, Vector3.UP, mult * 0.8, "", radius / 0.6 * 1.15)
			_cue("wall_rise", at)
		"water":
			_spawn(school + ".impact", "collapse", at + Vector3.UP * 0.1, Vector3.UP, mult * 1.2, "")
			_spawn(school + ".tail", "collapse_drips", at + Vector3.UP * height * 0.5, Vector3.UP, mult, "")
			director.decals.place("wet", at, Vector3.UP, radius * 3.0 / float((VfxData.dict("vfx.decal.kinds").wet as Dictionary).size_m), id + 1)
			_cue("impact", at)
		"fire":
			_spawn(school + ".tail", "burn_down", at + Vector3.UP * height * 0.4, Vector3.UP, mult * 1.4, "")
		"air":
			for r in 3:
				var rs := VoxelShape.new()
				rs.set_cubes(VoxelShape.ring(1.0, int(sh.ring_n), float(VfxData.arr("vfx.voxel_m")[0]), pal.color("air", "body"), float(sh.e_ring), Vector3.BACK))
				add_child(rs)
				_part(rs, "ring", (14.0 + 4.0 * float(r)) / FPS, {"r0": radius, "r1": radius * (2.2 + 0.4 * float(r)), "at": at + Vector3.UP * (0.15 + height * 0.3 * float(r)), "axis": Vector3.UP, "delay": float(r) * 3.0 / FPS})
		"ice":
			_cue("impact_ice", at + Vector3.UP * height * 0.5)
	if _lens != null and is_instance_valid(_lens):
		_lens.t = 0.0
		_lens.life = float(RaiseData.dict("raise.frames").end) / FPS
		_part(_lens, "distort", _lens.life, {})
		_lens = null


func _end_done() -> void:
	_beat("done")
	if _pit != null:
		_pit.restore()
		_pit = null
	if _col != null:
		_free(_col)
		_col = null
	top_y = 0.0
	pit_depth = 0.0
	if _light > 0:
		director.lights.release(_light)
		_light = -1
	if _disc != null:
		_part(_disc, "fade", float(RaiseData.dict("raise.frames").linger) / FPS * 0.5, {})
		_disc = null
	end_f = end_done_f + int(RaiseData.dict("raise.frames").linger)


## The telekinesis slab comes down into its socket: the thump (dust ring, chips, a ripple, the sound).
func _thump() -> void:
	_spawn_raw("dust", "thump", at + Vector3.UP * 0.02, Vector3.UP, mult, "", radius / 0.6 * 1.2)
	var rs := VoxelShape.new()
	rs.set_cubes(VoxelShape.release_ring("telekinesis", 1.0, pal))
	add_child(rs)
	_part(rs, "ring", 18.0 / FPS, {"r0": radius, "r1": radius + VfxData.f("vfx.distort.ripple_speed_mps") * 18.0 / FPS, "at": at + Vector3.UP * 0.03, "axis": Vector3.UP})
	_cue("impact_earth", at)
	director.feel.impact_near(FeelService.klass_of(J * 0.5), director.eye_pos().distance_to(at))


## The ice spire breaks (after its crack lines): crisp shards from along its height, the shatter sound.
func _shatter() -> void:
	_shattered = true
	_spawn(school + ".impact", "shatter", at + Vector3.UP * height * 0.35, Vector3.UP, mult * 1.3, "")
	_cue("impact_ice", at + Vector3.UP * height * 0.5)
	if _col != null:
		_free(_col)
		_col = null


# ------------------------------------------------------------------------------------------------ every render frame

func _continuous(dt: float, eye: Vector3) -> void:
	super._continuous(dt, eye)
	var ff := t * FPS
	if _body != null:
		var u := clampf((ff - float(fire_f)) / float(strike_f - fire_f), 0.0, 1.0)
		_body.position = orb_pos().lerp(at, u * u)
		for rb: FxRibbon in _ribbons:
			rb.push(_body.position, t)
			rb.rebuild(eye)
	var us := Time.get_ticks_usec()
	_update_disc(ff)
	_update_column(ff)
	cpu_us_max = maxi(cpu_us_max, Time.get_ticks_usec() - us)
	_follow("top", at + Vector3.UP * top_y)
	if _lens != null and is_instance_valid(_lens):
		_lens.position = at + Vector3.UP * (top_y * 0.5 if school != "telekinesis" else maxf(top_y - row_m * 3.0, 0.1))
	if _light > 0:
		director.lights.move(_light, _light_pos())
	_measure()


func _light_pos() -> Vector3:
	var lk: Dictionary = RaiseData.dict("raise.light")
	if reversed:
		return at + Vector3.UP * 0.2
	return at + Vector3.UP * maxf(top_y * float(lk.up_k), 0.2) + Vector3.UP * 0.05


func _measure() -> void:
	var nv := 0
	var ne := 0
	for n: Variant in [_col, _disc]:
		if n != null and is_instance_valid(n):
			nv += (n as VoxelShape).count
	for p: Dictionary in parts:
		if p.node is VoxelEmitter:
			ne += 1
			nv += (p.node as VoxelEmitter).voxels
		elif p.node is VoxelShape and is_instance_valid(p.node):
			nv += (p.node as VoxelShape).count
	peak_voxels = maxi(peak_voxels, nv)
	peak_emitters = maxi(peak_emitters, ne)
	peak_lights = maxi(peak_lights, director.lights.active())


func _quant(x: float, levels: int) -> float:
	return floorf(clampf(x, 0.0, 1.0) * float(levels - 1) + 0.5) / float(levels - 1)


## The ground disc: it spreads ring by ring over the disc beat, then stays under the column at a lower energy.
func _update_disc(ff: float) -> void:
	if _disc == null:
		return
	var disc_f := float(rise_f - strike_f)
	var u := clampf((ff - float(strike_f)) / disc_f, 0.0, 1.0)
	var vm: Array = VfxData.arr("vfx.voxel_m")
	var v := float(vm[1])
	var rings := maxi(1, int(ceil(radius * 1.15 / v)))
	var n := int(ceil(u * float(rings)))
	var shrink := 1.0
	if ff >= float(hold_end_f):
		shrink = 1.0 - clampf((ff - float(hold_end_f)) / float(end_done_f - hold_end_f), 0.0, 1.0)
	if relief != null:
		_footing(ff, u, shrink)
		return
	# (the Pit: once the floor goes down, nothing of the disc is drawn over the hole)
	var hole := radius + v if reversed and ff >= float(rise_f) else 0.0
	var key := "%d|%.2f|%.2f" % [n, shrink, hole]
	if key != _disc_key:
		_disc_key = key
		_disc.set_cubes(disc_cubes(school, reversed, n, rings, v, VfxSeed.of(id, "disc"), pal, shrink, hole))
	var e := 1.0 if ff < float(rise_f) else 0.55
	if ff >= float(hold_end_f):
		e *= shrink
	_disc.set_fade(1.0, e * dim)


## The outer footing rises at the live column radius. It never obscures
## the open pit. Two fixed buffers replace rebuilding its disc mesh.
func _footing(ff: float, u: float, shrink: float) -> void:
	var step := floori(ff) if u < 1.0 or shrink < 1.0 else floori(ff * 0.25)
	if step != _relief_step:
		_relief_step = step
		_disc.matter_count = 0
		_disc.light_count = 0
		var reach := radius * smoothstep(0.0, 0.8, u)
		relief.draw(_footing_block, reach, size, ff / FPS, u * shrink, 0.0, 0.0, 1.0, true, director.low_graphics)
		_disc.multimesh.visible_instance_count = _disc.matter_count
		_disc.light.multimesh.visible_instance_count = _disc.light_count
		_disc.count = _disc.matter_count + _disc.light_count
	_disc.set_fade(1.0, dim * shrink)


func _footing_block(p: Vector3, axis: Basis, c: Color, e: float) -> void:
	var lit := e > 0.0
	var mm := _disc.light.multimesh if lit else _disc.multimesh
	var index := _disc.light_count if lit else _disc.matter_count
	mm.set_instance_transform(index, Transform3D(axis, p))
	mm.set_instance_color(index, c)
	mm.set_instance_custom_data(index, Color(e, 0.0 if lit else 1.0, 0.4, 0.0))
	if lit:
		_disc.light_count += 1
	else:
		_disc.matter_count += 1


func _update_column(ff: float) -> void:
	if _col == null:
		return
	var step := int(floorf(t * VfxData.f("vfx.texture_step_hz")))
	var rise_u := clampf((ff - float(rise_f)) / float(top_f - rise_f), 0.0, 1.0)
	var end_u := clampf((ff - float(hold_end_f)) / float(end_done_f - hold_end_f), 0.0, 1.0)
	var rows := int(floorf(rise_u * float(rows_total) + 0.0001))
	var energy := 1.0
	var q := {"school": school, "rows_total": rows_total, "v": row_m, "r": radius, "step": step, "t": t, "seed": VfxSeed.of(id, "column"),
		"end_u": end_u, "cols": floor_cols, "sh": sh, "cracks": _cracks}
	if reversed:
		var sunk := rows
		if end_u > 0.0:
			sunk = int(ceil(float(rows_total) * (1.0 - end_u) - 0.0001))
		pit_depth = float(sunk) * row_m
		var pit: Dictionary = RaiseData.dict("raise.pit")
		var br: Array = pit.breathe
		energy = lerpf(float(br[0]), float(br[1]), _quant(0.5 + 0.5 * sin(TAU * SEAM_STEP_HZ * t), VfxData.i("vfx.orb.pulse_levels"))) * (1.0 - end_u)
		if ff < float(top_f):
			energy = 1.0
		q["rows"] = sunk
		var key := "pit|%d|%.2f" % [sunk, end_u]
		if key != _key:
			_key = key
			_col.set_cubes(pit_cubes(q, pal))
		_col.set_fade(1.0, energy * dim)
		return
	match school:
		"blades":
			if _key.is_empty():
				_key = "blade"
				_col.set_cubes(VoxelShape.body("blades", body_m, "travel", VfxSeed.rng(id, "edge", 0), pal))
			top_y = height * rise_u
			if ff <= float(top_f):
				_col.position = at + Vector3.UP * top_y
			_col.set_fade(1.0 - end_u, dim)
			return
		"telekinesis":
			var lift := height * (1.0 - pow(1.0 - rise_u, 3.0))
			if ff >= float(top_f):
				lift = height + float(sh.bob_m) * sin(TAU * float(sh.bob_hz) * (ff - float(top_f)) / FPS)
			if ff >= float(hold_end_f):
				# (it hangs, then drops: telekinesis lets go, the slab falls under gravity into its socket)
				var ts := (ff - float(hold_end_f)) / FPS
				lift = maxf(height + float(sh.drop_g) * 0.5 * ts * ts, -float(int(sh.slab_rows)) * row_m - 0.01)
			_slab_y = lift
			top_y = maxf(lift, 0.0) + float(int(sh.slab_rows)) * row_m
			var key := "tk|%d" % (1 if lift > 0.0 else 0)
			if key != _key:
				_key = key
				_col.set_cubes(slab_cubes(q, pal))
			_col.position = at + Vector3.UP * lift
			_col.set_fade(1.0, dim)
			return
		"earth":
			if end_u > 0.0:
				rows = int(ceil(float(rows_total) * (1.0 - end_u) - 0.0001))
			var br: Array = sh.breathe
			energy = lerpf(float(br[0]), float(br[1]), _quant(0.5 + 0.5 * sin(TAU * SEAM_STEP_HZ * t), VfxData.i("vfx.orb.pulse_levels")))
			if ff < float(top_f):
				energy = 1.0
			if ff >= float(hold_end_f) and ff < float(hold_end_f + int(sh.flash_frames)):
				energy = float(sh.flash)
			elif ff >= float(hold_end_f):
				energy = lerpf(1.0, 0.0, end_u)
			q["rows"] = rows
			_set_col("earth|%d" % rows, q)
		"water":
			if end_u > 0.0:
				rows = int(ceil(float(rows_total) * (1.0 - end_u * end_u) - 0.0001))
			q["rows"] = rows
			_set_col("water|%d|%d" % [rows, step], q)
		"fire":
			q["rows"] = rows
			_set_col("fire|%d|%d|%.2f" % [rows, step, end_u], q)
		"air":
			q["rows"] = rows
			energy = 1.0 - end_u * end_u
			_set_col("air|%d|%.3f" % [rows, t], q)
		"ice":
			if _shattered:
				return
			q["rows"] = rows
			q["crack"] = end_u > 0.0
			_set_col("ice|%d|%s" % [rows, end_u > 0.0], q)
	top_y = float(int(q.get("rows", rows))) * row_m
	if school == "fire" and end_u > 0.0:
		top_y *= 1.0 - end_u
	_col.set_fade(1.0, energy * dim)


func _set_col(key: String, q: Dictionary) -> void:
	if key == _key:
		return
	_key = key
	if school == "ice":
		var cubes := column_cubes(q, pal)
		if int(q.rows) >= rows_total:
			cubes.append_array(_spire_spikes())
		_col.set_cubes(cubes)
		return
	_col.set_cubes(column_cubes(q, pal))


## The spikes and rime at the foot of the ice spire (SpellFx's impact spikes, pushed out to the spire's foot).
var _spikes: Array = []
func _spire_spikes() -> Array:
	if _spikes.is_empty():
		for c: Array in _ice_spikes(VfxSeed.rng(id, "spire_spikes")):
			var p: Vector3 = c[0]
			var d := Vector3(p.x, 0.0, p.z)
			d = d.normalized() if d.length() > 0.001 else Vector3.RIGHT
			var cc := c.duplicate()
			cc[0] = p + d * radius * 0.95
			_spikes.append(cc)
	return _spikes


## Spawns one of the form's own recipes (data/vfx_raise.json "raise.recipe.<key>"), its disc / ring footprint scaled by
## `ext_k`; a stream (`stream`) keeps emitting until the end beat stops it.
func _spawn_raw(key: String, beat: String, anchor: Vector3, fwd: Vector3, m: float, follow: String, ext_k := 1.0, stream := false) -> void:
	var sub := 0
	for raw: Dictionary in RaiseData.arr("raise.recipe." + key):
		var sp := FxRecipes.to_spec(raw, m, pal, school, desat)
		if sp.has("extents"):
			var ex: Vector3 = sp.extents
			sp["extents"] = Vector3(ex.x * ext_k, ex.y, ex.z * ext_k) if int(sp.get("shape", 0)) == 3 else Vector3(ex.x * ext_k, ex.y, ex.z)
		if stream and not bool(sp.get("one_shot", true)):
			sp["emit_s"] = 1000.0   # (until the end beat stops it)
		_spawn_spec(sp, beat, anchor, fwd, follow, sub)
		sub += 1


# ------------------------------------------------------------------------------------------------ the rasterisers

static var _ring_cache := {}


## The cells of a ring of radius `r` on the grid `v` (local XZ), stair-stepped (each cell snapped to the grid, no repeats),
## in order round the ring: [[Vector3 (y = 0), angle], ...].
static func _ring_cells(r: float, v: float) -> Array:
	var key := "%.3f|%.3f" % [r, v]
	if _ring_cache.has(key):
		return _ring_cache[key]
	var out := []
	var seen := {}
	var n := maxi(8, int(ceil(TAU * r / v * 1.5)))
	for i in n:
		var a := TAU * float(i) / float(n)
		var c := Vector3i(int(round(cos(a) * r / v)), 0, int(round(sin(a) * r / v)))
		if seen.has(c):
			continue
		seen[c] = true
		out.append([Vector3(float(c.x) * v, 0.0, float(c.z) * v), a])
	_ring_cache[key] = out
	return out


## The cells of a filled disc of radius `r` on the grid `v` (local XZ).
static func _disc_cells(r: float, v: float) -> Array:
	var out := []
	var n := int(ceil(r / v))
	for i in range(-n, n + 1):
		for k in range(-n, n + 1):
			var p := Vector3(float(i) * v, 0.0, float(k) * v)
			if Vector2(p.x, p.z).length() <= r:
				out.append(p)
	return out


static func _hf(a: int, b: int, c: int, s: int) -> float:
	return float(hash([a, b, c, s]) & 0xffff) / 65535.0


## Earth: the stepped crack paths up the pillar (a ring index per object row, moving at most one cell a row).
static func _crack_paths(seed_: int, n: int, rows: int, ring_n: int) -> Array:
	var out := []
	for q in n:
		var path := []
		var i := int(_hf(q, 0, 7, seed_) * float(ring_n)) + q * ring_n / maxi(n, 1)
		for j in rows:
			var w := _hf(q, j, 11, seed_)
			i += -1 if w < 0.3 else (1 if w > 0.7 else 0)
			path.append(posmod(i, ring_n))
		out.append(path)
	return out


## The ground disc of the school's decal (bible 4.6), `n` of its `rings` grown, as thin floor cells (each cube sunk so
## only its top shows, a few millimetres proud of the floor). Emissive marks per school; matter cells shrink with `shrink`.
static func disc_cubes(sc: String, rev: bool, n: int, rings: int, v: float, seed_: int, p: VfxPalette, shrink := 1.0, hole := 0.0) -> Array:
	var out := []
	var lift := 0.006
	var y := -v * 0.5 + lift
	var r_edge := float(n) * v
	for k in n:
		var rr := (float(k) + 0.5) * v
		var outer := k == n - 1
		if rr < hole:
			continue
		for c: Array in _ring_cells(rr, v):
			var pos: Vector3 = (c[0] as Vector3) + Vector3(0, y, 0)
			var a := float(c[1])
			var i := int(a * 100.0)
			var hsh := _hf(i, k, 3, seed_)
			if rev:
				# the Pit: a ring crack of the school's core where the floor will break, radial cracks inside
				var spoke := posmod(int(floorf(a / TAU * 9.0 + 0.5 * _hf(k, 0, 9, seed_))), 9) == 0 and hsh < 0.7
				if outer and hsh < 0.85:
					out.append(VoxelShape.cube(pos, v * 0.9, p.color(sc, "core"), 1.6, 0.0))
				elif spoke:
					out.append(VoxelShape.cube(pos, v * 0.8, p.color("earth", "core"), 1.0, 0.0))
				continue
			match sc:
				"blades":
					if outer and sin(3.0 * a) > 0.0:
						out.append(VoxelShape.cube(pos + Vector3.UP * v * 0.5, v * shrink, p.color(sc, "core"), 1.0, 0.0))
				"earth":
					var spoke := posmod(int(round(a / TAU * 7.0 + float(k) * 0.08 * (hsh - 0.5))), 7) == 0 and int(a / TAU * 70.0) % 10 < 2
					if spoke or (outer and hsh < 0.35):
						out.append(VoxelShape.cube(pos, v * 0.85, p.color("earth", "core"), 1.1, 0.0))
				"fire":
					if outer and hsh < 0.6:
						out.append(VoxelShape.cube(pos, v, p.color("fire", "edge") if hsh < 0.3 else p.color("fire", "body"), 1.4, 0.0))
					elif hsh < 0.12:
						out.append(VoxelShape.cube(pos, v * 0.6, p.color("fire", "accent"), 1.6, 0.0))
				"water":
					if outer and hsh < 0.75:
						out.append(VoxelShape.cube(pos, v, p.color("water", "core"), 1.5, 0.0))
					elif k == n / 2 and hsh < 0.6:
						out.append(VoxelShape.cube(pos, v * 0.8, p.color("water", "accent"), 0.6, 0.0))
					elif hsh < 0.5:
						out.append(VoxelShape.cube(pos, v * shrink, p.color("water", "body"), 0.0, 1.0, 1.0))
				"air":
					if outer and hsh < 0.7:
						out.append(VoxelShape.cube(pos + Vector3(0, v * 0.25, 0), v * shrink, p.color("air", "matter"), 0.0, 1.0))
					elif k == n - 2 and hsh < 0.35:
						out.append(VoxelShape.cube(pos, v * 0.5, p.color("air", "body"), 0.7, 0.0))
				"ice":
					var branch := absf(fmod(a / TAU * 6.0 + 0.5, 1.0) - 0.5) < 0.06 + 0.03 * float(k % 3)
					if branch:
						out.append(VoxelShape.cube(pos, v * 0.9 * shrink, p.color("ice", "accent"), 0.0, 1.0, 1.0))
					elif outer and hsh < 0.5:
						out.append(VoxelShape.cube(pos, v * 0.9, p.color("ice", "edge"), 0.55, 0.0))
					if hsh > 0.985:
						out.append(VoxelShape.cube(pos + Vector3(0, v * 0.5, 0), v * 0.5, p.color("ice", "core"), 2.6, 0.0))
				"telekinesis":
					if outer:
						out.append(VoxelShape.cube(pos, v * 0.8, p.color("telekinesis", "core") if hsh < 0.3 else p.color("telekinesis", "body"), 1.6, 0.0))
					elif k == n - 3 and hsh < 0.6:
						out.append(VoxelShape.cube(pos, v * 0.6, p.color("telekinesis", "edge"), 1.2, 0.0))
					elif r_edge > 0.0 and hsh < 0.9:
						out.append(VoxelShape.cube(pos + Vector3(0, -0.002, 0), v * shrink, p.color("telekinesis", "edge").darkened(0.8), 0.0, 0.0))
	return out


## The risen thing's cubes (local: the floor point at the origin, +Y up) for q = {school, rows, rows_total, v, r, step, t,
## seed, end_u, cols, sh, cracks (earth)}. Solid schools show the TOP `rows` rows of the object (it pushes up out of the
## floor); fluids show their lowest `rows` (they grow from the floor).
static func column_cubes(q: Dictionary, p: VfxPalette) -> Array:
	match String(q.school):
		"earth":
			return _pillar(q, p)
		"water":
			return _spout(q, p)
		"fire":
			return _fire_column(q, p)
		"air":
			return _updraft(q, p)
		"ice":
			return _spire(q, p)
	return []


static func _pillar(q: Dictionary, p: VfxPalette) -> Array:
	var out := []
	var sh: Dictionary = q.sh
	var v := float(q.v)
	var r := float(q.r)
	var rows := int(q.rows)
	var total := int(q.rows_total)
	var seed_ := int(q.seed)
	var ring := _ring_cells(r, v)
	var tones: Array = [p.color("earth", "body"), p.color("earth", "accent"), p.color("earth", "edge")]
	# (the pillar is the floor's own stone torn up with it, mixed with earth's dark blocks: bible 1.2 surface colours)
	var cols: Array = q.cols
	var stone: Array = []
	for c: Color in cols:
		stone.append(c.darkened(float(sh.floor_dark)))
	var share := float(sh.floor_share) if not stone.is_empty() else 0.0
	var bw := int(sh.block_w)
	var bh := int(sh.block_h)
	var cracks: Array = q.cracks
	for j in rows:
		var jj := total - rows + j
		var y := (float(j) + 0.5) * v
		var course := jj / bh
		var shift := (course % 2) * (bw / 2)
		if jj == total - 1:
			# the cap: rough (outer cells missing here and there) with two crossing seams
			for c: Vector3 in _disc_cells(r, v):
				var edge := Vector2(c.x, c.z).length() > r - v * 1.2
				var hh := _hf(int(round(c.x / v)), int(round(c.z / v)), 5, seed_)
				if edge and hh < float(sh.cap_gap):
					continue
				var seam := absi(int(round(c.x / v))) == 0 or absi(int(round(c.z / v))) == 0
				if seam and not edge:
					out.append(VoxelShape.cube(c + Vector3(0, y - v * 0.2, 0), v * 0.9, p.color("earth", "core"), float(sh.crack_energy), 0.0))
				else:
					var tc: Color = stone[int(hh * 7.0) % stone.size()] if _hf(int(round(c.x / v)), int(round(c.z / v)), 6, seed_) < share else tones[int(hh * 3.0) % 3]
					out.append(VoxelShape.cube(c + Vector3(0, y, 0), v, tc, 0.0, 1.0))
			continue
		var crack_at := {}
		for path: Array in cracks:
			crack_at[int(path[jj])] = true
		for i in ring.size():
			var c: Vector3 = ring[i][0]
			var out_d := Vector3(c.x, 0, c.z).normalized()
			var pos := c + Vector3(0, y, 0)
			if crack_at.has(i):
				# (the seam sits deep in the crack, thinner than a block: the light is in the cracks, not on the faces)
				out.append(VoxelShape.cube(pos - out_d * v * 0.3, v * 0.95, (tones[2] as Color).darkened(1.0 - float(sh.joint_shade)), 0.0, 1.0))
				out.append(VoxelShape.cube(pos + out_d * v * (0.5 - float(sh.crack_k) * 0.5), v * float(sh.crack_k), p.color("earth", String(sh.crack_layer)), float(sh.crack_energy), 0.0))
				continue
			var joint := jj % bh == 0 or (i + shift) % bw == 0
			if joint:
				out.append(VoxelShape.cube(pos - out_d * v * 0.3, v, (tones[2] as Color).darkened(1.0 - float(sh.joint_shade)), 0.0, 1.0))
			else:
				var blk := (i + shift) / bw
				var hb := _hf(blk, course, 1, seed_)
				var tc: Color = stone[int(hb * 7.0) % stone.size()] if _hf(blk, course, 4, seed_) < share else tones[int(hb * 3.0) % 3]
				out.append(VoxelShape.cube(pos, v, tc, 0.0, 1.0))
	# the floor heaved round its foot: chunks of the floor's own stone, tipped up
	if rows > 0:
		var hn := int(sh.heave)
		for k in hn:
			var a := TAU * (float(k) + _hf(k, 0, 13, seed_) * 0.6) / float(hn)
			var d := r + v * (0.7 + _hf(k, 1, 13, seed_))
			var hgt := v * (0.2 + 0.6 * _hf(k, 2, 13, seed_)) * (1.0 - float(q.end_u))
			var cc: Color = cols[k % cols.size()] if not cols.is_empty() else tones[1]
			out.append(VoxelShape.cube(Vector3(cos(a) * d, -v * 0.5 + hgt, sin(a) * d), v, cc, 0.0, 1.0))
	return out


static func _spout(q: Dictionary, p: VfxPalette) -> Array:
	var out := []
	var sh: Dictionary = q.sh
	var v := float(q.v)
	var r := float(q.r)
	var rows := int(q.rows)
	var step := int(q.step)
	var ts := float(step) / VfxData.f("vfx.texture_step_hz")
	var be := int(sh.band_every)
	for j in rows:
		var y := (float(j) + 0.5) * v
		var rj := r * (1.0 + float(sh.wobble) * sin(TAU * float(sh.wobble_hz) * ts + float(j) * 0.7))
		var band := posmod(j - step, be) == 0
		for c: Array in _ring_cells(snappedf(rj, v * 0.5), v):
			var pos: Vector3 = (c[0] as Vector3) + Vector3(0, y, 0)
			if band:
				out.append(VoxelShape.cube(pos, v, p.color("water", "accent"), float(sh.e_band), 0.0))
			else:
				var back := pos.z < -r * 0.3
				out.append(VoxelShape.cube(pos, v, p.color("water", "edge") if back and float(c[1]) > PI * float(sh.deep_back) else p.color("water", "body"), 0.0, 1.0, float(sh.sheen)))
	if rows > 0:
		var top := float(rows) * v
		# the crest crown: a white lip flaring out over the top, curling down
		for cr in int(sh.crown_rows):
			var rr := r * float(sh.crown_k) * (1.0 + 0.15 * float(cr))
			for c: Array in _ring_cells(rr, v):
				if _hf(int(float(c[1]) * 50.0), cr, step, int(q.seed)) < 0.2:
					continue
				out.append(VoxelShape.cube((c[0] as Vector3) + Vector3(0, top + v * 0.5 - float(cr) * v, 0), v, p.color("water", "core"), float(sh.e_crest), 0.0))
		for c: Vector3 in _disc_cells(r * 0.9, v):
			out.append(VoxelShape.cube(c + Vector3(0, top - v * 0.2, 0), v, p.color("water", "body"), 0.0, 1.0, float(sh.sheen)))
		# the foam ring at its foot
		for c: Array in _ring_cells(r * 1.3, v):
			if _hf(int(float(c[1]) * 50.0), 0, step, int(q.seed)) < 0.45:
				continue
			out.append(VoxelShape.cube((c[0] as Vector3) + Vector3(0, v * 0.15, 0), v * 0.8, p.color("water", "core"), float(sh.e_foam), 0.0))
	return out


static func _fire_column(q: Dictionary, p: VfxPalette) -> Array:
	var out := []
	var sh: Dictionary = q.sh
	var v := float(q.v)
	var r := float(q.r)
	var rows := int(q.rows)
	var total := int(q.rows_total)
	var step := int(q.step)
	var seed_ := int(q.seed)
	var keep := 1.0 - float(q.end_u)
	var ring := _ring_cells(r, v)
	for i in ring.size():
		var c: Vector3 = ring[i][0]
		var hmax := int(float(total) * (float(sh.tongue_lo) + float(sh.tongue_hi) * absf(sin(float(i) * 1.7 + float(step) * 0.9))) * keep)
		var top := mini(hmax, rows)
		for j in top:
			if _hf(i, j, step, seed_) < float(sh.hole):
				continue
			var y := (float(j) + 0.5) * v
			var col := p.color("fire", "accent")
			var e := float(sh.e_low)
			if j >= int(float(total) * float(sh.accent_rows)):
				col = p.color("fire", "body") if j < hmax - 3 else p.color("fire", "edge")
				e = float(sh.e_mid) if j < hmax - 3 else float(sh.e_tip)
			# (tongues lean in toward the top: the column draws up into itself)
			var lean := 1.0 - 0.25 * float(j) / float(maxi(total, 1))
			out.append(VoxelShape.cube(Vector3(c.x * lean, y, c.z * lean), v, col, e, 0.0))
	var core_top := mini(rows, int(float(total) * float(sh.core_rows) * keep))
	for j in core_top:
		for c: Array in _ring_cells(r * float(sh.core_k), v):
			out.append(VoxelShape.cube((c[0] as Vector3) + Vector3(0, (float(j) + 0.5) * v, 0), v, p.color("fire", "core"), float(sh.e_core), 0.0))
	return out


static func _updraft(q: Dictionary, p: VfxPalette) -> Array:
	var out := []
	var sh: Dictionary = q.sh
	var vs := float(VfxData.arr("vfx.voxel_m")[0])
	var r := float(q.r) * (1.0 + float(q.end_u))
	var top := float(int(q.rows)) * float(q.v)
	var t := float(q.t)
	if top <= 0.0:
		return out
	var tpm := float(sh.turns_per_m)
	var spin := float(sh.spin_rps)
	var on := int(sh.dash_on)
	var off := int(sh.dash_off)
	# the twin spiral: two thin dashed lines winding up round an empty centre, turning
	var dy := vs / sqrt(1.0 + pow(TAU * r * tpm, 2.0))
	var n := int(top / dy)
	var seen := {}
	for s in 2:
		for k in n:
			if (k / 2) % (on + off) >= on:
				continue
			var y := float(k) * dy
			var a := TAU * (tpm * y - spin * t) + PI * float(s)
			var c := Vector3i(int(round(cos(a) * r / vs)), int(round(y / vs)), int(round(sin(a) * r / vs)))
			if seen.has(c):
				continue
			seen[c] = true
			var col := p.color("air", "core") if k % 7 == 0 else p.color("air", "body")
			out.append(VoxelShape.cube(Vector3(c) * vs, vs, col, float(sh.e_line), 0.0))
	# pressure rings rising up the column
	var nr := int(sh.rings)
	for k in nr:
		var y := fposmod(t * float(sh.ring_rise_mps) + top * float(k) / float(nr), top)
		var rr := r * (1.05 + 0.2 * y / maxf(top, 0.01))
		for c: Array in VoxelShape.ring(rr, int(sh.ring_n), vs, p.color("air", "edge"), float(sh.e_ring), Vector3.UP):
			var cc := c.duplicate()
			cc[0] = (c[0] as Vector3) + Vector3(0, y, 0)
			out.append(cc)
	return out


static func _spire(q: Dictionary, p: VfxPalette) -> Array:
	var out := []
	var sh: Dictionary = q.sh
	var v := float(q.v) * 0.5      # (ice is crisp: half-size cells, M voxels)
	var r := float(q.r)
	var rows := int(q.rows) * 2
	var total := int(q.rows_total) * 2
	var sides := int(sh.sides)
	var crack := bool(q.get("crack", false))
	var cosk := cos(PI / float(sides))
	var lit := [p.color("ice", "accent"), p.color("ice", "accent"), p.color("ice", "body"), p.color("ice", "body"), p.color("ice", "matter"), p.color("ice", "matter")]
	for j in rows:
		var jj := total - rows + j
		var y := (float(j) + 0.5) * v
		var u := float(jj) / float(total)
		var rr := r * pow(1.0 - u, float(sh.taper))
		if rr < v * 0.5:
			out.append(VoxelShape.cube(Vector3(0, y, 0), v, p.color("ice", "core"), float(sh.e_glint) * 0.5, 0.0))
			continue
		var n := int(ceil(rr / v))
		for i in range(-n, n + 1):
			for k in range(-n, n + 1):
				var c := Vector3(float(i) * v, 0.0, float(k) * v)
				var a := atan2(c.z, c.x)
				var sector := posmod(int(floorf(a / (TAU / float(sides)) + float(sides))), sides)
				var mid := (float(sector) + 0.5) * TAU / float(sides)
				var hex_r := rr * cosk / maxf(cos(a - mid), 0.01)
				var d := Vector2(c.x, c.z).length()
				if d > hex_r or d < hex_r - v * 1.05:
					continue
				var to_corner := absf(fmod(a / (TAU / float(sides)) + float(sides) * 2.0, 1.0) - 0.0)
				var ridge := to_corner < v / maxf(rr, v) * 0.9 or to_corner > 1.0 - v / maxf(rr, v) * 0.9
				var pos := c + Vector3(0, y, 0)
				if ridge:
					out.append(VoxelShape.cube(pos, v, p.color("ice", "core") if crack else p.color("ice", "edge"), float(sh.e_crack) if crack else float(sh.e_edge), 0.0))
				elif crack and (jj + i * 3 + k * 5) % 11 == 0:
					out.append(VoxelShape.cube(pos, v, p.color("ice", "core"), float(sh.e_crack), 0.0))
				else:
					out.append(VoxelShape.cube(pos, v, lit[sector % lit.size()], float(sh.e_facet), 1.0, 0.8))
	# star glints on the ridges, hanging
	for g in int(sh.glints):
		var gj := int(float(total) * (0.25 + 0.2 * float(g)))
		if gj < total - rows:
			continue
		var y := (float(gj - (total - rows)) + 0.5) * v
		var rr := r * pow(1.0 - float(gj) / float(total), float(sh.taper))
		var a := TAU * float(g * 2 + 1) / float(sides)
		var cpos := Vector3(cos(a) * rr, y, sin(a) * rr)
		var s := float(VfxData.arr("vfx.voxel_m")[0])
		for o: Vector3 in [Vector3.ZERO, Vector3.UP, Vector3.DOWN, Vector3(cos(a + PI * 0.5), 0, sin(a + PI * 0.5)), -Vector3(cos(a + PI * 0.5), 0, sin(a + PI * 0.5))]:
			out.append(VoxelShape.cube(cpos + o * s + Vector3(cos(a), 0, sin(a)) * s, s, p.color("ice", "core"), float(sh.e_glint), 0.0))
	return out


## The telekinesis slab: the floor's own stone (its colours, two rows thick), a violet rim underneath, lifted whole.
static func slab_cubes(q: Dictionary, p: VfxPalette) -> Array:
	var out := []
	var sh: Dictionary = q.sh
	var v := float(q.v)
	var r := float(q.r)
	var cols: Array = q.cols
	var seed_ := int(q.seed)
	var nrows := int(sh.slab_rows)
	for j in nrows:
		var y := (float(j) + 0.5) * v
		for c: Vector3 in _disc_cells(r, v):
			var edge := Vector2(c.x, c.z).length() > r - v
			var hh := _hf(int(round(c.x / v)), int(round(c.z / v)), j, seed_)
			if edge and j == 0:
				out.append(VoxelShape.cube(c + Vector3(0, y, 0), v, p.color("telekinesis", "core") if hh < 0.25 else p.color("telekinesis", "body"), float(sh.e_rim), 0.0))
				continue
			if j < nrows - 1 and not edge:
				continue   # (the inside of the slab is never seen)
			var cc: Color = cols[int(hh * float(cols.size())) % cols.size()] if not cols.is_empty() else p.color("telekinesis", "matter")
			out.append(VoxelShape.cube(c + Vector3(0, y, 0), v, cc, 0.0, 1.0))
	# torn edges: a few chunks of the floor still clinging under the slab
	for k in 8:
		var a := TAU * (float(k) + _hf(k, 0, 17, seed_)) / 8.0
		var d := r * (0.4 + 0.5 * _hf(k, 1, 17, seed_))
		var cc: Color = cols[k % cols.size()] if not cols.is_empty() else p.color("telekinesis", "matter")
		out.append(VoxelShape.cube(Vector3(cos(a) * d, -v * (0.5 + _hf(k, 2, 17, seed_)), sin(a) * d), v, cc, 0.0, 1.0))
	return out


## The Pit: the floor plug sunk `rows` rows (its top at -rows x v), the well's wall above it (darker with depth), the
## rim's broken edge and the school's seam round it. Local: the floor point at the origin.
static func pit_cubes(q: Dictionary, p: VfxPalette) -> Array:
	var out := []
	var pit: Dictionary = RaiseData.dict("raise.pit")
	var v := float(q.v)
	var r := float(q.r)
	var rows := int(q.rows)
	var total := int(q.rows_total)
	var cols: Array = q.cols
	var seed_ := int(q.seed)
	var sc := String(q.school)
	var dk: Array = pit.wall_dark
	var top := -float(rows) * v
	for c: Vector3 in _disc_cells(r - v * 0.5, v):
		var hh := _hf(int(round(c.x / v)), int(round(c.z / v)), 0, seed_)
		var cc: Color = cols[int(hh * float(cols.size())) % cols.size()]
		out.append(VoxelShape.cube(c + Vector3(0, top - v * 0.5 - 0.004, 0), v, cc, 0.0, 1.0))
	var ring := _ring_cells(r + v * 0.5, v)
	for j in rows:
		var y := -(float(j) + 0.5) * v
		var dark := lerpf(float(dk[0]), float(dk[1]), float(j) / float(maxi(total - 1, 1)))
		for i in ring.size():
			var c: Vector3 = ring[i][0]
			var hh := _hf(i, j, 1, seed_)
			var cc: Color = cols[int(hh * float(cols.size())) % cols.size()]
			out.append(VoxelShape.cube(c + Vector3(0, y, 0), v, cc.darkened(1.0 - dark), 0.0, 1.0))
	var shrink := 1.0 - float(q.end_u)
	if rows > 0 or shrink < 1.0:
		var lift := float(pit.rim_lift) * shrink
		for i in ring.size():
			var c: Vector3 = ring[i][0]
			var hh := _hf(i, 0, 2, seed_)
			if hh < 0.4:
				var cc: Color = cols[int(hh * 7.0) % cols.size()]
				out.append(VoxelShape.cube(c + Vector3(0, -v * 0.5 + lift + 0.004, 0) + Vector3(c.x, 0, c.z).normalized() * v * 0.5, v, cc, 0.0, 1.0))
			if hh > 0.25:
				out.append(VoxelShape.cube(c * ((r + v * 0.05) / maxf(Vector2(c.x, c.z).length(), 0.01)) + Vector3(0, -v * 0.25 + 0.004, 0), v * 0.5,
					p.color(sc, String(pit.rim_layer)), float(pit.rim_energy), 0.0))
	return out
