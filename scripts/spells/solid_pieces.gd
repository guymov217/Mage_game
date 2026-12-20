class_name SolidPieces
extends Node3D
## SPELL MATTER IS SOLID (Guy's order, CLAUDE.md; docs/DESIGN.md "חומר של קסם הוא מוצק"; data/solid_matter.json). Every
## physical piece a spell throws (a Burst's stones and shards, a stone or ice Bolt, a water blob) is a piece here: it is
## swept against the world every physics step (a sphere cast of its own size along this step's motion: continuous, no
## tunnelling at a bolt's 30 m/s), and at its first contact it stops there. A contact with a wizard's part is ONE blow
## through the real hit path (HitQueue.push -> SpellHits.apply -> Knockback.on_hit + Fighter.apply_hit + HitChips: it
## pushes him, chips voxels at that point and can wound), merged per cast per wizard per step and capped at the cast's own
## momentum; then the piece does what SolidMatter.resolve says for its material:
##   lodge / snap   it stays in the part, partly sunk along its travel (a snapped one leaves its tip and the rest falls); it
##                  rides the part through ragdoll and severing (its transform is kept in the part's space), and leaves per
##                  its material's stay rule: a hard knock (stone), melting (ice), the voxels under it gone, the part gone
##   glance         it skids off along the surface
##   deflect        it stops dead (keeping at most deflect.stop_share of its speed), falls and rests at his feet as rubble
##   shatter        it bursts into smaller pieces of its "into" material that fall
##   splash         a fluid: it never passes; it soaks the part (and its neighbours) and is gone (the VFX draws the spray)
## A piece never makes a second blow: after its one contact it is loose matter that still never passes through anything.
## Pieces are not physics bodies (no Jolt cost); they are drawn by SolidDraw (scripts/ordan/vfx/solid_draw.gd). Every
## number: data/solid_matter.json (rules.* and materials.*).
## One per courtyard / lab (attach); SpellFx and BurstFx spawn into SolidPieces.current.

signal contacted(p: Piece, info: Dictionary)   # each contact: {kind, at, normal, body (bool), part, fighter, J, first, floor}

enum {FLY, LODGED, LOOSE, REST, GONE}

const STATE_NAMES := ["fly", "lodged", "loose", "rest", "gone"]

static var current: SolidPieces = null


class Piece:
	extends RefCounted
	var id := 0
	var cast := 0
	var school := ""
	var form := ""
	var mat := ""
	var size_m := 0.05
	var mass_kg := 0.1
	var leading := "point"
	var radius := 0.01
	var pos := Vector3.ZERO
	var prev := Vector3.ZERO
	var vel := Vector3.ZERO
	var basis := Basis.IDENTITY
	var prev_basis := Basis.IDENTITY
	var drag := 0.0                  # 1/s, while age < g_after (a Burst's shard eases to a stop, then falls)
	var g := 9.8
	var g_after := 0.0
	var skid_v := -1.0               # m/s: a chunk that lands keeps at most this much of its speed along the floor (< 0: material)
	var skid_a := 0.0                # m/s²: and loses this much a second skidding (0: the material's friction x g)
	var spin_axis := Vector3.ZERO    # crisp 90 deg steps while it flies (earth: stone never wobbles)
	var spin_every := 0.0
	var age := 0.0
	var state := FLY
	var ground := false
	var hits := 0                    # blows it made (only ever 0 or 1)
	var hit_age := -1.0              # its age at its first contact (< 0: none yet; SolidDraw cools its glow from then, draw.cool_s)
	var contacts := 0
	var outcome := ""
	var part: VoxelPart = null
	var fighter: Fighter = null
	var local := Transform3D.IDENTITY
	var lodge_tick := -1
	var lodge_age := 0.0
	var depth := 0.0
	var out_at := INF
	var hold_dv := INF
	var cut_off := false             # its part was severed (the sever's own jolt never shakes it out: lodge.knock_grace_s again)
	var vox0 := -1                   # flesh round its hole when it was first looked at (0: none then, so never "gone")
	var last_pv := Vector3.ZERO
	var fade := 1.0                  # 1 drawn whole .. 0 gone (melting, worked out, cleared)
	var fade_s := 0.0                # > 0: fading out at this rate
	var draw_s := 1.0                # the drawing's scale (a shattered piece's shards are smaller copies of it)
	var cut := Vector2(-INF, INF)    # the drawing kept along its length (own z; a snapped piece: its tip, or its rest)
	var shift_z := 0.0               # and moved so the part kept sits on the piece's middle
	var rest_t := 0.0
	var caster: Fighter = null
	var cubes: Array = []            # its look, in its own frame (-Z along its length): VoxelShape.cube rows
	var on_contact: Callable
	var owner_id := 0
	var kind := "blunt"              # HitEvent.kind of its blow
	var heat := 0.0
	var wet := 0.0
	var charge := 0.0
	var can_sever := false
	var through := false             # (tests) found inside a body it never touched
	var draw_fly := true             # drawn by SolidDraw in flight (a Bolt's piece is drawn by its SpellFx until it lands)
	# EVERY SPELL IS PHYSICAL (docs/tech/spell_physics.md): its matter class (SpellContact), whether it is energy (fire, air,
	# telekinesis's field, light...: no SolidMatter material, the class's own verb at the contact), the cast's charge (the
	# Ward's cost), the scatter's count multiplier, how many more blows a live remainder may make, whether it clashes with other
	# casts' spells in the air, and its clash radius.
	var cls := "stone"
	var energy := false
	var charge_k := 1.0
	var count_mult := 1.0
	var bounces := 0
	var clash := false
	var clash_r := 0.05
	var p0 := 0.0                    # its momentum at spawn (N s)
	var ward_hit := false            # (it met a Ward: never another)

	func state_name() -> String:
		return SolidPieces.STATE_NAMES[state]


