class_name MarkFx
extends RefCounted
## The MARK form (bible 4.7; DESIGN "שלוש צורות חדשות", סימן): the school's sigil sealed on a foe or an object, no damage;
## the next spell that hits the sigil detonates it (x2, one contact); the foe reads it and can clear it.
##   Charge    3.2         the orb at the wand, as every shot spell
##   Release   N           pinpoint, the school's ring, then the SIGIL-DART: the school's glyph itself, flat, facing its
##                         flight, at x1.2 a bolt's speed, a thin trail (a flying sign, never a missile with mass)
##   Land      I           no burst, no hitstop, no knock: the STAMP. The dart slams flat on the cloth (x1.4 -> x1 in 3
##                         frames), a ring CLOSES inward onto it (sealed, not struck), a 4-frame flash
##   Idle      8 s         the sigil at its drawn size (0.15 / 0.22 / 0.33 m) in the school's dress, pulsing on 8 steps at
##                         1 Hz, and over it the BEACON: a thin column of the school's motes, so it reads from 12 m and over
##                         the body's shoulder
##   Detonate  D           (detonate(), called when the next spell hits within its radius) the sigil flares white for 3
##                         frames, its lines fly out as shards, the school's burst and extras play at the point, two rings
##                         (the mark's and the trigger's) say "two spells, one blow", the hitstop takes the doubled energy
##   Clear     30 frames   (clear(), by the school's physical counter, the Ward, or time) the sigil unravels in reverse
##                         stroke order, each line leaving by the school's motion law; the beacon sinks
## Per school (2.2): fire a smouldering sigil singed into the robe, embers rise; water a dark wet print with a bright crest
## that drips, a fine jet; earth a stud of packed grit with gold seams, a plumb line of seam light; air a whorl turning on the
## cloth, a twin spiral of dashes; ice a rime sigil in two-tone facets with star glints, a line of hanging glints; telekinesis
## a lens (the only dark heart) gripping and puckering the cloth, three pebbles hanging over it.
## The sigil rides what it struck: set fx's meta "nf_host" (a Node3D, e.g. the struck VoxelPart) before it lands.
## Every number: data/vfx_new_forms.json ("nf.mark.*", "nf.rule.mark").

const FPS := 60.0

var fx: SpellFx
var school := "fire"
var state := "charge"               # charge, fly, idle, detonated, cleared, gone
var dart: VoxelShape = null
var dart_rb: FxRibbon = null
var sigil: VoxelShape = null
var beacon: VoxelShape = null
var host: Node3D = null
var local_at := Vector3.ZERO        # in the host's frame
var local_n := Vector3.BACK
var at := Vector3.ZERO              # the sigil's world point, this frame
var n := Vector3.BACK               # its world normal (out of the surface)
var land_f := -1
var end_by_f := -1
var cells: Array = []               # the sigil's glyph cells [[Vector3 local (x right, y up), stroke order]]
var dart_cells: Array = []
var sigil_m := 0.22
var peak := {"cubes": 0, "shapes": 0}
var _light := -1
var _step := -1
var _press_f := -1
var _cubes_now := 0
var _left_f := 0                    # the frame it detonated or was cleared (the beacon sinks from there)


func _init(owner: SpellFx) -> void:
	fx = owner
	school = fx.school
	sigil_m = NfData.by_size("nf.mark.sigil_m", fx.size)
	cells = glyph_upright(school, sigil_m)
	dart_cells = glyph_upright(school, NfData.by_size("nf.mark.dart_m", fx.size))


## The school's glyph as an upright sigil on an S-voxel grid: [[local position (x right, y up, z 0), stroke order 0..1]].
## (VoxelShape.glyph_cells lays it on the floor on an M grid; drawn twice as large and halved, it lands on the S grid.)
static func glyph_upright(sc: String, size_m: float) -> Array:
	var out := []
	for c: Array in VoxelShape.glyph_cells(sc, size_m * 2.0):
		var p: Vector3 = c[0]
		out.append([Vector3(p.x * 0.5, -p.z * 0.5, 0.0), float(c[1])])
	return out


# ------------------------------------------------------------------------------------------------ the beats

func frame(k: int) -> void:
	if k == fx.fire_f:
		_fire()
	if k == fx.impact_f and state == "fly":
		_land()
	if state == "idle" and land_f >= 0 and not fx.has_meta(&"mark_position") \
			and k >= land_f + int(float(NfData.dict("nf.rule.mark").duration_s) * FPS):
		clear("")
	if end_by_f > 0 and k >= end_by_f:
		_gone()


