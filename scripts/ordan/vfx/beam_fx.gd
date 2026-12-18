class_name BeamFx
extends SpellFx
## The BEAM form (docs/style/spell_vfx_bible.md 4.3; DESIGN "הסיומים: קרן"): a held channel from the wand to what it
## touches, for every MVP school. Beats (60-fps frames, from the effect's start):
##   charge     the orb at the wand tip, stretched 1.3x along the aim (SpellFx's charge: draw, then aim, bible 3.2)
##   strike     frame N: the release (pinpoint, ring, streak, kick, sound); the front shoots out at 120 m/s with the
##              release pinpoint riding its tip; the first contact is the beat "impact" (hitstop by its energy, the decal)
##   sustain    while held (spell.duration_s.beam at most): a square-section core rod, the school's sheath and body
##              scrolling ALONG the beam at the school's flow, the contact flower (a continuous small impact: the school's
##              hero impact looped small, plus its secondaries and the surface's own: stone chips, wood splinters, blood
##              beads on a body), the one light riding the contact point; the beam follows the aim at most
##              beam.follow_deg_per_s; the target takes a tick every 0.1 s (on_impact)
##   mana drain when the mana runs out before the button comes up: the beam thins to 60% over its last 0.3 s and the orb's
##              glow at the wand flickers down
##   release    button up, beat "stop": the far end retracts toward the wand over 8 frames; the flower's final burst at 50%
##   dissipate  30 frames: the school's residue along the beam's last line (embers and smoke rise, drops and grit fall,
##              glints hang, dashes and ripples spread), then only the decals
## Layers and draw calls (bible 1.1, 6.11: 400 voxels, 5 draw calls, 1 light): the core rod (BoxMesh, fx_beam_rod.gdshader),
## the sheath (a strip facing the eye about the axis, fx_beam_sheath.gdshader), the body (VoxelShape: the school's elements
## and every secondary along the beam, simulated on the CPU from seeded spawns, so a replay is the same) with the contact
## (the flower and its secondaries, built in the contact's frame and drawn in the body's meshes), and for air and
## telekinesis one bounded distortion at the contact. A VoxelShape draws twice (its matter mesh and its energy mesh), so
## the held beam is 4 draws, 5 with the distortion (cost() counts them as drawn: shape_draws).
## Every number: data/vfx_beam.json (BeamFx.dat), the spell's own from data/tuning.json, the shared beats from data/vfx.json.
##   var fx := BeamFx.play(director, {"school": "fire", "from": tip, "to": point, "surface": "stone", "hold_s": 2.0,
##       "aim_fn": func(t): return crosshair, "contact_fn": func(o, d, max_m): return {hit, point, normal, surface}})

const DATA := "res://data/vfx_beam.json"
const ROD_SHADER := "res://art/shaders/vfx/fx_beam_rod.gdshader"
const SHEATH_SHADER := "res://art/shaders/vfx/fx_beam_sheath.gdshader"

const F_FLOOR := 1
const F_STAR := 2
const F_RING := 4
const F_GLOW := 8

static var _table: Dictionary = {}
static var _rod_mats: Dictionary = {}
static var _sheath_mats: Dictionary = {}
static var _box: BoxMesh = null

# options
var hold_s := 1.2                  # how long the button is held, from the click (the strike is inside it)
var mana_s := -1.0                 # seconds of drain the mana pays for from the click (-1: enough)
var aim_fn: Callable               # (effect time s) -> the crosshair point (world)
var contact_fn: Callable           # (origin, dir, max_m) -> {hit, point, normal, surface, collider}

# state
var beam_dir := Vector3.FORWARD
var contact: Dictionary = {}
var reached := false
var reach_f := -1
var stop_f := -1
var mana_limited := false
var R := 0.375                     # the body's radius (m)
var core_w := 0.12                 # the core rod's width (m)
var front := 0.0                   # how far the drawn beam reaches from its origin (m)
## the most it cost: in all, and held (the sustain, once the release's transients are over); "own_": the beam's own
## layers only (core, sheath, body, contact, distortion), without the shared release's emitters that are still dying out
var peak := {"voxels": 0, "draws": 0, "lights": 0, "voxels_sustain": 0, "draws_sustain": 0, "body": 0, "contact": 0,
	"own_voxels_sustain": 0, "own_draws_sustain": 0, "lights_sustain": 0}
var _sd: Dictionary = {}
var _rod: MeshInstance3D = null
var _sheath: MeshInstance3D = null
var _sheath_im: ImmediateMesh = null
var _bshape: VoxelShape = null
var _cshape: VoxelShape = null     # the contact's frame (its cubes are drawn in _bshape's meshes)
var _contact_n := 0
var _dz: FxDistort = null
var _cpu_body: Array = []          # particles along the beam (world): see _particle()
var _cpu_contact: Array = []       # particles at the contact (world)
var _acc: Dictionary = {}          # spawn accumulators (name -> fraction carried)
var _stop_front := 0.0
var _origin := Vector3.ZERO
var _decal_at: Variant = null
var _decal_t := 0.0
var _decal_big := false
var _kept := false
var _elem_n := 0
var _run_m := 0.0                  # the front's reach at the last 60-fps frame (it runs on at strike speed when the
var _run_f := -1                   #   contact moves away or is lost: it never jumps); that frame


# ------------------------------------------------------------------------------------------------ data

static func _load() -> void:
	if not _table.is_empty():
		return
	var fa := FileAccess.open(DATA, FileAccess.READ)
	if fa == null:
		push_error("BeamFx: %s missing" % DATA)
		return
	var parsed: Variant = JSON.parse_string(fa.get_as_text())
	if parsed is Dictionary:
		_table = parsed


## A number of the beam form: BeamFx.dat("vfx.beam.strike_mps") -> 120. A missing key is an error, never a default.
static func dat(key: String) -> Variant:
	_load()
	if not _table.has(key):
		push_error("BeamFx: no key '%s' in %s" % [key, DATA])
		return null
	return (_table[key] as Dictionary).get("value")


static func has_key(key: String) -> bool:
	_load()
	return _table.has(key)


static func keys() -> Array:
	_load()
	return _table.keys().filter(func(k: String) -> bool: return not k.begins_with("_"))


static func entry(key: String) -> Dictionary:
	_load()
	return _table.get(key, {})


## A school's beam look ({} for a school with no beam yet: the neutral fallback draws).
static func school_data(sid: String) -> Dictionary:
	_load()
	var k := "vfx.beam.school." + sid
	return (_table[k] as Dictionary).get("value", {}) if _table.has(k) else {}


## Plays a beam through `d` (the director's play() makes the shared SpellFx; a beam is this class).
static func play(d: VfxDirector, opts: Dictionary) -> BeamFx:
	var fx := BeamFx.new()
	var id_ := int(opts.get("id", d._next_id))
	d._next_id = maxi(d._next_id, id_) + 1
	fx.setup(d, id_, opts)
	d.add_child(fx)
	d.effects.append(fx)
	d.played += 1
	return fx


# ------------------------------------------------------------------------------------------------ setup