var pieces: Array = []               # Piece, in spawn order
var spent: Array = []                # the last pieces gone (sweep.spent_keep: tests and probes read what a cast did)
var _next := 0
var _cap := {}                       # cast -> momentum left for its blows (N s)
var _pending := {}                   # "cast|fighter id" -> {f, part, at, dir, J, ev, n}
var _tick := 0
var _q := PhysicsShapeQueryParameters3D.new()
var _sphere := SphereShape3D.new()
var _ray := PhysicsRayQueryParameters3D.new()
var _none: Array[RID] = []
var blows: Array = []                # (tests, probes) every blow sent: {cast, fighter, part, J, tick, pieces}
var _brk := {}                       # "cast|breakable id" -> {b, jv, at, J}: a cast's blows on a Breakable this step (summed, H3)
var stats := {"spawned": 0, "contacts": 0, "body": 0, "lodge": 0, "snap": 0, "glance": 0, "deflect": 0, "shatter": 0, "splash": 0, "fell_out": 0, "evicted": 0, "through": 0, "out_knock": 0, "out_voxels": 0, "out_part": 0}


static func attach(holder: Node) -> SolidPieces:
	var s := SolidPieces.new()
	s.name = "SolidPieces"
	holder.add_child(s)
	return s


func _ready() -> void:
	current = self
	process_physics_priority = 5   # (before HitQueue's 10: a piece's blow lands in the step it struck)
	_q.shape = _sphere
	_q.collide_with_areas = false
	_q.collide_with_bodies = true
	_ray.collide_with_areas = false
	_ray.collide_with_bodies = true


func _exit_tree() -> void:
	if current == self:
		current = null


static func r(key: String) -> Variant:
	return SolidMatter.rule(key)


static func rf(key: String) -> float:
	return float(SolidMatter.rule(key))


## The layers a piece is swept against (sweep.layers: the world, bodies, the dead, rubble and props; cut-off parts lie on
## the debris layer and count too).
static func mask() -> int:
	return VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE | VoxelPart.LAYER_DEBRIS | Breakable.LAYER_RUBBLE


# ------------------------------------------------------------------------------------------------ spawning

## A cast's blows together never pass its own momentum (blow.cast_cap).
func set_cast_cap(cast: int, J: float) -> void:
	_cap[cast] = maxf(0.0, J)


## One piece. o: mat, school, form, cast, pos, vel, size_m, mass_kg; optional basis, leading, drag, g, g_after, skid_v, skid_a,
## thick_m, spin_axis, spin_every, caster (Fighter: not struck while sweep.caster_grace_s), cubes, on_contact, owner_id, kind, heat,
## wet, charge, can_sever.
func spawn(o: Dictionary) -> Piece:
	var p := Piece.new()
	p.id = _next
	_next += 1
	p.cast = int(o.get("cast", 0))
	p.school = String(o.get("school", ""))
	p.form = String(o.get("form", ""))
	p.mat = String(o.get("mat", "stone_pebble"))
	p.size_m = float(o.get("size_m", 0.05))
	p.mass_kg = float(o.get("mass_kg", 0.1))
	p.leading = String(o.get("leading", "point"))
	# (a long piece is swept by a sphere of its thickness, thick_m when given; else a share of its size)
	var thick := float(o.get("thick_m", 2.0 * p.size_m * rf("sweep.radius_k")))
	p.radius = clampf(0.5 * thick, rf("sweep.radius_min_m"), rf("sweep.radius_max_m"))
	p.pos = o.get("pos", Vector3.ZERO)
	p.prev = p.pos
	p.vel = o.get("vel", Vector3.ZERO)
	p.basis = o.get("basis", SolidPieces.basis_fwd(p.vel))
	p.prev_basis = p.basis
	p.drag = float(o.get("drag", 0.0))
	p.g = float(o.get("g", rf("fly.gravity")))
	p.g_after = float(o.get("g_after", 0.0))
	p.skid_v = float(o.get("skid_v", -1.0))
	p.skid_a = float(o.get("skid_a", 0.0))
	p.spin_axis = o.get("spin_axis", Vector3.ZERO)
	p.spin_every = float(o.get("spin_every", 0.0))
	p.caster = o.get("caster", null)
	p.cubes = o.get("cubes", [])
	if o.has("on_contact"):
		p.on_contact = o.on_contact
	p.owner_id = int(o.get("owner_id", 0))
	p.draw_fly = bool(o.get("draw_fly", true))
	var m := SolidMatter.material(p.mat)
	p.kind = String(o.get("kind", {"point": "stab", "edge": "cut", "blunt": "blunt"}.get(String(m.get("blow", "blunt")), "blunt")))
	var el: Dictionary = Grammar.element(p.school) if p.school != "" else {}
	p.heat = float(o.get("heat", el.get("heat", 0.0)))
	p.wet = float(o.get("wet", el.get("wet", 0.0)))
	p.charge = float(o.get("charge", el.get("charge", 0.0)))
	p.can_sever = bool(o.get("can_sever", form_severs(p.form)))
	p.cls = String(o.get("cls", SpellContact.class_of(p.school) if p.school != "" else "stone"))
	if p.cls == "borrow":
		p.cls = "stone"
	p.energy = bool(o.get("energy", SpellContact.is_energy(p.cls)))
	p.charge_k = float(o.get("charge_k", 1.0))
	p.count_mult = float(o.get("count_mult", 1.0))
	p.bounces = int(o.get("bounces", 0))
	p.clash = bool(o.get("clash", false))
	p.clash_r = float(o.get("clash_r", p.radius))
	p.p0 = p.mass_kg * p.vel.length()
	pieces.append(p)
	stats.spawned += 1
	return p