func _fire() -> void:
	fx._release(true)
	fx.phase = "travel"
	state = "fly"
	fx.director.governor.set_kind(fx.id, "threat" if fx.threat else "travel")
	dart = VoxelShape.new()
	dart.name = "MarkDart"
	fx.add_child(dart)
	var d: Dictionary = NfData.dict("nf.mark.dart")
	dart_rb = FxRibbon.make(school, float(d.trail_w), fx.id)
	dart_rb.keep_s = float(d.trail_keep_s)
	fx.add_child(dart_rb)
	fx._spawn(school + ".travel", "travel", fx.from, fx.aim, fx.mult * float(d.secondaries), "body", true)
	var li: Dictionary = VfxData.school(school, "light")
	if fx._light > 0:
		fx.director.lights.release(fx._light)
		fx._light = -1
	_light = fx.director.lights.request("threat" if fx.threat else "travel", fx.pal.color(school, "light"), float(li.energy) * 0.6, float(li.range) * 0.6, fx.from)


func _land() -> void:
	state = "idle"
	land_f = fx.f
	_press_f = fx.f
	fx.mark_beat("land")
	fx.phase = "impact"
	fx.director.governor.set_kind(fx.id, "tail")
	n = fx.normal.normalized() if fx.normal.length() > 0.001 else -fx.aim
	at = fx.to
	var h: Variant = fx.get_meta("nf_host") if fx.has_meta("nf_host") else null
	if h is Node3D and is_instance_valid(h):
		host = h
		local_at = host.global_transform.affine_inverse() * at
		local_n = host.global_transform.basis.inverse() * n
	_kill(dart)
	dart = null
	if dart_rb != null:
		fx._part(dart_rb, "fade", 0.2, {})
		dart_rb = null
	fx._stop_follow("body")
	sigil = VoxelShape.new()
	sigil.name = "Sigil"
	fx.add_child(sigil)
	beacon = VoxelShape.new()
	beacon.name = "Beacon"
	fx.add_child(beacon)
	var st: Dictionary = NfData.dict("nf.mark.stamp")
	# The stamp: a ring closing INWARD onto the sigil (sealed), never the outward burst of a blow.
	var rs := VoxelShape.new()
	rs.set_cubes(VoxelShape.ring(1.0, 28, float(VfxData.arr("vfx.voxel_m")[0]), fx.pal.color(school, "core"), float(st.flash_energy), Vector3.BACK))
	fx.add_child(rs)
	fx._part(rs, "ring", float(st.frames) / FPS, {"r0": float(st.ring_r0) * sigil_m / 0.22, "r1": float(st.ring_r1) * sigil_m / 0.22, "at": at + n * 0.03, "axis": n})
	fx._spawn(school + ".release", "stamp", at, n, fx.mult * 0.25, "")
	fx._cue("orb_seat", at)
	fx._cue("mark_stamp", at)
	if _light > 0:
		fx.director.lights.release(_light)
	var li: Dictionary = VfxData.school(school, "light")
	_light = fx.director.lights.request("travel", fx.pal.color(school, "light"), float(li.energy) * 0.35, float(li.range) * 0.5, at + n * 0.2)


