class_name BeamFx
extends SpellFx
## The BEAM form (docs/style/spell_vfx_bible.md 4.3; DESIGN "הסיומים: קרן"): a held channel from the wand to what it
## touches, for every MVP school. Beats (60-fps frames, from the effect's start):
##   charge     the orb at the wand tip, stretched 1.3x along the aim (SpellFx's charge: draw, then aim, bible 3.2)
##   strike     frame N: the beam's own release at the wand (pinpoint, the school's ring and hero release, secondaries,
##              sound, kick), drawn in the beam's own meshes; the front shoots out at 120 m/s with a pinpoint riding its
##              tip; the core peaks; the first contact is the beat "impact" (hitstop by its energy, the decal)
##   sustain    while held (spell.duration_s.beam at most): the school's look ALONG the beam, rooted at the orb's place
##              (the tip + vfx.orb.reach_m) with a short collar at the wand: a thin core where the school has one (0.08 m,
##              the only white), the school's sheath and body scrolling at its flow, the contact flower (a continuous
##              small impact plus the surface's own layer), the one light riding the contact point; the beam follows the
##              aim at most beam.follow_deg_per_s; the target takes a tick every 0.1 s (on_impact)
##   mana drain when the mana runs out before the button comes up: the beam thins to 60% over its last 0.3 s and the orb's
##              glow at the wand flickers down
##   release    button up, beat "stop": the far end retracts toward the wand over 8 frames with a pinpoint on its shrinking
##              front; the flower's final burst at 50% (the school's hero impact and half a bolt's secondaries)
##   dissipate  30 frames: the school's residue along the beam's last line, then only the decals
## The schools (bible 2.2, 2.3, 4.3; beam fix round 1):
##   fire        a stream of tongues (orange body, white only in the thin core), embers peel off upward, smoke above
##   water       a shaded dark-blue mass (the sheath and irregular bevelled droplets and foam cubes in S, M and L) with a
##               broken white crest on its upper edge only (8-15% of it); the contact: a splash fan under gravity, an open
##               crest arc, the wet decal
##   earth       heavy dark bevelled pebbles (L and M) tumbling in 90-degree steps every 6 frames, gold only as 1-voxel
##               seams on their edges; no glowing core; grit falls, the contact grinds
##   air         no core: a bounded refraction tube and exactly two thin open spiral ribbons, mostly empty; the contact: 3
##               open arms turning one way, never mirrored
##   ice         chained 0.1 m facet shards (bevelled, two-tone) cut by dark lines, a thin core, glints; frost crawls out
##               from the contact one segment at a time
##   telekinesis no core: a chain of bright violet lens rims, each round a dark heart (the screen behind it darkened, the
##               only school that does), flowing toward the target
## Layers and draw calls (bible 1.1, 6.11: 400 voxels, 5 draw calls, 1 light): the core rod (BoxMesh, fx_beam_rod), the
## sheath (a strip or air's ribbons, fx_beam_sheath), air's tube (fx_beam_tube) or telekinesis's hearts (fx_beam_lens), the
## body (VoxelShape: the elements, the release, every secondary, the contact flower and the final burst, simulated on the
## CPU from seeded spawns, so a replay is the same; a VoxelShape draws its matter and its energy: 2 draws), and
## telekinesis's lens at the contact. No school uses more than 4 of its 5 draws; the held beam keeps 10% under 400 voxels.
## Every number: data/vfx_beam.json (BeamFx.dat), the spell's own from data/tuning.json, the shared beats from data/vfx.json.
##   var fx := BeamFx.play(director, {"school": "fire", "from": tip, "to": point, "surface": "stone", "hold_s": 2.0,
##       "aim_fn": func(t): return crosshair, "contact_fn": func(o, d, max_m): return {hit, point, normal, surface}})

const DATA := "res://data/vfx_beam.json"
const ROD_SHADER := "res://art/shaders/vfx/fx_beam_rod.gdshader"
const SHEATH_SHADER := "res://art/shaders/vfx/fx_beam_sheath.gdshader"
const TUBE_SHADER := "res://art/shaders/vfx/fx_beam_tube.gdshader"
const HEART_SHADER := "res://art/shaders/vfx/fx_beam_lens.gdshader"

const F_FLOOR := 1
const F_STAR := 2
const F_RING := 4
const F_GLOW := 8

static var _table: Dictionary = {}
static var _rod_mats: Dictionary = {}
static var _sheath_mats: Dictionary = {}
static var _tube_mat: ShaderMaterial = null
static var _heart_mat: ShaderMaterial = null
static var _box: BoxMesh = null
static var _cyl: CylinderMesh = null

# options
var hold_s := 0.0                  # how long the button is held, from the click (the strike is inside it)
var mana_s := -1.0                 # seconds of drain the mana pays for from the click (-1: enough)
var held_fn: Callable              # the caster owns the input, duration and mana clock
var aim_fn: Callable               # (effect time s) -> the crosshair point (world)
var contact_fn: Callable           # (origin, dir, max_m) -> {hit, point, normal, surface, collider}

# state
# Optional meeting point supplied only by the two-beam contest. It
# truncates the actual ray before the contact query or any damage tick.
var meeting: Callable
var width_k := 1.0
var beam_dir := Vector3.FORWARD
var contact: Dictionary = {}
var reached := false
var reach_f := -1
var stop_f := -1
var mana_limited := false
var R := 0.0                       # the body's radius (m)
var core_w := 0.0                  # the core rod's width (m)
var front := 0.0                   # how far the drawn beam reaches from its origin (m)
## the most it cost: in all, held (the sustain, once the strike's transients are over), and from the strike to the end
## ("after_fire": everything the beam draws, its release and final burst included: bible 6.11's ceiling holds there too)
var peak := {"voxels": 0, "draws": 0, "lights": 0, "voxels_sustain": 0, "draws_sustain": 0, "body": 0, "contact": 0,
	"own_voxels_sustain": 0, "own_draws_sustain": 0, "lights_sustain": 0, "voxels_after_fire": 0, "draws_after_fire": 0}
var _sd: Dictionary = {}
var _rod: MeshInstance3D = null
var _sheath: MeshInstance3D = null
var _sheath_im: ImmediateMesh = null
var _tube: MeshInstance3D = null
var _heart: MeshInstance3D = null
var _heart_im: ImmediateMesh = null
var _bshape: VoxelShape = null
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
var _rel_t := -1.0                 # when the beam's own release played (effect time)
var _stop_t := -1.0                # when the button came up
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


## The body's soft knee (bible 1.5): an energy E drawn as knee x (1 - exp(-E / knee)), so a body stays saturated and
## only a core reaches white.
static func knee(e: float) -> float:
	var k := float(dat("vfx.beam.knee"))
	return k * (1.0 - exp(-e / k)) if k > 0.0 and e > 0.0 else e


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
	held_fn = o.get("held_fn", Callable())
	if o.has("aim_fn"):
		aim_fn = o.aim_fn
	if o.has("contact_fn"):
		contact_fn = o.contact_fn
	var ce := pow(charge, Tuning.f("spell.charge_radius_exp"))
	var sr := float(Tuning.arr("spell.size_radius")[size]) * ce * size_k
	R = Tuning.f("spell.radius_m.beam") * sr
	# (the core keeps the bible's 0.08 m at every size: it is the only white, bible 1.1)
	core_w = float(dat("vfx.beam.core_m")) * ce
	beam_dir = aim
	contact = {"hit": surface != "none", "point": to, "normal": normal, "surface": surface, "collider": null}
	var run_s := mana_s if mana_limited else hold_s
	stop_f = fire_f + maxi(1, int(round(run_s * FPS)))


func _part_on(part: String) -> bool:
	return bool((_sd.get(part, {}) as Dictionary).get("on", false))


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
	_stretch_orb()
	_beam_draw(eye)


func finish_now() -> void:
	super.finish_now()
	_cpu_body.clear()
	_cpu_contact.clear()


func shed() -> void:
	super.shed()
	_cpu_body.clear()
	_cpu_contact.clear()