## May a blow of this form's matter sever (blow.sever: the form's; forms.<form>.sever in the data).
static func form_severs(form: String) -> bool:
	var fd: Dictionary = (SolidMatter.data().get("forms", {}) as Dictionary).get(form, {})
	return bool(fd.get("sever", false))


## A basis whose -Z is `fwd` (the pieces' own frame: their length along -Z, as the VFX shapes are drawn).
static func basis_fwd(fwd: Vector3) -> Basis:
	var z := -fwd.normalized() if fwd.length() > 0.0001 else Vector3.BACK
	var up := Vector3.UP if absf(z.y) < 0.98 else Vector3.FORWARD
	var x := up.cross(z).normalized()
	var y := z.cross(x).normalized()
	return Basis(x, y, z)


# ------------------------------------------------------------------------------------------------ queries (tests, probes, drawing)

## The wizards in the scene (Combat's fighters), in their order there.
static func fighters() -> Array:
	var out := []
	if Combat.current != null and is_instance_valid(Combat.current):
		for f in Combat.current.fighters:
			if f is Fighter and is_instance_valid(f):
				out.append(f)
	return out


func live() -> Array:
	return pieces.filter(func(p: Piece) -> bool: return p.state != GONE)


func lodged_on(f: Fighter) -> Array:
	return pieces.filter(func(p: Piece) -> bool: return p.state == LODGED and p.fighter == f)


func of_cast(cast: int) -> Array:
	return (spent + pieces).filter(func(p: Piece) -> bool: return p.cast == cast)


## Where a piece is now (world): a lodged one rides its part.
func world_xform(p: Piece, interpolated := false) -> Transform3D:
	if p.state == LODGED and is_instance_valid(p.part):
		var pt: Transform3D = p.part.get_global_transform_interpolated() if interpolated and p.part.is_inside_tree() else p.part.global_transform
		return pt * p.local
	if interpolated:
		var k := Engine.get_physics_interpolation_fraction()
		return Transform3D(p.basis, p.prev.lerp(p.pos, k))
	return Transform3D(p.basis, p.pos)


# ------------------------------------------------------------------------------------------------ the step

func _physics_process(dt: float) -> void:
	step(dt)


func step(dt: float) -> void:
	_tick += 1
	if not is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	var swept := {}
	for p: Piece in pieces.duplicate():   # (a contact can add pieces: a snapped rest, shards, a bolt's flakes)
		match p.state:
			FLY, LOOSE:
				# (sweep.max_per_cast_step: a cast's pieces past the budget wait a step, still where they were)
				var n := int(swept.get(p.cast, 0))
				if p.state == FLY and n >= int(r("sweep.max_per_cast_step")):
					continue
				swept[p.cast] = n + 1
				_fly(p, dt, space)
			LODGED:
				_ride(p, dt)
			REST:
				_rest(p, dt)
	_flush()
	_flush_breakables()
	if _tick % 60 == 0:
		_tidy()


func _fly(p: Piece, dt: float, space: PhysicsDirectSpaceState3D) -> void:
	p.prev = p.pos
	p.prev_basis = p.basis
	p.age += dt
	if p.pos.y < rf("fly.lost_below_m"):
		p.state = GONE   # (out of the world)
		return
	if p.energy and p.state == FLY and p.age > SpellContact.t("miss_life_s"):
		# (energy that met nothing: it fades by its class where it is, never plays an impact in empty air: spell_physics 2.4)
		p.state = GONE
		p.outcome = "faded"
		return
	if p.state == FLY and p.age > rf("fly.life_max_s"):
		p.state = LOOSE   # (spent: it touched nothing and falls)
	if p.fade_s > 0.0:
		_fade(p, dt)
		if p.state == GONE:
			return
	if p.age < p.g_after:
		if p.drag > 0.0:
			p.vel *= exp(-p.drag * dt)
	elif not p.ground:
		p.vel.y -= p.g * dt
	if p.ground:
		_skid(p, dt, space)
	if p.spin_every > 0.0 and p.state == FLY and p.spin_axis != Vector3.ZERO:
		var k0 := int(floorf((p.age - dt) / p.spin_every))
		var k1 := int(floorf(p.age / p.spin_every))
		if k1 != k0:
			p.basis = Basis(p.spin_axis.normalized(), -PI * 0.5 * float(k1 - k0)) * p.basis
	var motion := p.vel * dt
	if motion.length() < 1e-6:
		return
	var hit := sweep(space, p, motion)
	if hit.is_empty():
		p.pos += motion
		return
	p.pos += motion * float(hit.safe)
	_contact(p, hit, dt)