func setup(d: VfxDirector, id_: int, o: Dictionary) -> void:
	var oo := o.duplicate()
	oo["form"] = "beam"
	super.setup(d, id_, oo)
	name = "BeamFx_%d" % id
	_sd = school_data(school)
	if _sd.is_empty():
		push_error("BeamFx: no beam look for school '%s' (data/vfx_beam.json)" % school)
		_sd = school_data("fire")
	hold_s = clampf(float(o.get("hold_s", VfxData.f("vfx.form.beam.hold_s"))), 0.0, Tuning.f("spell.duration_s.beam"))
	mana_s = float(o.get("mana_s", -1.0))
	mana_limited = mana_s >= 0.0 and mana_s < hold_s
	if o.has("aim_fn"):
		aim_fn = o.aim_fn
	if o.has("contact_fn"):
		contact_fn = o.contact_fn
	var ce := pow(charge, Tuning.f("spell.charge_radius_exp"))
	var sr := float(Tuning.arr("spell.size_radius")[size]) * ce * size_k
	R = Tuning.f("spell.radius_m.beam") * sr
	core_w = float(dat("vfx.beam.core_m")) * sr
	beam_dir = aim
	contact = {"hit": surface != "none", "point": to, "normal": normal, "surface": surface, "collider": null}
	var run_s := mana_s if mana_limited else hold_s
	stop_f = fire_f + maxi(1, int(round(run_s * FPS)))


# ------------------------------------------------------------------------------------------------ the clock

func advance(dt: float, hold: bool, eye: Vector3) -> void:
	super.advance(dt, hold, eye)
	if done or not is_instance_valid(director):
		return
	var c := cost()
	director.governor.set_load(id, int(c.draws), int(c.voxels))
	_track(c)


func _frame(k: int) -> void:
	_charge_frame(k)
	_beam_frame_k(k)


func _continuous(dt: float, eye: Vector3) -> void:
	super._continuous(dt, eye)
	_beam_draw(eye)


func finish_now() -> void:
	super.finish_now()
	_cpu_body.clear()
	_cpu_contact.clear()


func shed() -> void:
	super.shed()
	_cpu_body.clear()
	_cpu_contact.clear()


## What this beam costs right now (bible 6.11): its live voxels (CPU cubes and any emitter it spawned), its draw calls
## (every visible mesh, shape and emitter) and its lights.
## A VoxelShape's real draw calls: its matter mesh and its energy mesh each draw when they hold cubes, and fading energy
## draws twice (its depth pass, then the additive pass: bible 1.4 "how the voxel shapes keep C1 and C4").
static func shape_draws(s: VoxelShape) -> int:
	if not s.visible:
		return 0
	return (1 if s.matter_count > 0 else 0) + ((2 if s.fading else 1) if s.light_count > 0 else 0)


func cost() -> Dictionary:
	var vox := 0
	var draws := 0
	for n: Variant in [_rod, _sheath, _dz]:
		if is_instance_valid(n) and (n as Node3D).visible:
			draws += 1
	for n: Variant in [_bshape, _cshape]:
		if is_instance_valid(n) and (n as Node3D).visible:
			draws += shape_draws(n as VoxelShape)
	if is_instance_valid(_bshape):
		vox += _bshape.count
	var extra_v := 0
	var extra_d := 0
	for p: Dictionary in parts:
		if p.node is VoxelEmitter:
			extra_v += (p.node as VoxelEmitter).voxels
			extra_d += 1
		elif p.node is VoxelShape and p.node != _bshape and p.node != _cshape:
			extra_v += (p.node as VoxelShape).count
			extra_d += shape_draws(p.node as VoxelShape)
		elif p.node is MeshInstance3D:
			extra_d += 1
	var lights := 1 if _contact_light > 0 and director.lights.alive(_contact_light) else 0
	return {"voxels": vox + extra_v, "draws": draws + extra_d, "lights": lights + (1 if _light > 0 and director.lights.alive(_light) else 0),
		"own_voxels": vox, "own_draws": draws, "body": (_bshape.count - _contact_n) if is_instance_valid(_bshape) else 0,
		"contact": _contact_n}


func _track(c: Dictionary) -> void:
	peak.voxels = maxi(int(peak.voxels), int(c.voxels))
	peak.draws = maxi(int(peak.draws), int(c.draws))
	peak.lights = maxi(int(peak.lights), int(c.lights))
	peak.body = maxi(int(peak.body), int(c.body))
	peak.contact = maxi(int(peak.contact), int(c.contact))
	peak.elem = maxi(int(peak.get("elem", 0)), _elem_n)
	if reached and f < stop_f and f > reach_f + int(VfxData.dict("vfx.form.beam.frames").strike) * 3:
		# (the steady state: the release's own transients are over)
		peak.voxels_sustain = maxi(int(peak.voxels_sustain), int(c.voxels))
		peak.draws_sustain = maxi(int(peak.draws_sustain), int(c.draws))
		peak.own_voxels_sustain = maxi(int(peak.own_voxels_sustain), int(c.own_voxels))
		peak.own_draws_sustain = maxi(int(peak.own_draws_sustain), int(c.own_draws))
		peak.lights_sustain = maxi(int(peak.lights_sustain), int(c.lights))


# ------------------------------------------------------------------------------------------------ beats (60-fps frames)

func _beam_frame_k(k: int) -> void:
	var tk := float(k) / FPS
	if k < fire_f:
		# (draw, then aim: before the click the orb turns freely with the crosshair)
		if aim_fn.is_valid():
			var want: Vector3 = (aim_fn.call(tk) as Vector3) - tip()
			if want.length() > 0.01:
				aim = want.normalized()
				beam_dir = aim
		return
	if k == fire_f:
		_fire_beam()
	var fr: Dictionary = VfxData.dict("vfx.form.beam.frames")
	if k < stop_f:
		_follow_aim(tk)
	_origin = tip() + beam_dir * (VfxData.f("vfx.orb.reach_m") + core_w)
	if k <= stop_f:
		_query_contact()
	var dist := _dist()
	if k < stop_f:
		var ran := float(dat("vfx.beam.strike_mps")) / FPS * float(k - maxi(_run_f, fire_f - 1))
		_run_m = minf(dist, (0.0 if _run_f < 0 else _run_m) + ran)
		_run_f = k
	if not reached and k < stop_f:
		if bool(contact.hit) and _run_m >= dist:
			_first_contact(k)
	if reached and k < stop_f:
		var every := maxi(1, int(round(VfxData.f("vfx.form.beam.flower_every_s") * FPS)))
		if (k - reach_f) % every == 0:
			_tick()
	if k < stop_f:
		_emit_stream(k)
		if reached:
			_emit_contact(k)
	if k == stop_f:
		_stop()
	var ret := int(fr.retract)
	if k > stop_f and k <= stop_f + ret:
		var a := _stop_front * (1.0 - _retract_u(float(k - 1 - stop_f) / float(ret)))
		var b := _stop_front * (1.0 - _retract_u(float(k - stop_f) / float(ret)))
		_emit_residue(k, b, a)
	if k == stop_f + ret:
		_retracted(k)


func _retract_u(u: float) -> float:
	# (the far end leaves first and accelerates toward the wand)
	var c := clampf(u, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c) * 0.5 + c * 0.5


func _fire_beam() -> void:
	_release(true)
	phase = "travel"
	director.governor.set_kind(id, "threat" if threat else "travel")
	if _light > 0:
		director.lights.release(_light)
		_light = -1
	var pal_ := pal
	var rd: Dictionary = _sd.rod
	_rod = MeshInstance3D.new()
	_rod.name = "BeamCore"
	if _box == null:
		_box = BoxMesh.new()
		_box.size = Vector3.ONE
	_rod.mesh = _box
	_rod.material_override = _rod_material(school, rd, pal_)
	_rod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rod.top_level = true
	_rod.set_instance_shader_parameter("seed", float(id % 997) / 997.0)
	_rod.set_instance_shader_parameter("energy", float(rd.energy))
	_rod.set_instance_shader_parameter("jitter", 0.0 if school == "ice" else 0.35)
	add_child(_rod)
	var sh: Dictionary = _sd.sheath
	_sheath_im = ImmediateMesh.new()
	_sheath = MeshInstance3D.new()
	_sheath.name = "BeamSheath"
	_sheath.mesh = _sheath_im
	_sheath.material_override = _sheath_material(school, sh, pal_)
	_sheath.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sheath.top_level = true
	_sheath.set_instance_shader_parameter("seed", float((id * 7) % 997) / 997.0)
	_sheath.set_instance_shader_parameter("energy", float(sh.energy))
	add_child(_sheath)
	_bshape = VoxelShape.new()
	_bshape.name = "BeamBody"
	_bshape.top_level = true
	add_child(_bshape)
	_cshape = VoxelShape.new()
	_cshape.name = "BeamContact"
	_cshape.top_level = true
	_cshape.visible = false
	add_child(_cshape)


