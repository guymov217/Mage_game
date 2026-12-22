class_name TetherFx
extends RefCounted
## The TETHER form (bible 4.8; DESIGN "שלוש צורות חדשות", קשירה): a cord of the school's matter between two things that
## pulls them together; it reels, strains and snaps. Drawing only: the pull is the physics' (a spring constraint); the lab
## (or P3-2 from the joint) hands this file the ends, the slack and the tension every frame (set_pull), and calls snap().
##   Charge    3.2          the orb at the wand
##   Release   N            pinpoint and ring; the HEAD (a barbed hook of the school) flies at x0.8 a bolt, paying the cord
##                          out behind it from the wand, slack and sagging
##   Latch     L            the head bites (a small impact, 0.2 of the power) and its three barbs clamp shut in 6 frames;
##                          until the second end is set the cord stays slack from the wand
##   Second    S            (anchor_b(): the second click) the cord's wand end lashes to the point in 8 frames and bites
##   Pull      while reeling the cord straightens as the slack goes, its matter FLOWS toward the reeling end, its core
##                          brightens with the tension
##   Strain    tension > 70% of its break force: it trembles sideways at 15 Hz, gaps open in it, its weakest point glows
##                          toward white and sheds the school's matter every 6 frames
##   Snap      B            (snap()) a white pinpoint at the break, the two halves whip back to their anchors in 10 frames and
##                          end by the school's law; or, at the end of its time, it goes slack and dissolves from the middle
## Per school (2.2): fire a braided rope of flame, tongues licking up off it, embers; water a dark flowing rope with a white
## crest, bands running along it, drops falling from it; earth a heavy chain of stone links with gold seam pins, the deepest
## sag; air no rope at all: a draft line of twin dashed spirals streaming along, mostly empty; ice a faceted frozen rope with
## dark edge lines and glints, frost at both anchors, rigid at its shortest; telekinesis the unseen hand's rod: dead straight,
## a thin violet line with lens beads sliding along it, a dark-hearted grip at each end.
## Every number: data/vfx_new_forms.json ("nf.tether.*", "nf.rule.tether").

const FPS := 60.0

var fx: SpellFx
var school := "fire"
var state := "charge"               # charge, fly, latched, lashing, tied, snapped, ended, gone
var head: VoxelShape = null
var cord: VoxelShape = null
var halves: VoxelShape = null
var a_node: Node3D = null
var a_local := Vector3.ZERO
var a_world := Vector3.ZERO
var b_node: Node3D = null
var b_local := Vector3.ZERO
var b_world := Vector3.ZERO
var b_set := false
var latch_f := -1
var lash_f := -1
var snap_f := -1
var end_f_ := -1
var tension_k := 0.0                # tension over the break force (0..1+), from the physics
var slack_m := 0.0                  # how much longer the cord is than the gap between its ends
var strained := false
var snap_u := 0.5
var head_m := 0.2
var peak := {"cubes": 0, "shapes": 0}
var _light := -1
var _head_dir := Vector3.FORWARD
var _snap_p := Vector3.ZERO
var _snap_a := Vector3.ZERO
var _snap_b := Vector3.ZERO
var _last_shed := -100
var _paid := 0.0


func _init(owner: SpellFx) -> void:
	fx = owner
	school = fx.school
	head_m = NfData.by_size("nf.tether.head_m", fx.size)


# ------------------------------------------------------------------------------------------------ the beats

func frame(k: int) -> void:
	if k == fx.fire_f:
		_fire()
	if k == fx.impact_f and state == "fly":
		_latch()
	if state == "lashing" and k >= lash_f + int(NfData.dict("nf.tether.latch").lash_frames):
		_bite_b()
	if not fx.has_meta(&"tether_head") and latch_f >= 0 and state in ["latched", "tied"] and k >= latch_f + int(float(NfData.dict("nf.rule.tether").duration_s) * FPS):
		_end()
	if state == "tied" and not strained and tension_k >= float(NfData.dict("nf.tether.strain").at):
		strained = true
		fx.mark_beat("strain")
		fx._cue("tether_strain", mid())
	if state == "tied" and tension_k >= float(NfData.dict("nf.tether.strain").at) and k - _last_shed >= int(NfData.dict("nf.tether.strain").shed_every_f):
		_last_shed = k
		fx._spawn(school + ".tail", "strain", mid(), Vector3.UP, fx.mult * 0.25, "")
	if end_f_ > 0 and k >= end_f_:
		_gone()