## The first thing `p` meets moving `motion` from where it is: {} or {safe (0..1 of the motion), collider, normal, point}.
## A sphere of the piece's own radius (sweep.radius_*) cast along the motion; the caster's own body is not met while
## sweep.caster_grace_s (the wand is in his hand).
func sweep(space: PhysicsDirectSpaceState3D, p: Piece, motion: Vector3) -> Dictionary:
	_sphere.radius = p.radius
	_q.transform = Transform3D(Basis.IDENTITY, p.pos)
	_q.motion = motion
	_q.collision_mask = mask()
	var ex: Array[RID] = []
	if p.caster != null and is_instance_valid(p.caster) and p.age < rf("sweep.caster_grace_s"):
		for cp: VoxelPart in p.caster.parts:
			if is_instance_valid(cp):
				ex.append(cp.get_rid())
	_q.exclude = ex
	var cm := space.cast_motion(_q)
	if cm.is_empty() or float(cm[1]) >= 1.0:
		return {}
	var safe := float(cm[0])
	var unsafe := float(cm[1])
	_q.transform = Transform3D(Basis.IDENTITY, p.pos + motion * unsafe)
	var info := space.get_rest_info(_q)
	if info.is_empty():
		# (the rest query missed by a hair: the ray along the motion finds the face)
		_ray.from = p.pos
		_ray.to = p.pos + motion * minf(1.0, unsafe + 0.05) + motion.normalized() * p.radius
		_ray.collision_mask = mask()
		_ray.exclude = ex
		var rh := space.intersect_ray(_ray)
		if rh.is_empty():
			return {}
		return {"safe": safe, "collider": rh.collider, "normal": rh.normal, "point": rh.position}
	return {"safe": safe, "collider": instance_from_id(int(info.collider_id)), "normal": info.normal, "point": info.point}


# ------------------------------------------------------------------------------------------------ contact

func _contact(p: Piece, hit: Dictionary, dt: float) -> void:
	var col: Object = hit.collider
	var n: Vector3 = (hit.normal as Vector3).normalized() if (hit.normal as Vector3).length() > 0.001 else -p.vel.normalized()
	var at: Vector3 = hit.point
	p.contacts += 1
	stats.contacts += 1
	if p.hit_age < 0.0:
		p.hit_age = p.age
	var part := col as VoxelPart
	var body := part != null and part.fighter is Fighter and is_instance_valid(part.fighter)
	var pv := Vector3.ZERO
	var M := INF   # (the struck thing's mass in the law: a wizard's part, a wall, a Breakable are immovable for it, C3)
	if col is RigidBody3D:
		var rb := col as RigidBody3D
		pv = rb.linear_velocity + rb.angular_velocity.cross(at - rb.global_position)
		if not body or part.severed:
			M = rb.mass
	# EVERY SPELL IS PHYSICAL (docs/tech/spell_physics.md 3): the ONE contact law gives the blow's vector and what is left of
	# the spell. On a wizard the normal is his part's smooth stand-in's (C5), never the box face.
	var ln := n
	if body:
		ln = SpellPhysics.part_normal(part, at).n
		if body and not part.severed and not p.ward_hit and SpellPhysics.warded(part.fighter as Fighter, p):
			SpellPhysics.ward_contact(self, p, part.fighter as Fighter, at, hit)
			return
	var law := SpellContact.resolve(p.cls, SpellPhysics.surface_of(col), p.mass_kg, p.vel, pv, ln, M,
		SpellPhysics.action_target(self, p, part.fighter if body else null, at) != null, p.count_mult)
	if col is Breakable and law.ok:
		add_breakable(p, col as Breakable, at, law.J)
	if p.energy:
		SpellPhysics.energy_contact(self, p, col, part if body else null, at, ln, law)
		return
	var vrel := p.vel - pv
	var speed := vrel.length()
	if speed < 1e-4:
		speed = 1e-4
	var dir := vrel / speed
	var ang := rad_to_deg(acos(clampf(dir.dot(-n), -1.0, 1.0)))
	var thick := part_thickness(part, dir) if body else 1.0
	var res := SolidMatter.resolve(p.mat, p.size_m, p.mass_kg, speed, ang, p.leading, "body" if body else "world", -1.0, thick, p.form)
	var kind := String(res.get("kind", "deflect"))
	var first := p.hits == 0   # (its one blow: in flight, or skidding into him after it landed)
	var J := 0.0
	var jdir := law.J.normalized() if law.ok and law.J.length() > 1e-6 else dir
	if body:
		stats.body += 1
		if first:
			J = law.J.length() if law.ok else p.mass_kg * speed * float(res.get("blow_k", 1.0))
			_blow(p, part.fighter as Fighter, part, at, jdir, J, speed)
			p.hits += 1
		elif kind in ["lodge", "snap", "shatter"]:
			kind = "deflect"   # (loose matter that meets him again only falls off him: one blow per piece)
	elif col is RigidBody3D and not (col is VoxelPart):
		# A prop: the piece's momentum pushes it (its own Breakable damage is the prop's affair).
		var rb2 := col as RigidBody3D
		J = law.J.length() if law.ok else p.mass_kg * speed * float(res.get("blow_k", 1.0))
		rb2.sleeping = false
		rb2.apply_impulse(jdir * J, at - rb2.global_position)
	var floor_hit := not body and n.y > 0.7
	if (body and first) or p.outcome == "":
		p.outcome = kind
		if body and first and stats.has(kind):
			stats[kind] += 1
	# (after its contact it is loose matter: it falls, whatever carried it before)
	p.g = maxf(p.g, rf("fly.gravity"))
	p.g_after = 0.0
	p.drag = 0.0
	var info := {"kind": kind, "at": at, "normal": n, "body": body, "part": part if body else null, "fighter": part.fighter if body else null,
		"J": J, "first": p.contacts == 1, "floor": floor_hit, "speed": speed, "dir": dir, "collider": col}
	SpellPhysics.note_contact(self, p, info, law)
	match kind:
		"lodge", "snap":
			_lodge(p, part, at, dir, res)
		"splash":
			_splash(p, part if body else null, at)
		"shatter":
			_shatter(p, at, n, speed, res, law.axis if law.ok and law.kind != "stop" and law.kind != "crown" else n)
		"glance":
			p.state = LOOSE
			if law.ok:
				p.vel = law.v_out   # (it leaves along the mirror, slowed by what it gave: the law)
			else:
				var vt := vrel - n * vrel.dot(n)
				p.vel = vt * rf("loose.glance_keep") + pv
			p.pos = at + n * (p.radius + 0.002)
		_:
			_deflect(p, at, n, vrel, pv, speed, res, floor_hit, law)
	if p.on_contact.is_valid():
		p.on_contact.call(p, info)
	contacted.emit(p, info)