static func _rod_material(sid: String, rd: Dictionary, p: VfxPalette) -> ShaderMaterial:
	if _rod_mats.has(sid):
		return _rod_mats[sid]
	var m := ShaderMaterial.new()
	m.shader = load(ROD_SHADER)
	m.set_shader_parameter("c_in", _col_of(String(rd.c_in), sid, p))
	m.set_shader_parameter("c_out", _col_of(String(rd.c_out), sid, p))
	m.set_shader_parameter("c_crest", _col_of(String(rd.get("crest", "core")), sid, p))
	m.set_shader_parameter("crest_e", float(rd.get("crest_e", 0.0)))
	m.set_shader_parameter("matter", int(rd.matter))
	m.set_shader_parameter("vox", float(VfxData.arr("vfx.voxel_m")[1]))
	m.set_shader_parameter("dash", float(rd.dash))
	m.set_shader_parameter("levels", VfxData.i("vfx.orb.pulse_levels"))
	_rod_mats[sid] = m
	return m


static func _sheath_material(sid: String, sh: Dictionary, p: VfxPalette) -> ShaderMaterial:
	if _sheath_mats.has(sid):
		return _sheath_mats[sid]
	var m := ShaderMaterial.new()
	m.shader = load(SHEATH_SHADER)
	m.set_shader_parameter("pattern", int(sh.pattern))
	m.set_shader_parameter("c_a", _col_of(String(sh.c_a), sid, p))
	m.set_shader_parameter("c_b", _col_of(String(sh.c_b), sid, p))
	m.set_shader_parameter("c_c", _col_of(String(sh.c_c), sid, p))
	m.set_shader_parameter("vox", float(VfxData.arr("vfx.voxel_m")[int(sh.get("vox", 0))]))
	m.set_shader_parameter("cover", float(sh.cover))
	m.set_shader_parameter("turns_m", float(sh.get("turns_m", 1.0)))
	_sheath_mats[sid] = m
	return m


## A colour by palette layer name, "#rrggbb", or "surface" (the touched surface's own first colour; `surf`).
static func _col_of(c: String, sid: String, p: VfxPalette, surf := "") -> Color:
	if c.begins_with("#"):
		return Color.html(c)
	if c == "surface":
		var sp: Dictionary = (dat("vfx.beam.surface") as Dictionary).get(surf, {})
		var cs: Array = sp.get("colors", ["#6d6658"])
		return Color.html(String(cs[0]))
	return p.color(sid, c)


## The beam turns toward the crosshair at most beam.follow_deg_per_s (DESIGN "כוון, ואז צייר"; bible 4.3).
func _follow_aim(tk: float) -> void:
	if not aim_fn.is_valid():
		return
	var want: Vector3 = (aim_fn.call(tk) as Vector3) - _origin
	if want.length() < 0.01:
		return
	want = want.normalized()
	var ang := beam_dir.angle_to(want)
	var cap := deg_to_rad(Tuning.f("beam.follow_deg_per_s")) / FPS
	if ang <= cap:
		beam_dir = want
	else:
		var ax := beam_dir.cross(want)
		if ax.length() < 0.000001:
			ax = Vector3.UP
		beam_dir = beam_dir.rotated(ax.normalized(), cap).normalized()
	aim = beam_dir


func _query_contact() -> void:
	var max_m := float(dat("vfx.beam.max_m"))
	if contact_fn.is_valid():
		var c: Variant = contact_fn.call(_origin, beam_dir, max_m)
		if c is Dictionary:
			contact = c
	else:
		# (no world to ask: the plane of the aim point, square to the first aim)
		var n0: Vector3 = normal
		var den := beam_dir.dot(n0)
		var hit := absf(den) > 0.0001 and (to - _origin).dot(n0) / den > 0.0
		var dd := (to - _origin).dot(n0) / den if hit else max_m
		contact = {"hit": hit and surface != "none", "point": _origin + beam_dir * minf(dd, max_m), "normal": n0, "surface": surface, "collider": null}
	if bool(contact.get("hit", false)):
		to = contact.point
		normal = contact.normal
		surface = String(contact.surface)
	else:
		to = contact.point


func _dist() -> float:
	return (_origin.distance_to(contact.point) if contact.has("point") else float(dat("vfx.beam.max_m")))


## The front touches: beat "impact" (bible 4.3 "contact"): sound, the decal, the hitstop by its energy, the light at the
## contact, the first tick on the target.
func _first_contact(k: int) -> void:
	reached = true
	reach_f = k
	_beat("impact")
	phase = "impact"
	director.governor.set_kind(id, "threat" if threat else "impact")
	var at: Vector3 = contact.point
	_cue("impact", at)
	for sc: String in ["impact_" + surface, "impact_%s_%s" % [school, surface], "impact_" + school]:
		if director.cues.cues.has(sc):
			_cue(sc, at)
	var li: Dictionary = VfxData.school(school, "light")
	_contact_light = director.lights.request("threat" if threat else "travel", pal.color(school, "light"), float(li.energy) * light_k,
		float(li.range), at + (contact.normal as Vector3) * 0.3, {"flicker_hz": float(li.flicker_hz), "flicker_amp": float(li.flicker_amp), "mult": 1.0})
	var jk := float(dat("vfx.beam.strike_J_k"))
	director.feel.hit(J * jk, {"charge": charge})
	var klass := FeelService.klass_of(J * jk, {"charge": charge})
	if view == "victim":
		director.feel.victim_kick(klass, Vector3(beam_dir.x, 0, beam_dir.z))
	_place_decal(1.0)
	_cshape.visible = true
	var cd: Dictionary = _sd.contact
	if cd.has("distort"):
		var mode := String(cd.distort)
		var cyc := float(cd.cycle_f) / FPS * 2.0
		var cyclic := mode == "ring" or mode == "gust"
		var tint := Color(pal.color(school, "core"), float(VfxData.dict("vfx.air.spiral").distort_tint_a)) if mode == "gust" else pal.color(school, "core")
		_dz = FxDistort.make(mode, R * (0.9 if mode == "lens" else 0.5), cyc if cyclic else 0.0, tint, director.low_graphics)
		if cyclic:
			_dz.grow = VfxData.f("vfx.distort.ring_speed_mps") * 0.25
		add_child(_dz)
		_dz.top_level = true


## Every 0.1 s on the target: the real hit (on_impact: the body and Breakable damage path), and the decal as it moves.
func _tick() -> void:
	if not bool(contact.hit):
		return
	var at: Vector3 = contact.point
	if on_impact.is_valid():
		on_impact.call(self, at, contact.normal, J * float(dat("vfx.beam.tick_J_k")))
	if surface in ["stone", "wood", "floor"]:
		if _decal_at == null or (at as Vector3).distance_to(_decal_at) > float(dat("vfx.beam.decal_move_m")):
			_place_decal(0.8)
		elif not _decal_big and t - _decal_t > float(dat("vfx.beam.decal_regrow_s")):
			_decal_big = true
			_place_decal(1.4)


