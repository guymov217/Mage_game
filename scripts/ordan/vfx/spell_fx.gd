class_name SpellFx
extends Node3D
## One played spell effect (bible 3, 4, 5): the five beats of a cast built from the toolkit's layers.
##   core / body   VoxelShape (crisp school shapes: the charged orb, the travel body, the release pinpoint, rings, walls,
##                 carved glyphs)
##   secondaries   VoxelEmitter (FxRecipes per school and beat; the surface's own layer at impact)
##   trail / beam  FxRibbon (the trail speaks)
##   light         LightPool (budgeted, curved, value-capped)
##   distortion    FxDistort (air, telekinesis, heat over great fire)
##   decal         DecalPool
##   sound         SoundCues, scheduled on the beat's own frame
##   feel          FeelService (hitstop by the impact's energy, camera kick and trauma)
## Forms: bolt (orb -> release N -> travel -> impact I -> tail), burst (gather -> cone), beam (orb -> strike -> sustain ->
## retract), wall (orb -> comet -> rise row by row -> hold -> collapse), rune (orb -> dive -> carve row by row -> wait ->
## trigger -> geyser). Variants: perfect, crumble, backfire, echo, mix:<school>.
## Time: frames at 60 fps (bible units), counted from the effect's start; every beat fires exactly once, in order, however
## the render rate or the slow-motion slices them. Positions move smoothly every render frame; textures step at 15 Hz.
## World space: the director and this node sit at the origin, so children's local transforms are world transforms.

const FPS := 60.0

var director: VfxDirector
var id := 0
## Physical hits only. The book must never learn from a cosmetic impact.
signal physical_contact(material: String)

var school := "fire"
var school2 := ""                  # a mixture's second school (trail and secondaries)
var form := "bolt"
var size := 1
var charge := 1.0
const MixedLook = preload("res://scripts/ordan/vfx/mixed_fx.gd")
const VisionContact := preload("res://scripts/ordan/vfx/vision_impact.gd")
var _source_school := ""
var _trial_signature := {}
var _trial_model: Node3D
var _mix_spec: SpellSpec
var cast_heat := NAN
var variant := ""
var surface := "stone"
var from := Vector3.ZERO
var to := Vector3.FORWARD
var normal := Vector3.BACK
var aim := Vector3.FORWARD
var hold_frames := 24
var on_impact: Callable
var tip_fn: Callable
var threat := false
var J := 0.0
var view := ""                     # "caster": the camera is the caster's (release kick); "victim": the target's
var pal: VfxPalette

var t := 0.0
var f := 0                         # the last 60-fps frame processed
var done := false
var dim := 1.0
var shed_count := 0               # times the governor took this effect's particles
var beats := {}                    # name -> {f: effect frame, frame: director frame}
var parts: Array = []              # {node, kind, t0, life, data}
var _pending: Array = []           # delayed spawns: {at, key, beat, anchor, fwd, mult, follow}
var phase := "charge"
## Draw-then-aim preview. The caster's clock owns the fuse and its release.
var orb_only := false
var orb_left_s := INF
var orb_fraction_left := 1.0

# derived
var form_frames := 10
var fire_f := 0
var impact_f := 0
var end_f := 0
var speed := 22.0
var body_m := 0.45
var orb_m := 0.22
var mult := 1.0                    # secondaries
var light_k := 1.0
var desat := 1.0
var size_k := 1.0                  # variant size
var _orb: VoxelShape = null
var held_bones := 0
var _fuse: VoxelShape = null
var _body: VoxelShape = null
var _pebbles: VoxelShape = null
var _ribbons: Array = []
var _lens: FxDistort = null
var _light := -1
var _contact_light := -1
var _last_step := -1
var _fuse_lit := -1
var _wall: VoxelShape = null
var _wall_rows := -1
var _wall_brk: Variant = null     # EVERY SPELL IS PHYSICAL (4.2): a solid Wall (earth, ice, metal...) is a Breakable the law strikes
var _wall_med := {}                 # (4.3, M3): a medium Wall (fire, air, telekinesis, water...) is SpellPhysics' analytic box
var _glyph: VoxelShape = null
var _glyph_cells: Array = []
var _glyph_n := -1
var _t_formed := 0.0
var _beam_tail := 1.0
var glyph_at: Variant = null        # where the drawn glyph hangs (world): it pours into the wand tip (bible 3.2 frames 2-10)
var glyph_m := 0.8
var _glyph_in: VoxelShape = null
var _glyph_pts: Array = []          # [[world position, order along the stroke 0..1]]
var _flatten := false               # the impact is on a Ward: the burst spreads along the pane (bible 4.1 "Ward")
var hero_k := 1.0                   # the hero layers' size scale (this bolt's body over a medium bolt's)
var burst: BurstFx = null           # form "burst": the cone (scripts/ordan/vfx/burst_fx.gd)
var piece: Variant = null            # (a SolidPieces.Piece, untyped: SolidLink) a Bolt of matter (earth, ice, water): its missile is a solid piece, swept every step
var solid_hit := {}                  # and where it first met something (the contact SolidPieces reported)
var wall: WallFx = null             # form "wall": the barrier (scripts/ordan/vfx/wall_fx.gd)
## (Wall, bible 4.4 / 4.1) what a surface the missile was stopped on does to its secondaries: (spec, key) -> spec. A wall
## dresses the blow's dust and chunks in its own matter (foam spray on water, frost chips on ice) and caps their life;
## unset, the secondaries are the school's own.
var dress := Callable()
var impact_light_k := 1.0           # (the surface's cap on the impact light: a glassy ice wall takes it locally)
var _ride_part: Node3D = null         # (a VoxelPart, untyped: SolidLink) a matter Bolt that struck a body: its impact's emitters and hero shape ride that part
var fuse_color := Color.WHITE       # the fuse's colour (the school's edge: tests read it)
var rune: RuneFx = null             # form "rune": the trap (scripts/ordan/vfx/rune_fx.gd)
var impact_axis := Vector3.ZERO     # the scatter's axis at the contact (the mirror of the travel over the struck surface: SpellContact)
var beam_hit := {}                  # the beam's contact this window (SpellPhysics.beam_contact) and its law
var _beam_acc := {}                 # Breakable id -> the window blows summed until J_MIN (H3)
var blast_front := {}                     # a Nova's ring or a rune's boom: the blast front SpellPhysics.blast sent out (tests read it)
# In play (SpellPresenter): an executor that owns the blow and the contact (the trials' CreatureSpells) plays the effect
# draw-only: no SolidPieces body, no SpellPhysics law, no Breakable of its own; it draws at the contacts it is told.
var draw_only := false
var _flight_path: Callable                  # (Bolt, in play) -> Vector3: where the executor's live body is this frame (INF: gone)
var _ride_prev := Vector3.INF
var _struck := false                # (Bolt, in play) the executor reported its contact: strike()
var struck_at := Vector3.INF           # where the executor's body met something (strike), INF until then
var nf: RefCounted = null           # forms mark / tether / orbit: their own file (MarkFx, TetherFx, OrbitFx; bible 4.7-4.9)
var hit_k := 1.0                    # form "hit": the bare impact's scale (a detonation, an orbit body's blow, a tether's bite)


func setup(d: VfxDirector, id_: int, o: Dictionary) -> void:
	director = d
	id = id_
	name = "SpellFx_%d" % id
	pal = d.palette
	school = String(o.get("school", "fire"))
	form = String(o.get("form", "bolt"))
	size = clampi(int(o.get("size", 1)), 0, 2)
	var cr: Array = VfxData.arr("vfx.charge.range")
	charge = clampf(float(o.get("charge", 1.0)), float(cr[0]), float(cr[1]))
	variant = String(o.get("variant", ""))
	_mix_spec = o.get("mix_spec")
	# A visual stand-in (e.g. an advanced school sharing a projectile
	# family) should never lend its glyph to the spell it illustrates.
	_source_school = str(o.get("spell_school",school))
	cast_heat = float(o.get("cast_heat", NAN))
	surface = String(o.get("surface", "stone"))
	from = o.get("from", Vector3(0, 1.4, 0))
	to = o.get("to", from + Vector3(0, 0, -12))
	aim = (to - from).normalized() if (to - from).length() > 0.001 else Vector3.FORWARD
	normal = o.get("normal", -aim)
	hold_frames = int(o.get("hold_frames", VfxData.i("vfx.form.bolt.hold_frames")))
	hold_frames = mini(hold_frames, int(VfxData.f("vfx.orb.auto_fire_s") * FPS))
	if o.has("on_impact"):
		on_impact = o.on_impact
	if o.has("tip"):
		tip_fn = o.tip
	if SolidLink.is_fighter(o.get("caster_fighter", null)):
		set_meta("caster_fighter", o.caster_fighter)
	threat = bool(o.get("threat", false))
	view = String(o.get("view", ""))
	draw_only = bool(o.get("draw_only", false))
	if o.get("ride") is Callable:
		_flight_path = o.ride
		if form=="bolt" and draw_only and not threat:
			_trial_signature = o.get("trial_signature", {})
	elif form=="bolt" and not draw_only:
		_trial_signature = o.get("academy_bolt",{})
	glyph_at = o.get("glyph_at", null)
	glyph_m = float(o.get("glyph_m", VfxData.dict("vfx.glyph").size_m))
	if variant.begins_with("mix:"):
		school2 = variant.substr(4)
	elif form == "bolt" and variant == "perfect":
		school2 = String(o.get("school2", ""))
	var vv: Dictionary = VfxData.dict("vfx.variant")
	if variant == "crumble":
		size_k = float(vv.crumble.size)
		desat = 1.0
	elif variant == "echo":
		size_k = float(vv.echo.size)
	form_frames = int(VfxData.at("vfx.size.form_frames", size))
	var ce := pow(charge, Tuning.f("spell.charge_radius_exp"))
	body_m = VfxData.at("vfx.size.bolt_body_m", size) * ce * size_k
	orb_m = VfxData.at("vfx.size.orb_m", size) * ce * size_k
	hero_k = body_m / VfxData.at("vfx.size.bolt_body_m", 1)
	speed = float(Tuning.arr("spell.bolt_speed_mps")[1]) * float(Tuning.arr("spell.size_speed")[size]) / pow(charge, Tuning.f("spell.charge_speed_exp"))
	mult = FxRecipes.count_mult(size, charge) * (float(vv.echo.secondaries) if variant == "echo" else 1.0)
	light_k = VfxData.at("vfx.size.light_mult", size) * sqrt(charge)
	var mass := Tuning.f("spell.missile_mass_kg") * float(Tuning.arr("spell.size_mass")[size])
	# (EVERY SPELL IS PHYSICAL, spell_physics.md 2.1: the spell's momentum is the grammar's, SpellSpec.extra.momentum, never one
	# invented J for every school; an executor hands its SpellSpec's own as "J")
	J = float(o.get("J", SolidLink.physics.momentum(school, form, size, charge) if SolidLink.has_physics() and form in ["bolt", "burst", "beam", "nova", "wall", "rune"] else mass * speed))
	if J <= 0.0:
		J = mass * speed
	fire_f = form_frames + hold_frames
	if form == "burst":
		fire_f = int(VfxData.dict("vfx.form.burst.frames").gather)
	match form:
		# (bible 4.7-4.9: the Mark's sigil-dart flies at x1.2 a bolt, the Tether's head at x0.8; the Orbit is not shot, it
		# gathers like a Burst; "hit" is a bare impact on frame 1, no orb, no flight)
		"mark":
			speed *= float(NfData.dict("nf.rule.mark").speed)
		"tether":
			speed *= float(NfData.dict("nf.rule.tether").head_speed)
		"orbit":
			fire_f = int(NfData.dict("nf.orbit.form").gather_frames)
		"hit":
			fire_f = 0
			hit_k = float(o.get("k", 1.0))
	var tf := int(ceil((to - from).length() / speed * FPS))
	impact_f = fire_f + maxi(1, tf)
	director.governor.admit(id, "threat" if threat else "release", 0, 0, director.frame, threat)