## The charged orb stretched 1.3x along the aim (bible 4.3 Charge), for every school: SpellFx stretches it along the world
## axis it faces, except for the schools whose orb keeps world up (fire rises, water drips), which it leaves round.
func _stretch_orb() -> void:
	if _orb == null or not is_instance_valid(_orb):
		return
	var ow: Array = dat("vfx.beam.orb_world_up")
	if not ow.has(school):
		return
	var a := aim.normalized()
	var k := float(dat("vfx.beam.orb_stretch")) - 1.0
	var m := Basis(Vector3.RIGHT + a * a.x * k, Vector3.UP + a * a.y * k, Vector3.BACK + a * a.z * k)
	var xf := _orb.transform
	_orb.transform = Transform3D(m * xf.basis, xf.origin)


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
	for n: Variant in [_rod, _sheath, _tube, _heart, _dz]:
		if is_instance_valid(n) and (n as Node3D).visible:
			draws += 1
	if is_instance_valid(_bshape) and _bshape.visible:
		draws += shape_draws(_bshape)
		vox += _bshape.count
	var extra_v := 0
	var extra_d := 0
	for p: Dictionary in parts:
		if p.node is VoxelEmitter:
			extra_v += (p.node as VoxelEmitter).voxels
			extra_d += 1
		elif p.node is VoxelShape and p.node != _bshape:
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
	if f >= fire_f:
		peak.voxels_after_fire = maxi(int(peak.voxels_after_fire), int(c.voxels))
		peak.draws_after_fire = maxi(int(peak.draws_after_fire), int(c.draws))
	var settle := int(VfxData.dict("vfx.form.beam.frames").strike) * int((dat("vfx.beam.track") as Dictionary).after_strikes)
	if reached and f < stop_f and f > reach_f + settle:
		# (the steady state: the strike's own transients are over)
		peak.voxels_sustain = maxi(int(peak.voxels_sustain), int(c.voxels))
		peak.draws_sustain = maxi(int(peak.draws_sustain), int(c.draws))
		peak.own_voxels_sustain = maxi(int(peak.own_voxels_sustain), int(c.own_voxels))
		peak.own_draws_sustain = maxi(int(peak.own_draws_sustain), int(c.own_draws))
		peak.lights_sustain = maxi(int(peak.lights_sustain), int(c.lights))


# ------------------------------------------------------------------------------------------------ beats (60-fps frames)

## The orb's place, where the beam is rooted (bible 3.2: the tip + vfx.orb.reach_m along the aim).
func _root() -> Vector3:
	return tip() + beam_dir * VfxData.f("vfx.orb.reach_m")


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
	if k < stop_f and held_fn.is_valid() and not bool(held_fn.call()):
		stop_f = k
	var fr: Dictionary = VfxData.dict("vfx.form.beam.frames")
	if k < stop_f:
		_follow_aim(tk)
	_origin = _root()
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


## The retract's progress at `u` of its frames (the far end leaves at once and accelerates toward the wand).
func _retract_u(u: float) -> float:
	var c := clampf(u, 0.0, 1.0)
	var sm := float((dat("vfx.beam.retract") as Dictionary).ease_share)
	return c * c * (3.0 - 2.0 * c) * sm + c * (1.0 - sm)


func _fire_beam() -> void:
	_beam_release()
	phase = "travel"
	director.governor.set_kind(id, "threat" if threat else "travel")
	if _light > 0:
		director.lights.release(_light)
		_light = -1
	var pal_ := pal
	if _part_on("rod"):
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
		_rod.set_instance_shader_parameter("seed", float(id % 997) / float(997))
		_rod.set_instance_shader_parameter("energy", float(rd.energy_strike))
		_rod.set_instance_shader_parameter("jitter", float(rd.jitter))
		add_child(_rod)
	if _part_on("sheath"):
		var sh: Dictionary = _sd.sheath
		_sheath_im = ImmediateMesh.new()
		_sheath = MeshInstance3D.new()
		_sheath.name = "BeamSheath"
		_sheath.mesh = _sheath_im
		_sheath.material_override = _sheath_material(school, sh, pal_)
		_sheath.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sheath.top_level = true
		_sheath.set_instance_shader_parameter("seed", float((id * 7) % 997) / float(997))
		_sheath.set_instance_shader_parameter("energy", float(sh.energy))
		add_child(_sheath)
	if _part_on("tube") and not director.low_graphics:
		# (air's refraction tube; at low graphics no refraction (bible 1.1): its two ribbons remain)
		if _cyl == null:
			_cyl = CylinderMesh.new()
			_cyl.top_radius = 1.0
			_cyl.bottom_radius = 1.0
			_cyl.height = 1.0
			_cyl.cap_top = false
			_cyl.cap_bottom = false
			_cyl.rings = 1
		_tube = MeshInstance3D.new()
		_tube.name = "BeamTube"
		_tube.mesh = _cyl
		_tube.material_override = _tube_material(_sd.tube)
		_tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_tube.top_level = true
		add_child(_tube)
	if _part_on("lens") and not director.low_graphics:
		# (telekinesis's dark hearts; at low graphics no screen reads (bible 1.1): the rims remain round the dark night)
		_heart_im = ImmediateMesh.new()
		_heart = MeshInstance3D.new()
		_heart.name = "BeamHearts"
		_heart.mesh = _heart_im
		_heart.material_override = _heart_material(_sd.lens, pal_)
		_heart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_heart.top_level = true
		add_child(_heart)
	_bshape = VoxelShape.new()
	_bshape.name = "BeamBody"
	_bshape.top_level = true
	add_child(_bshape)


## The beam's own release (bible 4.3 Strike, 4.1 Release N): the beat, the sound, the light, the kick, and the release's
## secondaries as the beam's own particles; its pinpoint, ring and hero shape are drawn by _release_cubes in the body's
## meshes, so the strike keeps to the beam's own draws and voxels (6.11).
func _beam_release() -> void:
	_beat("release")
	_rel_t = t
	var at := orb_pos()
	_cue("release", at)
	if variant == "crumble":
		_cue("crumble", at)
	var rl: Dictionary = dat("vfx.beam.release")
	var li: Dictionary = VfxData.school(school, "light")
	director.lights.request("release", pal.color(school, "light"), float(li.energy) * light_k * float(rl.light_k), float(li.range), at)
	if view == "caster":
		director.feel.release_kick(size, charge, false)
	var specs: Array = _sd.get("residue", [])
	if specs.is_empty():
		return
	var n := int(round(float((_sd.get("release", {}) as Dictionary).get("count", rl.count)) * mult))
	var per := maxi(1, int(ceil(float(n) / float(specs.size()))))
	var cap := int((_caps() as Dictionary).body)
	var ad := aim
	for sp: Dictionary in specs:
		if bool(sp.get("ring", false)):
			continue
		var r := VfxSeed.rng(id, "release_" + String(sp.name), fire_f)
		_spawn_cpu(_cpu_body, cap, sp, per, r, func(_i: int, _rg: RandomNumberGenerator) -> Array:
			return [at, ad])


static func _rod_material(sid: String, rd: Dictionary, p: VfxPalette) -> ShaderMaterial:
	if _rod_mats.has(sid):
		return _rod_mats[sid]
	var m := ShaderMaterial.new()
	m.shader = load(ROD_SHADER)
	m.set_shader_parameter("c_in", _col_of(String(rd.c_in), sid, p))
	m.set_shader_parameter("c_out", _col_of(String(rd.c_out), sid, p))
	m.set_shader_parameter("c_crest", _col_of(String(rd.get("crest", "core")), sid, p))
	m.set_shader_parameter("crest_e", float(rd.get("crest_e", 0.0)))
	m.set_shader_parameter("crest_cover", float(rd.get("crest_cover", 0.0)))
	m.set_shader_parameter("matter", int(rd.matter))
	m.set_shader_parameter("vox", float(VfxData.arr("vfx.voxel_m")[1]))
	m.set_shader_parameter("dash", float(rd.dash))
	m.set_shader_parameter("levels", VfxData.i("vfx.orb.pulse_levels"))
	m.set_shader_parameter("knee", float(dat("vfx.beam.knee")))
	m.set_shader_parameter("centre_k", float(rd.centre_k))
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
	m.set_shader_parameter("vox", float(VfxData.arr("vfx.voxel_m")[int(sh.vox)]))
	m.set_shader_parameter("cover", float(sh.cover))
	var pk: Array = sh.pk
	m.set_shader_parameter("pk", Vector4(float(pk[0]), float(pk[1]), float(pk[2]), float(pk[3])))
	m.set_shader_parameter("knee", float(dat("vfx.beam.knee")))
	if sh.has("glint_e"):
		m.set_shader_parameter("glint_e", float(sh.glint_e))
	if sh.has("edge_cover"):
		m.set_shader_parameter("edge_cover", float(sh.edge_cover))
	_sheath_mats[sid] = m
	return m