func _place_decal(k: float) -> void:
	if not (surface in ["stone", "wood", "floor"]):
		return
	# (a school's contact may keep its mark smaller than the bolt's: air's swept disc heaps its dust in a rim, and a held
	# beam's mark grown to 1.4x read as a large closed loop round the contact)
	var dk := float((_sd.contact as Dictionary).get("decal_k", 1.0))
	director.decals.place(String(VfxData.school(school, "decal")), contact.point, contact.normal, k * dk * (0.5 + 0.25 * float(size)), id)
	_decal_at = contact.point
	_decal_t = t


## Button up (or the mana is gone): beat "stop". The flower's final burst at 50% (the bolt's impact secondaries and hero
## shape), a short light at the contact in place of the riding one, the retract starts (bible 4.3 Release).
func _stop() -> void:
	_beat("stop")
	phase = "tail"
	director.governor.set_kind(id, "tail")
	_stop_front = minf(_run_m, _dist())
	if not reached:
		return
	var fb := float(dat("vfx.beam.final_burst"))
	var at: Vector3 = contact.point
	var n: Vector3 = contact.normal
	_cue("impact", at)
	_spawn(school + ".impact", "final", at, n, mult * fb, "")
	var hb := _basis_up(n)
	var hi := VoxelShape.new()
	hi.name = "FinalBurst"
	add_child(hi)
	_part(hi, "hero", HeroFx.life(school, "impact") / FPS, {"beat": "impact", "at": at + n * 0.01, "basis": hb, "k": hero_k * fb,
		"seed": VfxSeed.of(id, "final"), "up": hb.inverse() * Vector3.UP, "surface": surface})
	if _contact_light > 0:
		director.lights.release(_contact_light)
		_contact_light = -1
	var li: Dictionary = VfxData.school(school, "light")
	_contact_light = director.lights.request("impact", pal.color(school, "light"), float(li.energy) * light_k * fb * 1.6, float(li.range), at + n * 0.3)
	if _dz != null:
		_free(_dz)
		_dz = null


## The far end has reached the wand: the core, sheath and elements are gone; what is left is the residue (it lives in the
## body and contact shapes until its last particle dies) and the decals.
func _retracted(k: int) -> void:
	for nd: Variant in [_rod, _sheath]:
		if is_instance_valid(nd):
			_free(nd as Node)
	_rod = null
	_sheath = null
	var fr: Dictionary = VfxData.dict("vfx.form.beam.frames")
	end_f = k + int(fr.dissipate)
	var last := 0.0
	for p: Array in _cpu_body + _cpu_contact:
		last = maxf(last, float(p[2]) + float(p[3]) - t)
	var keep := maxf(last, float(fr.dissipate) / FPS) + 2.0 / FPS
	# (the shapes ride out the residue as parts: SpellFx frees them when their life is over, and ends the effect)
	for s: Variant in [_bshape, _cshape]:
		if is_instance_valid(s):
			_part(s as VoxelShape, "beam_keep", keep, {})
	_kept = true


# ------------------------------------------------------------------------------------------------ cpu secondaries

## A particle (world): [p0, v0, t0, life, size, colour, emit, bevel, sheen, g, damp, grow, flags, extra]
func _particle(p0: Vector3, v0: Vector3, life: float, sz: float, col: Color, emit: float, sp: Dictionary, extra := Vector3.ZERO) -> Array:
	var fl := 0
	if bool(sp.get("floor", false)):
		fl |= F_FLOOR
	if bool(sp.get("star", false)):
		fl |= F_STAR
	if bool(sp.get("ring", false)):
		fl |= F_RING
	if sp.has("underglow"):
		fl |= F_GLOW
	return [p0, v0, t, life, sz, col, emit, float(sp.get("bevel", 1.0 if emit <= 0.0 else 0.0)), float(sp.get("sheen", 0.0)),
		float(sp.gravity), float(sp.damp), float(sp.get("grow", 0.0)), fl, extra]


## One spec's spawn of `n` particles. `pick` gives (position, base direction) for index i from the rng.
func _spawn_cpu(into: Array, cap: int, sp: Dictionary, n: int, r: RandomNumberGenerator, pick: Callable) -> void:
	var vm: Array = VfxData.arr("vfx.voxel_m")
	var mix: Array = sp.get("mix", [0.6, 0.3, 0.1])
	var cols: Array = sp.get("colors", ["core"])
	var lv: Array = sp.life
	var spd: Array = sp.speed
	var hero := VfxData.f("vfx.hero_life_mult")
	for i in n:
		if into.size() >= cap:
			return
		var pd: Array = pick.call(i, r)
		var base: Vector3 = pd[1]
		var dir := _cone(base, deg_to_rad(float(sp.spread_deg)), r)
		var v := dir * r.randf_range(float(spd[0]), float(spd[1]))
		if pd.size() > 2:
			v += pd[2] as Vector3
		var u := r.randf()
		var si := 0 if u < float(mix[0]) else (1 if u < float(mix[0]) + float(mix[1]) else 2)
		var sz := float(vm[si])
		var life := r.randf_range(float(lv[0]), float(lv[1])) * (hero if si == 2 else 1.0)
		var col := _col_of(String(cols[r.randi_range(0, cols.size() - 1)]), school, pal, surface)
		into.append(_particle(pd[0], v, life, sz, col, float(sp.emit), sp, base))


## A direction within `spread` radians of `base` (uniform on the cap).
static func _cone(base: Vector3, spread: float, r: RandomNumberGenerator) -> Vector3:
	var b := base.normalized() if base.length() > 0.0001 else Vector3.UP
	if spread <= 0.0001:
		return b
	var ref := Vector3.UP if absf(b.y) < 0.95 else Vector3.RIGHT
	var x := b.cross(ref).normalized()
	var y := b.cross(x).normalized()
	var ct := lerpf(1.0, cos(spread), r.randf())
	var st := sqrt(maxf(0.0, 1.0 - ct * ct))
	var ph := r.randf() * TAU
	return (b * ct + x * st * cos(ph) + y * st * sin(ph)).normalized()


## How many to spawn this frame at `rate` per second (the fraction carries over; deterministic).
func _count(key: String, rate: float) -> int:
	var a := float(_acc.get(key, 0.0)) + rate / FPS
	var n := int(floorf(a))
	_acc[key] = a - float(n)
	return n


func _caps() -> Dictionary:
	return dat("vfx.beam.cap")


func _basis() -> Basis:
	return _basis_fwd(beam_dir)


## The stream along the sustained beam (embers peel off fire upward, water sprays and drips, earth sheds grit and dust,
## ice breathes vapour): spawned per 60-fps frame from the spell's seed, along the part of the beam already drawn.
func _emit_stream(k: int) -> void:
	var L := _front_at(float(k) / FPS)
	if L <= R:
		return
	var b := _basis()
	var flow := float(_sd.flow_mps)
	var cap := int(_caps().body) - _elem_n
	var si := 0
	for sp: Dictionary in _sd.get("stream", []):
		var n := _count("s%d" % si, float(sp.rate_m) * L * mult / VfxData.at("vfx.size.secondary_mult", 1))
		si += 1
		if n <= 0:
			continue
		var r := VfxSeed.rng(id, "stream_" + String(sp.name), k)
		var o := _origin
		var bd := beam_dir
		var rr := R * float(sp.from_k)
		var dir_k := String(sp.dir)
		var fk := float(sp.get("flow_k", 0.0)) * flow
		_spawn_cpu(_cpu_body, cap, sp, n, r, func(_i: int, rg: RandomNumberGenerator) -> Array:
			var s := rg.randf_range(R, L)
			var ang := rg.randf() * TAU
			var rad := b.x * cos(ang) + b.y * sin(ang)
			if dir_k == "up":
				rad = (b.x * cos(ang) * 0.6 + b.y * absf(sin(ang))).normalized()
			elif dir_k == "down":
				rad = (b.x * cos(ang) * 0.6 - b.y * absf(sin(ang))).normalized()
			var p := o + bd * s + rad * rr * rg.randf_range(0.6, 1.0)
			var base := rad
			if dir_k == "up":
				base = Vector3.UP
			elif dir_k == "down":
				base = Vector3.DOWN
			return [p, base, bd * fk])