## The next spell hit the sigil (bible 4.7 Detonate): `trigger` the hitting spell's school, `dir` its flight, `J` its blow.
func detonate(trigger: String, dir: Vector3, J := 0.0) -> void:
	if state != "idle":
		return
	state = "detonated"
	_left_f = fx.f
	fx.mark_beat("detonate")
	fx.phase = "impact"
	var dt: Dictionary = NfData.dict("nf.mark.detonate")
	var k := fx.f
	# The flare (3 frames, white-hot) and then the sigil's own lines fly out as shards.
	var flare := VoxelShape.new()
	flare.set_cubes(_sigil_cubes(k, float(dt.flare_energy), true))
	flare.transform = _frame_xf()
	fx.add_child(flare)
	fx._part(flare, "flash", float(dt.flare_frames) / FPS, {})
	var sh := VoxelShape.new()
	sh.name = "MarkShards"
	fx.add_child(sh)
	var xf := _frame_xf()
	var base := _sigil_cubes(k, 1.4, false)
	var sc := school
	var life := float(dt.shard_life_s)
	var spd := float(dt.shard_speed_mps)
	fx._part(sh, "call", life, {"fn": func(age: float) -> bool:
		return MarkFx._shards(sh, base, xf, sc, age, life, spd, fx.dim)})
	# Two rings, the mark's and the trigger's: two spells, one blow.
	for r in 2:
		var s2 := trigger if r == 1 and trigger != "" else school
		var rs := VoxelShape.new()
		rs.set_cubes(VoxelShape.release_ring(s2, 1.0, fx.pal))
		fx.add_child(rs)
		fx._part(rs, "ring", (float(dt.ring_frames) + 3.0 * float(r)) / FPS, {"r0": 0.12, "r1": float(dt.ring_m) * (1.0 - 0.25 * float(r)) * sigil_m / 0.22 * 1.6,
			"at": at + n * (0.03 + 0.02 * float(r)), "axis": n, "delay": float(r) * 2.0 / FPS})
	# The school's own burst at the point (its hero shape and secondaries; the contact the design names, bible 7).
	var hi := VoxelShape.new()
	fx.add_child(hi)
	var hb := SpellFx._basis_up(n)
	fx._part(hi, "hero", HeroFx.life(school, "impact") / FPS, {"beat": "impact", "at": at + n * 0.01, "basis": hb, "k": float(dt.impact_k) * sigil_m / 0.22 * 1.4,
		"seed": VfxSeed.of(fx.id, "mark_det"), "up": hb.inverse() * Vector3.UP, "surface": "body"})
	fx._spawn(school + ".impact", "detonate", at, n, fx.mult * float(dt.impact_k), "")
	fx._spawn(school + ".body", "detonate_body", at, n, fx.mult * 0.8, "")
	fx._impact_school_extras(at, n, float(dt.impact_k))
	match school:
		"fire":
			# (the robe there catches: flames keep licking up from the mark, DESIGN: Fire.tick at the mark)
			fx._spawn("fire.tail", "detonate_tail", at, Vector3.UP, fx.mult * 1.4, "")
		"ice":
			if not fx.has_meta(&"defer_ice_shell"):
				_shell()
		"water":
			fx._spawn("water.impact", "detonate_splash", at, n, fx.mult * 0.7, "", false, 1.0, "", 2.0 / FPS)
		"telekinesis":
			# (the hand closes: a lens ripple pulled INTO the point, then thrown along the trigger's flight)
			var rs := VoxelShape.new()
			rs.set_cubes(VoxelShape.release_ring("telekinesis", 1.0, fx.pal))
			fx.add_child(rs)
			fx._part(rs, "ring", 8.0 / FPS, {"r0": 0.55, "r1": 0.06, "at": at + n * 0.05, "axis": n})
			fx._spawn("telekinesis.impact", "detonate_throw", at, dir if dir.length() > 0.01 else -n, fx.mult * 0.6, "", false, 1.0, "", 6.0 / FPS)
	var li: Dictionary = VfxData.school(school, "light")
	fx.director.lights.request("impact", fx.pal.color(school, "light"), float(li.energy) * 2.0, float(li.range), at + n * 0.3)
	fx._cue("impact", at)
	fx._cue("mark_detonate", at)
	if J > 0.0:
		fx.director.feel.hit(J * float(dt.hitstop_mult), {"charge": fx.charge, "great": true})
	_retire(k + 90)