# ------------------------------------------------------------------------------------------------ in play (SpellPresenter)

## The cast was drawn and released in play (Caster: the stroke is the charge): the effect starts on its release frame N,
## its charge and orb skipped, so the picture leaves the wand on the step the executor launches the spell. Call once,
## right after setup (a subclass sets its own fire_f in its setup).
func at_release() -> void:
	if f > 0:
		return
	if form == "burst" and burst == null:
		burst = BurstFx.new(self)   # (its root, plan and shape are built on frame 1: run it, then jump to N)
		f = 1
		burst.frame(1)
	if form == "rune" and rune == null:
		rune = RuneFx.new(self)   # (made now: an executor may trip or put out the glyph before its first frame runs)
	f = maxi(f, fire_f - 1)
	t = float(f) / FPS


## The executor's live body (Bolt) met something at `at` (normal `n`) on `surface_` ("body", "stone", "wood", "floor",
## "ward", "none"): the school's impact plays there, on this frame (bible 4.1), the hit flash and wound ride `part` when it
## is a wizard's or a creature's VoxelPart, and the body ends. The blow itself is the executor's (draw-only). Before the
## release frame (a point-blank contact on the cast's own step) the release is played first.
func strike(at: Vector3, n: Vector3, surface_ := "stone", part: Object = null) -> void:
	if done or _struck or orb_only:
		return
	while f < fire_f and not done:
		f += 1
		t = float(f) / FPS
		_frame(f)
	_struck = true
	struck_at = at
	surface = surface_
	impact_f = f
	var keep := on_impact
	on_impact = Callable()   # (the executor made the blow: never a second one from the picture)
	_impact(at, n if n.length() > 0.001 else -aim, 1.0)
	on_impact = keep
	if SolidLink.is_global(part, &"VoxelPart"):
		director.body_hit(self, part as Node3D, at, n)
	_end_body()
	end_f = f + int(VfxData.dict("vfx.form.bolt.frames").dissipate)


## The executor's live body glanced off something and flies on (a bounce off cover, a reflection): a smaller impact of the
## school's matter there (the scatter's way `out`), the body keeps riding.
func graze(at: Vector3, n: Vector3, out := Vector3.ZERO) -> void:
	if done or _struck or orb_only or f < fire_f:
		return
	_spawn(school + ".impact", "impact", at, out if out.length() > 0.5 else n, mult * VfxData.f("vfx.play.graze_k"), "")
	_cue("impact", at)


## The executor's live body is spent without a contact (out of range, swallowed): it fades where it is.
func spent() -> void:
	if done or _struck or orb_only:
		return
	_struck = true
	_end_body()
	end_f = f + int(VfxData.dict("vfx.form.bolt.frames").dissipate)


# ------------------------------------------------------------------------------------------------ the clock

## One render frame: `dt` s of effect time (0 while a hitstop holds), `hold` the hitstop, `eye` the camera.
func advance(dt: float, hold: bool, eye: Vector3) -> void:
	if done:
		return
	for p: Dictionary in parts:
		if p.node is VoxelEmitter:
			(p.node as VoxelEmitter).step(dt, hold)
	if hold:
		return
	t += dt
	var next_frame := int(floorf(t * FPS + 0.0001))
	while f < next_frame and not done:
		f += 1
		_frame(f)
	_pending_spawns()
	_continuous(dt, eye)
	_animate_parts(dt)
	if is_instance_valid(director):
		var ne := 0
		var nv := 0
		for p: Dictionary in parts:
			if p.node is VoxelEmitter:
				ne += 1
				nv += (p.node as VoxelEmitter).voxels
		director.governor.set_load(id, ne, nv)
		director.governor.set_aabb(id, AABB(to - Vector3.ONE, Vector3.ONE * 2.0) if phase != "charge" else AABB(from - Vector3.ONE * 0.5, Vector3.ONE))
	if end_f > 0 and f >= end_f and parts.is_empty() and _pending.is_empty():
		finish_now()


func finish_now() -> void:
	if done:
		return
	done = true
	for h in [_light, _contact_light]:
		if h > 0 and is_instance_valid(director):
			director.lights.release(h)
	if rune != null:
		# (a rune cut short: its light and a glyph decal not yet the pool's go with it)
		rune.dispose()
	if wall != null:
		# (a wall cut short: its light and any segments still standing go with it)
		wall.dispose()
	if nf != null:
		nf.call("dispose")


## The governor needed this effect's room for a higher one: its particles go (those alive and those still to come); the
## body, ribbons, light, rings, decal and beats stay, so a missile in flight never vanishes. It is admitted again, empty,
## at its present rank: what it spawns from now on asks for room like any other.
func shed() -> void:
	shed_count += 1
	var k := 0
	while k < parts.size():
		var p: Dictionary = parts[k]
		if p.node is VoxelEmitter:
			_free(p.node)
			parts.remove_at(k)
			continue
		k += 1
	_pending.clear()
	if is_instance_valid(director):
		var kind := "threat" if threat and phase == "travel" else {"charge": "release", "travel": "travel", "impact": "impact", "tail": "tail"}.get(phase, "tail")
		director.governor.admit(id, kind, 0, 0, director.frame, threat)


func _beat(name_: String) -> void:
	beats[name_] = {"f": f, "frame": director.frame if is_instance_valid(director) else 0}


func beat_frame(name_: String) -> int:
	return int((beats.get(name_, {}) as Dictionary).get("frame", -1))


func _cue(cue: String, at: Vector3) -> void:
	var own := cue + "_" + school
	director.cues.schedule(own if cue == "release" and director.cues.cues.has(own) else cue, director.frame, at, id)


func tip() -> Vector3:
	if tip_fn.is_valid():
		var v: Variant = tip_fn.call()
		if v is Vector3:
			return v
	return from


func orb_pos() -> Vector3:
	return tip() + aim * (VfxData.f("vfx.orb.reach_m") + orb_m * 0.5)


func _frame(k: int) -> void:
	if orb_only:
		_charge_frame(k)
		return
	match form:
		"burst":
			_burst_frame(k)
		"beam":
			_charge_frame(k)
			_beam_frame(k)
		"wall":
			_charge_frame(k)
			_wall_frame(k)
		"rune":
			_charge_frame(k)
			_rune_frame(k)
		"nova":
			_charge_frame(k)
			_nova_frame(k)
		"mark", "tether":
			_charge_frame(k)
			_nf_frame(k)
		"orbit":
			_nf_frame(k)
		"hit":
			if k == 1:
				_impact(to, normal, hit_k)
				end_f = k + int(VfxData.dict("vfx.form.bolt.frames").dissipate)
		_:
			_charge_frame(k)
			_bolt_frame(k)


# ------------------------------------------------------------------------------------------------ charge (draw, then aim)

func _charge_frame(k: int) -> void:
	if k == 1:
		phase = "charge"
		_spawn("gather", "gather", orb_pos(), aim, 1.0, "")
		_orb = VoxelShape.new()
		_orb.name = "Orb"
		add_child(_orb)
		_orb.scale = Vector3.ONE * 0.01
		_fuse = VoxelShape.new()
		_fuse.name = "Fuse"
		add_child(_fuse)
		var li: Dictionary = VfxData.school(school, "light")
		var hl: Array = VfxData.arr("vfx.orb.hand_light")
		_light = director.lights.request("orb", pal.color(school, "light"), float(li.energy) * float(hl[0]) * light_k * 1.6, float(hl[1]), orb_pos(),
			{"flicker_hz": float(li.flicker_hz), "flicker_amp": float(li.flicker_amp)})
		if glyph_at is Vector3:
			_glyph_build()
	if k == form_frames:
		_beat("orb")
		_t_formed = t
		_cue("orb_seat", orb_pos())
		_spawn(school + ".orb", "orb", orb_pos(), aim, mult, "orb", true)
		if school == "telekinesis":
			_pebbles = VoxelShape.new()
			add_child(_pebbles)
			_lens = FxDistort.make("lens", orb_m * VfxData.f("vfx.distort.lens_radius_mult"), 0.0, _lens_rim(school), director.low_graphics)
			add_child(_lens)
		if variant == "perfect":
			var pr := VoxelShape.new()
			pr.set_cubes(VoxelShape.perfect_ring(1.0))
			add_child(pr)
			var rr: Array = VfxData.dict("vfx.variant").perfect.ring_m
			_part(pr, "ring", 12.0 / FPS, {"r0": float(rr[0]), "r1": float(rr[1]), "at": orb_pos(), "axis": aim})
			_cue("perfect", orb_pos())
	if not orb_only and k == fire_f and _orb != null:
		_orb_gone()


## The drawn glyph, in the air where it was drawn, facing the caster (its plane square to the aim), as cells to pour.
func _glyph_build() -> void:
	var b := _basis_fwd(Vector3(aim.x, 0.0, aim.z) if Vector2(aim.x, aim.z).length() > 0.1 else aim)
	_glyph_pts = []
	for c: Array in VoxelShape.glyph_cells(school, glyph_m):
		var lp: Vector3 = c[0]
		# (glyph_cells lies on the floor, x right and z down the page; stood up here: x right, -z up)
		_glyph_pts.append([(glyph_at as Vector3) + b.x * lp.x - b.y * lp.z, float(c[1])])
	_glyph_in = VoxelShape.new()
	_glyph_in.name = "GlyphIn"
	add_child(_glyph_in)


## The glyph collapses into the tip (bible 3.2): its reveal frame at double energy, then each cell pours in, in the order
## it was drawn, easing in (it accelerates into the tip), the last arriving on the orb's forming frame.
func _update_glyph() -> void:
	if _glyph_in == null:
		return
	var g: Dictionary = VfxData.dict("vfx.glyph")
	var ff := t * FPS
	var start := float(g.pour_start)
	var stagger := float(g.stagger_frames)
	var pour := maxf(1.0, float(form_frames) - start - stagger)
	var to_p := orb_pos()
	var v := float(VfxData.arr("vfx.voxel_m")[int(g.voxel)])
	var cubes := []
	var core := pal.color(school, "core")
	var body_c := pal.color(school, "body") if school != "water" and school != "earth" else pal.color(school, "core")
	for pt: Array in _glyph_pts:
		var u := clampf((ff - start - float(pt[1]) * stagger) / pour, 0.0, 1.0)
		if u >= 1.0:
			continue
		var e := float(g.reveal_energy) if ff < float(g.reveal_frames) else float(g.energy) * (1.0 + float(g.gain) * u)
		var p: Vector3 = (pt[0] as Vector3).lerp(to_p, u * u)
		cubes.append(VoxelShape.cube(p, v * (1.0 - float(g.shrink) * u), body_c.lerp(core, u), e, 0.0))
	_glyph_in.set_cubes(cubes)
	_glyph_in.set_fade(1.0, dim)
	if cubes.is_empty() and ff > float(form_frames):
		_free(_glyph_in)
		_glyph_in = null