func _fire() -> void:
	fx._release(true)
	fx.phase = "travel"
	state = "fly"
	fx.director.governor.set_kind(fx.id, "threat" if fx.threat else "travel")
	head = VoxelShape.new()
	head.name = "TetherHead"
	fx.add_child(head)
	cord = VoxelShape.new()
	cord.name = "Cord"
	fx.add_child(cord)
	_head_dir = fx.aim
	if fx._light > 0:
		fx.director.lights.release(fx._light)
		fx._light = -1
	var li: Dictionary = VfxData.school(school, "light")
	_light = fx.director.lights.request("threat" if fx.threat else "travel", fx.pal.color(school, "light"), float(li.energy) * 0.7, float(li.range) * 0.7, fx.from)
	fx._spawn(school + ".travel", "travel", fx.from, fx.aim, fx.mult * 0.4, "body", true)


func _latch() -> void:
	state = "latched"
	latch_f = fx.f
	fx.mark_beat("latch")
	fx.phase = "impact"
	a_world = fx.to
	var h: Variant = fx.get_meta("nf_host") if fx.has_meta("nf_host") else null
	if h is Node3D and is_instance_valid(h):
		a_node = h
		a_local = a_node.global_transform.affine_inverse() * a_world
	fx._stop_follow("body")
	_bite(a_world, fx.normal, float(NfData.dict("nf.tether.latch").bite_k), "latch")
	# (the cord stays slack from the wand until the second end is set: DESIGN, the second click's window)
	b_world = fx.tip()


func _bite(p: Vector3, nrm: Vector3, k: float, beat: String) -> void:
	var hi := VoxelShape.new()
	fx.add_child(hi)
	var hb := SpellFx._basis_up(nrm)
	fx._part(hi, "hero", HeroFx.life(school, "impact") / FPS, {"beat": "impact", "at": p + nrm.normalized() * 0.01, "basis": hb, "k": fx.hero_k * k,
		"seed": VfxSeed.of(fx.id, "bite_" + beat), "up": hb.inverse() * Vector3.UP, "surface": fx.surface})
	fx._spawn(school + ".impact", beat, p, nrm, fx.mult * k, "")
	fx._cue("impact", p)
	var li: Dictionary = VfxData.school(school, "light")
	fx.director.lights.request("impact", fx.pal.color(school, "light"), float(li.energy) * k * 2.0, float(li.range) * 0.6, p + nrm.normalized() * 0.2)


## The second click (bible 4.8 Second): the cord's wand end lashes to `p` on `node` (null: the floor or a fixed point).
func anchor_b(node: Node3D, p: Vector3) -> void:
	if state != "latched":
		return
	state = "lashing"
	lash_f = fx.f
	fx.mark_beat("second")
	b_node = node
	if node != null:
		b_local = node.global_transform.affine_inverse() * p
	_snap_b = p
	_snap_a = b_world


func _bite_b() -> void:
	state = "tied"
	b_set = true
	b_world = _snap_b
	fx.mark_beat("tied")
	var nrm := (a_world - b_world).normalized()
	_bite(b_world, nrm, float(NfData.dict("nf.tether.latch").second_bite_k), "second")


## The physics' state this frame (bible 4.8 Pull and Strain): `tension_k_` the tension over the break force, `slack_` the
## cord's length over the gap (m, 0 when taut).
func set_pull(tension_k_: float, slack_: float) -> void:
	tension_k = maxf(0.0, tension_k_)
	slack_m = maxf(0.0, slack_)