## The flower's secondaries at the contact, and the surface's own layer (bible 4.1 by surface).
func _emit_contact(k: int) -> void:
	if not bool(contact.hit):
		return
	var at: Vector3 = contact.point
	var n: Vector3 = (contact.normal as Vector3).normalized()
	var cap := int(_caps().contact)
	var specs: Array = (_sd.contact as Dictionary).get("stream", []).duplicate()
	var surf: Dictionary = (dat("vfx.beam.surface") as Dictionary).get(surface, {})
	if not surf.is_empty():
		var s2 := surf.duplicate()
		s2["name"] = "surface"
		specs.append(s2)
	var si := 0
	var m := mult / VfxData.at("vfx.size.secondary_mult", 1)
	for sp: Dictionary in specs:
		var cnt := _count("c%d" % si, float(sp.rate) * m)
		si += 1
		if cnt <= 0:
			continue
		if (sp.get("skip_on", []) as Array).has(surface):
			continue
		var r := VfxSeed.rng(id, "contact_" + String(sp.name), k)
		var dir_k := String(sp.dir)
		var lift := float(sp.get("lift_m", 0.0))
		var bu := _basis_up(n)
		# (arms: the stream leaves along `n` open sectors of arc_deg that turn at spin_hz, each particle curled by swirl;
		# air's dust blown out round the whole contact settled into a closed ring a metre wide: bible 2.2 air is open arcs)
		var arms: Dictionary = sp.get("arms", {})
		var t0 := t
		_spawn_cpu(_cpu_contact, cap, sp, cnt, r, func(_i: int, rg: RandomNumberGenerator) -> Array:
			var ang := rg.randf() * TAU
			if not arms.is_empty():
				var na := maxi(1, int(arms.n))
				ang = TAU * (float(rg.randi_range(0, na - 1)) / float(na) + float(arms.spin_hz) * t0) + deg_to_rad(float(arms.arc_deg)) * rg.randf()
			var tang := bu.x * cos(ang) + bu.z * sin(ang)
			tang = tang.normalized() if tang.length() > 0.001 else bu.x
			var base := n
			if dir_k == "up":
				base = Vector3.UP
			elif dir_k == "tangent":
				base = (tang + n * 0.25).normalized()
			var p := at + n * (0.03 + lift) + tang * rg.randf_range(0.0, R * 0.35)
			if not arms.is_empty():
				return [p, base, n.cross(tang).normalized() * float(arms.swirl_mps)]
			return [p, base])


## The dissipation along the beam's last line (bible 4.3): residue spawned on the stretch the retracting far end has just
## left, between `s0` and `s1` metres from the origin.
func _emit_residue(k: int, s0: float, s1: float) -> void:
	var span := s1 - s0
	if span <= 0.0:
		return
	var b := _basis()
	var o := _origin
	var bd := beam_dir
	var cap := int(int(_caps().body) * (1.0 + float(_caps().residue_share)))
	var si := 0
	for sp: Dictionary in _sd.get("residue", []):
		var cnt := _count("r%d" % si, float(sp.per_m) * span * FPS * mult / VfxData.at("vfx.size.secondary_mult", 1))
		si += 1
		if cnt <= 0:
			continue
		var r := VfxSeed.rng(id, "residue_" + String(sp.name), k)
		var dir_k := String(sp.dir)
		_spawn_cpu(_cpu_body, cap, sp, cnt, r, func(_i: int, rg: RandomNumberGenerator) -> Array:
			var s := rg.randf_range(s0, s1)
			var ang := rg.randf() * TAU
			var rad := b.x * cos(ang) + b.y * sin(ang)
			var p := o + bd * s + rad * R * rg.randf_range(0.0, 0.5)
			var base := rad
			if dir_k == "up":
				base = Vector3.UP
			elif dir_k == "down":
				base = Vector3.DOWN
			if bool(sp.get("ring", false)):
				return [o + bd * s, bd]
			return [p, base])


## The particles' cubes at this moment, in the frame of `xf` (the shape's transform), dropping the dead.
func _particles_cubes(list: Array, xf: Transform3D, out: Array, cap: int) -> void:
	var inv := xf.affine_inverse()
	var fy := director.floor_y
	var min_fade := 6.0 / FPS
	var k := 0
	var vs := float(VfxData.arr("vfx.voxel_m")[0])
	while k < list.size():
		var p: Array = list[k]
		var a := t - float(p[2])
		var life := float(p[3])
		if a >= life:
			list.remove_at(k)
			continue
		k += 1
		if a < 0.0 or out.size() >= cap:
			continue
		var d := float(p[10])
		var v0: Vector3 = p[1]
		var pos: Vector3 = (p[0] as Vector3) + (v0 * a if d <= 0.0001 else v0 * ((1.0 - exp(-d * a)) / d))
		pos.y += 0.5 * float(p[9]) * a * a
		var sz := float(p[4])
		var u := a / life
		if float(p[11]) > 0.0:
			sz *= 1.0 + (float(p[11]) - 1.0) * u
		if u > 0.85:
			sz *= (1.0 - u) / 0.15
		if int(p[12]) & F_FLOOR and pos.y < fy + sz * 0.5:
			pos.y = fy + sz * 0.5
		var fspan := minf(life, maxf(life * 0.5, min_fade))
		var fe := clampf((life - a) / fspan, 0.0, 1.0)
		var e := float(p[6]) * fe * fe
		var col: Color = p[5]
		var fl := int(p[12])
		if fl & F_RING:
			var ax: Vector3 = p[13]
			var rr := R * 0.4 + VfxData.f("vfx.distort.ripple_speed_mps") * a
			var bb := _basis_fwd(ax)
			for c in 12:
				var ang := TAU * float(c) / 12.0
				out.append(VoxelShape.cube(inv * (pos + (bb.x * cos(ang) + bb.y * sin(ang)) * rr), vs, col, e, 0.0))
			continue
		var lp := inv * pos
		out.append(VoxelShape.cube(lp, sz, col, e, float(p[7]), float(p[8])))
		if fl & F_STAR:
			for dd: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT]:
				out.append(VoxelShape.cube(lp + dd * sz, sz, col, e * 0.7, 0.0))
		if fl & F_GLOW:
			out.append(VoxelShape.cube(inv * (pos + Vector3.DOWN * sz), sz * 0.5, pal.color(school, "body"), 1.4 * fe, 0.0))


# ------------------------------------------------------------------------------------------------ the picture (every render frame)

## How far the drawn beam reaches at effect time `tt` (strike, sustain, retract).
func _front_at(tt: float) -> float:
	var fire_t := float(fire_f) / FPS
	if tt < fire_t:
		return 0.0
	var dist := _dist()
	var st := float(stop_f) / FPS
	if tt < st:
		# (from the last frame's reach on at strike speed, never past what it touches)
		if _run_f < 0:
			return minf(float(dat("vfx.beam.strike_mps")) * (tt - fire_t), dist)
		return minf(dist, _run_m + float(dat("vfx.beam.strike_mps")) * maxf(0.0, tt - float(_run_f) / FPS))
	var ret := float(VfxData.dict("vfx.form.beam.frames").retract) / FPS
	return _stop_front * (1.0 - _retract_u((tt - st) / ret))