func _orb_gone() -> void:
	# (the orb's own secondaries go with it on the release frame N, which may cut (C4): left to live out their 0.5-1.2 s
	# they hung at the wand as an orb-sized remnant in the school's colour for 40+ frames after the bolt had gone)
	var k := 0
	while k < parts.size():
		var p: Dictionary = parts[k]
		if p.kind == "emitter" and String(p.data.get("follow", "")) == "orb" and is_instance_valid(p.node):
			_free(p.node)
			parts.remove_at(k)
			continue
		k += 1
	for n: Node in [_orb, _fuse, _pebbles]:
		if n != null and is_instance_valid(n):
			_free(n)
	_orb = null
	_fuse = null
	_pebbles = null
	if _lens != null and is_instance_valid(_lens) and form != "bolt":
		_free(_lens)
		_lens = null
	_stop_follow("orb")


func _orb_scale() -> float:
	var ff := t * FPS
	var pop: Array = VfxData.arr("vfx.orb.pop")
	var pf: Array = VfxData.arr("vfx.orb.pop_frames")
	if ff < float(form_frames):
		return float(pop[0]) * ff / float(form_frames)
	var a := ff - float(form_frames)
	if a < float(pf[0]):
		return lerpf(float(pop[0]), float(pop[1]), a / float(pf[0]))
	if a < float(pf[0]) + float(pf[1]):
		return lerpf(float(pop[1]), float(pop[2]), (a - float(pf[0])) / float(pf[1]))
	return float(pop[2])


func _update_orb(eye: Vector3) -> void:
	_update_glyph()
	if _orb == null:
		return
	var at := orb_pos()
	var step := int(floorf(t * VfxData.f("vfx.texture_step_hz")))
	if held_bones > 0 and orb_only:
		# A single cached pose in the existing wand mesh. The second face
		# looks downrange. Keep charge feedback on the usual fuse and pulse.
		if _orb.count == 0:
			var bones := []
			var k := orb_m * 1.65
			var lift := Vector3.UP * 0.032 * k
			var jaw := 0.83 if held_bones == 2 else 0.21
			preload("res://scripts/duel/pairs/risen_skull.gd").draw(bones, lift + Vector3.BACK * 0.16 * k, Vector3.BACK, k, 1.44, jaw)
			preload("res://scripts/duel/pairs/risen_skull.gd").draw(bones, lift + Vector3.FORWARD * 0.16 * k, Vector3.FORWARD, k, 1.44, jaw)
			if held_bones == 2:
				for sign_: float in [-1.0, 1.0]:
					for i in 6:
						var p := Vector3(sign_ * (0.19 + 0.10 * sin(i * 0.54)), 0.064 * i - 0.022, 0)
						bones.append(VoxelShape.cube(p * k, (0.093 - 0.011*i) * k, Color("8cffbc"), 1.1, 0.0))
			_orb.set_cubes(bones)
	elif step != _last_step:
		_last_step = step
		var r := VfxSeed.rng(id, "orb_step", step)
		var cells := VoxelShape.body(school, orb_m, "orb", r, pal)
		MixedLook.mark(cells, _mix_spec, orb_m, step, pal)
		_orb.set_cubes(cells)
	var sc := _orb_scale()
	var formed := t * FPS >= float(form_frames)
	var since := maxf(0.0, t - _t_formed)
	var auto_s := VfxData.f("vfx.orb.auto_fire_s")
	var hz: Array = VfxData.arr("vfx.orb.pulse_hz")
	var remaining := orb_left_s if orb_only else auto_s - since
	var last := remaining < VfxData.f("vfx.orb.fuse_last_s")
	var levels := float(VfxData.i("vfx.orb.pulse_levels"))
	var w := 0.5 + 0.5 * sin(TAU * float(hz[1] if last else hz[0]) * since)
	var pulse := 0.85 + 0.3 * floorf(w * (levels - 1.0) + 0.5) / (levels - 1.0)
	if variant == "perfect" and formed and since * FPS < float(VfxData.dict("vfx.variant").perfect.lift_frames):
		pulse *= 1.3
	var basis := _basis_fwd(aim)
	if form == "beam":
		basis = basis.scaled(Vector3(1, 1, 1.3))
	if held_bones > 0 and orb_only:
		basis = _basis_fwd(aim)
	elif school == "earth":
		basis = basis * Basis(Vector3.RIGHT, PI * 0.5 * floorf(t * FPS / 10.0))
	elif school == "blades":
		basis = basis * Basis(Vector3.BACK, TAU * float(VfxData.school("blades", "motion").spin_rps) * t)
	elif school == "ice":
		basis = basis * Basis(Vector3.FORWARD, PI * 0.25 * floorf(t * FPS / 15.0))
	elif school == "water" or school == "fire":
		basis = Basis.IDENTITY   # (fire rises and water drips: world up)
	if variant == "crumble" and formed:
		# (a weak cast: the orb wobbles off its seat and its shape shudders, re-rolled at the texture rate)
		var wr := VfxSeed.rng(id, "wobble", step)
		var wb: float = VfxData.dict("vfx.variant").crumble.wobble
		at += Vector3(wr.randf_range(-1, 1), wr.randf_range(-1, 1), wr.randf_range(-1, 1)) * orb_m * wb
		basis = basis.scaled(Vector3(1.0 + wr.randf_range(-wb, wb), 1.0 + wr.randf_range(-wb, wb), 1.0))
	_orb.transform = Transform3D(basis.scaled(Vector3.ONE * maxf(sc, 0.01)), at)
	_orb.set_fade(1.0, pulse * dim * float((VfxData.dict("vfx.orb.school_energy") as Dictionary).get(school, 1.0)))
	if _fuse != null and formed:
		var frac := 1.0 - orb_fraction_left if orb_only else clampf(since / auto_s, 0.0, 1.0)
		var lit := int(floorf(frac * float(VfxData.i("vfx.orb.fuse_voxels"))))
		if lit != _fuse_lit:
			_fuse_lit = lit
			# (the school's edge colour, under the orb's own step: the fuse is a clock, never the brightest shape there)
			fuse_color = pal.color(school, "edge")
			_fuse.set_cubes(VoxelShape.fuse(orb_m * 0.5 + 0.06, frac, fuse_color))
		_fuse.transform = Transform3D(_basis_fwd(aim), at)
		_fuse.set_fade(1.0, 1.0)
	if _pebbles != null:
		var cubes := []
		for k in 3:
			var a := TAU * (0.5 * since + float(k) / 3.0)
			cubes.append(VoxelShape.cube(Vector3(cos(a) * orb_m * 0.9, sin(a * 2.0) * 0.03, sin(a) * orb_m * 0.9), 0.04, Color(0.45, 0.43, 0.4), 0.0))
		_pebbles.set_cubes(cubes)
		_pebbles.position = at
	if _lens != null and form != "bolt" or (_lens != null and phase == "charge"):
		_lens.position = at
	if _light > 0:
		director.lights.move(_light, at)


# ------------------------------------------------------------------------------------------------ bolt

func _bolt_frame(k: int) -> void:
	if k == fire_f:
		if variant == "backfire":
			_backfire()
			return
		_release(true)
		phase = "travel"
		director.governor.set_kind(id, "threat" if threat else "travel")
		if not _trial_signature.is_empty():
			var look := _trial_signature
			if not draw_only:
				_academy_shot(look)
			else:
				_trial_model = look.model.trial(self, from, aim*speed, look.radius, look.first, look.second)
			impact_f = 1 << 30
			return
		_body = VoxelShape.new()
		_body.name = "Body"
		add_child(_body)
		var trail_school := school2 if school2 != "" else school
		var rb := FxRibbon.make(trail_school, -1.0, id)
		add_child(rb)
		_ribbons.append(rb)
		if school2 != "":
			var rb2 := FxRibbon.make(school, -1.0, id + 1)
			add_child(rb2)
			_ribbons.append(rb2)
		_spawn(trail_school + ".travel", "travel", from, aim, mult, "body", true, 1.0, trail_school)
		var li: Dictionary = VfxData.school(school, "light")
		if _light > 0:
			director.lights.release(_light)
		_light = director.lights.request("threat" if threat else "travel", pal.color(school, "light"), float(li.energy) * light_k, float(li.range), from,
			{"flicker_hz": float(li.flicker_hz), "flicker_amp": float(li.flicker_amp)})
		if school == "telekinesis" and _lens == null:
			_lens = FxDistort.make("lens", body_m * 0.5 * VfxData.f("vfx.distort.lens_radius_mult"), 0.0, _lens_rim(school), director.low_graphics)
			add_child(_lens)
		elif school == "air":
			_lens = FxDistort.make(String(VfxData.school("air", "distort")), body_m * 0.7, 0.0, Color(0, 0, 0, 0), director.low_graphics)
			add_child(_lens)
		if _flight_path.is_valid() or draw_only:
			impact_f = 1 << 30   # (in play the executor's body strikes: strike() / spent())
		else:
			_solid_bolt()
			if piece != null and is_finite(cast_heat):
				piece.heat = cast_heat
			if piece != null and has_meta("mixed_cast"):
				get_meta("mixed_cast").bind_piece(piece)
		if piece != null:
			# (a thrown stone or shard is matter, not energy: its trail is a dull ribbon of dust or frost, its light a
			# small glow; bible: matter shaded, energy glows. Never a hot streak along its path)
			var SB := VfxData.dict("vfx.form.bolt.solid")
			var te: Variant = (SB.get("trail_e", {}) as Dictionary).get(school)
			if te != null:
				for rb3: FxRibbon in _ribbons:
					rb3.set_energy(float(te))
			var tl: Variant = (SB.get("travel_light_k", {}) as Dictionary).get(school)
			if tl != null and _light > 0:
				director.lights.release(_light)
				_light = director.lights.request("travel", pal.color(school, "light"), float(li.energy) * light_k * float(tl), float(li.range) * sqrt(float(tl)), from,
					{"flicker_hz": float(li.flicker_hz), "flicker_amp": float(li.flicker_amp)})
	if variant == "backfire":
		return
	if _flight_path.is_valid() or (draw_only and impact_f == 1 << 30):
		return
	if piece != null:
		# (a Bolt strikes where its piece meets something: _on_bolt_piece; one that met nothing is spent; a live remainder
		# (a glance, light's reflection, arcane's bead) is drawn on until it too is spent)
		if not solid_hit.is_empty() and not bool(piece.in_flight()) and (_body != null or not _trial_signature.is_empty()) and end_f == 0:
			_end_body()
			end_f = f + int(VfxData.dict("vfx.form.bolt.frames").dissipate)
		if solid_hit.is_empty() and not bool(piece.in_flight()) and end_f == 0:
			solid_hit = {"spent": true}
			if _body != null:
				_free(_body)
				_body = null
			_stop_follow("body")
			if _light > 0:
				director.lights.release(_light)
				_light = -1
			end_f = f + int(VfxData.dict("vfx.form.bolt.frames").dissipate)
		return
	if k == impact_f - 1 and _body != null:
		_body.scale = Vector3(1, 1, 1.0 - VfxData.f("vfx.form.bolt.squash"))
	if k == impact_f:
		_impact(to, normal, 1.0)
		if _body != null:
			_free(_body)
			_body = null
		if _lens != null:
			_free(_lens)
			_lens = null
		_stop_follow("body")
		if _light > 0:
			director.lights.release(_light)
			_light = -1
		end_f = impact_f + int(VfxData.dict("vfx.form.bolt.frames").dissipate)