## The cord breaks at `u` along it (0 at end A, 1 at end B): bible 4.8 Snap.
func snap(u := 0.5) -> void:
	if state != "tied" and state != "latched":
		return
	state = "snapped"
	snap_f = fx.f
	snap_u = u
	fx.mark_beat("snap")
	_snap_a = a_world
	_snap_b = b_world
	_snap_p = point_at(u)
	var sn: Dictionary = NfData.dict("nf.tether.snap")
	var pin := VoxelShape.new()
	var v := float(VfxData.arr("vfx.voxel_m")[0])
	var cubes := []
	for p: Vector3 in VoxelShape.shell_cells(Vector3.ONE * 0.08, v):
		cubes.append(VoxelShape.cube(p, v, fx.pal.color(school, "core"), float(sn.flash_energy), 0.0))
	pin.set_cubes(cubes)
	pin.position = _snap_p
	fx.add_child(pin)
	fx._part(pin, "flash", 4.0 / FPS, {})
	var side := (_snap_b - _snap_a).cross(Vector3.UP).normalized()
	fx._spawn(school + ".impact", "snap", _snap_p, side, fx.mult * float(sn.burst_k), "")
	fx._spawn(school + ".impact", "snap2", _snap_p, -side, fx.mult * float(sn.burst_k), "")
	match school:
		"ice":
			for k in 3:
				fx._spawn("ice.impact", "snap_shatter%d" % k, _snap_a.lerp(_snap_b, 0.2 + 0.3 * float(k)), Vector3.UP, fx.mult * 0.35, "", false, 1.0, "", float(k) * 2.0 / FPS)
		"air", "telekinesis":
			fx._impact_school_extras(_snap_p, side, 0.6)
		"fire":
			fx._spawn("fire.tail", "snap_smoke", _snap_p, Vector3.UP, fx.mult * 0.8, "")
		"water":
			fx._spawn("water.impact", "snap_splash", _snap_p, Vector3.DOWN, fx.mult * 0.5, "")
		"earth":
			fx._spawn("earth.impact", "snap_links", _snap_p, Vector3.UP, fx.mult * 0.45, "")
	fx._cue("tether_snap", _snap_p)
	fx._cue("impact", _snap_p)
	fx.director.feel.impact_near(1, fx.director.eye_pos().distance_to(_snap_p))
	_kill(cord)
	cord = null
	halves = VoxelShape.new()
	halves.name = "CordHalves"
	fx.add_child(halves)
	end_f_ = snap_f + int(sn.end_frames)
	if _light > 0:
		fx.director.lights.release(_light)
		_light = -1
	fx.director.lights.request("impact", fx.pal.color(school, "light"), float((VfxData.school(school, "light") as Dictionary).energy) * 1.6, 2.0, _snap_p)


func _end() -> void:
	state = "ended"
	fx.mark_beat("end")
	snap_f = fx.f
	_snap_a = a_world
	_snap_b = b_world
	end_f_ = fx.f + 30
	if _light > 0:
		fx.director.lights.release(_light)
		_light = -1


func _gone() -> void:
	state = "gone"
	end_f_ = -1
	for s: Node in [head, cord, halves]:
		_kill(s)
	head = null
	cord = null
	halves = null
	fx.end_f = fx.f + 1


func dispose() -> void:
	if _light > 0 and is_instance_valid(fx.director):
		fx.director.lights.release(_light)
		_light = -1


func tied() -> bool:
	return state == "tied"


func mid() -> Vector3:
	return point_at(0.5)


## A point `u` along the cord as it hangs now (0 at end A).
func point_at(u: float) -> Vector3:
	var sag := _sag()
	return a_world.lerp(b_world, u) + Vector3.DOWN * sag * 4.0 * u * (1.0 - u)


func _sag() -> float:
	if state=="tied" and fx.has_meta(&"earth_strut"):
		return 0.0
	var sd: Dictionary = NfData.school("nf.tether.school", school)
	var gap := a_world.distance_to(b_world)
	return sqrt(maxf(0.0, 0.375 * gap * slack_m)) * float(sd.sag) * float(NfData.dict("nf.tether.cord").sag_k) * 2.0


# ------------------------------------------------------------------------------------------------ every render frame