static func _tube_material(td: Dictionary) -> ShaderMaterial:
	if _tube_mat != null:
		return _tube_mat
	_tube_mat = ShaderMaterial.new()
	_tube_mat.shader = load(TUBE_SHADER)
	_tube_mat.set_shader_parameter("px", VfxData.f("vfx.distort.px"))
	_tube_mat.set_shader_parameter("strength", float((VfxData.dict("vfx.distort.strength") as Dictionary).ring))
	_tube_mat.set_shader_parameter("ring_m", float(td.ring_m))
	_tube_mat.set_shader_parameter("ring_share", float(td.ring_share))
	return _tube_mat


static func _heart_material(ld: Dictionary, p: VfxPalette) -> ShaderMaterial:
	if _heart_mat != null:
		return _heart_mat
	_heart_mat = ShaderMaterial.new()
	_heart_mat.shader = load(HEART_SHADER)
	_heart_mat.set_shader_parameter("darken", VfxData.f("vfx.distort.lens_darken"))
	_heart_mat.set_shader_parameter("px", VfxData.f("vfx.distort.px"))
	_heart_mat.set_shader_parameter("pull", float((VfxData.dict("vfx.distort.strength") as Dictionary).lens))
	_heart_mat.set_shader_parameter("bands", float(ld.bands))
	var tc := p.color("telekinesis", String(ld.tint))
	_heart_mat.set_shader_parameter("tint", Color(tc, float(ld.tint_a)))
	return _heart_mat


## A colour by palette layer name, "#rrggbb", or "surface" (the touched surface's own first colour; `surf`).
static func _col_of(c: String, sid: String, p: VfxPalette, surf := "") -> Color:
	if c.begins_with("#"):
		return Color.html(c)
	if c == "surface":
		var sp: Dictionary = (dat("vfx.beam.surface") as Dictionary).get(surf, {})
		var cs: Array = sp.get("colors", [])
		return Color.html(String(cs[0])) if not cs.is_empty() else p.color(sid, "matter")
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
	if meeting.is_valid():
		var knot: Vector3 = meeting.call(self)
		if knot.is_finite():
			beam_dir = tip().direction_to(knot)
			aim = beam_dir
			_origin = _root()
			to = knot
			contact = {"hit":false,"point":knot,"normal":-beam_dir,"surface":"none","collider":null}
			return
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
	var cl: Dictionary = dat("vfx.beam.contact_light")
	_contact_light = director.lights.request("threat" if threat else "travel", pal.color(school, "light"), float(li.energy) * light_k,
		float(li.range), at + (contact.normal as Vector3) * float(cl.offset_m), {"flicker_hz": float(li.flicker_hz), "flicker_amp": float(li.flicker_amp), "mult": 1.0})
	var jk := float(dat("vfx.beam.strike_J_k"))
	director.feel.hit(J * jk, {"charge": charge})
	var klass := FeelService.klass_of(J * jk, {"charge": charge})
	if view == "victim":
		director.feel.victim_kick(klass, Vector3(beam_dir.x, 0, beam_dir.z))
	_place_decal("first")
	var cd: Dictionary = _sd.contact
	if cd.has("distort"):
		var mode := String(cd.distort)
		var dd: Dictionary = dat("vfx.beam.distort")
		var cyc := float(cd.cycle_f) / FPS * float(dd.cycle_k)
		var cyclic := mode == "ring" or mode == "gust"
		var tint := Color(pal.color(school, "core"), float(VfxData.dict("vfx.air.spiral").distort_tint_a)) if mode == "gust" else pal.color(school, "core")
		_dz = FxDistort.make(mode, R * float(dd.lens_r_k if mode == "lens" else dd.ring_r_k), cyc if cyclic else 0.0, tint, director.low_graphics)
		if cyclic:
			_dz.grow = VfxData.f("vfx.distort.ring_speed_mps") * float(dd.grow_k)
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
			_place_decal("moved")
		elif not _decal_big and t - _decal_t > float(dat("vfx.beam.decal_regrow_s")):
			_decal_big = true
			_place_decal("regrown")


## The school's mark where the beam touches (bible 1.1 Decal): `which` of vfx.beam.decal (first, moved, regrown).
func _place_decal(which: String) -> void:
	if not (surface in ["stone", "wood", "floor"]):
		return
	# (a school's contact may keep its mark smaller or larger than the bolt's: air's swept disc heaps its dust in a rim and
	# grown large it read as a closed loop round the contact; water's wet patch is wider than the jet)
	var dk := float((_sd.contact as Dictionary).get("decal_k", 1.0))
	var dc: Dictionary = dat("vfx.beam.decal")
	director.decals.place(String(VfxData.school(school, "decal")), contact.point, contact.normal, float(dc[which]) * dk * (float(dc.base) + float(dc.per_size) * float(size)), id)
	_decal_at = contact.point
	_decal_t = t


## Button up (or the mana is gone): beat "stop". The flower's final burst at 50% (the school's hero impact, drawn by
## _contact_draw, and half a bolt's secondaries as the beam's own particles), a short light at the contact in place of the
## riding one, the retract starts (bible 4.3 Release).
func _stop() -> void:
	_beat("stop")
	phase = "tail"
	_stop_t = t
	director.governor.set_kind(id, "tail")
	_stop_front = minf(_run_m, _dist())
	if not reached:
		return
	var fb := float(dat("vfx.beam.final_burst"))
	var at: Vector3 = contact.point
	var n: Vector3 = (contact.normal as Vector3).normalized()
	_cue("impact", at)
	var specs: Array = (_sd.contact as Dictionary).get("stream", [])
	var total := 0.0
	for sp: Dictionary in specs:
		total += float(sp.rate)
	var nn := float((dat("vfx.beam.final") as Dictionary).bolt_secondaries) * fb * mult
	var cap := int((_caps() as Dictionary).release_contact)
	var bu := _basis_up(n)
	var sk: Dictionary = dat("vfx.beam.spawn")
	for sp: Dictionary in specs:
		if (sp.get("skip_on", []) as Array).has(surface):
			continue
		var cnt := int(round(nn * float(sp.rate) / maxf(total, 0.001)))
		var r := VfxSeed.rng(id, "final_" + String(sp.name), stop_f)
		var dir_k := String(sp.dir)
		_spawn_cpu(_cpu_contact, cap, sp, cnt, r, func(_i: int, rg: RandomNumberGenerator) -> Array:
			var ang := rg.randf() * TAU
			var tang := (bu.x * cos(ang) + bu.z * sin(ang)).normalized()
			return [at + n * float(sk.contact_lift_m), _dir_of(dir_k, n, tang, sk)])
	if _contact_light > 0:
		director.lights.release(_contact_light)
		_contact_light = -1
	var li: Dictionary = VfxData.school(school, "light")
	var cl: Dictionary = dat("vfx.beam.contact_light")
	_contact_light = director.lights.request("impact", pal.color(school, "light"), float(li.energy) * light_k * fb * float(cl.final_k), float(li.range), at + n * float(cl.offset_m))