func _academy_shot(look: Dictionary) -> void:
	# The sculpture follows a single physical shot through a Ward return.
	if SolidLink.live()!=null and SolidLink.has_physics():
		var at := orb_pos()
		piece = SolidLink.physics.bolt({"school":look.first,"from":at,"to":at+aim*30.0,
			"size":size,"charge":charge,"cast":id,"caster":get_meta("caster_fighter",null),
			"J":J,"speed":speed,"draw":false,"on_contact":_on_bolt_piece})
	if piece==null:
		end_f = f + 1
		return
	if is_finite(cast_heat):
		piece.heat = cast_heat
	look.model.missile(self, piece, "")


## A Bolt of matter (vfx.form.bolt.solid.schools, with SolidPieces in the scene): its missile is a solid piece from the
## wand on, swept every physics step (SolidPieces); it strikes where and when it first meets something, never at a point
## fixed at the cast (data/solid_matter.json forms.bolt). Earth's is a stone chunk that sheds flakes as it strikes (the
## chunk stops dead and drops, the flakes lodge); ice's a shard (its tip lodges, the rest snaps off); water's a blob (it
## splashes). The piece is drawn by this effect while it flies, by SolidDraw once it has struck.
func _solid_bolt() -> void:
	if school == "telekinesis" and has_meta("mixed_cast"):
		var objects: Variant = load("res://scripts/spells/mix_objects.gd")
		if objects.launch(self):
			return
	var sp: Variant = SolidLink.live()
	var B := VfxData.dict("vfx.form.bolt.solid")
	# A mixture still has one missile. Its primary school owns contact and its secondary colours the trail and impact.
	if sp == null or not is_instance_valid(sp) or not sp.is_inside_tree():
		return
	if not school in (B.schools as Array):
		if not SolidLink.has_physics():
			return
		# EVERY SPELL IS PHYSICAL: an energy Bolt (fire, air, telekinesis...) is a live body too, swept every step: it strikes the
		# first thing in its way (cover, a prop, a wall, the Ward, him) where and when it gets there, never at a point fixed at
		# the cast; meeting nothing it flies on and fades (spell_physics.md 2.4). Drawn by this effect while it flies.
		var options := {"school": school, "from": orb_pos(), "to": orb_pos() + aim * 30.0, "size": size, "charge": charge, "cast": id,
			"caster": get_meta("caster_fighter") if has_meta("caster_fighter") else null, "J": J, "speed": speed, "draw": false, "on_contact": _on_bolt_piece}
		if school == "blades":
			options["cubes"] = _solid_cubes(0)
		piece = SolidLink.physics.bolt(options)
		if piece != null:
			if school == "telekinesis" and (_mix_spec != null or is_finite(cast_heat)):
				piece.set_meta(&"fixed_throw", true)
			piece.count_mult = mult
			impact_f = 1 << 30
		return
	var mats: Dictionary = B.mats
	var mass := J / maxf(speed, 0.001)
	var core_k := 1.0 - float(B.flake_share) if school == "earth" else 1.0
	sp.set_cast_cap(id, SpellContact.cast_cap(SpellContact.class_of(school), J))
	var at := orb_pos()
	var cubes := _solid_cubes(0)
	piece = sp.spawn({"mat": String(mats[school]), "school": school, "form": "bolt", "cast": id, "pos": at, "vel": aim * speed,
		"size_m": body_m, "thick_m": body_m * float((B.thick_k as Dictionary)[school]), "mass_kg": mass * core_k, "g": 0.0, "basis": _basis_fwd(aim), "leading": "point" if school == "ice" else "flat",
		"caster": get_meta("caster_fighter") if has_meta("caster_fighter") else null, "cubes": cubes, "draw_fly": false, "owner_id": id, "on_contact": _on_bolt_piece,
		"charge_k": charge, "count_mult": mult, "clash": true, "clash_r": body_m * 0.5})
	impact_f = 1 << 30


## A matter Bolt's missile as drawn in flight and as its piece (SolidDraw draws it once it has met something): earth's is a
## rough stone (vfx.form.bolt.solid.stone: the Burst's thrown chunk, BurstFx.chunk_cubes: shaded blocks of the school's
## stone, jittered, its corners knocked off, a dark stone inside and a thin low seam; never a lit grate of big cream cubes);
## the others the school's travel body with its seam turned down (_solid_look). The same stone every step: a thrown stone
## does not change its shape in the air (it tumbles: _continuous turns it).
func _solid_cubes(step: int) -> Array:
	var ST: Dictionary = VfxData.dict("vfx.form.bolt.solid").get("stone", {})
	if school == "earth" and not ST.is_empty():
		var n: Array = ST.cells
		var v := body_m / float(ST.span_cells)
		return BurstFx.chunk_cubes({"cells": n, "seed": VfxSeed.of(id, "stone"), "removed": []}, v, pal)
	return _solid_look(VoxelShape.body(school, body_m, "travel", VfxSeed.rng(id, "body", step), pal))


## A matter Bolt's missile reads as a block of stone, not a lit grate: its glowing seam core (the unbevelled emissive
## cube showing in the gaps between the blocks) is turned down (vfx.form.bolt.solid.seam_k per school) and takes the
## school's darkest shade, so the gaps read as dark cracks and the shaded blocks give it its volume.
func _solid_look(cubes: Array) -> Array:
	var k := float((VfxData.dict("vfx.form.bolt.solid").get("seam_k", {}) as Dictionary).get(school, 1.0))
	if k >= 1.0:
		return cubes
	for c: Array in cubes:
		if float(c[3]) > 0.0 and float(c[4]) <= 0.0:
			c[3] = float(c[3]) * k
			c[2] = pal.color(school, "edge")
	return cubes


func _on_bolt_piece(p: Variant, info: Dictionary) -> void:
	if done:
		return
	var again := not solid_hit.is_empty()
	if again and p.energy and info.get("v_out") is Vector3:
		# (a live remainder struck again: a smaller impact where it did, the law's scatter is SprayDraw's)
		_spawn(school + ".impact", "impact", info.at, (info.normal as Vector3), mult * 0.4, "")
		return
	if again:
		return
	solid_hit = info
	if has_meta("mixed_cast") and is_instance_valid(get_meta("mixed_cast")):
		get_meta("mixed_cast").impact(p, info)
		if school == "earth" and not bool(info.get("ward", false)):
			var objects: Variant = load("res://scripts/spells/mix_objects.gd")
			objects.rethrow(self, info)
	var at: Vector3 = info.at
	var n: Vector3 = info.normal
	var body := bool(info.body)
	# (what it met is what it struck: the surface is the collider's, never the caller's target; the blow is the piece's own,
	# by the law, on whatever it met: a stone that met a wall in front of him never strikes him)
	var col: Object = info.get("collider")
	var prop := _breakable_of(col)
	if body:
		surface = "body"
	elif bool(info.get("ward", false)):
		surface = "ward"
	elif bool(info.floor):
		surface = "floor"
	elif prop != null:
		surface = "wood" if String(prop.get("kind")) in ["wood", "straw"] else "stone"
	else:
		surface = "stone"
	if body or surface == "ward" or (prop != null and surface != "floor" and prop.get("family") != "tile"):
		physical_contact.emit(surface)
	impact_f = f
	impact_axis = info.get("axis", Vector3.ZERO) if String(info.get("law_kind", "")) in ["scatter", "glance", "reflect"] else Vector3.ZERO
	if school == "earth" and body:
		_shed_flakes(p, info)
	if body:
		_ride_part = info.part
	var keep := on_impact
	on_impact = Callable()   # (the piece made its own blow: a wizard through HitQueue, a Breakable struck once by the law
	# (SolidPieces.add_breakable, the prop the collider belongs to), a prop pushed: never a second, whatever it was aimed at)
	_impact(at, n, 1.0)
	on_impact = keep
	impact_axis = Vector3.ZERO
	if body:
		for q: Dictionary in parts:
			if float(q.t0) == t and (q.node is VoxelEmitter or String(q.kind) in ["hero", "spike"]):
				ride(q.node, _ride_part)
				if String(q.kind) == "spike":
					# (ice's frost spikes grow out of HIM and go with him: a short bloom on the part, never a tree of ice
					# left hanging where he stood once he is pushed away)
					q.life = minf(float(q.life), float(VfxData.dict("vfx.form.bolt.solid").get("body_spike_s", q.life)))
	if body:
		director.body_hit(self, info.part, at, n)
	if bool(p.in_flight()):
		return   # (a live remainder flies on, drawn on: _bolt_frame ends it when it is spent)
	if _body != null:
		_free(_body)
		_body = null
	if _lens != null:
		_free(_lens)
		_lens = null
	_stop_follow("body")
	if _light > 0:
		director.lights.release(_light)
		_light = -1
	end_f = f + int(VfxData.dict("vfx.form.bolt.frames").dissipate)


func _end_body() -> void:
	if is_instance_valid(_trial_model):
		_free(_trial_model)
		_trial_model = null
	if _body != null:
		_free(_body)
		_body = null
	if _lens != null:
		_free(_lens)
		_lens = null
	_stop_follow("body")
	if _light > 0:
		director.lights.release(_light)
		_light = -1


## The Breakable a collider belongs to (itself, or a node above it), or null.
## (untyped, through SolidLink.is_global: a typed Breakable here pulled the props' chain into the pure effect suites' compile)
static func _breakable_of(col: Object) -> Node:
	var n := col as Node
	while n != null:
		if SolidLink.is_global(n, &"Breakable"):
			return n
		n = n.get_parent()
	return null


## Earth's chunk strikes a body: its loose flakes go on with its speed and lodge where they meet him (each its own blow,
## all within the cast's momentum).
func _shed_flakes(_p: Variant, info: Dictionary) -> void:
	var B := VfxData.dict("vfx.form.bolt.solid")
	var sp: Variant = SolidLink.current
	var dir: Vector3 = info.dir
	var spd := float(info.speed)
	var n := int(B.flakes)
	var side := dir.cross(Vector3.UP).normalized() if absf(dir.y) < 0.98 else Vector3.RIGHT
	var up := side.cross(dir).normalized()
	var r := VfxSeed.rng(id, "flakes", 0)
	var fm: Array = B.flake_m
	var mass := J / maxf(speed, 0.001) * float(B.flake_share) / float(n)
	for i in n:
		var a := TAU * float(i) / float(n) + r.randf() * float(B.flake_jit)
		var size := r.randf_range(float(fm[0]), float(fm[1]))
		var off := (side * cos(a) + up * sin(a)) * float(B.spread_m) * sqrt(r.randf())
		var start: Vector3 = (info.at as Vector3) - dir * float(B.back_m) + off
		var d := (dir + off * float(B.fan_k)).normalized()
		sp.spawn({"mat": String(B.flake_mat), "school": school, "form": "bolt", "cast": id, "pos": start, "vel": d * spd,
			"size_m": size, "thick_m": size * float(B.flake_thin), "mass_kg": mass, "g": 0.0, "basis": _basis_fwd(d), "leading": "point", "owner_id": id,
			"cubes": BurstFx.grit_cubes(size, true, r.randi(), pal)})