## The ice mark's shell (DESIGN: the frost grows into a shell that locks the nearest joint for 1 s): rime cubes grow over
## the point one row at a time, hold, and crack off.
func _shell(limb: Node3D = null) -> void:   # (a VoxelPart, untyped: SolidLink)
	var sd: Dictionary = NfData.dict("nf.mark.shell")
	var s := VoxelShape.new()
	s.name = "IceShell"
	fx.add_child(s)
	var r := float(sd.r_m)
	var v := float(VfxData.arr("vfx.voxel_m")[1]) * 0.5
	var all := []
	for p: Vector3 in VoxelShape.shell_cells(Vector3(r, r * 1.2, r * 0.7), v):
		var facet := (int(round(p.x / v)) + int(round(p.y / v))) % 3
		var c := fx.pal.color("ice", "accent") if facet == 0 else (fx.pal.color("ice", "body") if facet == 1 else fx.pal.color("ice", "edge"))
		all.append(VoxelShape.cube(p, v, c, 0.5 if facet == 2 else 0.25, 1.0 if facet != 2 else 0.0, 0.8))
	var grow := float(sd.frames) / FPS
	var follow := limb != null
	var hold := maxf(0.0, float(sd.hold_s) - grow) if follow else float(sd.hold_s)
	var xf := _frame_xf()
	fx._part(s, "call", grow + hold + 0.3, {"fn": func(age: float) -> bool:
		if follow and (not is_instance_valid(limb) or not limb.is_inside_tree() or limb.missing or limb.severed):
			return false
		var u := clampf(age / grow, 0.0, 1.0)
		var rows := floorf(u * 8.0) / 8.0
		var keep := []
		for c: Array in all:
			if ((c[0] as Vector3).y / (r * 1.2) * 0.5 + 0.5) <= rows + 0.001:
				keep.append(c)
		s.set_cubes(keep)
		s.transform = Transform3D(limb.global_basis, limb.to_global(limb.ca)) if follow else xf
		s.set_fade(clampf((grow + hold + 0.3 - age) / 0.3, 0.0, 1.0), fx.dim)
		return age < grow + hold + 0.3})


## The sigil leaves (bible 4.7 Clear): `counter` the school whose touch cleared it ("" the Ward or time).
func clear(counter := "") -> void:
	if state != "idle":
		return
	state = "cleared"
	_left_f = fx.f
	fx.mark_beat("clear")
	var cd: Dictionary = NfData.dict("nf.mark.clear")
	var frames := float(cd.frames)
	var base := _sigil_cubes(fx.f, 1.0, false)
	var orders := []
	for c: Array in cells:
		orders.append(float(c[1]))
	var xf := _frame_xf()
	var un := VoxelShape.new()
	un.name = "Unravel"
	fx.add_child(un)
	var sc := school
	var drift := float(cd.drift_mps)
	var life := frames / FPS + float(cd.life_s)
	fx._part(un, "call", life, {"fn": func(age: float) -> bool:
		return MarkFx._unravel(un, base, cells.size(), orders, xf, sc, age, frames / FPS, float(cd.life_s), drift, fx.dim)})
	if counter != "":
		fx._spawn(counter + ".release", "clear_touch", at, n, fx.mult * 0.5, "", false, 1.0, counter)
		if counter == "water" and school == "fire" or counter == "fire" and school in ["water", "ice"]:
			# (heat on water, water on fire: a hiss of steam where the sigil was)
			fx._spawn("fire.tail", "clear_steam", at, Vector3.UP, fx.mult * 0.6, "", false, 0.25)
	fx._cue("mark_clear", at)
	_kill(sigil)
	sigil = null
	_retire(fx.f + int(frames) + 40)


func _retire(at_f: int) -> void:
	if _light > 0:
		fx.director.lights.release(_light)
		_light = -1
	end_by_f = at_f


func _gone() -> void:
	state = "gone"
	end_by_f = -1
	for s: Node in [sigil, beacon, dart]:
		_kill(s)
	sigil = null
	beacon = null
	dart = null
	fx.end_f = fx.f + 1


func dispose() -> void:
	if _light > 0 and is_instance_valid(fx.director):
		fx.director.lights.release(_light)
		_light = -1


# ------------------------------------------------------------------------------------------------ every render frame