## How thick `part` is along `dir` through its middle (its box: the far side is never reached, lodge.part_depth_share).
static func part_thickness(part: VoxelPart, dir: Vector3) -> float:
	if part == null:
		return 1.0
	var d := part.global_basis.inverse() * dir
	var h := part.half_ext
	var t := INF
	for i in 3:
		if absf(d[i]) > 1e-4:
			t = minf(t, h[i] / absf(d[i]))
	return 2.0 * t if t < INF else 2.0 * h.x


func _deflect(p: Piece, at: Vector3, n: Vector3, vrel: Vector3, pv: Vector3, speed: float, res: Dictionary, floor_hit: bool, law: SpellContact.Result = null) -> void:
	var m := SolidMatter.material(p.mat)
	var dd: Dictionary = m.get("deflect", {})
	var rest := float(res.get("restitution", dd.get("restitution", 0.2)))
	var fr := float(res.get("friction", dd.get("friction", 0.5)))
	var vn := vrel.dot(n)
	var vt := vrel - n * vn
	var out := vt * (1.0 - fr) - n * vn * rest
	if floor_hit and p.skid_v >= 0.0 and p.state == FLY:
		# (a slammed chunk skids on along the floor: bible 4.2's earth; what it keeps is the plan's skid)
		var h := Vector3(vrel.x, 0.0, vrel.z)
		out = h.normalized() * minf(h.length(), p.skid_v) + Vector3.UP * (-vn * rest)
	elif not floor_hit:
		# (against a body or a wall: the law's remainder, mirrored over the struck surface and slowed by what it gave; a blunt
		# chunk keeps at most deflect.stop_share of its speed, and drops)
		if law != null and law.ok:
			out = law.w_out
		var cap := minf(rf("deflect.stop_share") * speed, rf("deflect.stop_max_mps"))
		if out.length() > cap:
			out = out.normalized() * cap
	p.vel = out + pv
	p.pos = at + n * (p.radius + 0.002)
	p.state = LOOSE
	if floor_hit and absf(p.vel.y) < rf("loose.ground_vy"):
		p.ground = true
		p.vel.y = 0.0


func _skid(p: Piece, dt: float, space: PhysicsDirectSpaceState3D) -> void:
	# On the floor: no fall, friction slows it to rest; it leaves the floor where the floor ends.
	_ray.from = p.pos
	_ray.to = p.pos + Vector3.DOWN * (p.radius + rf("loose.ground_probe_m"))
	_ray.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
	_ray.exclude = _none
	if space.intersect_ray(_ray).is_empty():
		p.ground = false
		return
	var m := SolidMatter.material(p.mat)
	var a := p.skid_a if p.skid_a > 0.0 else float((m.get("deflect", {}) as Dictionary).get("friction", 0.5)) * rf("fly.gravity")
	var h := Vector3(p.vel.x, 0.0, p.vel.z)
	var hs := maxf(0.0, h.length() - a * dt)
	p.vel = h.normalized() * hs if h.length() > 1e-5 else Vector3.ZERO
	if hs < rf("loose.rest_mps"):
		p.vel = Vector3.ZERO
		p.state = REST
		p.rest_t = 0.0


func _rest(p: Piece, dt: float) -> void:
	p.prev = p.pos
	p.prev_basis = p.basis
	p.age += dt
	p.rest_t += dt
	var m := SolidMatter.material(p.mat)
	var keep := rf("loose.rest_keep_s")
	var dd: Dictionary = m.get("deflect", {})
	if dd.has("melt_s"):
		keep = float(dd.melt_s)
	elif (m.get("lodge", {}) as Dictionary).get("stay", {}).get("mode", "") == "timed":
		keep = float(((m.lodge as Dictionary).stay as Dictionary).s[0])
	if p.rest_t > keep and p.fade_s <= 0.0:
		p.fade_s = 1.0 / rf("loose.fade_s")
	if p.fade_s > 0.0:
		_fade(p, dt)