## Release, frame N (bible 4.1): the white pinpoint (full on N, half by N+2), the school's release ring facing the aim, a
## streak along it, the release secondaries, the light on its curve, the caster's kick, the sound on this very frame.
func _release(ring_too: bool) -> void:
	_beat("release")
	var at := orb_pos()
	_cue("release", at)
	if not _trial_signature.is_empty():
		director.lights.request("release", _trial_signature.tint, light_k, 1.45, at)
		if view=="caster":
			director.feel.release_kick(size, charge, false)
		return
	var pin := VoxelShape.new()
	var v := float(VfxData.arr("vfx.voxel_m")[0])
	var cubes := []
	var fr := VfxData.dict("vfx.flash.release")
	for p: Vector3 in VoxelShape.shell_cells(Vector3.ONE * float(fr.radius_m) * (1.0 + float(fr.size_k) * float(size)), v):
		cubes.append(VoxelShape.cube(p, v, pal.color(school, "core"), float(fr.energy), 0.0))
	pin.set_cubes(cubes)
	pin.position = at
	add_child(pin)
	_part(pin, "flash", float(fr.frames) / FPS, {})
	var hr := VoxelShape.new()
	hr.name = "HeroRelease"
	add_child(hr)
	_part(hr, "hero", HeroFx.life(school, "release") / FPS, {"beat": "release", "at": at, "basis": _basis_fwd(aim), "k": hero_k, "seed": VfxSeed.of(id, "hero_release")})
	if variant == "crumble":
		_cue("crumble", at)
	if ring_too:
		var rs := VoxelShape.new()
		rs.set_cubes(VoxelShape.release_ring(school, 1.0, pal))
		add_child(rs)
		var rd := {"r0": 0.15, "r1": VfxData.at("vfx.size.release_ring_m", size), "at": at + aim * 0.05, "axis": aim}
		if school == "air":
			rd["spin"] = TAU * float(VfxData.dict("vfx.air.spiral").spin_turns)
		_part(rs, "ring", float(VfxData.dict("vfx.form.bolt.frames").ring) / FPS, rd)
		if school == "telekinesis":
			var rs2 := VoxelShape.new()
			rs2.set_cubes(VoxelShape.release_ring(school, 1.0, pal))
			add_child(rs2)
			_part(rs2, "ring", 9.0 / FPS, {"r0": 0.1, "r1": VfxData.at("vfx.size.release_ring_m", size) * 0.7, "at": at + aim * 0.12, "axis": aim})
		if school == "air":
			var dz := FxDistort.make(String(VfxData.school("air", "distort")), VfxData.at("vfx.size.release_ring_m", size), 0.15, Color(0.88, 0.97, 0.93, float(VfxData.dict("vfx.air.spiral").distort_tint_a)), director.low_graphics)
			dz.position = at
			dz.grow = VfxData.f("vfx.distort.ring_speed_mps") * 0.25
			add_child(dz)
			_part(dz, "distort", 0.15, {})
	# The streak: a short bright ribbon along the aim, thinning over 3 frames.
	var st := FxRibbon.make(school, 0.06 + 0.02 * float(size), id + 7)
	st.set_beam(true)
	st.set_line(at + aim * VfxData.at("vfx.size.streak_m", size), at, 6)
	add_child(st)
	_part(st, "streak", float(VfxData.dict("vfx.form.bolt.frames").streak) / FPS, {})
	_spawn(school + ".release", "release", at, aim, mult, "")
	if variant == "crumble":
		_spawn("fizzle", "crumble", at, aim, mult * float(VfxData.dict("vfx.variant").crumble.break_frac) * 2.0, "", false, float(VfxData.dict("vfx.variant").crumble.desat))
	var li: Dictionary = VfxData.school(school, "light")
	director.lights.request("release", pal.color(school, "light"), float(li.energy) * light_k * 1.5, float(li.range), at)
	if view == "caster":
		director.feel.release_kick(size, charge, form == "burst")


func _backfire() -> void:
	_beat("release")
	var at := orb_pos()
	_cue("misfire", at)
	var bf: Dictionary = VfxData.dict("vfx.variant").backfire
	_spawn(school + ".impact", "backfire", at, -aim, mult * float(bf.power), "")
	_spawn("backfire_smoke", "backfire_smoke", at, -aim, 1.0, "")
	var li: Dictionary = VfxData.school(school, "light")
	director.lights.request("impact", pal.color(school, "light"), float(li.energy) * 0.8, float(li.range) * 0.7, at)
	director.feel.add_trauma(float(VfxData.arr("vfx.cam.trauma_by_class")[2]))
	_orb_gone()
	end_f = fire_f + int(VfxData.dict("vfx.form.bolt.frames").dissipate)


## Impact, peak frame I (bible 4.1): the core flash, the school's burst (and a mixture's second), the surface's own layer,
## the light, the decal, the hitstop by its energy, the camera, the sound on this frame, and the real hit (on_impact: the
## body and Breakable damage path).
func _impact(at: Vector3, n: Vector3, scale_k: float) -> void:
	_beat("impact")
	phase = "impact"
	director.governor.set_kind(id, "impact")
	var k := scale_k * (float(VfxData.dict("vfx.variant").crumble.impact) if variant == "crumble" else 1.0)
	_cue("impact", at)
	if form=="bolt" and not director.manual and variant not in ["crumble","backfire"] and surface!="none":
		if _mix_spec!=null:
			VisionContact.play(director,at,n,_mix_spec.subject,_mix_spec.payload,str(Grammar.extras(_mix_spec).get("payload2","")))
		else:
			VisionContact.play(director,at,n,_source_school,school2)
	if form == "bolt" and director.has_meta(&"social_impacts") and surface not in ["ward", "none"] and variant not in ["crumble", "backfire"]:
		preload("res://scripts/duel/school_impact.gd").play(director, at, school, school2, 0.67, 0.78)
	if not _trial_signature.is_empty():
		var look := _trial_signature
		preload("res://scripts/duel/school_impact.gd").play(director, at, look.first, look.second, 0.67, clampf(k*hero_k,0.5,1.15))
		director.lights.request("impact",look.tint,light_k*k,1.8,at+n*0.14)
		if director.cues.cues.has("impact_" + surface):
			_cue("impact_" + surface, at)
		_impact_response(at,n,k)
		return
	for sc: String in ["impact_" + surface, "impact_%s_%s" % [school, surface], "impact_" + school]:
		if director.cues.cues.has(sc):
			_cue(sc, at)
	# The core flattens on the surface on frame I and the school's hero shape takes over (bible 4.1; never a round flash).
	# (a matter Bolt on a body: the stone or shard itself is the impact; the school's hero shape is a share of it
	# (vfx.form.bolt.solid.body_hero_k), none for stone: its glowing cracks on a robe read as lightning)
	var hk := 1.0
	if piece != null and surface == "body":
		hk = float((VfxData.dict("vfx.form.bolt.solid").get("body_hero_k", {}) as Dictionary).get(school, 1.0))
	var hb := _basis_up(n)
	if hk > 0.0:
		var hi := VoxelShape.new()
		hi.name = "HeroImpact"
		add_child(hi)
		_part(hi, "hero", HeroFx.life(school, "impact") / FPS, {"beat": "impact", "at": at + n.normalized() * 0.01, "basis": hb, "k": hero_k * k * hk,
			"seed": VfxSeed.of(id, "hero_impact"), "up": hb.inverse() * Vector3.UP, "surface": surface})
	if school2 != "":
		var hi2 := VoxelShape.new()
		add_child(hi2)
		_part(hi2, "hero", HeroFx.life(school2, "impact") / FPS, {"beat": "impact", "school": school2, "at": at + n.normalized() * 0.02, "basis": hb,
			"k": hero_k * k * (1.0 - float(VfxData.dict("vfx.variant").mixture.split)), "seed": VfxSeed.of(id, "hero_impact2"), "up": hb.inverse() * Vector3.UP, "surface": surface})
	var m := mult * k
	var lk := 1.0
	if piece != null and surface == "body":
		# (a matter Bolt on a body: the stone itself is the impact (it stops, sheds, lodges, falls); the drawn burst of
		# matter is a share of a free bolt's, and its light a small seam-coloured glow, never a fiery flash on his chest)
		var SB := VfxData.dict("vfx.form.bolt.solid")
		m *= float(SB.get("body_impact_k", 1.0))
		lk = float(SB.get("body_light_k", 1.0))
	_flatten = surface == "ward"
	if _flatten:
		# On a Ward the burst spreads along the pane, never through it, and half of it comes back off the pane.
		var back := aim - 2.0 * aim.dot(n.normalized()) * n.normalized()
		_spawn(school + ".impact", "impact", at, n, m * 0.5, "")
		_flatten = false
		_spawn(school + ".impact", "deflect", at, back, m * 0.5, "")
	elif school2 != "":
		var split := float(VfxData.dict("vfx.variant").mixture.split)
		_spawn(school + ".impact", "impact", at, n, m * split, "")
		_spawn(school2 + ".impact", "impact2", at, n, m * (1.0 - split), "", false, 1.0, school2)
	else:
		# (the burst leaves along the scatter's axis: the incoming way mirrored over the struck surface, SpellContact)
		_spawn(school + ".impact", "impact", at, impact_axis if impact_axis.length() > 0.5 else n, m, "")
	if surface == "body":
		_spawn(school + ".body", "body", at, n, m, "")
	_spawn("surface." + surface, "surface", at, n, m, "")
	_spawn(school + ".tail", "tail", at, n, m, "", false, 1.0, "", 6.0 / FPS)
	_impact_school_extras(at, n, k)
	var li: Dictionary = VfxData.school(school, "light")
	if piece != null and piece.has_meta(&"took_hold"):   # (PartyHeave: what is seen is the thing that rises, not a violet floor)
		lk *= float(piece.get_meta(&"took_hold"))
	# (both caps: the wall surface's own (impact_light_k) and a matter Bolt on a body's small glow (lk))
	director.lights.request("impact", pal.color(school, "light"), float(li.energy) * light_k * 1.6 * k * lk * impact_light_k, float(li.range) * (0.8 + 0.2 * float(size)) * sqrt(lk), at + n.normalized() * 0.3,
		{"flicker_hz": float(li.flicker_hz), "flicker_amp": float(li.flicker_amp)})
	if surface in ["stone", "wood", "floor"]:
		director.decals.place(String(VfxData.school(school, "decal")), at, n, VfxData.at("vfx.size.secondary_mult", size) * 0.6 + 0.4, id)
	_impact_response(at,n,k)


func _impact_response(at: Vector3, n: Vector3, k: float) -> void:
	var flags := {"charge": charge, "great": size == 2 and charge >= VfxData.f("vfx.charge.hitstop_class_at")}
	director.feel.hit(J * k, flags)
	var klass := FeelService.klass_of(J * k, flags)
	if view == "victim":
		director.feel.victim_kick(klass, Vector3(aim.x, 0, aim.z))
	else:
		director.feel.impact_near(klass, director.eye_pos().distance_to(at))
	if on_impact.is_valid():
		on_impact.call(self, at, n, J * k)