func update(eye: Vector3, _dt: float) -> void:
	var ff := fx.t * FPS
	if state == "fly":
		var u := clampf((fx.t - float(fx.fire_f) / FPS) * fx.speed / maxf((fx.to - fx.from).length(), 0.01), 0.0, 1.0)
		a_world = fx.get_meta(&"tether_head", fx.orb_pos().lerp(fx.to, u))
		b_world = fx.tip()
		_paid = a_world.distance_to(b_world)
		# (paid out behind the head: slack and sagging while it flies)
		slack_m = _paid * 0.12
		fx._follow("body", a_world)
	elif a_node != null and is_instance_valid(a_node):
		a_world = a_node.global_transform * a_local
	if state == "latched":
		b_world = fx.tip()
		slack_m = maxf(slack_m, a_world.distance_to(b_world) * 0.1)
	elif state == "lashing":
		var lf := float(NfData.dict("nf.tether.latch").lash_frames)
		var u := clampf((ff - float(lash_f)) / lf, 0.0, 1.0)
		var e := 1.0 - (1.0 - u) * (1.0 - u)
		var target := b_node.global_transform * b_local if b_node != null and is_instance_valid(b_node) else _snap_b
		_snap_b = target
		b_world = _snap_a.lerp(target, e) + Vector3.UP * sin(u * PI) * 0.6
		slack_m = a_world.distance_to(b_world) * 0.08 * (1.0 - u) + slack_m * u
	elif state == "tied" and b_node != null and is_instance_valid(b_node):
		b_world = b_node.global_transform * b_local
	if head != null:
		_draw_head(ff)
	if cord != null:
		var step := int(floorf(fx.t * VfxData.f("vfx.texture_step_hz")))
		var cubes := _stone_chain() if school == "earth" and fx.has_meta(&"tether_head") \
			else cord_cubes(school, a_world, b_world, _sag(), tension_k, fx.t, step, fx.id, fx.pal)
		if school == "ice" and state == "tied" and fx.has_meta(&"ice_rigid"):
			_frost_cuffs(cubes)
		cord.set_cubes(cubes)
		cord.transform = Transform3D.IDENTITY
		cord.set_fade(1.0, fx.dim)
		peak.cubes = maxi(int(peak.cubes), cubes.size() + (head.count if head != null else 0))
		peak.shapes = maxi(int(peak.shapes), 2)
		fx._follow("cord", mid())
	if halves != null:
		var sn: Dictionary = NfData.dict("nf.tether.snap")
		var age := (ff - float(snap_f)) / FPS
		var cubes := snap_cubes(school, _snap_a, _snap_b, _snap_p, snap_u, age, state == "ended", fx.id, fx.pal, director_floor())
		halves.set_cubes(cubes)
		halves.set_fade(clampf(1.0 - (age - float(sn.fall_s)) / 0.3, 0.0, 1.0) if state == "snapped" else clampf(1.0 - age / 0.5, 0.0, 1.0), fx.dim)
		if head != null:
			head.set_fade(clampf(1.0 - age / 0.4, 0.0, 1.0), fx.dim)
	elif state == "ended" and cord == null:
		pass
	if state == "ended" and cord != null:
		_kill(cord)
		cord = null
		halves = VoxelShape.new()
		fx.add_child(halves)
	if _light > 0:
		var p := a_world if state == "fly" else mid()
		fx.director.lights.move(_light, p)
		fx.director.lights.set_energy(_light, float((VfxData.school(school, "light") as Dictionary).energy) * (0.5 + 0.8 * minf(tension_k, 1.2)))


func director_floor() -> float:
	return fx.director.floor_y


## Three six-point crystals lock around the narrow cord while it resists
## compression. Visible even looking down the line. Same batch, 24 cells.
func _frost_cuffs(out: Array) -> void:
	var span := b_world - a_world
	if span.length_squared() < 0.01:
		return
	var axes := SpellFx._basis_fwd(span.normalized())
	var centre := mid()
	var width := float(NfData.school("nf.tether.school", "ice").w)
	var blue := fx.pal.color("ice", "edge")
	var white := fx.pal.color("ice", "core")
	for i in 6:
		var angle := i * TAU / 6.0
		var spoke := (axes.x * cos(angle) + axes.y * sin(angle)) * width
		for u: float in [0.24, 0.76]:
			out.append(VoxelShape.cube(a_world + span * u + spoke, width, blue, 0.55, 1.0))
		out.append(VoxelShape.cube(centre + spoke, 1.2 * width, blue, 0.64, 1.0))
		out.append(VoxelShape.cube(centre + spoke * 2.0, width * 0.86, white, 1.4, 0.0))