## The far end has reached the wand: the core, sheath, tube and hearts are gone; what is left is the residue and the final
## burst (they live in the body shape until the last particle dies) and the decals.
func _retracted(k: int) -> void:
	for nd: Variant in [_rod, _sheath, _tube, _heart, _dz]:
		if is_instance_valid(nd):
			_free(nd as Node)
	_rod = null
	_sheath = null
	_tube = null
	_heart = null
	_dz = null
	var fr: Dictionary = VfxData.dict("vfx.form.beam.frames")
	end_f = k + int(fr.dissipate)
	var last := 0.0
	for p: Array in _cpu_body + _cpu_contact:
		last = maxf(last, float(p[2]) + float(p[3]) - t)
	if _stop_t >= 0.0:
		last = maxf(last, _stop_t + HeroFx.life(school, "impact") / FPS - t)
	var keep := maxf(last, float(fr.dissipate) / FPS) + 2.0 / FPS
	# (the shape rides out the residue as a part: SpellFx frees it when its life is over, and ends the effect)
	if is_instance_valid(_bshape):
		_part(_bshape, "beam_keep", keep, {})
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
	return [p0, v0, t, life, sz, col, knee(emit), float(sp.get("bevel", 1.0 if emit <= 0.0 else 0.0)), float(sp.get("sheen", 0.0)),
		float(sp.gravity), float(sp.damp), float(sp.get("grow", 0.0)), fl, extra]


## One spec's spawn of `n` particles. `pick` gives (position, base direction) for index i from the rng.
func _spawn_cpu(into: Array, cap: int, sp: Dictionary, n: int, r: RandomNumberGenerator, pick: Callable) -> void:
	var vm: Array = VfxData.arr("vfx.voxel_m")
	var mix: Array = sp.get("mix", dat("vfx.beam.size_mix_default"))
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
	var ref := Vector3.UP if absf(b.y) < 0.5 else Vector3.RIGHT
	var x := b.cross(ref).normalized()
	var y := b.cross(x).normalized()
	var ct := lerpf(1.0, cos(spread), r.randf())
	var st := sqrt(maxf(0.0, 1.0 - ct * ct))
	var ph := r.randf() * TAU
	return (b * ct + x * st * cos(ph) + y * st * sin(ph)).normalized()


## A contact spec's base direction: off the surface (normal), straight up, along it (tangent, lifted a little) or a splash
## fan (water: out along the surface and up off it, so the drops arc and fall).
static func _dir_of(dir_k: String, n: Vector3, tang: Vector3, sk: Dictionary) -> Vector3:
	match dir_k:
		"up":
			return Vector3.UP
		"tangent":
			return (tang + n * float(sk.tangent_lift)).normalized()
		"fan":
			return (tang * float(sk.fan_out) + n * float(sk.fan_up)).normalized()
	return n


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
	var sk: Dictionary = dat("vfx.beam.spawn")
	var flat := float(sk.stream_flatten)
	var rr_r: Array = sk.stream_r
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
				rad = (b.x * cos(ang) * flat + b.y * absf(sin(ang))).normalized()
			elif dir_k == "down":
				rad = (b.x * cos(ang) * flat - b.y * absf(sin(ang))).normalized()
			var p := o + bd * s + rad * rr * rg.randf_range(float(rr_r[0]), float(rr_r[1]))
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
	var sk: Dictionary = dat("vfx.beam.spawn")
	var spread := R * float(sk.contact_spread_k)
	var lift0 := float(sk.contact_lift_m)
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
			var base := _dir_of(dir_k, n, tang, sk)
			var p := at + n * (lift0 + lift) + tang * rg.randf_range(0.0, spread)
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
	var cap := int(_caps().release_body)
	var rk := float((dat("vfx.beam.spawn") as Dictionary).residue_r_k)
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
			var p := o + bd * s + rad * R * rg.randf_range(0.0, rk)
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
	var pd: Dictionary = dat("vfx.beam.particle")
	var min_fade := float(pd.min_fade_f) / FPS
	var shrink_u := float(pd.shrink_from_u)
	var r0k := float(pd.ripple_r0_k)
	var rcells := int(pd.ripple_cells)
	var star_k := float(pd.star_k)
	var glow_e := float(pd.underglow_e)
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
		if u > shrink_u:
			sz *= (1.0 - u) / (1.0 - shrink_u)
		if int(p[12]) & F_FLOOR and pos.y < fy + sz * 0.5:
			pos.y = fy + sz * 0.5
		var fspan := minf(life, maxf(life * 0.5, min_fade))
		var fe := clampf((life - a) / fspan, 0.0, 1.0)
		var e := float(p[6]) * fe * fe
		var col: Color = p[5]
		var fl := int(p[12])
		if fl & F_RING:
			var ax: Vector3 = p[13]
			var rr := R * r0k + VfxData.f("vfx.distort.ripple_speed_mps") * a
			var bb := _basis_fwd(ax)
			for c in rcells:
				var ang := TAU * float(c) / float(rcells)
				out.append(VoxelShape.cube(inv * (pos + (bb.x * cos(ang) + bb.y * sin(ang)) * rr), vs, col, e, 0.0))
			continue
		var lp := inv * pos
		out.append(VoxelShape.cube(lp, sz, col, e, float(p[7]), float(p[8])))
		if fl & F_STAR:
			for dd: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT]:
				out.append(VoxelShape.cube(lp + dd * sz, sz, col, e * star_k, 0.0))
		if fl & F_GLOW:
			out.append(VoxelShape.cube(inv * (pos + Vector3.DOWN * sz), sz * 0.5, pal.color(school, "body"), knee(glow_e) * fe, 0.0))


## Cubes faded by `f` the voxel way (bible 1.4): energy x f^2, and every cube thinned in quarter steps, so a fading
## pinpoint, ring or petal drawn solid goes to nothing, never to a dark cube.
static func fade_cubes(cubes: Array, f: float) -> Array:
	var q := ceilf(clampf(f, 0.0, 1.0) * 4.0) / 4.0
	if q <= 0.0:
		return []
	var out := []
	for c: Array in cubes:
		var d := c.duplicate()
		if float(d[3]) > 0.0:
			d[3] = float(d[3]) * f * f
		d[1] = float(d[1]) * q
		out.append(d)
	return out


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


## The core's energy now: its strike peak until the first contact, settling to its held energy (bible 1.1 Core).
func _rod_energy() -> float:
	var rd: Dictionary = _sd.rod
	var es := float(rd.energy_strike)
	var eh := float(rd.energy)
	if not reached:
		return es
	var u := clampf((t * FPS - float(reach_f)) / float(dat("vfx.beam.rod_settle_f")), 0.0, 1.0)
	return lerpf(es, eh, u)