## The rim a lens distortion adds (bible 2.2 telekinesis: a dark lens with a bright rim): the school's `vfx.distort.lens_rim`
## layer at its alpha. Fix round 1: the near-white core at full alpha drew a white ring round every telekinesis orb and bolt
## (its median 25 L* over its step 54); the voxel rim already carries the bright accent.
func _lens_rim(sc: String) -> Color:
	var lr: Dictionary = VfxData.dict("vfx.distort.lens_rim")
	var c := pal.color(sc, String(lr.layer))
	c.a = float(lr.alpha)
	return c


func _impact_school_extras(at: Vector3, n: Vector3, k: float) -> void:
	var low := director.low_graphics
	match school:
		"air":
			# Gust spirals (air's shape), never concentric rings: 2 spirals that open and turn as they spread, the second
			# a beat later and the other way round; the pressure distortion barely tinted.
			var sp := VfxData.dict("vfx.air.spiral")
			for r in 2:
				var rs := VoxelShape.new()
				rs.set_cubes(VoxelShape.spiral(1.0, int(sp.arms), float(sp.turns), float(sp.r_in), float(VfxData.arr("vfx.voxel_m")[0]), pal.color("air", "body"), float(VfxData.dict("vfx.body.air").impact_spiral), Vector3.BACK, pal.color("air", "core")))
				add_child(rs)
				_part(rs, "ring", (12.0 + 5.0 * float(r)) / FPS, {"r0": 0.1, "r1": (0.55 + 0.3 * float(r)) * k * VfxData.f("vfx.form.bolt.burst_m"), "at": at + n * (0.02 + 0.03 * float(r)), "axis": n,
					"delay": float(r) * 3.0 / FPS, "spin": TAU * float(sp.spin_turns) * (1.0 if r == 0 else -1.0), "roll": float(r) * 1.3})
			var dz := FxDistort.make(String(VfxData.school("air", "distort")), 0.3, 0.3, Color(0.88, 0.97, 0.93, float(sp.distort_tint_a)), low)
			dz.position = at + n * 0.1
			dz.grow = VfxData.f("vfx.distort.ring_speed_mps") * 0.4
			add_child(dz)
			_part(dz, "distort", 0.3, {})
		"telekinesis":
			for r in 2:
				var rs := VoxelShape.new()
				rs.set_cubes(VoxelShape.release_ring("telekinesis", 1.0, pal))
				add_child(rs)
				_part(rs, "ring", (18.0 + 6.0 * float(r)) / FPS, {"r0": 0.15, "r1": VfxData.f("vfx.distort.ripple_speed_mps") * (18.0 + 6.0 * float(r)) / FPS, "at": at + n * 0.03, "axis": n, "delay": float(r) * 6.0 / FPS})
			var dz := FxDistort.make("lens", 0.5 * k, 0.45, _lens_rim("telekinesis"), low)
			dz.position = at + n * 0.1
			add_child(dz)
			_part(dz, "distort", 0.45, {})
		"ice":
			var spikes := VoxelShape.new()
			spikes.set_cubes(_ice_spikes(VfxSeed.rng(id, "spikes")))
			spikes.transform = Transform3D(_basis_up(n), at)
			add_child(spikes)
			_part(spikes, "spike", 2.0, {})
		"fire":
			if size == 2:
				var dz := FxDistort.make("heat", 0.8, 1.2, Color(0, 0, 0, 0), low)
				dz.position = at + Vector3.UP * 0.8
				add_child(dz)
				_part(dz, "distort", 1.2, {})


## 3-5 short ice spikes growing out of the surface (local +Y = the surface normal).
func _ice_spikes(r: RandomNumberGenerator) -> Array:
	var out := []
	var v := float(VfxData.arr("vfx.voxel_m")[1]) * 0.5
	var n := r.randi_range(3, 5)
	for s in n:
		var a := TAU * float(s) / float(n) + r.randf() * 0.5
		var base := Vector3(cos(a), 0, sin(a)) * r.randf_range(0.05, 0.22)
		var lean := Vector3(cos(a), 0, sin(a)) * r.randf_range(0.2, 0.6)
		var h := r.randi_range(4, 9)
		for k in h:
			var w := maxi(1, int(round(2.0 * (1.0 - float(k) / float(h)))))
			var c := pal.color("ice", "accent") if k > h / 2 else pal.color("ice", "body")
			var centre := base + (Vector3.UP + lean).normalized() * float(k) * v
			for i in w:
				for j in w:
					out.append(VoxelShape.cube(centre + Vector3(float(i), 0, float(j)) * v, v, c, 0.45 if k < h - 1 else 2.5, 1.0))
	return out


# ------------------------------------------------------------------------------------------------ burst

## The Burst form lives in its own file (bible 4.2, 8.2): BurstFx draws the gather, the release, the school's cone and
## its tail, and strikes what stands in the cone.
func _burst_frame(k: int) -> void:
	if burst == null:
		burst = BurstFx.new(self)
	burst.frame(k)


# ------------------------------------------------------------------------------------------------ beam

func _beam_frame(k: int) -> void:
	var fr: Dictionary = VfxData.dict("vfx.form.beam.frames")
	var hold := int(VfxData.f("vfx.form.beam.hold_s") * FPS)
	var reach_f := fire_f + int(fr.strike)
	var stop_f := reach_f + hold
	if k == fire_f:
		_release(true)
		phase = "travel"
		var wm: Array = VfxData.arr("vfx.form.beam.width_m")
		var sr := float(Tuning.arr("spell.size_radius")[size]) * pow(charge, Tuning.f("spell.charge_radius_exp"))
		var body_rb := FxRibbon.make(school, float(wm[1]) * 2.0 * sr, id)
		body_rb.set_beam(true)
		add_child(body_rb)
		var core_rb := FxRibbon.make(school, float(wm[0]) * 2.0 * sr, id + 3)
		core_rb.set_beam(true)
		core_rb.set_energy(3.0)
		add_child(core_rb)
		_ribbons = [body_rb, core_rb]
		if _light > 0:
			director.lights.release(_light)
			_light = -1
	if k == reach_f:
		_beat("impact")
		phase = "impact"
		director.governor.set_kind(id, "impact")
		_cue("impact", to)
		var li: Dictionary = VfxData.school(school, "light")
		_contact_light = director.lights.request("impact", pal.color(school, "light"), float(li.energy) * light_k * 1.4, float(li.range), to + normal * 0.3,
			{"flicker_hz": float(li.flicker_hz), "flicker_amp": float(li.flicker_amp), "mult": 1.0})
		director.feel.hit(J * 0.5, {"charge": charge})
		if surface in ["stone", "wood", "floor"]:
			director.decals.place(String(VfxData.school(school, "decal")), to, normal, 1.0, id)
	var every := int(VfxData.f("vfx.form.beam.flower_every_s") * FPS)
	var win := maxi(1, int(round(SpellContact.t("beam_agg_s") * FPS)))
	if not draw_only and SolidLink.has_physics() and k >= reach_f and k < stop_f and (k - reach_f) % win == 0:
		# EVERY SPELL IS PHYSICAL (spell_physics.md 6 Beam, H3): the stream meets the first thing in its way (cover stops it);
		# each beam_agg_s window is ONE contact of the law on the flux x window: one blow on a wizard, a Breakable summed
		# until J_MIN, a prop pushed; the spray streams along the mirror.
		var caster := _caster()
		var c: Dictionary = SolidLink.physics.beam_contact(tip() + aim * 0.05, to, caster)
		beam_hit = c
		if not c.is_empty():
			var rec: Dictionary = SolidLink.physics.beam_window(id, school, J, SpellContact.t("beam_agg_s"), speed, c, _beam_acc, false, 1.0, null, cast_heat)
			beam_hit["axis"] = rec.get("axis", c.n)
	var hit_at: Vector3 = beam_hit.at if not beam_hit.is_empty() else to
	var hit_n: Vector3 = beam_hit.n if not beam_hit.is_empty() else normal
	if k >= reach_f and k < stop_f and (k - reach_f) % every == 0:
		_spawn(school + ".impact", "flower", hit_at, beam_hit.get("axis", hit_n) as Vector3, mult / 3.0, "")
		if (k - reach_f) % (every * 3) == 0:
			_spawn("surface." + surface, "surface", hit_at, hit_n, mult / 3.0, "")
		if on_impact.is_valid() and not SolidLink.has_physics():
			on_impact.call(self, to, normal, J * 0.15)
		if _contact_light > 0 and not director.lights.alive(_contact_light):
			var li2: Dictionary = VfxData.school(school, "light")
			_contact_light = director.lights.request("travel", pal.color(school, "light"), float(li2.energy) * light_k, float(li2.range), to + normal * 0.3)
	if k == stop_f:
		_spawn(school + ".impact", "final", to, normal, mult * 0.5, "")
		_spawn(school + ".tail", "tail", to, normal, mult, "")
		phase = "tail"
		director.governor.set_kind(id, "tail")
	if k == stop_f + int(fr.retract):
		if _contact_light > 0:
			director.lights.release(_contact_light)
			_contact_light = -1
		for rb: FxRibbon in _ribbons:
			_part(rb, "fade", float(fr.dissipate) / FPS, {})
		_ribbons = []
		end_f = k + int(fr.dissipate)


func _update_beam(eye: Vector3) -> void:
	if form != "beam" or _ribbons.is_empty():
		return
	var fr: Dictionary = VfxData.dict("vfx.form.beam.frames")
	var a := tip() + aim * 0.05
	var ff := t * FPS
	var front := clampf((ff - float(fire_f)) / float(fr.strike), 0.0, 1.0)
	var stop_f := float(fire_f + int(fr.strike)) + VfxData.f("vfx.form.beam.hold_s") * FPS
	var back := clampf((ff - stop_f) / float(fr.retract), 0.0, 1.0)
	var end: Vector3 = beam_hit.at if not beam_hit.is_empty() else to   # (it ends where it meets something: never through cover)
	var head := a.lerp(end, front * (1.0 - back))   # (the far end retracts first, toward the wand)
	var thin := 1.0 - 0.4 * back
	for rb: FxRibbon in _ribbons:
		rb.set_line(head, a, 10)
		rb.scale = Vector3.ONE
		rb.rebuild(eye)
		rb.set_fade(thin * dim)
	if _contact_light > 0:
		director.lights.move(_contact_light, head + (beam_hit.n if not beam_hit.is_empty() else normal) * 0.3)


# ------------------------------------------------------------------------------------------------ wall

## The Wall form lives in its own file (bible 4.4, 8.2): WallFx draws the aim preview, the comet, the stepped rise and
## its skirt, the school's idle, the hit reactions and damage states, and the school's expire / break.
func _wall_frame(k: int) -> void:
	if wall == null:
		wall = WallFx.new(self)
	wall.frame(k)
	if k == wall.rise0 and not draw_only:
		_wall_physics(wall.fwd, float(wall.expire_f - k) / FPS)
	if wall.break_f >= 0 and not _wall_med.is_empty():
		_wall_med["until"] = -INF   # (the wall comes down: its medium goes with it, SpellPhysics._media drops it)
		_wall_med = {}
	if wall.break_f >= 0 and _wall_brk != null and is_instance_valid(_wall_brk) and _wall_brk.has_meta("spell_fx_own"):
		_wall_brk.queue_free()   # (a solid wall WallFx draws no segments for: its own box goes with the collapse)
		_wall_brk = null