## Open alternating links, with the gold pins running towards the second
## anchor. One existing MultiMesh, fewer cells than the fine preview braid.
## A caster looking straight down the chain still sees the side-facing links.
func _stone_chain() -> Array:
	if state=="tied" and fx.has_meta(&"earth_strut"):
		return _stone_strut()
	var out := []
	var span := b_world - a_world
	var gap := span.length()
	if gap < 0.05:
		return out
	var width := float(NfData.school("nf.tether.school", "earth").w)
	var links := clampi(ceili(gap / (width * 2.55)), 1, 80)
	var pitch := gap / links
	var sag := _sag()
	var load_k := clampf(tension_k, 0.0, 1.0)
	var stress := smoothstep(0.7, 1.0, load_k)
	var stone := fx.pal.color("earth", "body")
	var seam := fx.pal.color("earth", "core")
	var amber := seam.lerp(Color("ffbf4d"), 0.52)
	var bright := seam.lerp(Color("fff1be"), 0.55)
	var pace := float(NfData.dict("nf.tether.cord").flow_mps)
	for i in links:
		var u := (i + 0.5) / links
		var bell := 4.0 * u * (1.0 - u)
		var at := a_world + span * u + Vector3.DOWN * (sag * bell)
		var axis := (span + Vector3.DOWN * (4.0 * sag * (1.0 - 2.0 * u))).normalized()
		var side := axis.cross(Vector3.UP)
		side = side.normalized() if side.length_squared() > 0.0001 else Vector3.RIGHT
		at += side * (0.021 * stress * bell * sin(fx.t * 53.0 + u * TAU))
		var rib := side.rotated(axis, (i % 2) * PI * 0.5 + 0.28)
		var pulse := pow(maxf(0.0, cos(TAU * (u * gap - pace * fx.t) / 1.55)), 4.0)
		var hot := clampf(pulse * 0.75 + load_k * 0.32 + stress * bell * 0.4, 0.0, 1.0)
		var edge := stone.lerp(amber, 0.34 + 0.42 * hot)
		var length := pitch * 0.60
		var radius := width * 0.73
		# Chamfered stone corners and polished studs at each crossing.
		for sign_: float in [-1.0, 1.0]:
			for k in range(-2, 3):
				var corner := absi(k) == 2
				var p := at + axis * (k * length * 0.405) + rib * (sign_ * radius * (0.7 if corner else 1.0))
				var gold := k == 0 or (corner and i % 3 == 0)
				var pigment := amber.lerp(bright, hot) if gold else edge
				var glow := 0.92 + 0.92 * hot if gold else 0.22 + 0.26 * hot
				out.append(VoxelShape.cube(p, width * (0.84 if gold else 0.77), pigment, glow, 1.0))
		out.append(VoxelShape.cube(at + axis * length, width * 0.86, bright, 1.18 + hot, 0.0))
		out.append(VoxelShape.cube(at - axis * length, width * 0.86, amber, 0.92 + hot, 0.0))
	return out


## The reversed chain locks into a basalt piston. A socket at the centre
## sends inlaid chevrons out to both brass shoes. Near fracture the seams
## turn to amber. The same voxel batch draws the entire telescoping shaft.
func _stone_strut() -> Array:
	var out := []
	var span := b_world-a_world
	var gap := span.length()
	if gap<0.05:
		return out
	var axis := span/gap
	var side := axis.cross(Vector3.UP)
	side = side.normalized() if side.length_squared()>0.0001 else Vector3.RIGHT
	var up := side.cross(axis).normalized()
	var width := float(NfData.school("nf.tether.school","earth").w)
	var stone := fx.pal.color("earth","body").lerp(Color("182d40"),0.65)
	var amber := fx.pal.color("earth","core").lerp(Color("ffca66"),0.72)
	var load_k := clampf(tension_k,0.0,1.0)
	var seam := Color("61ffda").lerp(amber,smoothstep(0.56,0.93,load_k))
	var cells := clampi(ceili(gap/width),2,176)
	var speed := float(NfData.dict("nf.tether.cord").flow_mps)
	for i in cells:
		var u := (i+0.5)/cells
		var at := a_world+span*u
		var travel := absf(u-0.5)*gap
		var hot := pow(maxf(0.0,cos(TAU*(travel-speed*fx.t)/1.3)),4.0)
		var sleeve := travel<width*2.0 or mini(i,cells-1-i)<2
		var edge := stone.lerp(amber,0.75 if sleeve else 0.11+0.08*(i%2))
		out.append(VoxelShape.cube(at,width*(2.32 if sleeve else 1.52),edge,0.31,1.0))
		for sign_: float in [-1.0,1.0]:
			var rib := (side+up*sign_).normalized()
			var radius := width*(1.24 if sleeve else 0.86)
			out.append(VoxelShape.cube(at+rib*radius,width*0.73,seam,0.64+hot+load_k*0.36,0.0))
			out.append(VoxelShape.cube(at-rib*radius,width*0.73,seam,0.64+hot+load_k*0.36,0.0))
	# Each pair opens outwards from the piston, readable from the side or above.
	var marks := clampi(floori(gap/1.9),1,8)
	for sign_: float in [-1.0,1.0]:
		for i in marks:
			var u := 0.5+sign_*(i+0.5)*0.5/marks
			var tip := a_world+span*u
			for d: Vector3 in [up,-up,side,-side]:
				out.append(VoxelShape.cube(tip+d*width*1.35,width*0.86,amber,1.0,1.0))
				out.append(VoxelShape.cube(tip+d*width*2.0-axis*sign_*width*0.85,width*0.88,seam,1.2,0.0))
	return out