func _beam_draw(eye: Vector3) -> void:
	if f < fire_f or not is_instance_valid(_bshape):
		return
	var st := float(stop_f) / FPS
	var fire_t := float(fire_f) / FPS
	if t < st + float(VfxData.dict("vfx.form.beam.frames").retract) / FPS:
		_origin = tip() + beam_dir * (VfxData.f("vfx.orb.reach_m") + core_w)
	front = _front_at(t)
	var b := _basis()
	var ff := float(dat("vfx.beam.fade_frames"))
	var appear := clampf((t - fire_t) * FPS / ff, 0.0, 1.0)
	var mt: Dictionary = dat("vfx.beam.mana_thin")
	var thin := 1.0
	var drain := 0.0
	if mana_limited:
		drain = clampf((t - (st - float(mt.last_s))) / float(mt.last_s), 0.0, 1.0)
		thin = lerpf(1.0, float(mt.width), drain)
	var wk := appear * thin
	var flow_m := _flow_m()
	var stp := floorf(t * VfxData.f("vfx.texture_step_hz"))
	var on := front > 0.001 and _rod != null
	# the core rod
	if _rod != null:
		_rod.visible = on
		if on:
			var rw := core_w * float((_sd.rod as Dictionary).width_k) * wk
			_rod.transform = Transform3D(b * Basis.from_scale(Vector3(rw, rw, front)), _origin + beam_dir * front * 0.5)
			_rod.set_instance_shader_parameter("len_m", front)
			_rod.set_instance_shader_parameter("width_m", rw)
			_rod.set_instance_shader_parameter("flow", flow_m)
			_rod.set_instance_shader_parameter("tstep", stp)
			_rod.set_instance_shader_parameter("fade", dim)
	# the sheath
	if _sheath != null:
		_sheath.visible = on
		if on:
			var sw := R * 2.0 * float((_sd.sheath as Dictionary).width_k) * wk
			_sheath_strip(_origin, _origin + beam_dir * front, sw, eye)
			_sheath.set_instance_shader_parameter("width_m", sw)
			_sheath.set_instance_shader_parameter("flow", flow_m)
			_sheath.set_instance_shader_parameter("tstep", stp)
			_sheath.set_instance_shader_parameter("fade", dim)
	# the body: the school's elements along the drawn beam, the seated glow at the wand, the strike pinpoint, and every
	# particle along the beam
	var xf := Transform3D(b, _origin)
	var cubes := []
	if on:
		_elements(cubes, front, flow_m, int(stp), b.inverse() * Vector3.UP, wk)
		_nub(cubes, drain)
		if not reached and t < st:
			_strike_pin(cubes, front)
	_elem_n = cubes.size()
	var bcap := int(_caps().body) if t < st else int(float(_caps().body) * (1.0 + float(_caps().residue_share)))
	_particles_cubes(_cpu_body, xf, cubes, bcap)
	# the contact, drawn in the body's meshes (one matter and one energy draw for the whole beam: bible 6.11's 5 draws
	# hold with the core, the sheath and air's or telekinesis' distortion; its cubes take the beam's frame)
	_contact_n = 0
	var cc := _contact_draw(eye, drain)
	if not cc.is_empty():
		var to_b: Transform3D = xf.affine_inverse() * (cc[1] as Transform3D)
		for c: Array in cc[0]:
			var q := c.duplicate()
			q[0] = to_b * (c[0] as Vector3)
			cubes.append(q)
		_contact_n = (cc[0] as Array).size()
	_bshape.transform = xf
	_bshape.set_cubes(cubes)
	_bshape.set_fade(1.0, dim)


## Metres the school's body has scrolled along the beam since the click (ice steps: its segments move a whole pitch at a
## time, every flow_step frames; still and crisp).
func _flow_m() -> float:
	var since := maxf(0.0, t - float(fire_f) / FPS)
	var fs := int(_sd.get("flow_step", 0))
	if fs > 0:
		since = floorf(since * FPS / float(fs)) * float(fs) / FPS
	return float(_sd.flow_mps) * since


func _sheath_strip(a: Vector3, h: Vector3, w: float, eye: Vector3) -> void:
	_sheath_im.clear_surfaces()
	var d := h - a
	var len := d.length()
	if len < 0.001:
		return
	_sheath_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := 6
	for i in n + 1:
		var u := float(i) / float(n)
		var p := a + d * u
		var side := d.cross(eye - p)
		if side.length() < 0.00001:
			side = d.cross(Vector3.UP)
		side = side.normalized() * w * 0.5
		_sheath_im.surface_set_uv(Vector2(len * u, 0.0))
		_sheath_im.surface_add_vertex(p - side)
		_sheath_im.surface_set_uv(Vector2(len * u, 1.0))
		_sheath_im.surface_add_vertex(p + side)
	_sheath_im.surface_end()