func update(eye: Vector3, _dt: float) -> void:
	var ff := fx.t * FPS
	if dart != null:
		var u := clampf((fx.t - float(fx.fire_f) / FPS) * fx.speed / maxf((fx.to - fx.from).length(), 0.01), 0.0, 1.0)
		var p := fx.orb_pos().lerp(fx.to, u) if ff < float(fx.impact_f) else fx.to
		if fx.has_meta(&"mark_position"):
			p = fx.get_meta(&"mark_position")
		var d: Dictionary = NfData.dict("nf.mark.dart")
		var cubes := []
		var core := fx.pal.color(school, "core")
		var body := fx.pal.color(school, "body") if school != "water" and school != "earth" else fx.pal.color(school, "accent")
		var v := float(VfxData.arr("vfx.voxel_m")[0])
		for c: Array in dart_cells:
			cubes.append(VoxelShape.cube(c[0], v, body.lerp(core, 0.35), float(d.energy) * float(NfData.school("nf.mark.energy", school)), 0.0))
		dart.set_cubes(cubes)
		# (flat, the glyph's face toward where it flies: the foe sees the sign coming at him)
		dart.transform = Transform3D(SpellFx._basis_fwd(-fx.aim), p)
		dart.set_fade(1.0, fx.dim)
		fx._follow("body", p)
		if dart_rb != null:
			dart_rb.push(p, fx.t)
			dart_rb.rebuild(eye)
		if _light > 0:
			fx.director.lights.move(_light, p)
	if state == "idle":
		_track()
		var step := int(floorf(fx.t * VfxData.f("vfx.texture_step_hz")))
		var pu: Dictionary = NfData.dict("nf.mark.pulse")
		var w := 0.5 + 0.5 * sin(TAU * float(pu.hz) * (fx.t - float(land_f) / FPS))
		var lv := float(pu.levels)
		var e := lerpf(float(pu.lo), float(pu.hi), floorf(w * (lv - 1.0) + 0.5) / (lv - 1.0))
		var st: Dictionary = NfData.dict("nf.mark.stamp")
		var since := ff - float(_press_f)
		if since < float(st.flash_frames):
			e *= 1.0 + float(st.flash_energy) * (1.0 - since / float(st.flash_frames))
		if step != _step or since < float(st.press_frames) + 1.0:
			_step = step
			var sc := _sigil_cubes(fx.f, 1.0, false)
			sigil.set_cubes(sc)
			var bc := beacon_cubes(school, fx.t - float(land_f) / FPS, fx.id, fx.pal)
			beacon.set_cubes(bc)
			_cubes_now = sc.size() + bc.size()
			peak.cubes = maxi(int(peak.cubes), _cubes_now)
			peak.shapes = maxi(int(peak.shapes), 2)
		var press := 1.0 + 0.4 * clampf(1.0 - since / float(st.press_frames), 0.0, 1.0)
		sigil.transform = _frame_xf().scaled_local(Vector3.ONE * press)
		sigil.set_fade(1.0, e * fx.dim)
		var spray := Basis.IDENTITY
		if school == "water" and absf(n.y) < 0.98:
			spray = Basis(Vector3.UP, atan2(n.x, n.z))
		beacon.transform = Transform3D(spray, at + n * 0.04 + Vector3.UP * sigil_m * 0.55)
		beacon.set_fade(1.0, fx.dim)
		if _light > 0:
			fx.director.lights.move(_light, at + n * 0.2)
	elif beacon != null and state != "gone":
		# (after a clear or a detonation the beacon sinks into the point over 12 frames)
		var since := ff - float(_left_f)
		var u := clampf(since / 12.0, 0.0, 1.0)
		beacon.scale = Vector3(1.0, maxf(0.001, 1.0 - u), 1.0)
		beacon.set_fade(1.0 - u, fx.dim)


## Where the sigil is this frame: it rides its host (a body part, a crate), its face out of the surface.
func _track() -> void:
	if host != null and is_instance_valid(host):
		at = host.global_transform * local_at
		n = (host.global_transform.basis * local_n).normalized()


## The sigil's frame: origin on the surface (a little out of it), +Z out of the surface, +X right, +Y as near up as it goes.
func _frame_xf() -> Transform3D:
	return Transform3D(SpellFx._basis_fwd(-n), at + n * 0.02)


## The sigil's cubes in its own frame for effect frame `k` (its dress re-rolls at 15 Hz); `e` scales its emission; `flare`
## draws it white-hot (the detonation's first frames).
func _sigil_cubes(k: int, e: float, flare: bool) -> Array:
	return sigil_cubes(school, cells, sigil_m, int(floorf(float(k) / 4.0)), fx.id, fx.pal, e, flare)