## The head: the school's travel body at head size, three barbs swept back from its nose; once latched it rests at end A,
## its nose in the surface, the barbs clamped (30 -> 8 degrees over 6 frames).
func _draw_head(ff: float) -> void:
	var step := int(floorf(fx.t * VfxData.f("vfx.texture_step_hz")))
	var cubes := VoxelShape.body(school, head_m, "travel", VfxSeed.rng(fx.id, "head", step), fx.pal)
	var clamp_u := 0.0
	if latch_f >= 0:
		clamp_u = clampf((ff - float(latch_f)) / float(NfData.dict("nf.tether.latch").clamp_frames), 0.0, 1.0)
	var ang := deg_to_rad(lerpf(32.0, 8.0, clamp_u))
	var v := float(VfxData.arr("vfx.voxel_m")[0])
	var ec := fx.pal.color(school, "edge") if school != "water" and school != "earth" else fx.pal.color(school, "core")
	for b in 3:
		var a := TAU * float(b) / 3.0
		var out := Vector3(cos(a), sin(a), 0.0)
		for s in 6:
			var r := float(s) * v
			cubes.append(VoxelShape.cube(Vector3(0, 0, -head_m * 0.45) + out * sin(ang) * r + Vector3(0, 0, r * cos(ang)), v, ec, 1.4, 0.0))
	head.set_cubes(cubes)
	var dir := fx.aim
	if latch_f >= 0:
		dir = (a_world - b_world).normalized() if a_world.distance_to(b_world) > 0.05 else _head_dir
		_head_dir = dir
	head.transform = Transform3D(SpellFx._basis_fwd(dir), a_world - dir * head_m * (0.25 if latch_f >= 0 else 0.0))
	head.set_fade(1.0, fx.dim)