## A cheap stable hash of integers to [0, 1).
static func _hz(a: int, b: int, c := 0) -> float:
	var h := (a * 73856093) ^ (b * 19349663) ^ (c * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(h & 0xffff) / 65536.0


## The school's elements along the beam (local frame: -Z from the origin to the far end, +Y up). `L` the drawn length,
## `fl` the flow (m), `stp` the 15 Hz step, `up_l` world up in this frame, `wk` the width (appear x mana thinning).
func _elements(out: Array, L: float, fl: float, stp: int, up_l: Vector3, wk: float) -> void:
	var bd: Dictionary = _sd.body
	var p := float(bd.pitch_m)
	var k0 := ceili((0.0 - fl) / p)
	var k1 := floori((L - fl) / p)
	var vm: Array = VfxData.arr("vfx.voxel_m")
	var Rw := R * wk
	match String(bd.kind):
		"tongues":
			var v := float(vm[int(bd.voxel)])
			var e: Array = bd.e
			var ramp := [[0.3, pal.color("fire", "accent"), float(e[0])], [0.7, pal.color("fire", "body"), float(e[1])], [1.0, pal.color("fire", "edge"), float(e[2])]]
			var lk: Array = bd.len_k
			for k in range(k0, k1 + 1):
				var s := float(k) * p + fl
				if s < R * 0.6 or s > L:
					continue
				if _thin(k, s, out):
					continue
				var h1 := _hz(k, 1, id)
				var below := h1 < 0.3
				# (two in three tongues lick up off the top of the stream, the rest short ones under it: fire rises)
				var ang := -PI * 0.5 + (h1 / 0.3 - 0.5) * 1.6
				if not below:
					ang = PI * 0.5 + ((h1 - 0.3) / 0.7 - 0.5) * 2.4
				var rad := Vector3(cos(ang), sin(ang), 0.0)
				var root := rad * float(bd.root_k) * Rw + Vector3(0, 0, -s)
				var ln := lerpf(float(lk[0]), float(lk[1]), _hz(k, stp, id + 5)) * Rw * (float(bd.below_k) if below else 1.0)
				var ub := float(bd.up_bias) * (0.4 if below else 1.0)
				var dv := (rad * (1.0 - ub) + up_l * ub).normalized() + Vector3(0, 0, -float(bd.lean))
				var tp := root + dv.normalized() * ln + Vector3(_hz(k, stp, 3) - 0.5, 0, 0) * v
				HeroFx._strip(out, root, tp, v, int(bd.width_vox), 1, Vector3(-rad.y, rad.x, 0.0), ramp)
		"slugs":
			var v := float(vm[1])
			var body_c := pal.color("water", "body")
			var deep := pal.color("water", "edge")
			var crest := pal.color("water", "core")
			for k in range(k0, k1 + 1):
				var s := float(k) * p + fl
				if s < R * 0.5 or s > L:
					continue
				if _thin(k, s, out):
					continue
				var wob := 1.0 + float(bd.wobble) * sin(TAU * float(bd.wobble_hz) * t + float(k))
				var n := 3 + int(_hz(k, 2, id) * 3.0)
				var a0 := _hz(k, 3, id) * TAU
				for i in n:
					var ang := a0 + TAU * float(i) / float(n)
					var rr := float(bd.r_k) * Rw * wob * (0.8 + 0.4 * _hz(k, i, 7))
					var c := body_c if sin(ang) > -0.2 else deep
					out.append(VoxelShape.cube(Vector3(cos(ang) * rr, sin(ang) * rr * 0.8, -s - _hz(k, i, 9) * p * 0.5), v * (1.0 + _hz(k, i, 11)), c, 0.0, 1.0, 1.0))
				if k % int(bd.crest_every) == 0:
					var top := float(bd.r_k) * Rw * wob * 0.8 + v
					for j in 3:
						out.append(VoxelShape.cube(Vector3((float(j) - 1.0) * v * 0.9, top, -s - float(j) * v), v * 0.8, crest, float(bd.e_crest), 0.0))
		"pebbles":
			var v := float(vm[1])
			var big := float(vm[2])
			var shades := [pal.color("earth", "body"), pal.color("earth", "accent"), pal.color("earth", "edge")]
			var rot := int(floorf(t * FPS / float(bd.rot_step_frames)))
			var dirs := [Vector3.RIGHT, Vector3.UP, Vector3.LEFT, Vector3.DOWN]
			for k in range(k0, k1 + 1):
				var s := float(k) * p + fl
				if s < R * 0.5 or s > L:
					continue
				if _thin(k, s, out):
					continue
				var ang := _hz(k, 1, id) * TAU
				var rr := float(bd.r_k) * Rw * sqrt(_hz(k, 2, id))
				var c0 := Vector3(cos(ang) * rr, sin(ang) * rr, -s)
				var cs: Color = shades[int(_hz(k, 3, id) * 3.0) % 3]
				if _hz(k, 4, id) < float(bd.big_share):
					out.append(VoxelShape.cube(c0, big * 0.85, cs, 0.0, 1.0))
					if k % int(bd.seam_every) == 0:
						var dv: Vector3 = dirs[(k + rot) % 4]
						out.append(VoxelShape.cube(c0 + dv * big * 0.5, v * 0.5, pal.color("earth", "core"), float(bd.e_seam), 0.0))
				else:
					# (a small chunk of 2-3 blocks that tumbles in 90-degree steps)
					var n := 2 + int(_hz(k, 5, id) * 2.0)
					for i in n:
						var dv: Vector3 = dirs[(k + rot + i) % 4]
						out.append(VoxelShape.cube(c0 + dv * v * float(mini(i, 1)), v, shades[(k + i) % 3], 0.0, 1.0))
					if k % int(bd.seam_every) == 0:
						out.append(VoxelShape.cube(c0 + Vector3(0, 0, v * 0.5), v * 0.5, pal.color("earth", "core"), float(bd.e_seam), 0.0))
		"gusts":
			# (air's own shape along the beam: small gust spirals, 3 open arcs that turn as they run down the beam and
			# open out, dashed; never a closed ring: a ring read as a reticle and as telekinesis at 12 m, bible 2.2)
			var v := float(vm[0])
			var n := int(bd.arms)
			var cells := int(bd.cells_per_arm)
			var arc := deg_to_rad(float(bd.arc_deg))
			for k in range(k0, k1 + 1):
				var s := float(k) * p + fl
				if s < R or s > L:
					continue
				if _thin(k, s, out):
					continue
				var u := clampf(s / maxf(L, 0.001), 0.0, 1.0)
				var rr := float(bd.r_k) * Rw * (0.7 + 0.5 * u)
				var rot := TAU * (float(bd.spin_hz) * t + _hz(k, 1, id))
				for j in n:
					var a0 := rot + TAU * float(j) / float(n)
					for i in cells:
						var w := float(i) / float(maxi(cells - 1, 1))
						if i < cells - 1 and _hz(k, j * cells + i, id + 3) < float(bd.gap):
							continue
						var ang := a0 + arc * w
						var rad := rr * lerpf(float(bd.r_in_k), 1.0, w)
						var c := pal.color("air", "core") if i == cells - 1 else (pal.color("air", "body") if i % 2 == 0 else pal.color("air", "edge"))
						out.append(VoxelShape.cube(Vector3(cos(ang) * rad, sin(ang) * rad, -s - w * float(bd.lean_m)), v, c, float(bd.e) * (0.6 + 0.4 * w), 0.0))
		"facets":
			var e: Array = bd.e
			var lv := float(vm[2]) * float(Tuning.arr("spell.size_radius")[size]) / float(Tuning.arr("spell.size_radius")[1]) * wk
			var sk: Array = bd.seg_k
			var gp := float(bd.glint_every_s) * 10.0
			for k in range(k0, k1 + 1):
				var s := float(k) * p + fl
				if s < R * 0.5 or s > L:
					continue
				if _thin(k, s, out):
					continue
				var sz := lv * float(sk[absi(k) % 2])
				out.append(VoxelShape.cube(Vector3(0, sz * 0.22, -s), sz * 0.62, pal.color("ice", "accent"), float(e[0]), 1.0, 0.8))
				out.append(VoxelShape.cube(Vector3(0, -sz * 0.22, -s), sz * 0.62, pal.color("ice", "body") if k % 2 == 0 else pal.color("ice", "matter"), float(e[1]), 1.0, 0.8))
				if k % int(bd.ridge_every) == 0:
					var ev := float(vm[0])
					for sx: float in [-1.0, 1.0]:
						out.append(VoxelShape.cube(Vector3(sx * sz * 0.42, 0, -s), ev, pal.color("ice", "edge"), float(e[2]), 0.0))
				# star glints on facet corners: flash for glint_frames, then hang dimmer until glint_hang_s
				var ph := _hz(k, 6, id) * gp
				var age := fmod(t + ph, gp)
				if age < float(bd.glint_hang_s) and _hz(k, int(floorf((t + ph) / gp)), 13) < 0.25:
					var ge := float(e[3]) * (1.0 if age * FPS < float(bd.glint_frames) else 0.35)
					var gpos := Vector3(sz * 0.35 * (1.0 if k % 2 == 0 else -1.0), sz * 0.4, -s)
					var gv := float(vm[0])
					for dd: Vector3 in [Vector3.ZERO, Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT]:
						out.append(VoxelShape.cube(gpos + dd * gv, gv, pal.color("ice", "core"), ge, 0.0))
		"lens_rings":
			var v := float(vm[0])
			var e: Array = bd.e
			var n := int(bd.cells)
			for k in range(k0, k1 + 1):
				var s := float(k) * p + fl
				if s < R or s > L:
					continue
				if _thin(k, s, out):
					continue
				var rr := float(bd.r_k) * Rw
				for i in n:
					var ang := TAU * float(i) / float(n)
					var q := Vector3(cos(ang) * rr, sin(ang) * rr, -s)
					out.append(VoxelShape.cube(q, v * 1.4, pal.color("telekinesis", "core") if i % 3 != 0 else pal.color("telekinesis", "body"), float(e[0]), 0.0))
					if i % 2 == 0:
						out.append(VoxelShape.cube(Vector3(q.x * float(bd.inner_k), q.y * float(bd.inner_k), -s - v), v, pal.color("telekinesis", "body"), float(e[1]), 0.0))


## The budget along a long beam (bible 6.11: 400 voxels at the duel's 12 m): past vfx.beam.elem.dense_m only every
## second element is drawn, past twice that every fourth (each keeps its own place as the body scrolls: no swimming), and
## never more than the elements' share of the body's cap (the far end goes bare first: its core and sheath remain).
func _thin(k: int, s: float, out: Array) -> bool:
	var el: Dictionary = dat("vfx.beam.elem")
	if out.size() >= int(float(_caps().body) * float(el.share)):
		return true
	var dm := float(el.dense_m)
	var stride := 1 if s < dm else (2 if s < dm * 2.0 else 4)
	return posmod(k, stride) != 0


## The orb's seat at the wand while the beam runs (bible 3.2, 4.3): a small glow on 8 quantised levels; it flickers down as
## the mana runs out.
func _nub(out: Array, drain: float) -> void:
	var nb: Dictionary = dat("vfx.beam.nub")
	var lv := float(nb.levels) - 1.0
	var w := 0.5 + 0.5 * sin(TAU * float(nb.pulse_hz) * t)
	var e := float(nb.energy) * (0.85 + 0.3 * floorf(w * lv + 0.5) / lv)
	if drain > 0.0:
		var mt: Dictionary = dat("vfx.beam.mana_thin")
		var flick := 1.0 if int(floorf(t * float(mt.flicker_hz))) % 2 == 0 else 0.5
		e *= lerpf(1.0, float(mt.nub_low), drain) * lerpf(1.0, flick, drain)
	var vs := float(VfxData.arr("vfx.voxel_m")[int(nb.voxel)])
	for p: Vector3 in VoxelShape.shell_cells(Vector3.ONE * float(nb.radius_m) * (1.0 + 0.3 * float(size)), vs):
		out.append(VoxelShape.cube(p + Vector3(0, 0, core_w), vs, pal.color(school, "core"), e, 0.0))
	if _contact_light > 0 and drain > 0.0:
		var li: Dictionary = VfxData.school(school, "light")
		director.lights.set_energy(_contact_light, float(li.energy) * light_k * e / float(nb.energy))


## The release pinpoint riding the front while it strikes (bible 4.3).
func _strike_pin(out: Array, L: float) -> void:
	var sp: Dictionary = dat("vfx.beam.strike_pin")
	var vs := float(VfxData.arr("vfx.voxel_m")[0])
	for p: Vector3 in VoxelShape.shell_cells(Vector3.ONE * float(sp.radius_m) * (1.0 + 0.3 * float(size)), vs):
		out.append(VoxelShape.cube(p + Vector3(0, 0, -L), vs, pal.color(school, "core"), float(sp.energy), 0.0))


## `cubes` redrawn on a grid of `cell` m: one cube per occupied cell, the brightest of those that fell in it (so crests,
## seams and glints survive), never smaller than it was. Deterministic (the first of equals wins, in input order).
static func coarsen(cubes: Array, cell: float) -> Array:
	var best := {}
	var order := []
	for c: Array in cubes:
		var key := Vector3i(((c[0] as Vector3) / cell).floor())
		if not best.has(key):
			order.append(key)
			best[key] = c
		elif float(c[3]) > float((best[key] as Array)[3]):
			best[key] = c
	var out := []
	for key: Vector3i in order:
		var c: Array = best[key]
		var q := c.duplicate()
		q[0] = (Vector3(key) + Vector3.ONE * 0.5) * cell
		q[1] = maxf(cell, float(c[1]))
		out.append(q)
	return out


## The contact flower (bible 4.3): the school's bolt-impact hero shape, small and looped in overlapping phases (each phase
## appears over 2 frames and goes over 3: no pops), so the contact reads as a continuous small impact; ice instead grows
## its frost creep outward for as long as it is held (the frost crawls out). Plus its particles and the surface's.
## Returns [cubes, their frame] (empty once the contact node is gone).
func _contact_draw(eye: Vector3, drain: float) -> Array:
	if not is_instance_valid(_cshape):
		return []
	var at: Vector3 = contact.get("point", to)
	var n: Vector3 = (contact.get("normal", -beam_dir) as Vector3).normalized()
	var hb := _basis_up(n)
	var xf := Transform3D(hb, at + n * 0.01)
	var cubes := []
	var st := float(stop_f) / FPS
	var live := reached and t < st and bool(contact.get("hit", false))
	if live:
		var cd: Dictionary = _sd.contact
		var age_f := (t - float(reach_f) / FPS) * FPS
		var kf := float(dat("vfx.beam.flower_k")) * float(cd.get("k", 1.0)) * hero_k * lerpf(1.0, float((dat("vfx.beam.mana_thin") as Dictionary).width), drain)
		var up_l := hb.inverse() * Vector3.UP
		var cyc := float(cd.cycle_f)
		var cell := float(dat("vfx.beam.flower_cell_m"))
		if cyc <= 0.0:
			var gk := kf * lerpf(1.0, float(cd.grow_k), clampf(age_f / FPS / float(cd.grow_s), 0.0, 1.0))
			cubes.append_array(coarsen(HeroFx.impact(school, age_f, gk, VfxSeed.of(id, "flower"), up_l, pal, surface), cell))
		else:
			var ph := int(cd.phases)
			for i in ph:
				var aa := age_f + float(i) * cyc / float(ph)
				var a := fmod(aa, cyc)
				var nth := int(floorf(aa / cyc))
				var env := minf(1.0, a / 2.0) * minf(1.0, (cyc - a) / 3.0)
				# (energy dims as env^2 AND thins in quarter steps, like VoxelShape's own fade: a phase's energy cubes
				# dimmed alone stayed full size as dull lit cubes, and air's faint curls drew a pale loop round the contact)
				var envq := ceilf(env * 4.0) / 4.0
				for c: Array in coarsen(HeroFx.impact(school, a, kf, VfxSeed.of(id, "flower", nth * ph + i), up_l, pal, surface), cell):
					if float(c[3]) > 0.0:
						c[3] = float(c[3]) * env * env
					c[1] = float(c[1]) * envq
					if envq > 0.0:
						cubes.append(c)
		var fa: Dictionary = cd.get("arms", {})
		if not fa.is_empty():
			# (air: the flower keeps only its gust's open sectors, turning; the looped pinwheel of curls, small and in two
			# overlapping phases, closed into a solid pale ring round the contact: bible 2.2 air is open arcs, never a ring)
			var na := maxi(1, int(fa.n))
			var sec := TAU / float(na)
			var arc := deg_to_rad(float(fa.arc_deg))
			var rot := TAU * float(fa.spin_hz) * t
			var kept := []
			for c: Array in cubes:
				var lp: Vector3 = c[0]
				if Vector2(lp.x, lp.z).length() < float(fa.keep_r_m):
					kept.append(c)
					continue
				if fposmod(atan2(lp.z, lp.x) - rot, sec) < arc:
					kept.append(c)
			cubes = kept
		if _dz != null:
			_dz.position = at + n * 0.12
			if String(cd.distort) in ["ring", "gust"]:
				var life := float(cd.cycle_f) / FPS * 2.0
				_dz.t = fmod(t, life)
				_dz._apply(_dz.t)
			else:
				_dz._apply(0.0)
		if _contact_light > 0:
			director.lights.move(_contact_light, at + n * 0.3)
	var ccap := int(_caps().contact)
	if cubes.size() > ccap:
		cubes.resize(ccap)
	_particles_cubes(_cpu_contact, xf, cubes, ccap)
	_cshape.transform = xf
	return [cubes, xf]