## EVERY SPELL IS PHYSICAL (docs/tech/spell_physics.md 4.2, 4.3): the risen Wall is physical. A solid school's wall (data
## wall_media.solid: earth, ice, metal, bone, wood) is a Breakable box the law strikes (spells stop at it, it loses hp and comes
## down early when it breaks); a medium's (fire, air, telekinesis, water, shadow) is SpellPhysics' analytic box: every spell body
## that crosses it is slowed and bent by momentum (or, fire in water, turned to steam). Host-side: the director's physics.
func _wall_physics(fwd: Vector3, life_s: float) -> void:
	if not SolidLink.has_physics():
		return
	var sz: Array = VfxData.arr("vfx.form.wall.size_m")
	var length := float(sz[0]) * float(Tuning.arr("spell.size_radius")[size]) / float(Tuning.arr("spell.size_radius")[1])
	var dims := Vector3(length, float(sz[1]), float(sz[2]))
	var foot := Vector3(to.x, director.floor_y, to.z)
	var basis := _basis_fwd(fwd)
	var wm: Dictionary = SpellContact.data().get("wall_media", {})
	var solid := String((wm.get("solid", {}) as Dictionary).get(school, ""))
	if solid != "" and wall != null and not wall.segs.is_empty():
		# (earth and ice: WallFx's own segments are the Breakables the law strikes; the one at the wall's middle is the one
		# tests and probes read, and any of them breaking brings the wall down early, as its own durability does)
		var best: Variant = null
		for sg: Variant in wall.segs:
			if is_instance_valid(sg) and (best == null or absf(float(sg.get_meta("wall_x", 0.0))) < absf(float(best.get_meta("wall_x", 0.0)))):
				best = sg
		_wall_brk = best
		for sg: Variant in wall.segs:
			if is_instance_valid(sg) and sg.has_signal("broke"):
				sg.broke.connect(func(_b: Node) -> void:
					if wall != null and wall.break_f < 0:
						wall.start_break(true, fwd))
		return
	if solid != "":
		var holder := SolidLink.current.get_parent() as Node3D if SolidLink.current != null else null
		if holder == null:
			return
		var model := String((wm.get("solid_model", {}) as Dictionary).get(solid, "sp_wall_stone"))
		var box := BoxShape3D.new()
		box.size = dims
		_wall_brk = SolidLink.physics.make_cover(holder, model, solid, foot, atan2(basis.z.x, basis.z.z), box, Vector3(0, dims.y * 0.5, 0), [], {}, false, float(wm.get("solid_hp_mul", 1.0)))
		_wall_brk.set_meta("spell_fx_own", true)
		_wall_brk.broke.connect(func(_b: Node) -> void:
			if wall != null and wall.break_f < 0:
				wall.start_break(true, fwd))
		return
	_wall_med = SolidLink.physics.add_medium(school, id, foot, basis, dims, life_s)


func _update_wall(eye: Vector3) -> void:
	if form != "wall" or wall == null:
		return
	wall.update(eye, _dt)


## (Wall, bible 4.4: water, earth and ice stop a missile on their face) This missile stops at `at`: its impact plays there,
## on that surface, on the frame it gets there (the line it flies is the same, only shorter).
func stop_at(at: Vector3, n: Vector3, surface_: String, dress_ := Callable(), light_k_ := 1.0) -> void:
	to = at
	normal = n
	surface = surface_
	dress = dress_
	impact_light_k = light_k_
	impact_f = fire_f + maxi(1, int(ceil((to - from).length() / speed * FPS)))


## (Wall, bible 4.4: air deflects a missile, telekinesis slows and bends it) Hand the missile over: its body, lens, light
## and travel stream stop here and it never strikes; the wall draws what becomes of it.
## -> {school, body_m, at, aim, speed, J, id}
func hand_over() -> Dictionary:
	var at := _body.position if _body != null and is_instance_valid(_body) else to
	var out := {"school": school, "body_m": body_m, "at": at, "aim": aim, "speed": speed, "J": J, "id": id}
	if _body != null:
		_free(_body)
		_body = null
	if _lens != null:
		_free(_lens)
		_lens = null
	_stop_follow("body")
	if _light > 0:
		director.lights.release(_light)
		_light = -1
	impact_f = -1
	phase = "tail"
	end_f = f + int(VfxData.dict("vfx.form.bolt.frames").dissipate)
	return out


# ------------------------------------------------------------------------------------------------ rune

## Nova (docs/tech/spell_physics.md 6): the charged orb breaks at the caster into a ring front over the floor. With the physics
## layer in the scene the ring is SpellPhysics.blast: it strikes each wizard (Knockback.on_blast at p x his unblocked share,
## falling off with distance, voxels where it reached him), each Breakable and each live spell of another cast once, as it
## reaches them; the caster is never struck by his own ring. Without it (the headless effect suites) on_impact takes p at once.
func _nova_frame(k: int) -> void:
	if k != fire_f:
		return
	_release(false)
	phase = "impact"
	var c := _nova_centre()
	_beat("impact")
	_cue("impact", c)
	_spawn(school + ".impact", "impact", c, Vector3.UP, mult, "")
	var li: Dictionary = VfxData.school(school, "light")
	director.lights.request("impact", pal.color(school, "light"), float(li.energy) * light_k, float(li.range), c)
	if not draw_only and SolidLink.has_physics():
		blast_front = SolidLink.physics.blast({"school": school, "cast_heat": cast_heat, "form": "nova", "cast": id, "caster": _caster(), "centre": c, "size": size, "charge": charge, "J": J})
	elif on_impact.is_valid():
		on_impact.call(self, c, Vector3.UP, J)
	end_f = k + int(VfxData.dict("vfx.form.bolt.frames").dissipate) + 30


## The caster's body (the meta the director's caller set), or null.
func _caster() -> Node:
	if has_meta("caster_fighter") and SolidLink.is_fighter(get_meta("caster_fighter")):
		return get_meta("caster_fighter") as Node
	return null


## Where a Nova's ring leaves: the caster's centre of mass (else just behind the wand tip).
func _nova_centre() -> Vector3:
	var f: Variant = _caster()
	if SolidLink.has_physics() and f != null and f.torso != null and is_instance_valid(f.torso):
		return SolidLink.physics.centre_of_mass(f)
	return tip() - aim * 0.3


## The Rune form lives in its own file (bible 4.5, 8.2): RuneFx draws the aim circle, the dive, the carve, the breathing
## wait, the trigger's warning beat, the school's burst upward and the aftermath decal.
func _rune_frame(k: int) -> void:
	if rune == null:
		rune = RuneFx.new(self)
	rune.frame(k)


func _update_rune(eye: Vector3, dt: float) -> void:
	if form != "rune" or rune == null:
		return
	rune.update(eye, dt)


# ------------------------------------------------------------------------------------------------ every render frame

func _continuous(_dt: float, eye: Vector3) -> void:
	_update_orb(eye)
	if is_instance_valid(_trial_model) and _flight_path.is_valid():
		var point: Vector3 = _flight_path.call()
		if point.is_finite():
			if _ride_prev.is_finite() and point.distance_to(_ride_prev) > 0.001:
				aim = _ride_prev.direction_to(point)
			_ride_prev = point
			_trial_model.follow(_dt,point,aim*speed,true,dim)
	if form == "bolt" and _body != null:
		var ff := t * FPS
		var u := clampf((t - float(fire_f) / FPS) * speed / maxf((to - from).length(), 0.01), 0.0, 1.0)
		var p := orb_pos().lerp(to, u) if ff < float(impact_f) else to
		if piece != null and SolidLink.current != null and is_instance_valid(SolidLink.current):
			p = (SolidLink.current.call("world_xform", piece, true) as Transform3D).origin
		elif _flight_path.is_valid():
			var rp: Variant = _flight_path.call()
			if rp is Vector3 and (rp as Vector3).is_finite():
				p = rp
				if _ride_prev.is_finite() and p.distance_to(_ride_prev) > 0.001:
					aim = (p - _ride_prev).normalized()   # (the body faces the way it really goes: bounces, homing, an arc)
				_ride_prev = p
			elif _ride_prev.is_finite():
				p = _ride_prev
		var step := int(floorf(t * VfxData.f("vfx.texture_step_hz")))
		if step != _last_step or _body.count == 0:
			_last_step = step
			var bc := VoxelShape.body(school, body_m, "travel", VfxSeed.rng(id, "body", step), pal) if piece == null else _solid_cubes(step)
			if variant == "perfect":
				bc.append_array(_pin_line(bc))
			MixedLook.mark(bc, _mix_spec, body_m, step, pal)
			_body.set_cubes(bc)
		var b := _basis_fwd(aim)
		if school == "earth":
			b = b * Basis(Vector3.RIGHT, -PI * 0.5 * floorf((ff - float(fire_f)) / float(VfxData.school("earth", "motion").rot_step_frames)))
		elif school == "blades":
			b = b * Basis(Vector3.BACK, TAU * float(VfxData.school("blades", "motion").spin_rps) * (ff - float(fire_f)) / FPS)
		var squash := _body.scale
		_body.transform = Transform3D(b.scaled(squash if ff >= float(impact_f - 1) else Vector3.ONE), p)
		if piece != null and piece.has_meta(&"lens_factor") and bool(piece.in_flight()):
			_body.scale *= float(piece.get_meta(&"lens_factor"))
		_body.set_fade(1.0, dim * (1.15 if variant == "perfect" else 1.0))
		_follow("body", p)
		if _lens != null:
			_lens.position = p
		if _light > 0:
			director.lights.move(_light, p)
		for rb: FxRibbon in _ribbons:
			rb.push(p, t)
	else:
		_follow("orb", orb_pos())
	for rb: FxRibbon in _ribbons:
		if form == "bolt":
			if _body == null:
				rb.age_out(t)
			rb.rebuild(eye)
			rb.set_fade(dim)
	if form == "bolt" and _body == null and not _ribbons.is_empty() and phase != "travel":
		var alive := _ribbons.filter(func(rb: FxRibbon) -> bool: return rb.pts.size() >= 2)
		if alive.is_empty():
			for rb: FxRibbon in _ribbons:
				_free(rb)
			_ribbons = []
	_update_beam(eye)
	_update_wall(eye)
	_update_rune(eye, _dt)
	if nf != null:
		nf.call("update", eye, _dt)


# ------------------------------------------------------------------------------------------------ mark, tether, orbit

## The three new forms live in their own files (bible 4.7-4.9): SpellFx hands them every 60-fps frame and every rendered
## frame, as it does the Wall.
func _nf_frame(k: int) -> void:
	if nf == null:
		match form:
			"mark":
				nf = MarkFx.new(self)
			"tether":
				nf = TetherFx.new(self)
			"orbit":
				nf = OrbitFx.new(self)
	nf.call("frame", k)


## Spawn emitters from raw recipe entries (a form's own data, the same keys as data/vfx.json's vfx.recipe.*).
func spawn_raw(raws: Array, beat: String, anchor: Vector3, fwd: Vector3, m: float, follow: String, sc := "") -> void:
	var sub := 0
	for raw: Dictionary in raws:
		_spawn_spec(FxRecipes.to_spec(raw, m, pal, sc if sc != "" else school, desat), beat, anchor, fwd, follow, 100 + sub)
		sub += 1