func _fade(p: Piece, dt: float) -> void:
	p.fade = maxf(0.0, p.fade - p.fade_s * dt)
	if p.fade <= 0.0:
		p.state = GONE


# ------------------------------------------------------------------------------------------------ the blow

func _blow(p: Piece, f: Fighter, part: VoxelPart, at: Vector3, dir: Vector3, J: float, speed := -1.0) -> void:
	var key := "%d|%d" % [p.cast, f.get_instance_id()]
	var e: Dictionary = _pending.get(key, {})
	if e.is_empty():
		e = {"f": f, "part": part, "at": at, "dir": dir, "J": 0.0, "best": -1.0, "p": p, "n": 0, "speed": 1.0, "jv": Vector3.ZERO}
		_pending[key] = e
	e.J = float(e.J) + J
	e.jv = (e.jv as Vector3) + dir.normalized() * J   # (the law's impulse vectors of the cast's pieces this step: H3, H6)
	e.n = int(e.n) + 1
	if J > float(e.best):
		e.best = J
		e.part = part
		e.at = at
		e.dir = dir
		e.p = p
		e.speed = speed if speed > 0.0 else J / maxf(p.mass_kg, 1e-4)


## The step's blows: one per cast per wizard (blow.merge_frame), at its strongest piece's point, capped at what is left of
## the cast's momentum (blow.cast_cap), through HitQueue.
func _flush() -> void:
	if _pending.is_empty():
		return
	var keys := _pending.keys()
	keys.sort()
	for key: String in keys:
		var e: Dictionary = _pending[key]
		var p: Piece = e.p
		var J := float(e.J)
		if _cap.has(p.cast):
			J = minf(J, float(_cap[p.cast]))
			_cap[p.cast] = float(_cap[p.cast]) - J
		var f: Fighter = e.f
		var part: VoxelPart = e.part
		if not is_instance_valid(f) or not is_instance_valid(part):
			continue
		var ev := HitEvent.new()
		ev.kind = p.kind
		ev.school = p.school
		ev.spell_name = p.form
		ev.point = e.at
		var jv: Vector3 = e.jv
		var way: Vector3 = jv.normalized() if jv.length() > 1e-6 else (e.dir as Vector3)
		ev.normal = -way
		var speed := maxf(float(e.speed), 1.0)
		ev.velocity = way * speed   # (the blow and its chips follow the law's impulse: spell_physics 2.3)
		ev.mass_kg = J / speed
		ev.heat = p.heat
		ev.wet = p.wet
		ev.charge_e = p.charge
		ev.can_sever = p.can_sever
		ev.part = String(part.part_name)
		ev.time = float(_tick) / float(Engine.physics_ticks_per_second)
		if J > 0.0 or p.wet > 0.0 or p.heat != 0.0:
			if HitQueue.current != null and is_instance_valid(HitQueue.current):
				HitQueue.current.push(ev, f, part, J, e.at, p.cast, way)
			else:
				SpellHits.apply(ev, f, part, J, e.at, p.can_sever, way)
		blows.append({"cast": p.cast, "fighter": f, "part": String(part.part_name), "J": J, "tick": _tick, "pieces": int(e.n), "at": e.at, "way": way, "school": p.school})
	_pending.clear()


## A contact on a Breakable: summed as a vector per (cast, Breakable) per physics step, then ONE Breakable.struck (H3: split
## into pieces or rays a blow would fall under J_MIN or lose its square). The blow lands on what it touched and nothing else.
func add_breakable(p: Piece, b: Breakable, at: Vector3, J: Vector3) -> void:
	if b == null or not is_instance_valid(b) or b.broken:
		return
	var key := "%d|%d" % [p.cast, b.get_instance_id()]
	var e: Dictionary = _brk.get(key, {})
	if e.is_empty():
		e = {"b": b, "jv": Vector3.ZERO, "at": at, "best": 0.0, "cast": p.cast}
		_brk[key] = e
	e.jv = (e.jv as Vector3) + J
	if J.length() > float(e.best):
		e.best = J.length()
		e.at = at


func _flush_breakables() -> void:
	if _brk.is_empty():
		return
	var keys := _brk.keys()
	keys.sort()
	for key: String in keys:
		var e: Dictionary = _brk[key]
		var b: Breakable = e.b
		if not is_instance_valid(b) or b.broken:
			continue
		var jv: Vector3 = e.jv
		if _cap.has(int(e.cast)):
			var J := minf(jv.length(), float(_cap[int(e.cast)]))
			_cap[int(e.cast)] = float(_cap[int(e.cast)]) - J
			jv = jv.normalized() * J if jv.length() > 1e-6 else jv
		b.struck(e.at, jv.length(), jv.normalized() if jv.length() > 1e-6 else Vector3.DOWN)
		stats["breakable"] = int(stats.get("breakable", 0)) + 1
	_brk.clear()


# ------------------------------------------------------------------------------------------------ lodged