static func sigil_cubes(sc: String, cl: Array, size_m: float, step: int, seed_: int, pal: VfxPalette, e := 1.0, flare := false) -> Array:
	var out := []
	var v := float(VfxData.arr("vfx.voxel_m")[0])
	var en := float(NfData.school("nf.mark.energy", sc)) * e
	var r := RandomNumberGenerator.new()
	r.seed = VfxSeed.of(seed_, "sigil", step)
	var core := pal.color(sc, "core")
	if flare:
		for c: Array in cl:
			out.append(VoxelShape.cube(c[0], v * 1.2, core, en, 0.0))
		return out
	var occ := {}
	for c: Array in cl:
		occ[Vector2i(int(round((c[0] as Vector3).x / v)), int(round((c[0] as Vector3).y / v)))] = true
	match sc:
		"fire":
			# a smouldering sigil singed into the robe: dark char round it, orange lines, embers flickering off the top
			for k in 20:
				var a := TAU * float(k) / 20.0
				out.append(VoxelShape.cube(Vector3(cos(a), sin(a), -0.3) * size_m * 0.62, v * 1.4, pal.color("fire", "matter"), 0.0, 1.0))
			for c: Array in cl:
				var p: Vector3 = c[0]
				out.append(VoxelShape.cube(p, v, pal.color("fire", "body") if r.randf() < 0.7 else pal.color("fire", "accent"), en, 0.0))
				if r.randf() < 0.18:
					out.append(VoxelShape.cube(p + Vector3(0, v * r.randi_range(1, 2), v * 0.5), v * 0.8, pal.color("fire", "edge"), en * 1.2, 0.0))
		"water":
			# a dark wet print: shaded blue lines with a bright crest on every top edge; a drip hangs under the lowest
			var low := 0.0
			for c: Array in cl:
				var p: Vector3 = c[0]
				low = minf(low, p.y)
				out.append(VoxelShape.cube(p, v * 1.2, pal.color("water", "body"), 0.15 * e, 1.0, 1.0))
				var cell := Vector2i(int(round(p.x / v)), int(round(p.y / v)))
				if not occ.has(cell + Vector2i(0, 1)):
					out.append(VoxelShape.cube(p + Vector3(0, v * 0.6, v * 0.3), v * 0.9, pal.color("water", "core"), en * 0.7, 0.0))
			var drip := float(step % 6) / 6.0
			out.append(VoxelShape.cube(Vector3(0, low - v - drip * size_m * 0.6, v * 0.3), v, pal.color("water", "accent"), en * 0.6, 0.0, 1.0))
		"earth":
			# a stud of packed grit: shaded blocks standing out of the cloth, gold seam light between them
			var cols: Array = [pal.color("earth", "body"), pal.color("earth", "accent"), pal.color("earth", "edge")]
			var i := 0
			for c: Array in cl:
				var p: Vector3 = c[0]
				out.append(VoxelShape.cube(p + Vector3(0, 0, v * 0.6), v * 1.3, cols[r.randi_range(0, 2)], 0.0, 1.0))
				if i % 3 == 0:
					out.append(VoxelShape.cube(p + Vector3(0, 0, v * 1.3), v * 0.6, pal.color("earth", "core"), en, 0.0))
				i += 1
		"air":
			# a small whorl turning on the cloth: the spiral's lines at half density, turning in steps, the middle empty
			var a := float(step) * 0.35
			var i := 0
			for c: Array in cl:
				i += 1
				if (i + step) % 3 == 0:
					continue
				var p: Vector3 = c[0]
				var q := Vector3(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a), 0.0)
				out.append(VoxelShape.cube(q, v * 0.8, pal.color("air", "body") if i % 5 != 0 else pal.color("air", "core"), en, 0.0))
		"ice":
			# a rime sigil: two-tone facets cut by dark edge lines; two star glints at its corners take turns
			var i := 0
			for c: Array in cl:
				var p: Vector3 = c[0]
				var facet := i % 4
				var col := pal.color("ice", "accent") if facet < 2 else (pal.color("ice", "body") if facet == 2 else pal.color("ice", "edge"))
				out.append(VoxelShape.cube(p, v * 1.15, col, en * (0.6 if facet == 3 else 0.35), 1.0 if facet != 3 else 0.0, 0.8))
				i += 1
			var g: Vector3 = (cl[(step / 3) % cl.size()] as Array)[0] if not cl.is_empty() else Vector3.ZERO
			for d: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN]:
				out.append(VoxelShape.cube(g + d * v + Vector3(0, 0, v * 0.6), v, pal.color("ice", "core"), en * 2.2, 0.0))
		_:
			# telekinesis: a lens: a dark heart (the only one) gripping the cloth, the C in a violet rim with a near-white
			# voxel every third, and a ripple of the rim that puckers out and back
			for p: Vector3 in VoxelShape.shell_cells(Vector3(size_m * 0.42, size_m * 0.42, v * 0.5), v):
				if absf(p.z) < v * 0.6:
					out.append(VoxelShape.cube(p - Vector3(0, 0, v), v, Color(0.07, 0.04, 0.1), 0.0, 0.0))
			var i := 0
			for c: Array in cl:
				out.append(VoxelShape.cube(c[0], v, pal.color("telekinesis", "core") if i % 3 == 0 else pal.color("telekinesis", "body"), en, 0.0))
				i += 1
			var rr := size_m * (0.55 + 0.12 * float(step % 4))
			out.append_array(VoxelShape.ring(rr, 22, v * 0.8, pal.color("telekinesis", "body"), en * 0.6, Vector3.BACK))
	return out