func _beam_draw(eye: Vector3) -> void:
	if f < fire_f or not is_instance_valid(_bshape):
		return
	var st := float(stop_f) / FPS
	var fire_t := float(fire_f) / FPS
	var ret_s := float(VfxData.dict("vfx.form.beam.frames").retract) / FPS
	if t < st + ret_s:
		_origin = _root()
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
	var wk := appear * thin * width_k
	var flow_m := _flow_m()
	var stp := floorf(t * VfxData.f("vfx.texture_step_hz"))
	var on := front > 0.001 and t < st + ret_s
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
			_rod.set_instance_shader_parameter("energy", _rod_energy())
	# the sheath (a strip about the axis, or air's two ribbons)
	if _sheath != null:
		_sheath.visible = on
		if on:
			var sh: Dictionary = _sd.sheath
			if String(sh.mode) == "helix":
				_sheath_helix(_origin, front, flow_m, wk, eye)
				_sheath.set_instance_shader_parameter("width_m", float(sh.ribbon_m))
			else:
				var sw := R * 2.0 * float(sh.width_k) * wk
				_sheath_strip(_origin, _origin + beam_dir * front, sw, eye)
				_sheath.set_instance_shader_parameter("width_m", sw)
			_sheath.set_instance_shader_parameter("flow", flow_m)
			_sheath.set_instance_shader_parameter("tstep", stp)
			_sheath.set_instance_shader_parameter("fade", dim)
	# air's refraction tube
	if _tube != null:
		_tube.visible = on
		if on:
			var tr := R * float((_sd.tube as Dictionary).r_k) * wk
			_tube.transform = Transform3D(Basis(b.x * tr, -b.z * front, b.y * tr), _origin + beam_dir * front * 0.5)
			_tube.set_instance_shader_parameter("len_m", front)
			_tube.set_instance_shader_parameter("flow", flow_m)
			_tube.set_instance_shader_parameter("tstep", stp)
			_tube.set_instance_shader_parameter("fade", dim)
	# the body: the collar and the seated glow at the wand, the school's elements along the drawn beam, the release, the
	# strike's or the retract's pinpoint on the front, and every particle along the beam
	var xf := Transform3D(b, _origin)
	var cubes := []
	if on:
		_collar(cubes, drain)
		_nub(cubes, drain)
		_elements(cubes, front, flow_m, int(stp), b.inverse() * Vector3.UP, wk)
		if not reached and t < st:
			_front_pin(cubes, front, dat("vfx.beam.strike_pin"))
		elif t >= st:
			var rt: Dictionary = dat("vfx.beam.retract")
			_front_pin(cubes, front, {"radius_m": rt.pin_radius_m, "energy": rt.pin_energy})
	if _heart != null:
		_heart.visible = on
		if on:
			_hearts(front, flow_m, wk)
	_elem_n = cubes.size()
	var bcap := int(_caps().body) if t < st else int(_caps().release_body)
	# (the release takes what the short young beam leaves of the body's share, on the flower's coarser grid)
	var rel := []
	_release_cubes(rel, xf)
	rel = coarsen(rel, float(dat("vfx.beam.flower_cell_m")))
	if cubes.size() + rel.size() > bcap:
		rel.resize(maxi(0, bcap - cubes.size()))
	cubes.append_array(rel)
	_particles_cubes(_cpu_body, xf, cubes, bcap)
	# the contact, drawn in the body's meshes (one matter and one energy draw for the whole beam: bible 6.11's 5 draws
	# hold with the core, the sheath and the tube, hearts or lens; its cubes take the beam's frame)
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
	var n := int((dat("vfx.beam.strip") as Dictionary).segments)
	var up_side := 1.0
	for i in n + 1:
		var u := float(i) / float(n)
		var p := a + d * u
		var side := d.cross(eye - p)
		if side.length() < 0.00001:
			side = d.cross(Vector3.UP)
		side = side.normalized() * w * 0.5
		if i == 0:
			# (which edge is the upper one: water's crest rides only that edge)
			up_side = 1.0 if side.dot(Vector3.UP) >= 0.0 else -1.0
		_sheath_im.surface_set_uv(Vector2(len * u, 0.0))
		_sheath_im.surface_add_vertex(p - side)
		_sheath_im.surface_set_uv(Vector2(len * u, 1.0))
		_sheath_im.surface_add_vertex(p + side)
	_sheath_im.surface_end()
	_sheath.set_instance_shader_parameter("up_side", up_side)


## Air's two ribbons (bible 2.2 / 4.3: two thin ribbons winding round an empty centre, a corkscrew that turns): each a thin
## strip facing the eye along a helix of r_k x the body radius, turns_m turns a metre, spinning at spin_hz; one surface
## (one draw) for both. UV.y: the first strand 0..0.5, the second 0.5..1 (the shader dashes and tones them).
func _sheath_helix(a: Vector3, L: float, flow: float, wk: float, eye: Vector3) -> void:
	_sheath_im.clear_surfaces()
	if L < 0.001:
		return
	var sh: Dictionary = _sd.sheath
	var b := _basis()
	var rr := R * float(sh.r_k) * wk
	var tm := float(sh.turns_m)
	var spin := float(sh.spin_hz) * t
	var stp := float(sh.step_m)
	var hw := float(sh.ribbon_m) * 0.5
	var n := maxi(1, int(ceil(L / stp)))
	_sheath_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in 2:
		var ph0 := float(s) * PI
		var v0 := float(s) * 0.5
		var prev_l := Vector3.ZERO
		var prev_r := Vector3.ZERO
		var prev_u := 0.0
		for i in n + 1:
			var along := minf(L, float(i) * stp)
			var th := TAU * (tm * (along - flow) - spin) + ph0
			var p := a + beam_dir * along + (b.x * cos(th) + b.y * sin(th)) * rr
			var th2 := th + TAU * tm * stp
			var p2 := a + beam_dir * (along + stp) + (b.x * cos(th2) + b.y * sin(th2)) * rr
			var tng := p2 - p
			var side := tng.cross(eye - p)
			if side.length() < 0.00001:
				side = tng.cross(Vector3.UP)
			side = side.normalized() * hw
			var l := p - side
			var r := p + side
			if i > 0:
				for q: Array in [[prev_l, prev_u, v0], [prev_r, prev_u, v0 + 0.5], [r, along, v0 + 0.5],
						[prev_l, prev_u, v0], [r, along, v0 + 0.5], [l, along, v0]]:
					_sheath_im.surface_set_uv(Vector2(float(q[1]), minf(float(q[2]), 0.999)))
					_sheath_im.surface_add_vertex(q[0] as Vector3)
			prev_l = l
			prev_r = r
			prev_u = along
	_sheath_im.surface_end()


## Telekinesis's dark hearts: a disc inside every lens ring, in the ring's plane (the screen behind it pulled in and
## darkened to 45%: the dark centre of its pattern, bible 2.3). One surface for all.
func _hearts(L: float, fl: float, wk: float) -> void:
	_heart_im.clear_surfaces()
	var bd: Dictionary = _sd.body
	var ld: Dictionary = _sd.lens
	var p := float(bd.pitch_m)
	var k0 := ceili((0.0 - fl) / p)
	var k1 := floori((L - fl) / p)
	var b := _basis()
	var rr := float(bd.r_k) * R * wk * float(ld.inner_k)
	var segs := int(ld.segments)
	var any := false
	for k in range(k0, k1 + 1):
		var s := float(k) * p + fl
		if s < R or s > L:
			continue
		if not any:
			_heart_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			any = true
		var c := _origin + beam_dir * s
		for i in segs:
			var a0 := TAU * float(i) / float(segs)
			var a1 := TAU * float(i + 1) / float(segs)
			var u0 := Vector2(cos(a0), sin(a0))
			var u1 := Vector2(cos(a1), sin(a1))
			for q: Array in [[Vector2.ZERO, c], [u0, c + (b.x * u0.x + b.y * u0.y) * rr], [u1, c + (b.x * u1.x + b.y * u1.y) * rr]]:
				_heart_im.surface_set_uv(q[0] as Vector2)
				_heart_im.surface_add_vertex(q[1] as Vector3)
	if any:
		_heart_im.surface_end()