## The cord's cubes in the world from `a` to `b` (bible 4.8, per school), hanging `sag` m at its middle, at tension `tk`.
static func cord_cubes(sc: String, a: Vector3, b: Vector3, sag: float, tk: float, t: float, step: int, seed_: int, pal: VfxPalette) -> Array:
	var out := []
	var cd: Dictionary = NfData.dict("nf.tether.cord")
	var sd: Dictionary = NfData.school("nf.tether.school", sc)
	var stn: Dictionary = NfData.dict("nf.tether.strain")
	var L := a.distance_to(b)
	if L < 0.05:
		return out
	var v := float(VfxData.arr("vfx.voxel_m")[1]) * 0.5
	var N := maxi(2, int(ceil(L / v)))
	var T := (b - a) / L
	var s1 := T.cross(Vector3.UP)
	s1 = s1.normalized() if s1.length() > 0.01 else Vector3.RIGHT
	var s2 := T.cross(s1).normalized()
	var w := float(sd.w)
	var en := float(sd.energy)
	var strain := clampf((tk - float(stn.at)) / (1.0 - float(stn.at)), 0.0, 1.0)
	var r := RandomNumberGenerator.new()
	r.seed = VfxSeed.of(seed_, "cord", step)
	var flow := t * float(cd.flow_mps)
	var jit := float(stn.jitter_m) * strain * (1.0 if step % 2 == 0 else -1.0)
	var bright := en * (1.0 + 0.6 * minf(tk, 1.0))
	for i in N + 1:
		var u := float(i) / float(N)
		var bell := 4.0 * u * (1.0 - u)
		var p := a.lerp(b, u) + Vector3.DOWN * sag * bell + s1 * jit * bell * sin(u * PI * 3.0 + float(step))
		if strain > 0.0 and r.randf() < float(stn.gap) * strain * bell:
			continue
		var stress := strain * clampf(1.0 - absf(u - 0.5) / 0.15, 0.0, 1.0)
		var d := u * L - flow
		match sc:
			"fire":
				for s in 2:
					var ph := d * TAU * 3.0 + PI * float(s)
					var off := (s1 * cos(ph) + s2 * sin(ph)) * w * 0.4
					out.append(VoxelShape.cube(p + off, v * 1.4, pal.color("fire", "body").lerp(pal.color("fire", "core"), stress) if s == 0 else pal.color("fire", "edge"), bright, 0.0))
				if i % 2 == 0:
					out.append(VoxelShape.cube(p, v * 0.8, pal.color("fire", "accent"), bright * 1.3, 0.0))
				if i % 4 == 0 and r.randf() < 0.6:
					var hgt := r.randi_range(1, 3)
					for hh in hgt:
						out.append(VoxelShape.cube(p + Vector3.UP * (w * 0.5 + float(hh) * v), v * (1.0 - 0.25 * float(hh)), pal.color("fire", "body") if hh == 0 else pal.color("fire", "accent"), bright, 0.0))
			"water":
				var band := int(floorf(d / (v * 2.0))) % int(cd.bands) == 0
				for o: Vector3 in [s1 * w * 0.25, -s1 * w * 0.25]:
					out.append(VoxelShape.cube(p + o - Vector3.UP * w * 0.15, v * 1.5, pal.color("water", "accent") if band else pal.color("water", "body"), (0.6 if band else 0.12) * (1.0 + stress * 3.0), 1.0, 1.0))
				out.append(VoxelShape.cube(p + Vector3.UP * w * 0.3, v, pal.color("water", "core"), bright * 0.85, 0.0))
			"earth":
				var link := int(floorf(d / (v * 3.0)))
				var lu := fposmod(d, v * 3.0) / (v * 3.0)
				var side := s1 if link % 2 == 0 else s2
				var cols: Array = [pal.color("earth", "body"), pal.color("earth", "accent"), pal.color("earth", "edge")]
				# (a thin gold seam runs through every link, so the chain reads as a line at 12 m; the knot between links is its bright pin)
				if lu < 0.34 or lu >= 0.67:
					out.append(VoxelShape.cube(p, v * 0.5, pal.color("earth", "core"), bright * 0.45 * (1.0 + stress), 0.0))
				if lu < 0.34:
					out.append(VoxelShape.cube(p + side * w * 0.4, v * 1.6, cols[link % 3], 0.0, 1.0))
					out.append(VoxelShape.cube(p - side * w * 0.4, v * 1.6, cols[(link + 1) % 3], 0.0, 1.0))
				elif lu < 0.67:
					out.append(VoxelShape.cube(p, v * 0.8, pal.color("earth", "core"), bright * (1.0 + stress * 1.5), 0.0))
				else:
					out.append(VoxelShape.cube(p + side * w * 0.4, v * 1.4, cols[(link + 2) % 3], 0.0, 1.0))
					out.append(VoxelShape.cube(p - side * w * 0.4, v * 1.4, cols[link % 3], 0.0, 1.0))
			"air":
				for s in 2:
					var ph := d * TAU * 2.5 + PI * float(s)
					if int(floorf(d / v + float(s) * 3.0)) % 4 >= 2:
						continue
					var off := (s1 * cos(ph) + s2 * sin(ph)) * w * 0.6
					out.append(VoxelShape.cube(p + off, v * 0.6, pal.color("air", "body") if (i + s) % 6 != 0 else pal.color("air", "core"), bright, 0.0))
			"ice":
				var facet := int(floorf(u * L / (v * 3.0))) % 2
				var edge := i % 3 == 0
				for o: Vector3 in [s2 * w * 0.22, -s2 * w * 0.22]:
					var top := o.dot(Vector3.UP) > 0.0
					var col := pal.color("ice", "edge") if edge else (pal.color("ice", "accent") if top == (facet == 0) else pal.color("ice", "body"))
					out.append(VoxelShape.cube(p + o, v * 1.4, col.lerp(pal.color("ice", "core"), stress), en * (0.9 if edge else 0.4), 0.0 if edge else 1.0, 0.8))
				if r.randf() < 0.05:
					out.append(VoxelShape.cube(p + Vector3.UP * w * 0.4, v, pal.color("ice", "core"), 3.0, 0.0))
			_:
				out.append(VoxelShape.cube(p, v * 0.7, pal.color("telekinesis", "core") if i % 3 == 0 else pal.color("telekinesis", "body").lerp(pal.color("telekinesis", "core"), stress), bright, 0.0))
				var bead := fposmod(d, 0.6)
				if bead < v:
					for k in 8:
						var aa := TAU * float(k) / 8.0
						out.append(VoxelShape.cube(p + (s1 * cos(aa) + s2 * sin(aa)) * 0.05, v * 0.7, pal.color("telekinesis", "body"), bright * 0.8, 0.0))
					out.append(VoxelShape.cube(p, v * 1.6, Color(0.07, 0.04, 0.1), 0.0, 0.0))
	if sc == "telekinesis" or sc == "ice":
		# the grips at the ends: telekinesis a dark-hearted lens ring, ice a frost patch
		for e: Vector3 in [a, b]:
			for k in 10:
				var aa := TAU * float(k) / 10.0
				var c := pal.color(sc, "body") if sc == "telekinesis" else pal.color("ice", "accent")
				out.append(VoxelShape.cube(e + (s1 * cos(aa) + s2 * sin(aa)) * 0.09, v, c, en * 0.7, 0.0 if sc == "telekinesis" else 1.0, 0.8))
	return out