func _lodge(p: Piece, part: VoxelPart, at: Vector3, dir: Vector3, res: Dictionary) -> void:
	var tip := float(res.get("tip_m", p.size_m))
	p.depth = float(res.get("depth_m", 0.0))
	if String(res.kind) == "snap":
		# The tip stays in him, the rest of it breaks off and falls (its own piece, already spent: no blow).
		var rest_len := maxf(p.size_m - tip, 0.0)
		if rest_len > 0.005:
			var q := spawn({"mat": p.mat, "school": p.school, "form": p.form, "cast": p.cast, "size_m": rest_len,
				"mass_kg": p.mass_kg * rest_len / p.size_m, "pos": at - dir * (tip - p.depth + rest_len * 0.5 + p.radius),
				"vel": dir * rf("lodge.snap_fall_mps") + Vector3.UP * 0.0, "basis": p.basis, "cubes": p.cubes, "leading": p.leading})
			q.hits = 1
			q.hit_age = 0.0
			q.state = LOOSE
			# (its drawing: the original's from the break back; the piece's own z runs tail +S/2 .. point -S/2)
			q.cut = Vector2(-p.size_m * 0.5 + tip, p.size_m * 0.5)
			q.shift_z = -tip * 0.5
			q.outcome = "snapped_off"
			q.caster = p.caster
		p.cut = Vector2(-p.size_m * 0.5, -p.size_m * 0.5 + tip)
		p.shift_z = (p.size_m - tip) * 0.5
		p.mass_kg *= tip / p.size_m
		p.size_m = tip
	# Its tip `depth` in, along its travel; its middle half its length back from there.
	var centre := at + dir * p.depth - dir * (tip * 0.5)
	p.basis = basis_fwd(dir)
	p.pos = centre
	p.prev = centre
	p.prev_basis = p.basis
	p.local = part.global_transform.affine_inverse() * Transform3D(p.basis, centre)
	p.part = part
	p.fighter = part.fighter as Fighter
	p.state = LODGED
	p.vel = Vector3.ZERO
	p.lodge_tick = _tick
	p.lodge_age = 0.0
	p.last_pv = part.linear_velocity
	var stay: Dictionary = ((SolidMatter.material(p.mat).get("lodge", {}) as Dictionary).get("stay", {}))
	match String(stay.get("mode", "knock")):
		"timed":
			var s: Array = stay.s
			p.out_at = clampf(float(stay.get("s_per_cm", 0.0)) * tip * 100.0, float(s[0]), float(s[1]))
		_:
			p.hold_dv = float(stay.get("hold_dv", rf("lodge.knock_dv_default")))
	_limits(p)


## lodge.max_per_part / max_per_wizard: the part (or the wizard) full, the oldest piece on it falls out (lodge tick, then id).
func _limits(p: Piece) -> void:
	var on_f := lodged_on(p.fighter)
	var group := part_group(String(p.part.part_name))
	var per: Dictionary = r("lodge.max_per_part")
	var cap_part := int(per.get(group, 3))
	var on_part := on_f.filter(func(x: Piece) -> bool: return x.part == p.part)
	var oldest := func(list: Array) -> Piece:
		list.sort_custom(func(a: Piece, b: Piece) -> bool: return a.lodge_tick < b.lodge_tick or (a.lodge_tick == b.lodge_tick and a.id < b.id))
		return list[0]
	while on_part.size() > cap_part:
		var o: Piece = oldest.call(on_part)
		_fall_out(o, false)
		stats.evicted += 1
		on_part.erase(o)
		on_f.erase(o)
	while on_f.size() > int(r("lodge.max_per_wizard")):
		var o2: Piece = oldest.call(on_f)
		_fall_out(o2, false)
		stats.evicted += 1
		on_f.erase(o2)


## The group of lodge.max_per_part a part's name is in.
static func part_group(nm: String) -> String:
	for pre: String in ["head", "neck", "upperArm", "forearm", "hand", "thigh", "shin", "foot"]:
		if nm.begins_with(pre):
			return {"upperArm": "upper_arm"}.get(pre, pre)
	return "trunk"


## A lodged piece rides its part; it leaves on a hard knock (its hold_dv, after lodge.knock_grace_s), when it melts or works
## out (its timed stay), when the voxels it sits in are gone, or when the part is.
func _ride(p: Piece, dt: float) -> void:
	p.age += dt
	p.lodge_age += dt
	if p.part == null or not is_instance_valid(p.part) or not p.part.is_inside_tree() or p.part.missing:
		stats.out_part += 1
		_fall_out(p, true)
		return
	if p.part.severed and not p.cut_off:
		p.cut_off = true
		p.lodge_age = 0.0   # (lodge.severed: it goes with the part; the part falling clear of him is no knock)
	var x := world_xform(p)
	p.prev = p.pos
	p.prev_basis = p.basis
	p.pos = x.origin
	p.basis = x.basis.orthonormalized()
	var pv := p.part.linear_velocity
	var dv := (pv - p.last_pv).length()
	p.last_pv = pv
	if p.lodge_age > rf("lodge.knock_grace_s") and dv > p.hold_dv:
		stats.out_knock += 1
		_fall_out(p, true)
		return
	if p.lodge_age >= p.out_at and p.fade_s <= 0.0:
		p.fade_s = 1.0 / rf("lodge.melt_out_s")
		if p.wet <= 0.0 and Matter.current != null and SolidMatter.material(p.mat).get("lodge", {}).get("out", "") == "wet_mark":
			Matter.current.wet_part(p.part, rf("lodge.melt_wet"))
	if p.fade_s > 0.0:
		_fade(p, dt)
		return
	if p.lodge_age > rf("lodge.knock_grace_s") and (_tick + p.id) % int(r("lodge.voxel_check_steps")) == 0:
		# (the flesh round its hole, after its own blow made the hole: when that is all gone too, nothing holds it)
		var hole: Vector3 = p.local * (Vector3.FORWARD * (p.size_m * 0.5 - p.depth))
		var near := p.part.voxels_within(hole, p.depth + rf("lodge.voxel_check_m"), 1).size()
		if p.vox0 < 0:
			p.vox0 = near
		elif p.vox0 > 0 and near == 0:
			stats.out_voxels += 1
			_fall_out(p, true)