## The beacon over the sigil (bible 4.7 Idle): a thin column of the school's motes, `age` s after the landing; world axes,
## origin at its foot. Each school keeps its motion law (2.2): fire rises, water spurts and falls, earth's seam light
## stands still while grit falls down it, air twists, ice hangs, telekinesis hangs and turns.
static func beacon_cubes(sc: String, age: float, seed_: int, pal: VfxPalette) -> Array:
	var bd: Dictionary = NfData.dict("nf.mark.beacon")
	var H := float(bd.height_m)
	var v := float(bd.vox)
	var e := float(bd.energy)
	var out := []
	var grow := clampf(age / 0.25, 0.0, 1.0)
	match sc:
		"fire":
			for i in 10:
				var u := fposmod(age * 0.7 + float(i) / 10.0, 1.0) * grow
				var x := sin(float(i) * 2.1 + age * 6.0) * 0.03 * u
				var cols: Array = [pal.color("fire", "body"), pal.color("fire", "accent"), pal.color("fire", "edge")]
				out.append(VoxelShape.cube(Vector3(x, u * H, 0.0), v * (2.0 if i % 4 == 0 else 1.0), cols[i % 3], e * 2.2 * (1.0 - u * 0.6), 0.0))
			for i in 3:
				var u := fposmod(age * 0.4 + float(i) / 3.0, 1.0)
				out.append(VoxelShape.cube(Vector3(0.02 * float(i - 1), H * (0.75 + 0.35 * u), 0.0), v * (2.0 + 2.0 * u), pal.color("fire", "matter"), 0.0, 1.0))
		"water":
			# Two staggered jets to either side of the face. Keep the crown
			# visible at range and the centre clear when aiming at the mark.
			for i in 10:
				var u := fposmod(age * 1.1 + float(i) / 10.0, 1.0)
				var side := 1.0 if i % 2 == 0 else -1.0
				var y := H * (0.65 + 0.05 * side) * 4.0 * u * (1.0 - u)
				var p := Vector3(side * (0.06 + 0.37 * u), y, 0.1 * u) * grow
				var crest := u > 0.31 and u < 0.68
				var color := pal.color("water", "core" if crest else ("body" if u > 0.68 else "accent"))
				out.append(VoxelShape.cube(p, v * (1.05 if crest else 0.84), color, e * (1.15 - 0.64 * u), 0.0, 1.0))
		"earth":
			var nseg := int(H * grow / (v * 2.0))
			for i in nseg:
				if (i + int(age * 8.0)) % 3 == 0:
					continue
				out.append(VoxelShape.cube(Vector3(0, float(i) * v * 2.0, 0), v, pal.color("earth", "core"), e * 2.0, 0.0))
			for i in 4:
				var u := fposmod(age * 0.9 + float(i) / 4.0, 1.0)
				out.append(VoxelShape.cube(Vector3(0.025 * (1.0 if i % 2 == 0 else -1.0), H * grow * (1.0 - u * u), 0.0), v * 2.0, pal.color("earth", "body") if i % 2 == 0 else pal.color("earth", "edge"), 0.0, 1.0))
		"air":
			var nseg := int(H * grow / v)
			for i in nseg:
				var y := float(i) * v
				for s in 2:
					var a := TAU * (y * 2.2 - age * 1.5) + PI * float(s)
					if (i + s * 3 + int(age * 20.0)) % 5 < 2:
						continue
					out.append(VoxelShape.cube(Vector3(cos(a) * 0.045, y, sin(a) * 0.045), v * 0.8, pal.color("air", "body"), e * 1.1, 0.0))
		"ice":
			for i in 5:
				var y := H * grow * (0.15 + 0.2 * float(i))
				var lit := int(floorf(age * 6.0)) % 5 == i
				var g := e * (3.0 if lit else 0.8)
				out.append(VoxelShape.cube(Vector3(0, y, 0), v, pal.color("ice", "core"), g, 0.0))
				if lit:
					for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN]:
						out.append(VoxelShape.cube(Vector3(0, y, 0) + d * v, v, pal.color("ice", "core"), g * 0.7, 0.0))
			for i in 3:
				var u := fposmod(age * 0.5 + float(i) / 3.0, 1.0)
				out.append(VoxelShape.cube(Vector3(0.02 * float(i - 1), H * grow * (1.0 - u) * 0.6, 0.0), v * 1.6, pal.color("ice", "accent"), e * 0.4, 1.0, 0.8))
		_:
			for i in 3:
				var a := TAU * (0.5 * age + float(i) / 3.0)
				var y := H * grow * (0.3 + 0.25 * float(i))
				var p := Vector3(cos(a) * 0.07, y, sin(a) * 0.07)
				out.append(VoxelShape.cube(p, 0.045, Color(0.45, 0.43, 0.4), 0.0, 1.0))
				out.append(VoxelShape.cube(p - Vector3(0, 0.035, 0), v, pal.color("telekinesis", "body"), e * 1.8, 0.0))
			var nseg := int(H * grow / (v * 3.0))
			for i in nseg:
				out.append(VoxelShape.cube(Vector3(0, float(i) * v * 3.0, 0), v * 0.6, pal.color("telekinesis", "body"), e * 0.5, 0.0))
	return out