## A cheap stable hash of integers to [0, 1).
static func _hz(a: int, b: int, c := 0) -> float:
	var h := (a * 73856093) ^ (b * 19349663) ^ (c * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(h & 0xffff) / float(0x10000)


## An index into a size mix ([S, M, L] shares) from a hash `u` in [0, 1).
static func _mix_index(mix: Array, u: float) -> int:
	return 0 if u < float(mix[0]) else (1 if u < float(mix[0]) + float(mix[1]) else 2)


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
		"teeth":
			# One thin cutting plane. The teeth rake forward as the strip scrolls.
			var v := float(vm[int(bd.voxel)]) * wk
			var steel := pal.color("blades", "matter")
			var gold := pal.color("blades", "core")
			var edge := pal.color("blades", "edge")
			for k in range(k0, k1 + 1):
				var s := float(k) * p + fl
				if _thin(k, s, out):
					continue
				var glint := posmod(k, int(bd.glint_every)) == 0
				var side := 1.0 if k % 2 == 0 else -1.0
				var base := Vector3(0.0, side * v * float(bd.root_k), -s)
				out.append(VoxelShape.cube(base, v * float(bd.spine_k), steel, 0.0, float(bd.bevel), float(bd.sheen)))
				var tip := Vector3(0.0, side * v * float(bd.tip_k), -minf(s + v * float(bd.lean), L))
				out.append(VoxelShape.cube(tip, v, edge if glint else gold, float(bd.glint_e if glint else bd.energy), float(bd.edge_bevel)))
		"tongues":
			# fire: tongues licking off the stream, orange bodies (white only in the core rod), red tips (bible 2.2)
			var v := float(vm[int(bd.voxel)])
			var ramp := []
			for r: Array in bd.ramp:
				ramp.append([float(r[0]), pal.color("fire", String(r[1])), knee(float(r[2]))])
			var lk: Array = bd.len_k
			var bs := float(bd.below_share)
			for k in range(k0, k1 + 1):
				var s := float(k) * p + fl
				if s < R * float(bd.root_k) * 2.0 or s > L:
					continue
				if _thin(k, s, out):
					continue
				var h1 := _hz(k, 1, id)
				var below := h1 < bs
				# (most tongues lick up off the top of the stream, the rest short ones under it: fire rises)
				var ang := -PI * 0.5 + (h1 / bs - 0.5) * float(bd.below_spread)
				if not below:
					ang = PI * 0.5 + ((h1 - bs) / (1.0 - bs) - 0.5) * float(bd.top_spread)
				var rad := Vector3(cos(ang), sin(ang), 0.0)
				var root := rad * float(bd.root_k) * Rw + Vector3(0, 0, -s)
				var ln := lerpf(float(lk[0]), float(lk[1]), _hz(k, stp, id + 5)) * Rw * (float(bd.below_k) if below else 1.0)
				var ub := float(bd.up_bias) * (float(bd.below_up_k) if below else 1.0)
				var dv := (rad * (1.0 - ub) + up_l * ub).normalized() + Vector3(0, 0, -float(bd.lean))
				var tp := root + dv.normalized() * ln + Vector3(_hz(k, stp, 3) - 0.5, 0, 0) * v * float(bd.tip_jitter_vox)
				HeroFx._strip(out, root, tp, v, int(bd.width_vox), 1, Vector3(-rad.y, rad.x, 0.0), ramp)
		"slugs":
			# water: irregular droplets and foam cubes of three sizes in the dark mass (shaded, bevelled, a faint inner
			# light so the night does not swallow them), a broken white crest on top (bible 2.2, 1.3)
			var body_c := pal.color("water", "body")
			var deep := pal.color("water", "edge")
			var crest := pal.color("water", "core")
			var foam := pal.color("water", "accent")
			var mix: Array = bd.mix
			var nn: Array = bd.n
			var cn: Array = bd.crest_n
			for k in range(k0, k1 + 1):
				var s := float(k) * p + fl + (_hz(k, 8, id) - 0.5) * p * float(bd.along_jitter)
				if s < R * 0.5 or s > L:
					continue
				if _thin(k, s, out):
					continue
				var wob := 1.0 + float(bd.wobble) * sin(TAU * float(bd.wobble_hz) * t + float(k))
				var n := int(nn[0]) + int(_hz(k, 2, id) * float(int(nn[1]) - int(nn[0]) + 1))
				var a0 := _hz(k, 3, id) * TAU
				var top := 0.0
				for i in n:
					var ang := a0 + TAU * (float(i) + _hz(k, i, 5)) / float(n)
					var rr := float(bd.r_k) * Rw * wob * sqrt(_hz(k, i, 7))
					var sz := float(vm[_mix_index(mix, _hz(k, i, 11))])
					var y := sin(ang) * rr
					top = maxf(top, y + sz * 0.5)
					var c := body_c if y > 0.0 else deep
					var e := float(bd.e_body) if y > 0.0 else float(bd.e_deep)
					if _hz(k, i, 13) < float(bd.foam_share):
						c = foam
						e = float(bd.e_foam)
					out.append(VoxelShape.cube(Vector3(cos(ang) * rr, y, -s - _hz(k, i, 9) * p * 0.5), sz, c, e, 1.0, 1.0))
				if posmod(k, int(bd.crest_every)) == 0:
					var nc := int(cn[0]) + int(_hz(k, 4, id) * float(int(cn[1]) - int(cn[0]) + 1))
					var cv := float(vm[_mix_index(mix, _hz(k, 6, id))])
					for j in nc:
						out.append(VoxelShape.cube(Vector3((_hz(k, j, 15) - 0.5) * Rw, maxf(top, float(bd.r_k) * Rw * wob * 0.5), -s - float(j) * cv), cv, crest, knee(float(bd.e_crest)), 0.0))
		"pebbles":
			# earth: heavy dark bevelled pebbles (L and M) that tumble in 90-degree steps; gold only as 1-voxel seams on
			# their edges, the seam moving round the pebble with each step (bible 2.2: dark squares, bright seams)
			var vS := float(vm[0])
			var v := float(vm[1])
			var big := float(vm[2])
			var shades := []
			for l: String in bd.shades:
				# Keep the small pebbles ochre in moonlight. A grey body loses
				# its colour among the brighter seams at duel distance.
				var stone := pal.color("earth", l)
				stone.s = minf(1.0, stone.s * float(bd.saturation_k))
				shades.append(stone)
			var seam_c := pal.color("earth", "core")
			var es := knee(float(bd.e_seam))
			var eb := float(bd.e_body)
			var rot := int(floorf(t * FPS / float(bd.rot_step_frames)))
			var dirs := [Vector3.RIGHT, Vector3.UP, Vector3.LEFT, Vector3.DOWN]
			var cnr: Array = bd.chunk_n
			var sc := int(bd.seam_cells)
			for k in range(k0, k1 + 1):
				var s := float(k) * p + fl
				if s < R * 0.5 or s > L:
					continue
				if _thin(k, s, out):
					continue
				var ang := _hz(k, 1, id) * TAU
				var rr := float(bd.r_k) * Rw * sqrt(_hz(k, 2, id))
				var c0 := Vector3(cos(ang) * rr, sin(ang) * rr, -s)
				var cs: Color = shades[int(_hz(k, 3, id) * float(shades.size())) % shades.size()]
				var dv: Vector3 = dirs[posmod(k + rot, 4)]
				var across := Vector3(-dv.y, dv.x, 0.0)
				if _hz(k, 4, id) < float(bd.big_share):
					out.append(VoxelShape.cube(c0, big, cs, eb, 1.0))
					# The seam turns with the pebble on its trailing face.
					# Place it at the edge so its own stone does not hide it.
					var seam_at := c0 + Vector3.BACK * (big + vS) * 0.5 + dv * (big - vS) * 0.5
					for j in sc:
						var o := (float(j) - float(sc - 1) * 0.5) * vS
						out.append(VoxelShape.cube(seam_at + across * o, vS, seam_c, es, 0.0))
				else:
					# (a small chunk of 2-3 blocks that tumbles in 90-degree steps, a seam where they meet)
					var n := int(cnr[0]) + int(_hz(k, 5, id) * float(int(cnr[1]) - int(cnr[0]) + 1))
					for i in n:
						var di: Vector3 = dirs[posmod(k + rot + i, 4)]
						out.append(VoxelShape.cube(c0 + di * v * float(mini(i, 1)), v, shades[posmod(k + i, shades.size())], eb, 1.0))
					# On the longer strips the middle cell hides the joint.
					# Carry that seam onto the back face of the centre cell.
					var joint := c0 + dv * (v + vS) * 0.5
					if n > 2:
						joint = c0 + Vector3.BACK * (v + vS) * 0.5 + dv * (v - vS) * 0.5
					out.append(VoxelShape.cube(joint, vS, seam_c, es, 0.0))
		"facets":
			# ice: chained facet shards (L, two-tone: a mid body facet and a light upper facet, bevelled), set half a
			# pitch off the sheath's dark cut lines so a dark line falls between every two; star glints on corners
			var e: Array = bd.e
			var sk := float(Tuning.arr("spell.size_radius")[size]) / float(Tuning.arr("spell.size_radius")[1]) * wk
			var lv := float(vm[int(bd.shard_vox)]) * sk
			var cv := float(vm[int(bd.cap_vox)]) * sk
			var gp := float(bd.glint_every_s) * float(VfxData.f("vfx.texture_step_hz"))
			var gv := float(vm[0])
			for k in range(k0, k1 + 1):
				var s := (float(k) + 0.5) * p + fl
				if s < R * 0.5 or s > L:
					continue
				if _thin(k, s, out):
					continue
				out.append(VoxelShape.cube(Vector3(0, 0, -s), lv, pal.color("ice", "body") if posmod(k, 2) == 0 else pal.color("ice", "matter"), float(e[0]), 1.0, float(bd.sheen)))
				out.append(VoxelShape.cube(Vector3(0, lv * float(bd.cap_up_k), -s + lv * float(bd.cap_fwd_k)), cv, pal.color("ice", "accent"), float(e[1]), 1.0, float(bd.sheen)))
				# star glints: flash for glint_frames, then hang dimmer until glint_hang_s
				var ph := _hz(k, 6, id) * gp
				var age := fmod(t + ph, gp)
				if age < float(bd.glint_hang_s) and _hz(k, int(floorf((t + ph) / gp)), 13) < float(bd.glint_share):
					var ge := knee(float(e[2])) * (1.0 if age * FPS < float(bd.glint_frames) else float(bd.glint_hang_k))
					var gpos := Vector3(lv * 0.5 * (1.0 if posmod(k, 2) == 0 else -1.0), lv * 0.5, -s)
					for dd: Vector3 in [Vector3.ZERO, Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT]:
						out.append(VoxelShape.cube(gpos + dd * gv, gv, pal.color("ice", "core"), ge, 0.0))
		"lens_rings":
			# telekinesis: bright violet rims (a near-white bead every few cells) round a dark heart, an inner ring in the
			# deep edge violet; the hearts themselves are _hearts' discs (bible 2.2, 2.3: dark centre, bright ring)
			var v := float(vm[0])
			var e: Array = bd.e
			var n := int(bd.cells)
			var we := int(bd.white_every)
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
					out.append(VoxelShape.cube(q, v * float(bd.cell_k), pal.color("telekinesis", "core") if i % we == 0 else pal.color("telekinesis", "body"), knee(float(e[0])), 0.0))
					if i % 2 == 0:
						out.append(VoxelShape.cube(Vector3(q.x * float(bd.inner_k), q.y * float(bd.inner_k), -s - v), v, pal.color("telekinesis", "edge"), knee(float(e[1])), 0.0))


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
	var e := knee(float(nb.energy)) * (float(nb.pulse_lo) + float(nb.pulse_span) * floorf(w * lv + 0.5) / lv)
	if drain > 0.0:
		var mt: Dictionary = dat("vfx.beam.mana_thin")
		var flick := 1.0 if int(floorf(t * float(mt.flicker_hz))) % 2 == 0 else float(mt.flick_low)
		e *= lerpf(1.0, float(mt.nub_low), drain) * lerpf(1.0, flick, drain)
	var vs := float(VfxData.arr("vfx.voxel_m")[int(nb.voxel)])
	for p: Vector3 in VoxelShape.shell_cells(Vector3.ONE * float(nb.radius_m) * (1.0 + float(nb.size_grow) * float(size)), vs):
		out.append(VoxelShape.cube(p, vs, pal.color(school, "body"), e, 0.0))
	if _contact_light > 0 and drain > 0.0:
		var li: Dictionary = VfxData.school(school, "light")
		director.lights.set_energy(_contact_light, float(li.energy) * light_k * e / knee(float(nb.energy)))


## The collar at the wand tip (the beam pushed out of the wand, rooted where the orb sat): a ring of S voxels round the
## axis at the tip, in the school's body colour (beam fix round 1).
func _collar(out: Array, drain: float) -> void:
	var cl: Dictionary = dat("vfx.beam.collar")
	var vs := float(VfxData.arr("vfx.voxel_m")[int(cl.voxel)])
	var e := knee(float(cl.energy)) * lerpf(1.0, float((dat("vfx.beam.mana_thin") as Dictionary).nub_low), drain)
	out.append_array(VoxelShape.ring(float(cl.radius_m), int(cl.cells), vs, pal.color(school, "body"), e, Vector3.BACK,
		Vector3(0, 0, VfxData.f("vfx.orb.reach_m"))))


## A pinpoint on the beam's front: the release pinpoint riding it while it strikes (bible 4.3 Strike), or the retracting
## front's (Release), so the far end leaving first reads.
func _front_pin(out: Array, L: float, sp: Dictionary) -> void:
	var vs := float(VfxData.arr("vfx.voxel_m")[0])
	var nb: Dictionary = dat("vfx.beam.nub")
	for p: Vector3 in VoxelShape.shell_cells(Vector3.ONE * float(sp.radius_m) * (1.0 + float(nb.size_grow) * float(size)), vs):
		out.append(VoxelShape.cube(p + Vector3(0, 0, -L), vs, pal.color(school, "core"), float(sp.energy), 0.0))


## The beam's release at the wand (bible 4.1 Release N, 4.3 Strike), in the body's frame: the white pinpoint (full on its
## frame, half by +2, gone by its frames), the school's release ring opening along the aim, and the school's hero release
## shape, each fading the voxel way (fade_cubes).
func _release_cubes(out: Array, xf: Transform3D) -> void:
	if _rel_t < 0.0:
		return
	var a := (t - _rel_t) * FPS
	var rl: Dictionary = dat("vfx.beam.release")
	var to_b: Transform3D = xf.affine_inverse() * Transform3D(_basis_fwd(aim), orb_pos())
	var fr: Dictionary = VfxData.dict("vfx.flash.release")
	if a < float(fr.frames):
		var v := float(VfxData.arr("vfx.voxel_m")[0])
		var e := float(fr.energy) * float(rl.pin_k) * pow(0.5, a / 2.0)
		for p: Vector3 in VoxelShape.shell_cells(Vector3.ONE * float(fr.radius_m) * (1.0 + float(fr.size_k) * float(size)), v):
			out.append(VoxelShape.cube(to_b * p, v, pal.color(school, "core"), e, 0.0))
	var ring_f := float(VfxData.dict("vfx.form.bolt.frames").ring)
	if a < ring_f:
		var u := clampf(a / ring_f, 0.0, 1.0)
		var ease := 1.0 - (1.0 - u) * (1.0 - u)
		var r := lerpf(float(rl.ring_r0_m), VfxData.at("vfx.size.release_ring_m", size), ease) * float(rl.ring_k)
		var spin := TAU * float(VfxData.dict("vfx.air.spiral").spin_turns) * ease if school == "air" else 0.0
		var rot := Basis(Vector3.BACK, spin)
		var ahead := Vector3(0, 0, -float(rl.ring_ahead_m))
		for c: Array in fade_cubes(VoxelShape.release_ring(school, 1.0, pal), 1.0 - u):
			c[0] = to_b * (rot * ((c[0] as Vector3) * r) + ahead)
			out.append(c)
	var hl := HeroFx.life(school, "release")
	if a < hl:
		var hc := HeroFx.release(school, a, hero_k * float(rl.hero_k), VfxSeed.of(id, "hero_release"), pal)
		for c: Array in fade_cubes(hc, HeroFx.fade(school, "release", a)):
			c[0] = to_b * (c[0] as Vector3)
			out.append(c)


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
## appears over 2 frames and goes over 3: no pops), so the contact reads as a continuous small impact; air instead turns
## its own 3 open arms (one way, never mirrored); ice grows its impact and its frost crawl outward for as long as it is
## held; water adds its open crest arc. After the stop, the final burst at 50%. Plus its particles and the surface's.
## Returns [cubes, their frame].
func _contact_draw(_eye: Vector3, drain: float) -> Array:
	if not is_instance_valid(_bshape):
		return []
	var at: Vector3 = contact.get("point", to)
	var n: Vector3 = (contact.get("normal", -beam_dir) as Vector3).normalized()
	var hb := _basis_up(n)
	var xf := Transform3D(hb, at + n * 0.01)
	var cubes := []
	var st := float(stop_f) / FPS
	var live := reached and t < st and bool(contact.get("hit", false))
	var cd: Dictionary = _sd.contact
	var up_l := hb.inverse() * Vector3.UP
	var cell := float(dat("vfx.beam.flower_cell_m"))
	var thin := lerpf(1.0, float((dat("vfx.beam.mana_thin") as Dictionary).width), drain)
	var kf := float(dat("vfx.beam.flower_k")) * float(cd.get("k", 1.0)) * hero_k * thin
	var ks := float(cd.get("k", 1.0)) * hero_k * thin
	if live:
		# Contact latches at the simulation frame, sometimes just ahead of the render clock.
		var age_f := maxf(0.0, (t - float(reach_f) / FPS) * FPS)
		var cyc := float(cd.cycle_f)
		var env_d: Dictionary = dat("vfx.beam.flower_env")
		if cd.has("spiral"):
			cubes.append_array(_spiral_flower(cd, age_f, ks))
		elif cyc <= 0.0:
			var gk := kf * lerpf(1.0, float(cd.grow_k), clampf(age_f / FPS / float(cd.grow_s), 0.0, 1.0))
			cubes.append_array(coarsen(HeroFx.impact(school, age_f, gk, VfxSeed.of(id, "flower"), up_l, pal, surface), cell))
		else:
			var ph := int(cd.phases)
			for i in ph:
				var aa := age_f + float(i) * cyc / float(ph)
				var a := fmod(aa, cyc)
				var nth := int(floorf(aa / cyc))
				var env := minf(1.0, a / float(env_d.in_f)) * minf(1.0, (cyc - a) / float(env_d.out_f))
				cubes.append_array(fade_cubes(coarsen(HeroFx.impact(school, a, kf, VfxSeed.of(id, "flower", nth * ph + i), up_l, pal, surface), cell), env))
				if cd.has("crest_arc"):
					cubes.append_array(_crest_arc(cd.crest_arc, a / cyc, env, nth * ph + i))
		if cd.has("frost"):
			cubes.append_array(_frost(cd.frost, age_f))
		if _dz != null:
			_dz.position = at + n * float((dat("vfx.beam.distort") as Dictionary).lift_m)
			if String(cd.distort) in ["ring", "gust"]:
				var life := float(cd.cycle_f) / FPS * float((dat("vfx.beam.distort") as Dictionary).cycle_k)
				_dz.t = fmod(t, life)
				_dz._apply(_dz.t)
			else:
				_dz._apply(0.0)
		if _contact_light > 0:
			director.lights.move(_contact_light, at + n * float((dat("vfx.beam.contact_light") as Dictionary).offset_m))
	elif reached and _stop_t >= 0.0:
		# the release: the final burst at 50% (bible 4.3), the frost left where it grew, the lens closing
		var a := (t - _stop_t) * FPS
		var fb := float(dat("vfx.beam.final_burst"))
		var hl := HeroFx.life(school, "impact")
		if a < hl:
			if cd.has("spiral"):
				cubes.append_array(fade_cubes(_spiral_flower(cd, a, ks * fb), 1.0 - a / hl))
			else:
				cubes.append_array(fade_cubes(coarsen(HeroFx.impact(school, a, hero_k * fb, VfxSeed.of(id, "final"), up_l, pal, surface), cell), HeroFx.fade(school, "impact", a)))
		if cd.has("frost"):
			var held_f := (st - float(reach_f) / FPS) * FPS
			var ret := float(VfxData.dict("vfx.form.beam.frames").dissipate)
			cubes.append_array(fade_cubes(_frost(cd.frost, held_f), 1.0 - a / ret))
		if _dz != null:
			var ret_f := float(VfxData.dict("vfx.form.beam.frames").retract)
			_dz.set_instance_shader_parameter("fade", clampf(1.0 - a / ret_f, 0.0, 1.0))
	if cd.has("emit_cap"):
		# (a matter school's contact has no white-hot point: its flower's glow is held under the cap, bible 2.2)
		for c: Array in cubes:
			c[3] = minf(float(c[3]), float(cd.emit_cap))
	var ccap := int(_caps().contact) if t < st else int(_caps().release_contact)
	if cubes.size() > ccap:
		cubes.resize(ccap)
	_particles_cubes(_cpu_contact, xf, cubes, ccap)
	return [cubes, xf]


## Air's contact flower (bible 2.2: gust spirals, 3 open arms that turn as they open, never a closed ring; beam fix round 1:
## never two arcs facing each other across the contact): 3 open arms in the surface's plane, every looped phase turned the
## same way and set at the same angle (only its radius differs), so the arms run outward as one spiral that turns.
## `k`: its scale (the school's contact k x the hero scale x the mana thinning; x the final burst after the stop).
func _spiral_flower(cd: Dictionary, age_f: float, k: float) -> Array:
	var sp: Dictionary = cd.spiral
	var cyc := float(cd.cycle_f)
	var ph := int(sp.phases)
	var env_d: Dictionary = dat("vfx.beam.flower_env")
	var v := float(VfxData.arr("vfx.voxel_m")[int(sp.voxel)])
	var rot := Basis(Vector3.UP, -TAU * float((cd.get("arms", {}) as Dictionary).get("spin_hz", 0.0)) * t)
	var out := []
	for i in ph:
		var aa := age_f + float(i) * cyc / float(ph)
		var a := fmod(aa, cyc)
		var u := a / cyc
		var env := minf(1.0, a / float(env_d.in_f)) * minf(1.0, (cyc - a) / float(env_d.out_f))
		var r := lerpf(float(sp.r0_k), float(sp.r1_k), u) * R * k
		var arms := VoxelShape.spiral(r, int(sp.arms), float(sp.turns), float(sp.r_in), v, pal.color(school, "body"), knee(float(sp.e)), Vector3.UP, pal.color(school, "core"))
		for c: Array in fade_cubes(arms, env):
			c[0] = rot * (c[0] as Vector3)
			out.append(c)
	return out


## Water's open crest arc (beam fix round 1: a crest ring that opens and never closes): an arc of arc_deg of crest cubes
## on the surface round the contact, opening from r0_k to r1_k of the body radius over the phase `u`, its gap turned by
## the phase's seed so successive arcs never stack into a closed ring.
func _crest_arc(ca: Dictionary, u: float, env: float, nth: int) -> Array:
	var v := float(VfxData.arr("vfx.voxel_m")[int(ca.voxel)])
	var r := lerpf(float(ca.r0_k), float(ca.r1_k), 1.0 - (1.0 - u) * (1.0 - u)) * R
	var a0 := _hz(id, nth, 21) * TAU
	var arc := deg_to_rad(float(ca.arc_deg))
	var n := int(ca.cells)
	var cubes := []
	for i in n:
		var ang := a0 + arc * float(i) / float(maxi(n - 1, 1))
		cubes.append(VoxelShape.cube(Vector3(cos(ang) * r, float(ca.lift_m), sin(ang) * r), v, pal.color(school, String(ca.color)), knee(float(ca.e)), 0.0))
	return fade_cubes(cubes, env)


## Ice's frost crawl (bible 2.2 / 4.3: frost creeps out from the contact in steps, 0.12 m segments, branching at 45 deg;
## beam fix round 1: one segment row at a time while held): `branches` arms in the surface's plane, each growing one
## segment every step_f frames up to max_seg, kinking +-branch_deg by its seed, a short twig off some segments; shaded
## light facets (bevelled, a faint inner light), dark edge cubes between, a glint on each growing tip.
func _frost(fr: Dictionary, age_f: float) -> Array:
	var v := float(VfxData.arr("vfx.voxel_m")[int(fr.voxel)])
	var vS := float(VfxData.arr("vfx.voxel_m")[0])
	var segs := mini(int(fr.max_seg), int(floorf(age_f / float(fr.step_f))) + 1)
	var seg := float(fr.seg_m)
	var kink := deg_to_rad(float(fr.branch_deg))
	var nb := int(fr.branches)
	var light := pal.color("ice", "accent")
	var dark := pal.color("ice", "edge")
	var out := []
	for b in nb:
		var ang := TAU * (float(b) + _hz(id, b, 31)) / float(nb)
		var p := Vector2.ZERO
		for s in segs:
			var a := ang + ((kink if _hz(b, s, id + 33) < 0.5 else -kink) if s > 0 else 0.0)
			var d := Vector2(cos(a), sin(a))
			var q := p + d * seg
			for c in 2:
				var w := p.lerp(q, (float(c) + 0.5) * 0.5)
				out.append(VoxelShape.cube(Vector3(w.x, v * 0.5, w.y), v, light, float(fr.e), 1.0, 1.0))
			out.append(VoxelShape.cube(Vector3(q.x, vS * 0.5, q.y), vS, dark, float(fr.e_edge), 1.0))
			if s > 0 and _hz(b, s, id + 35) < float(fr.branch_share):
				var tw := Vector2(cos(a + kink * 2.0), sin(a + kink * 2.0)) * seg * 0.5
				out.append(VoxelShape.cube(Vector3(p.x + tw.x, v * 0.5, p.y + tw.y), v, light, float(fr.e), 1.0, 1.0))
			if s == segs - 1:
				out.append(VoxelShape.cube(Vector3(q.x, v, q.y), vS, pal.color("ice", "core"), knee(float(fr.tip_glint_e)), 0.0))
			p = q
	return out