func _fall_out(p: Piece, counted: bool) -> void:
	var x := world_xform(p)
	var pv := p.part.linear_velocity if p.part != null and is_instance_valid(p.part) else Vector3.ZERO
	p.state = LOOSE
	p.ground = false
	p.pos = x.origin
	p.prev = p.pos
	p.basis = x.basis.orthonormalized()
	p.prev_basis = p.basis
	p.vel = pv
	p.part = null
	p.out_at = INF
	_lift_out(p)
	if counted:
		stats.fell_out += 1


## A piece let go inside the floor (its part lay on it) is put on top of it first: loose matter never starts in the world.
func _lift_out(p: Piece) -> void:
	if not is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	_ray.from = p.pos + Vector3.UP * rf("loose.lift_probe_m")
	_ray.to = p.pos + Vector3.DOWN * p.radius
	_ray.collision_mask = VoxelPart.LAYER_WORLD
	_ray.exclude = _none
	var h := space.intersect_ray(_ray)
	if not h.is_empty() and (h.position as Vector3).y > p.pos.y - p.radius:
		p.pos.y = (h.position as Vector3).y + p.radius + 0.002
		p.prev = p.pos


# ------------------------------------------------------------------------------------------------ fluids, shatter

func _splash(p: Piece, part: VoxelPart, _at: Vector3) -> void:
	p.state = GONE
	p.fade = 0.0
	if part == null or Matter.current == null or p.wet <= 0.0:
		return
	# (the struck part soaks through SpellHits' element side; its neighbours take a share: splash.part_share x neighbour_share)
	var share := rf("splash.part_share") * rf("splash.neighbour_share") * p.wet
	var near: Array = part.child_parts.duplicate()
	if part.parent_part != null:
		near.append(part.parent_part)
	for q: VoxelPart in near:
		if is_instance_valid(q) and not q.severed:
			Matter.current.wet_part(q, share)


func _shatter(p: Piece, at: Vector3, n: Vector3, speed: float, res: Dictionary, axis := Vector3.ZERO) -> void:
	p.state = GONE
	p.fade = 0.0
	var pr: Array = res.get("pieces", [2, 3])
	var k := int(pr[0]) + (p.id % maxi(1, int(pr[1]) - int(pr[0]) + 1))
	var into := String(res.get("into", p.mat))
	var s := p.size_m / pow(float(k), 1.0 / 3.0)
	var v := rf("deflect.stop_share") * speed
	for i in k:
		var a := TAU * float(i) / float(k) + float(p.id) * 0.7
		# (the fan opens round the MIRROR of its travel over the struck surface, not the normal: spell_physics 3.3)
		var ax := axis if axis.length() > 0.5 else n
		var side := ax.cross(Vector3.UP)
		if side.length() < 0.1:
			side = ax.cross(Vector3.RIGHT)
		side = side.normalized()
		var up := side.cross(ax).normalized()
		var d := (ax * 0.6 + side * cos(a) + up * sin(a)).normalized()
		if d.dot(n) < 0.05:
			d = (d - n * (2.0 * d.dot(n) - 0.1)).normalized()
		var q := spawn({"mat": into, "school": p.school, "form": p.form, "cast": p.cast, "size_m": s, "mass_kg": p.mass_kg / float(k),
			"pos": at + n * (p.radius + 0.01) + d * 0.02, "vel": d * v, "cubes": p.cubes, "leading": p.leading})
		q.hits = 1
		q.hit_age = 0.0
		q.state = LOOSE
		q.draw_s = s / maxf(p.size_m, 0.001)
		q.outcome = "shard"
		q.caster = p.caster


# ------------------------------------------------------------------------------------------------ housekeeping

## The gone are forgotten; loose pieces past deflect.loose_cap: the oldest at rest fade first.
func _tidy() -> void:
	spent.append_array(pieces.filter(func(p: Piece) -> bool: return p.state == GONE))
	if spent.size() > int(r("sweep.spent_keep")):
		spent = spent.slice(spent.size() - int(r("sweep.spent_keep")))
	pieces = pieces.filter(func(p: Piece) -> bool: return p.state != GONE)
	var loose := pieces.filter(func(p: Piece) -> bool: return p.state == REST and p.fade_s <= 0.0)
	var over := loose.size() - int(r("deflect.loose_cap"))
	for i in maxi(0, over):
		(loose[i] as Piece).fade_s = 1.0 / rf("loose.fade_s")


## Everything cleared at once (a scene reset).
func clear() -> void:
	pieces.clear()
	spent.clear()
	_pending.clear()
	_cap.clear()
	_brk.clear()