## The detonation's shards: each line cell of the sigil flies out from its centre (and out of the surface) by the school's
## law; matter shrinks out, energy fades (C1, C4).
static func _shards(s: VoxelShape, base: Array, xf: Transform3D, sc: String, age: float, life: float, spd: float, dim: float) -> bool:
	var out := []
	var g := -9.8 if sc == "water" else (-12.0 if sc == "earth" else (0.9 if sc == "fire" else 0.0))
	var wb := xf.basis.inverse() * Vector3(0, g, 0)
	for c: Array in base:
		var p: Vector3 = c[0]
		var dir := Vector3(p.x, p.y, 0.0)
		dir = (dir.normalized() if dir.length() > 0.001 else Vector3.UP) + Vector3(0, 0, 0.8)
		var q := p + dir * spd * age + wb * 0.5 * age * age
		var c2: Array = c.duplicate()
		c2[0] = q
		out.append(c2)
	s.set_cubes(out)
	s.transform = xf
	s.set_fade(clampf(1.0 - age / life, 0.0, 1.0), dim)
	return age < life


## The unravel: cells peel off in reverse stroke order over `peel` s, each then leaves by the school's law for `life` s.
static func _unravel(s: VoxelShape, base: Array, n_line: int, orders: Array, xf: Transform3D, sc: String, age: float, peel: float, life: float, drift: float, dim: float) -> bool:
	var out := []
	var g := Vector3.ZERO
	var v0 := Vector3.ZERO
	match sc:
		"fire":
			v0 = Vector3(0, drift, 0)
			g = Vector3(0, 0.9, 0)
		"water":
			g = Vector3(0, -9.8, 0)
		"earth":
			g = Vector3(0, -12.0, 0)
		"air":
			v0 = Vector3(drift * 1.6, drift * 0.4, 0)
		"ice":
			v0 = Vector3(0, -drift * 0.3, 0)
		_:
			g = Vector3(0, -4.0, 0)
	var wg := xf.basis.inverse() * g
	var wv := xf.basis.inverse() * v0
	var k := 0
	for c: Array in base:
		var o := float(orders[mini(k, orders.size() - 1)]) if k < n_line else 1.0
		k += 1
		var t0 := (1.0 - o) * peel
		var a := age - t0
		var c2: Array = c.duplicate()
		if a > 0.0:
			if a > life:
				continue
			var hang := 0.3 if sc == "telekinesis" else 0.0
			var aa := maxf(0.0, a - hang)
			c2[0] = (c[0] as Vector3) + wv * aa + wg * 0.5 * aa * aa
			c2[3] = float(c[3]) * (1.0 - a / life) * (1.0 - a / life)
			c2[1] = float(c[1]) * (1.0 - 0.5 * a / life)
		else:
			c2[3] = float(c[3]) * 0.7
		out.append(c2)
	s.set_cubes(out)
	s.transform = xf
	s.set_fade(1.0, dim)
	return age < peel + life


## Frees a node of this form's if it is still there (a part may have freed it already).
static func _kill(nd: Variant) -> void:
	if nd != null and is_instance_valid(nd) and nd is Node:
		SpellFx._free(nd as Node)