## A beat of a form's own file (tests and the lab read fx.beats).
func mark_beat(name_: String) -> void:
	_beat(name_)


# ------------------------------------------------------------------------------------------------ parts

func _part(node: Node3D, kind: String, life: float, data: Dictionary) -> void:
	parts.append({"node": node, "kind": kind, "t0": t, "life": life, "data": data})
	if kind == "ring" or kind == "flash" or kind == "hero":
		_animate_one(parts.back())


var _dt := 0.0


func _animate_parts(dt: float) -> void:
	_dt = dt
	var k := 0
	while k < parts.size():
		var p: Dictionary = parts[k]
		if not is_instance_valid(p.node) or not _animate_one(p):
			if is_instance_valid(p.node):
				_free(p.node)
			parts.remove_at(k)
			continue
		k += 1


## Drives one part for its age; false once it is spent.
func _animate_one(p: Dictionary) -> bool:
	var age := t - float(p.t0)
	var life := float(p.life)
	var d: Dictionary = p.data
	match String(p.kind):
		"emitter":
			var e: VoxelEmitter = p.node
			_ride_one(e, d)
			return not e.finished()
		"flash":
			# full on its frame, half by +2 frames, gone by +4 (C1: an energy fade)
			var s: VoxelShape = p.node
			var fr := age * FPS
			s.set_fade(pow(0.5, fr / 2.0) if fr < life * FPS else 0.0, dim)
			s.scale = Vector3.ONE * (1.0 + float(VfxData.dict("vfx.flash.impact").grow) * fr)
			return age < life
		"ring":
			var s: VoxelShape = p.node
			var a := age - float(d.get("delay", 0.0))
			if a < 0.0:
				s.visible = false
				return true
			s.visible = true
			var u := clampf(a / life, 0.0, 1.0)
			var r := lerpf(float(d.r0), float(d.r1), 1.0 - (1.0 - u) * (1.0 - u))
			var at: Vector3 = d.at
			if d.has("move"):
				at += (d.move as Vector3) * u
			var bs := _basis_fwd(d.axis)
			if d.has("spin"):
				# (a gust turns as it opens: about its own axis, easing out with the spread)
				bs = bs * Basis(Vector3.BACK, float(d.get("roll", 0.0)) + float(d.spin) * (1.0 - (1.0 - u) * (1.0 - u)))
			s.transform = Transform3D(bs.scaled(Vector3(r, r, 1.0)), at)
			s.set_fade(1.0 - u, dim)
			return a < life
		"hero":
			var s: VoxelShape = p.node
			var a := age * FPS
			var sc := String(d.get("school", school))
			var cubes := HeroFx.release(sc, a, float(d.k), int(d.seed), pal) if String(d.beat) == "release" else \
				HeroFx.impact(sc, a, float(d.k), int(d.seed), d.get("up", Vector3.UP), pal, String(d.get("surface", "stone")))
			s.set_cubes(cubes)
			s.transform = Transform3D(d.basis, d.at)
			_ride_one(s, d)
			s.set_fade(HeroFx.fade(sc, String(d.beat), a), dim)
			return age < life
		"streak":
			var rb: FxRibbon = p.node
			var u := clampf(age / life, 0.0, 1.0)
			rb.set_fade(1.0 - u)
			rb.rebuild(director.eye_pos())
			return age < life
		"distort":
			var dz: FxDistort = p.node
			return dz.step(_dt)
		"spike":
			var s: VoxelShape = p.node
			_ride_one(s, d)
			var g := clampf(age / 0.2, 0.0, 1.0)
			s.scale = Vector3(1.0, floorf(g * 6.0) / 6.0 + 0.001, 1.0)
			s.set_fade(clampf((life - age) / 0.5, 0.0, 1.0), dim)
			return age < life
		"call":
			# (a part drawn by its form's own file: data.fn(age) -> false once spent)
			return bool((d.fn as Callable).call(age))
		"fade":
			var u := clampf(age / life, 0.0, 1.0)
			if p.node is FxRibbon:
				(p.node as FxRibbon).set_fade((1.0 - u) * dim)
				if form == "bolt" or form == "wall" or form == "rune":
					(p.node as FxRibbon).age_out(t)
				(p.node as FxRibbon).rebuild(director.eye_pos())
			elif p.node is VoxelShape:
				(p.node as VoxelShape).set_fade(1.0 - u, dim)
			return age < life
	return age < life


## Spawn a recipe's emitters at `anchor` facing `fwd` (-Z of the emitter = fwd unless the recipe keeps world axes).
## follow: "orb" / "body" (a stream that rides it until it ends), or "".
func _spawn(key: String, beat: String, anchor: Vector3, fwd: Vector3, m: float, follow: String, stream := false, desat_k := 1.0, sc := "", delay := 0.0) -> void:
	var s := sc if sc != "" else school
	if delay > 0.0:
		_pending.append({"at": t + delay, "key": key, "beat": beat, "anchor": anchor, "fwd": fwd, "mult": m, "follow": follow, "school": s})
		return
	var sub := 0
	for sp0: Dictionary in FxRecipes.specs(key, m, pal, s, desat_k * desat):
		var sp: Dictionary = dress.call(sp0, key) if dress.is_valid() else sp0
		if stream and not bool(sp.get("one_shot", true)) and not sp.has("emit_s"):
			sp["emit_s"] = 1000.0   # (until the beat it rides ends)
		var dl := float(sp.get("delay_s", 0.0))
		if dl > 0.0:
			_pending.append({"at": t + dl, "spec": sp, "beat": beat, "sub": sub, "anchor": anchor, "fwd": fwd, "follow": follow})
		else:
			_spawn_spec(sp, beat, anchor, fwd, follow, sub)
		sub += 1


func _spawn_spec(sp: Dictionary, beat: String, anchor: Vector3, fwd: Vector3, follow: String, sub: int) -> VoxelEmitter:
	var world_up := bool(sp.get("world_up", false))
	var b := Basis.IDENTITY if world_up else _basis_fwd(fwd)
	var off: Vector3 = sp.get("offset", Vector3.ZERO)
	var es := FxRecipes.emitter_spec(sp)
	if _flatten and not world_up:
		es["spread"] = maxf(float(es.get("spread", 30.0)), VfxData.f("vfx.ward.flatten_spread_deg"))
	if bool(es.get("floor", false)):
		es["floor_y"] = director.floor_y
	var seed_ := VfxSeed.of(id, beat, sub)
	var pl := VoxelEmitter.plan_of(es, seed_)
	var adm := director.governor.grow(id, 1, int(pl.amount), director.frame)
	for ev: int in adm.evict:
		director.shed(ev)
	if not bool(adm.ok):
		return null
	var vs := float(adm.scale) * (VfxData.f("vfx.budget.low_voxel_mult") if director.low_graphics else 1.0)
	var e := VoxelEmitter.make(es, seed_, vs)
	e.transform = Transform3D(b, anchor + b * off)
	add_child(e)
	if dim < 1.0:
		e.set_dim(dim)
	e.fire()
	parts.append({"node": e, "kind": "emitter", "t0": t, "life": e.span, "data": {"follow": follow, "off": off, "basis": b}})
	if _ride_part != null and is_instance_valid(_ride_part) and beat in ["impact", "body", "surface", "tail", "impact2"]:
		ride(e, _ride_part)
	return e


## SPELL MATTER IS SOLID: what a matter Bolt leaves on the body it struck (its impact's shape, its chips and drips) rides the
## part it struck (in that part's frame, interpolated), never hangs in the air where he stood once he is pushed away.
func ride(node: Node3D, part: Node3D) -> void:   # (part: a VoxelPart, untyped: SolidLink)
	if part == null or not is_instance_valid(part):
		return
	for p: Dictionary in parts:
		if p.node == node:
			p.data["ride"] = part
			p.data["ride_local"] = part.global_transform.affine_inverse() * node.global_transform
			return


func _ride_one(node: Node3D, d: Dictionary) -> void:
	if not d.has("ride"):
		return
	# A round can end while the last impact emitter is fading. A freed object
	# cannot even be assigned to a typed Node3D in Godot 4.7.
	if not is_instance_valid(d.ride) or not d.ride.is_inside_tree():
		d.erase("ride")
		return
	var part: Node3D = d.ride
	node.global_transform = part.get_global_transform_interpolated() * (d.ride_local as Transform3D)


func _pending_spawns() -> void:
	var k := 0
	while k < _pending.size():
		var p: Dictionary = _pending[k]
		if t >= float(p.at):
			if p.has("spec"):
				_spawn_spec(p.spec, String(p.beat), p.anchor, p.fwd, String(p.follow), int(p.sub))
			else:
				_spawn(String(p.key), String(p.beat), p.anchor, p.fwd, float(p.mult), String(p.follow), false, 1.0, String(p.school))
			_pending.remove_at(k)
			continue
		k += 1


func _follow(what: String, at: Vector3) -> void:
	for p: Dictionary in parts:
		if p.kind == "emitter" and String(p.data.get("follow", "")) == what:
			var e: VoxelEmitter = p.node
			e.position = at + (p.data.basis as Basis) * (p.data.off as Vector3)


func _stop_follow(what: String) -> void:
	for p: Dictionary in parts:
		if p.kind == "emitter" and String(p.data.get("follow", "")) == what:
			var e: VoxelEmitter = p.node
			if not e.one_shot:
				e.emitting = false
				e.span = e.age + e.lifetime
			p.data.follow = ""


func set_dim(d: float) -> void:
	if is_equal_approx(d, dim):
		return
	dim = d
	for p: Dictionary in parts:
		if p.node is VoxelEmitter:
			(p.node as VoxelEmitter).set_dim(d)


## The Perfect cast's mark for the spell's whole life (bible 5): a 1-voxel white pin-line ahead of the body's nose.
func _pin_line(cubes: Array) -> Array:
	var nose := 0.0
	for c: Array in cubes:
		nose = minf(nose, (c[0] as Vector3).z)
	var pv: Dictionary = VfxData.dict("vfx.variant").perfect
	var v := float(VfxData.arr("vfx.voxel_m")[0])
	var out := []
	for k in int(pv.pin_vox):
		out.append(VoxelShape.cube(Vector3(0, 0, nose - float(k + 1) * v), v, Color.WHITE, float(pv.pin_energy), 0.0))
	return out


## A basis whose -Z is `fwd` (+Y as close to up as it can be).
static func _basis_fwd(fwd: Vector3) -> Basis:
	var z := -fwd.normalized() if fwd.length() > 0.0001 else Vector3.BACK
	var up := Vector3.UP if absf(z.y) < 0.98 else Vector3.FORWARD
	var x := up.cross(z).normalized()
	var y := z.cross(x).normalized()
	return Basis(x, y, z)


## A basis whose +Y is `n`.
static func _basis_up(n: Vector3) -> Basis:
	var y := n.normalized() if n.length() > 0.0001 else Vector3.UP
	var ref := Vector3.FORWARD if absf(y.z) < 0.98 else Vector3.RIGHT
	var x := ref.cross(y).normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)


static func _free(n: Node) -> void:
	if n == null or not is_instance_valid(n):
		return
	if n.get_parent() != null:
		n.get_parent().remove_child(n)
	n.free()   # (out of the tree first: freed at once, nothing left for a later frame)