## After a snap (or at its end: `ended`, it goes slack where it is and dissolves): the two halves whip back from the break
## to their anchors in 10 frames and fall or fade by the school's law.
static func snap_cubes(sc: String, a: Vector3, b: Vector3, p: Vector3, u: float, age: float, ended: bool, seed_: int, pal: VfxPalette, floor_y: float) -> Array:
	var sn: Dictionary = NfData.dict("nf.tether.snap")
	var rec := clampf(age * FPS / float(sn.recoil_frames), 0.0, 1.0)
	var e := 1.0 - (1.0 - rec) * (1.0 - rec)
	var out := []
	var g := 12.0 if sc == "earth" else (9.8 if sc == "water" else (0.0 if sc in ["air", "telekinesis", "fire"] else 4.0))
	var drop := 0.5 * g * maxf(0.0, age - 0.1) * maxf(0.0, age - 0.1)
	if ended:
		var cc := cord_cubes(sc, a, b, a.distance_to(b) * 0.12 * minf(age * 3.0, 1.0), 0.0, age, int(age * 15.0), seed_, pal)
		var keep := []
		var L := a.distance_to(b)
		for c: Array in cc:
			var q: Vector3 = c[0]
			var uu := clampf((q - a).dot((b - a) / maxf(L, 0.01)) / maxf(L, 0.01), 0.0, 1.0)
			if absf(uu - 0.5) > age * 1.4:
				keep.append(c)
		return keep
	var side := (b - a).cross(Vector3.UP).normalized() if (b - a).cross(Vector3.UP).length() > 0.01 else Vector3.RIGHT
	for half in 2:
		var anchor := a if half == 0 else b
		var free := p.lerp(anchor, e * 0.85) + side * sin(rec * PI) * float(sn.whip_m) * (1.0 if half == 0 else -1.0)
		var hc := cord_cubes(sc, anchor, free, anchor.distance_to(free) * 0.15 * rec, 0.0, age, int(age * 15.0) + half * 7, seed_ + half, pal)
		var L := anchor.distance_to(free)
		for c: Array in hc:
			var q: Vector3 = c[0]
			var along := clampf((q - anchor).length() / maxf(L, 0.01), 0.0, 1.0)
			q += Vector3.DOWN * drop * along
			q.y = maxf(q.y, floor_y + 0.03)
			var c2: Array = c.duplicate()
			c2[0] = q
			if sc == "fire":
				c2[3] = float(c[3]) * clampf(1.0 - age / 0.6, 0.0, 1.0)
			out.append(c2)
	return out


## Frees a node of this form's if it is still there (a part may have freed it already).
static func _kill(nd: Variant) -> void:
	if nd != null and is_instance_valid(nd) and nd is Node:
		SpellFx._free(nd as Node)
