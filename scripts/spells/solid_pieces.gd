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
## The piece is solid over all of its drawn self: it is swept as the box its cubes fill (a long shard's point meets a body
## before its middle does), and every step it first asks whether it already overlaps something (a body that moved into it,
## a wizard who fell on it, a piece let go inside a part): that is its contact this step, and it is put back outside along
## the contact's normal. (A cast that starts inside a shape sees nothing: Jolt's cast_motion is [1, 1] there.) Rubble at
## rest near a wizard is asked too, so his body never covers it. Loose matter let go from a lodge leaves from outside him.
## A piece never makes a second blow: after its one contact it is loose matter that still never passes through anything.
## Pieces are not physics bodies (no Jolt cost); they are drawn by SolidDraw (scripts/ordan/vfx/solid_draw.gd). Every
## number: data/solid_matter.json (rules.* and materials.*).
## One per courtyard / lab (attach); SpellFx and BurstFx spawn into SolidPieces.current.

signal contacted(p: Piece, info: Dictionary)   # each contact: {kind, at, normal, body (bool), part, fighter, J, first, floor}

enum {FLY, LODGED, LOOSE, REST, GONE, WAIT_WARD}

const STATE_NAMES := ["fly", "lodged", "loose", "rest", "gone", "wait_ward"]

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
	var half := Vector3.ZERO         # its drawn box (own frame, half extents; ZERO: a sphere of `radius`): what is solid of it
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
	var spent_axis := Vector3.ZERO    # horizontal travel spent by a deflection on a body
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
	var ward_f := 0                  # (whose Ward it met: it never strikes him after, whatever overlap test meets him next)

	func state_name() -> String:
		return SolidPieces.STATE_NAMES[state]

	func in_flight() -> bool:   # (SpellFx reads this through an untyped piece: SolidLink)
		return state == FLY or state == WAIT_WARD


# Optional local mark channel. Resolve it on the merged, capped blow, after
# Ward interception and before the single hit is delivered at its own point.
var mark_boost: Callable
var ward_window: Callable             # Optional host-only contact grace, in physics ticks.
var prop_grip: Callable               # Social rooms, host only (PartyHeave.grip): this Bolt takes hold of that prop: no blow.
var _waiting := {}                    # piece id -> the original, as yet uncommitted body contact
var blade_walls: Array[Node] = []     # the live curtains of this courtyard only
var pieces: Array = []               # Piece, in spawn order
var spent: Array = []                # the last pieces gone (sweep.spent_keep: tests and probes read what a cast did)
var _next := 0
var _cap := {}                       # cast -> momentum left for its blows (N s)
var _spells := {}                    # cast -> its spell's one record over all its blows' HitEvents (SpellHits.spell_state)
var _pending := {}                   # "cast|fighter id" -> {f, part, at, dir, J, ev, n}
var _tick := 0
var _q := PhysicsShapeQueryParameters3D.new()
var _sphere := SphereShape3D.new()
var _box := BoxShape3D.new()
var _q2 := PhysicsShapeQueryParameters3D.new()
var _ahead_sphere := SphereShape3D.new()
var _ray := PhysicsRayQueryParameters3D.new()
var _pq := PhysicsPointQueryParameters3D.new()
var _none: Array[RID] = []
var _hit_now := {}                   # the contact being resolved (an overlap is pushed out, a swept one set on its face)
var blows: Array = []                # (tests, probes) every blow sent: {cast, fighter, part, J, tick, pieces}
var _brk := {}                       # "cast|breakable id" -> {b, jv, at, J}: a cast's blows on a Breakable this step (summed, H3)
var stats := {"spawned": 0, "contacts": 0, "body": 0, "lodge": 0, "snap": 0, "glance": 0, "deflect": 0, "shatter": 0, "splash": 0, "fell_out": 0, "evicted": 0, "through": 0, "out_knock": 0, "out_voxels": 0, "out_part": 0, "overlap": 0, "pushed_out": 0, "rest_nudged": 0, "air_lodge": 0, "ground": 0, "crushed": 0}


static func attach(holder: Node) -> SolidPieces:
	var s := SolidPieces.new()
	s.name = "SolidPieces"
	holder.add_child(s)
	return s


func _ready() -> void:
	current = self
	SolidLink.current = self   # (the spell effects reach the sweep through SolidLink: no compile tie to it)
	process_physics_priority = 5   # (before HitQueue's 10: a piece's blow lands in the step it struck)
	_q.shape = _sphere
	_q.collide_with_areas = false
	_q.collide_with_bodies = true
	_q2.shape = _ahead_sphere
	_q2.collide_with_areas = false
	_q2.collide_with_bodies = true
	_ray.collide_with_areas = false
	_ray.collide_with_bodies = true


func _exit_tree() -> void:
	if current == self:
		current = null
	if SolidLink.current == self:
		SolidLink.current = null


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
	fit(p)
	pieces.append(p)
	stats.spawned += 1
	return p


## Save the point in limb space while this exact paid contact waits in the queue.
func after_strike(h: HitEvent, part: VoxelPart, o: Dictionary) -> void:
	if not is_instance_valid(h) or not is_instance_valid(part) or not part.is_inside_tree():
		return
	var f: Fighter = part.fighter
	var caster: Fighter = o.get("caster")
	if not _shard_target(caster, h.caster_id, f, part):
		return
	var court := get_parent() as Courtyard
	var receipt := {"part":part.get_instance_id(), "target":f.get_instance_id(), "slot":f.slot,
		"caster":h.caster_id, "point":part.to_local(h.point), "piece":o.duplicate(),
		"way":part.global_basis.inverse() * h.velocity.normalized()}
	court.hits.on_strike(h, f, part, o.cast, _spent_landed.bind(receipt))


func _shard_target(caster: Fighter, slot: int, f: Fighter, part: VoxelPart) -> bool:
	var court := get_parent() as Courtyard
	if court == null or not is_instance_valid(caster) or not is_instance_valid(f) or f is Creature:
		return false
	if caster == f or caster.slot != slot or f.untouchable or SpellHits.teammate(slot, f):
		return false
	for actor: Fighter in [caster, f]:
		if actor.slot < 0 or actor.slot >= court.wizards.size() or not actor.is_inside_tree():
			return false
		var wizard: Wizard = court.wizards[actor.slot]
		if not is_instance_valid(wizard) or wizard.f != actor:
			return false
	return part.fighter == f and not part.stone and not part.missing and not part.severed


func _spent_landed(h: HitEvent, f: Fighter, part: VoxelPart, res: Dictionary, receipt: Dictionary) -> void:
	if res.get("injured_part", 0) != receipt.part or res.get("blocked", false) or res.get("stopped", false):
		return
	if not is_instance_valid(f) or not is_instance_valid(part) or not part.is_inside_tree():
		return
	if res.get("clot", false) or res.get("cocoon", false) or res.get("cloth_only", false) or not is_instance_valid(receipt.piece.caster):
		return
	if receipt.target != f.get_instance_id() or receipt.slot != f.slot or receipt.part != part.get_instance_id():
		return
	if h.caster_id != receipt.caster or not _shard_target(receipt.piece.caster, h.caster_id, f, part):
		return
	embed_spent(receipt.piece, part, part.to_global(receipt.point), part.global_basis * (receipt.way as Vector3))


## Enter the ordinary lodge / ride / knock-out cycle without ever entering
## FLY or emitting a second contact. A collider corner or an empty wound
## cannot hold a tip. Decorative debris never reaches this path.
func embed_spent(o: Dictionary, part: VoxelPart, at: Vector3, direction: Vector3) -> Piece:
	if not is_instance_valid(part) or part.missing or part.severed or not part.is_inside_tree():
		return null
	var caster: Fighter = o.get("caster")
	if not is_instance_valid(caster) or not _shard_target(caster, caster.slot, part.fighter, part):
		return null
	if not at.is_finite() or not direction.is_finite() or direction.is_zero_approx():
		return null
	var dir := direction.normalized()
	var probe := Piece.new()
	probe.size_m = float(o.size_m)
	var res := {"kind":"lodge"}
	if not flesh_at(part, at, dir, sunk_depth(probe, part, dir, res)):
		return null
	var p := spawn(o.merged({"energy":false, "heat":0.0, "wet":0.0, "charge":0.0, "can_sever":false,
		"bounces":0, "clash":false, "on_contact":Callable(), "vel":Vector3.ZERO, "pos":at, "basis":basis_fwd(dir)}, true))
	p.contacts = 1
	p.hits = 1
	p.hit_age = 0.0
	p.outcome = "lodge"
	_lodge(p, part, at, dir, res)
	p.vox0 = 1
	stats.lodge += 1
	return p


## May a blow of this form's matter sever (blow.sever: the form's; forms.<form>.sever in the data).
static func form_severs(form: String) -> bool:
	var fd: Dictionary = (SolidMatter.data().get("forms", {}) as Dictionary).get(form, {})
	return bool(fd.get("sever", false))


## The box a piece's drawing fills (own frame, half extents), as it is drawn now (its cut and shift, its draw scale): what
## of it is solid. A piece with no cubes is a sphere of its radius. Never thinner than sweep.radius_min_m.
static func fit(p: Piece) -> void:
	if p.cubes.is_empty():
		p.half = Vector3.ZERO
		return
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for c: Array in p.cubes:
		var lp: Vector3 = c[0]
		if lp.z < p.cut.x or lp.z > p.cut.y:
			continue
		lp.z += p.shift_z
		var h := float(c[1]) * 0.5
		lo = lo.min(lp - Vector3.ONE * h)
		hi = hi.max(lp + Vector3.ONE * h)
	if lo.x == INF:
		p.half = Vector3.ZERO
		return
	# (the box round its middle: the pieces' places are their middles)
	var m := rf("sweep.radius_min_m")
	var hh := Vector3(maxf(absf(lo.x), absf(hi.x)), maxf(absf(lo.y), absf(hi.y)), maxf(absf(lo.z), absf(hi.z))) * p.draw_s
	p.half = hh.max(Vector3.ONE * m)


## How far a piece reaches from its middle along world direction `n` (its box's support; a sphere's radius).
static func reach(p: Piece, n: Vector3) -> float:
	if p.half == Vector3.ZERO:
		return p.radius
	var b := p.basis.orthonormalized()
	return absf(n.dot(b.x)) * p.half.x + absf(n.dot(b.y)) * p.half.y + absf(n.dot(b.z)) * p.half.z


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
			if is_instance_valid(f) and f is Fighter:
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
		# A respawn removes the old body before Godot frees it. Its node can
		# still be valid, but only the last sampled world pose is meaningful.
		if not p.part.is_inside_tree():
			return Transform3D(p.basis, p.pos)
		var pt: Transform3D = p.part.get_global_transform_interpolated() if interpolated else p.part.global_transform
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
	var fields: Array = get_tree().get_nodes_in_group(&"pair_hour_fields") if get_tree().has_group(&"pair_hour_fields") else []
	var swept := {}
	for p: Piece in pieces.duplicate():   # (a contact can add pieces: a snapped rest, shards, a bolt's flakes)
		# A weightless globe owns only its captured loose pieces. Keep
		# drawing their real models but suspend gravity and contact until
		# release. A removed owner can never strand debris in mid-air.
		if p.state == LOOSE and p.has_meta(&"water_globe"):
			if is_instance_valid(p.get_meta(&"water_globe")):
				continue
			p.remove_meta(&"water_globe")
		match p.state:
			FLY, LOOSE:
				# (sweep.max_per_cast_step: a cast's pieces past the budget wait a step, still where they were)
				var n := int(swept.get(p.cast, 0))
				if p.state == FLY and n >= int(r("sweep.max_per_cast_step")):
					continue
				swept[p.cast] = n + 1
				var local_dt := dt
				for hour: Node in fields:
					if is_instance_valid(hour) and hour.solid == self:
						local_dt = minf(local_dt, dt * float(hour.path_rate(p.pos, p.pos + p.vel * dt, p.state == FLY)))
				_fly(p, local_dt, space)
			WAIT_WARD:
				_recheck(p, dt)
			LODGED:
				_ride(p, dt)
			REST:
				_rest(p, dt)
				if p.state == REST:
					_rest_clear(p, space)
	_flush()
	_flush_breakables()
	if _tick % 60 == 0:
		_tidy()


func _fly(p: Piece, dt: float, space: PhysicsDirectSpaceState3D) -> void:
	p.prev = p.pos
	# Catcher arrests a single live missile in its own mesh. A stale
	# owner can only drop it, never strand it or arm it a second time.
	if p.has_meta(&"catcher_hold"):
		if is_instance_valid(p.get_meta(&"catcher_hold")):
			return
		p.remove_meta(&"catcher_hold")
		p.state = LOOSE
		p.g = rf("fly.gravity")
		p.g_after = 0.0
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
		var fall_scale := 1.0
		if p.g>0.0 and is_inside_tree() and get_tree().has_group(&"feather_fields"):
			for field_: Node in get_tree().get_nodes_in_group(&"feather_fields"):
				if field_.court.solid == self:
					fall_scale = minf(fall_scale,float(field_.fall_rate(p.pos)))
		p.vel.y -= p.g * dt * fall_scale
	if p.ground:
		_skid(p, dt, space)
	if p.spin_every > 0.0 and not p.ground and p.spin_axis != Vector3.ZERO:
		var k0 := int(floorf((p.age - dt) / p.spin_every))
		var k1 := int(floorf(p.age / p.spin_every))
		if k1 != k0:
			p.basis = Basis(p.spin_axis.normalized(), -PI * 0.5 * float(k1 - k0)) * p.basis
	# (what it already overlaps first: a body that moved into it, a fall onto it; a cast from inside sees nothing)
	var ov := overlap(space, p)
	if ov.is_empty():
		ov = _voxel_overlap(p)
	if not ov.is_empty():
		stats.overlap += 1
		_contact(p, ov, dt)
		return
	var motion := p.vel * dt
	if motion.length() < 1e-6:
		return
	var hit := sweep(space, p, motion)
	if p.state == FLY and not blade_walls.is_empty() and _intercept(p, motion * float(hit.get("safe", 1.0))):
		return
	if hit.is_empty():
		# (skin drawn past a part's box, a crater's half-emptied cells: no collider there, his voxels all the same)
		var from := p.pos
		p.pos = from + motion
		var vo := _voxel_overlap(p)
		p.pos = from
		if not vo.is_empty():
			vo.overlap = false
			stats.overlap += 1
			_contact(p, vo, dt)
			return
		p.pos += motion
		# (and a body that will move into it in this step's physics: met now, not found inside it next step)
		var ah := _ahead(space, p, dt)
		if not ah.is_empty():
			_contact(p, ah, dt)
		return
	p.pos += motion * float(hit.safe)
	_contact(p, hit, dt)


## Test the entire segment before delivering a solid contact. If two curtains
## overlap that segment, the first one reached takes the cut, regardless of age.
func _intercept(p: Piece, motion: Vector3) -> bool:
	var cuts := []
	for curtain: Variant in blade_walls:
		var cut: Dictionary = curtain.cross_piece(p, motion)
		if not cut.is_empty():
			cuts.append(cut)
	if cuts.size() > 1:
		cuts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.fraction < b.fraction)
	for cut: Dictionary in cuts:
		if cut.curtain.intercept(p, cut):
			return true
	return false


## Cut at a curtain rather than a body. The pieces stay on the incoming side
## and are spent, as on a shattering world hit. Notify the original renderer.
func cut_at_curtain(p: Piece, at: Vector3, n: Vector3) -> void:
	p.pos = at + n * reach(p, n)
	p.contacts += 1
	p.hit_age = p.age
	p.outcome = "shatter"
	stats.contacts += 1
	stats.shatter += 1
	var speed := p.vel.length()
	var info := {"kind": p.outcome, "at": at, "normal": n, "body": false, "part": null, "fighter": null,
		"J": p.mass_kg * speed, "first": p.contacts == 1, "floor": false, "speed": speed,
		"dir": p.vel.normalized(), "collider": null, "curtain": true}
	_shatter(p, at, n, speed, {})
	if p.on_contact.is_valid():
		p.on_contact.call(p, info)
	contacted.emit(p, info)


## A single rigid body can draw a shell over its neighbour's flesh.
## Resolve at query time, before a ward delay can rebuild the shell.
## Keep the original point, normal, travel and obstruction unchanged.
static func contact_host(body: Object, shape_index: int) -> Object:
	var part := body as VoxelPart
	if part == null or part.severed or part.missing:
		return body
	return part.host_part(shape_index)


## The first thing `p` meets moving `motion` from where it is: {} or {safe (0..1 of the motion), collider, normal, point}.
## A sphere of the piece's own radius (sweep.radius_*) cast along the motion; the caster's own body is not met while
## sweep.caster_grace_s (the wand is in his hand).
func sweep(space: PhysicsDirectSpaceState3D, p: Piece, motion: Vector3) -> Dictionary:
	var met := _sweep_bodies(space, p, motion)
	if GrownBody.live == 0:
		return met
	for f: Fighter in fighters():
		if f.draw_grow > 1.01 and not _dodge_passes(p, f) and not (f == p.caster and p.age < rf("sweep.caster_grace_s")):
			var high := _sweep_grown(space, p, motion, f)
			if not high.is_empty() and (met.is_empty() or float(high.safe) < float(met.safe)):
				met = high
	return met


## A grown man (GrownBody) is met where he is drawn: the same way is asked of his own body, brought down to its size.
func _sweep_grown(space: PhysicsDirectSpaceState3D, p: Piece, motion: Vector3, f: Fighter) -> Dictionary:
	var small := f.draw_frame.affine_inverse()
	var r := reach(p, motion.normalized()) / f.draw_grow
	_ray.from = small * p.pos
	var step := small.basis * motion
	_ray.to = _ray.from + step + step.normalized() * r
	_ray.collision_mask = VoxelPart.LAYER_BODY
	var ex: Array[RID] = []
	for other: Fighter in fighters():
		if other != f:
			for q: VoxelPart in other.parts:
				if is_instance_valid(q):
					ex.append(q.get_rid())
	_ray.exclude = ex
	var hit := space.intersect_ray(_ray)
	if hit.is_empty() or not (hit.collider is VoxelPart) or (hit.collider as VoxelPart).fighter != f or step.length() < 1e-5:
		return {}
	return {"safe": clampf((_ray.from.distance_to(hit.position) - r) / step.length(), 0.0, 1.0), "collider": contact_host(hit.collider, int(hit.shape)),
		"normal": hit.normal, "point": hit.position}


func _sweep_bodies(space: PhysicsDirectSpaceState3D, p: Piece, motion: Vector3) -> Dictionary:
	var b := _shape(p)
	_q.transform = Transform3D(b, p.pos)
	_q.motion = motion
	_q.collision_mask = mask()
	var ex := _excluded(p)
	_q.exclude = ex
	var cm := space.cast_motion(_q)
	if cm.is_empty() or float(cm[1]) >= 1.0:
		return {}
	var safe := float(cm[0])
	var unsafe := float(cm[1])
	_q.transform = Transform3D(b, p.pos + motion * unsafe)
	_q.motion = Vector3.ZERO
	var info := space.get_rest_info(_q)
	if info.is_empty():
		# (the rest query missed by a hair: the ray along the motion finds the face)
		_ray.from = p.pos
		_ray.to = p.pos + motion * minf(1.0, unsafe + 0.05) + motion.normalized() * reach(p, motion.normalized())
		_ray.collision_mask = mask()
		_ray.exclude = ex
		var rh := space.intersect_ray(_ray)
		if rh.is_empty():
			return {}
		return {"safe": safe, "collider": contact_host(rh.collider, int(rh.shape)), "normal": rh.normal, "point": rh.position}
	return {"safe": safe, "collider": contact_host(instance_from_id(int(info.collider_id)), int(info.shape)), "normal": info.normal, "point": info.point}


## A wizard's part that moves into the piece during this step's physics (it falls, staggers or is knocked down onto it):
## the piece's shape cast back along that part's own motion this step. {} or a contact with that part, whose "lead" is
## the part's motion this step (the piece is put off the face where the part will be).
func _ahead(space: PhysicsDirectSpaceState3D, p: Piece, dt: float) -> Dictionary:
	var near := false
	for f: Fighter in fighters():
		if f.torso != null and is_instance_valid(f.torso) and f.torso.global_position.distance_to(p.pos) < rf("sweep.ahead_m"):
			near = true
			break
	if not near:
		return {}
	var big := p.half.length() if p.half != Vector3.ZERO else p.radius
	_ahead_sphere.radius = big + rf("sweep.ahead_speed_mps") * dt
	_q2.shape = _ahead_sphere
	_q2.transform = Transform3D(Basis.IDENTITY, p.pos)
	_q2.collision_mask = VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE | VoxelPart.LAYER_DEBRIS
	_q2.exclude = _excluded(p)
	var best := {}
	var best_t := 2.0
	var found := space.intersect_shape(_q2, 8)
	for h: Dictionary in found:
		var rb := h.collider as RigidBody3D
		if rb == null:
			continue
		var lead := (rb.linear_velocity + rb.angular_velocity.cross(p.pos - rb.global_position)) * dt
		if lead.length() < 1e-5:
			continue
		var b := _shape(p)
		_q.transform = Transform3D(b, p.pos)
		_q.motion = -lead
		_q.collision_mask = rb.collision_layer   # (only that part: the others near it are excluded below)
		var ex := _excluded(p)
		for h2: Dictionary in found:
			if h2.collider != rb and h2.collider is CollisionObject3D:
				ex.append((h2.collider as CollisionObject3D).get_rid())
		_q.exclude = ex
		var cm := space.cast_motion(_q)
		if cm.is_empty() or float(cm[1]) >= 1.0 or float(cm[1]) >= best_t:
			continue
		_q.transform = Transform3D(b, p.pos - lead * float(cm[1]))
		_q.motion = Vector3.ZERO
		var info := space.get_rest_info(_q)
		if info.is_empty() or instance_from_id(int(info.collider_id)) != rb:
			continue
		best_t = float(cm[1])
		best = {"safe": 1.0, "collider": contact_host(rb, int(info.shape)), "normal": info.normal, "point": info.point, "lead": lead}
	return best


## The query's shape set to the piece's own (its box, or its sphere) and the basis to place it with.
func _shape(p: Piece) -> Basis:
	if p.half == Vector3.ZERO:
		_sphere.radius = p.radius
		_q.shape = _sphere
		return Basis.IDENTITY
	_box.size = p.half * 2.0
	_q.shape = _box
	return p.basis.orthonormalized()


## Aimed spells pass through a dash. Check the very same predicate for
## the voxel fallback and for every shape cast, including moving parts.
func _dodge_passes(p: Piece, f: Fighter) -> bool:
	return f != p.caster and Knockback.dodge_check.is_valid() and Tuning.arr("defense.dodge_pass_forms").has(p.form) \
		and bool(Knockback.dodge_check.call(f))


## Ignore a dashing target and the caster's own parts while the piece is
## still leaving his wand (sweep.caster_grace_s).
func _excluded(p: Piece) -> Array[RID]:
	var ex: Array[RID] = []
	if p.school=="blades" and is_inside_tree():
		for ember_hull: Node in get_tree().get_nodes_in_group(&"ord_ember_hull"):
			if is_instance_valid(ember_hull) and ember_hull is CharacterBody3D and not ember_hull.is_queued_for_deletion() and ember_hull.get_world_3d()==get_world_3d():
				ex.append(ember_hull.get_rid())
	if p.caster != null and is_instance_valid(p.caster) and p.age < rf("sweep.caster_grace_s"):
		for cp: VoxelPart in p.caster.parts:
			if is_instance_valid(cp):
				ex.append(cp.get_rid())
	if Knockback.dodge_check.is_valid():
		for f: Fighter in fighters():
			if _dodge_passes(p, f):
				for fp: VoxelPart in f.parts:
					if is_instance_valid(fp):
						ex.append(fp.get_rid())
	return ex


## What the piece already overlaps where it is (a body that moved into it, a fall onto it, a piece let go inside a part,
## the floor it sank into): {} or {safe 0, collider, normal, point, overlap}. Asked before every sweep: a cast that starts
## inside a shape does not see it.
func overlap(space: PhysicsDirectSpaceState3D, p: Piece, layers := -1) -> Dictionary:
	var b := _shape(p)
	_q.transform = Transform3D(b, p.pos)
	_q.motion = Vector3.ZERO
	_q.collision_mask = mask() if layers < 0 else layers
	_q.exclude = _excluded(p)
	var info := space.get_rest_info(_q)
	if info.is_empty():
		return {}
	var col := instance_from_id(int(info.collider_id))
	var n: Vector3 = info.normal
	if n.length() < 0.001:
		n = Vector3.UP
	return {"safe": 0.0, "collider": contact_host(col, int(info.shape)), "normal": n.normalized(), "point": info.point, "overlap": true}


## The place along `n` where the piece no longer overlaps anything (its shape moved in from outside along -n until it
## touches): the push out of an overlap. Falls back to the contact point plus its reach.
func push_out(space: PhysicsDirectSpaceState3D, p: Piece, n: Vector3, at: Vector3) -> Vector3:
	# (never further than about its own reach and a little: it is moved out of what it touches, never jumped across a
	# body. The contact's normal first; when that start is taken too (wedged between parts, or the normal of a deep
	# overlap points the wrong way), out from the middle of what it touches, then up)
	var b := _shape(p)
	var ex := _excluded(p)
	var ways := [n]
	if _hit_now.get("collider") is Node3D:
		var cn := _hit_now.collider as Node3D
		var away := p.pos - cn.global_position
		if away.length() > 0.001:
			ways.append(away.normalized())
		# (and out through each face of what it is sunk in: a deep overlap's nearest way out is one of them)
		var cb := cn.global_basis.orthonormalized()
		for ax in 3:
			ways.append(cb[ax])
			ways.append(-cb[ax])
	ways.append(Vector3.UP)
	# (the shortest way out wins: every way tried at one reach before any is tried from further; a deep overlap, a trunk
	# the piece is sunk in, is tried from further out, still cast back in to the face it is under)
	var k := 1.0
	for i in 4:
		var best := Vector3.INF
		for w: Vector3 in ways:
			var span := (2.0 * reach(p, w) + rf("sweep.push_probe_m")) * k
			var start := p.pos + w * span
			_q.transform = Transform3D(b, start)
			_q.motion = Vector3.ZERO
			_q.collision_mask = mask()
			_q.exclude = ex
			if not space.get_rest_info(_q).is_empty():
				continue
			_q.motion = -w * span
			var cm := space.cast_motion(_q)
			if cm.is_empty():
				continue
			var q := start - w * span * float(cm[0])
			if q.distance_to(p.pos) > 2.0 * reach(p, w) + rf("sweep.push_max_m"):
				continue   # (across a body or a fallen wizard: no jump)
			if _crosses_body(space, p.pos, q, ex):
				continue   # (nor across a thin part in the way: a shard under a lying thigh is not put out on its far side)
			if best == Vector3.INF or q.distance_to(p.pos) < best.distance_to(p.pos):
				best = q
		if best != Vector3.INF:
			return best
		k *= 1.6
	return at + n * (reach(p, n) + 0.002)


## Whether the straight way from `a` to `b` passes into a wizard's part (one `a` is not already inside: a ray from
## inside a shape does not see it).
func _crosses_body(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, ex: Array[RID]) -> bool:
	if a.distance_to(b) < 1e-4:
		return false
	_ray.from = a
	_ray.to = b
	_ray.collision_mask = VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE
	_ray.exclude = ex
	_ray.hit_from_inside = false
	return not space.intersect_ray(_ray).is_empty()


## A loose or flying piece whose middle lies among a part's living voxels where the part's collider does not reach (a
## wound's crater, whose half-emptied cells are no longer solid; skin drawn past the boxes): an overlap all the same.
## {} or a contact with that part, its normal out from the nearest such voxel.
func _voxel_overlap(p: Piece, within := -1.0) -> Dictionary:
	var r0 := rf("sweep.voxel_overlap_m") if within < 0.0 else within
	for f: Fighter in fighters():
		if _dodge_passes(p, f) or (f == p.caster and p.age < rf("sweep.caster_grace_s")):
			continue
		if f.torso == null or not is_instance_valid(f.torso) or f.torso.global_position.distance_to(p.pos) > 1.6:
			continue
		for vp: VoxelPart in f.parts:
			if not is_instance_valid(vp) or vp.missing or not vp.is_inside_tree() or vp.global_position.distance_to(p.pos) > 0.7:
				continue
			var lp := vp.global_transform.affine_inverse() * p.pos
			var ids := vp.voxels_within(lp, r0, 1)
			if ids.is_empty():
				continue
			var vw := vp.global_transform * vp.local_of(ids[0])
			var nrm := p.pos - vw
			if nrm.length() < 1e-4:
				nrm = p.pos - vp.global_position
			return {"safe": 0.0, "collider": vp, "normal": nrm.normalized(), "point": vw, "overlap": true}
	return {}


# ------------------------------------------------------------------------------------------------ contact

## Save the swept contact before it can take durability, wound a fighter,
## emit the hit or trigger a mixed field. A waiting projectile has no second
## sweep, clash or medium interaction. Its deadline never moves with RTT.
func _recheck(p: Piece, dt: float) -> void:
	var saved: Dictionary = _waiting[p.id]
	var hit: Dictionary = saved.hit
	var part: VoxelPart = hit.collider if is_instance_valid(hit.collider) else null
	if part == null or part.severed or part.missing or not is_instance_valid(part.fighter) or not part.fighter.alive:
		_waiting.erase(p.id)
		p.state = GONE
		return
	if _tick < int(saved.deadline) and ward_window.is_valid() and int(ward_window.call(p, part)) > 0:
		return
	_waiting.erase(p.id)
	# Keep the same point on the moving part. A later step must not move
	# the impact to a different limb or grant a second dodge sweep.
	var delta := part.to_global(saved.local_point) - (hit.point as Vector3)
	hit.point += delta
	p.pos += delta
	p.prev = saved.prev + delta
	p.state = FLY
	_contact(p, hit, dt, true)


func _contact(p: Piece, hit: Dictionary, dt: float, rechecked := false) -> void:
	if not rechecked and ward_window.is_valid() and p.state == FLY and p.form == "bolt" \
			and p.contacts == 0 and not p.ward_hit and hit.collider is VoxelPart:
		var target := hit.collider as VoxelPart
		var ticks := int(ward_window.call(p, target))
		if ticks > 0:
			_waiting[p.id] = {"deadline": _tick + ticks, "hit": hit, "prev": p.prev,
				"local_point": target.to_local(hit.point)}
			p.prev = p.pos
			p.state = WAIT_WARD
			return
	_hit_now = hit
	var col: Object = hit.collider
	var n: Vector3 = (hit.normal as Vector3).normalized() if (hit.normal as Vector3).length() > 0.001 else -p.vel.normalized()
	var at: Vector3 = hit.point
	p.contacts += 1
	stats.contacts += 1
	if p.hit_age < 0.0:
		p.hit_age = p.age
	var part := col as VoxelPart
	var body := part != null and part.fighter is Fighter and is_instance_valid(part.fighter)
	if body and p.state == LOOSE and p.contacts > int(r("loose.wedged_contacts")) and p.size_m <= rf("loose.wedged_max_m"):
		# (a grain wedged between his arm and his side, met again every step: it is ground to dust there, never left
		# sitting inside him)
		p.state = GONE
		stats.ground += 1
		return
	var pv := Vector3.ZERO
	var M := INF   # (the struck thing's mass in the law: a wizard's part, a wall, a Breakable are immovable for it, C3)
	if col is RigidBody3D:
		var rb := col as RigidBody3D
		pv = rb.linear_velocity + rb.angular_velocity.cross(at - rb.global_position)
		# (what it can pass on goes by the masses: a chip flying into a heavy stone barely stirs it)
		pv *= minf(1.0, rf("contact.carry_elastic_k") * rb.mass / maxf(rb.mass + p.mass_kg, 1e-4))
		# (and never more than a limb's own swing: a ragdoll's joint snapping or a spinning part's far end does not bat a
		# stone at his feet away across the yard)
		if pv.length() > rf("contact.carry_max_mps"):
			pv = pv.normalized() * rf("contact.carry_max_mps")
		if not body or part.severed:
			M = rb.mass
	# EVERY SPELL IS PHYSICAL (docs/tech/spell_physics.md 3): the ONE contact law gives the blow's vector and what is left of
	# the spell. On a wizard the normal is his part's smooth stand-in's (C5), never the box face.
	var ln := n
	if body:
		# (from the stand-in toward the piece's own centre where it met him: a box piece's corner on a box part is a point of the
		# contact manifold, not the place it struck, and a normal read there leans by tens of degrees on a head-on hit)
		ln = SpellPhysics.part_normal(part, p.pos).n
		if ln.dot(-p.vel) < 0.0:
			ln = SpellPhysics.part_normal(part, at).n
		if not part.severed and not p.ward_hit and is_instance_valid(part.fighter) and part.fighter.has_meta(&"frost_cocoon"):
			if part.fighter.get_meta(&"frost_cocoon").absorb(at):
				p.state = GONE
				p.outcome = "cocoon"
				return
		if body and not part.severed and not p.ward_hit and SpellPhysics.warded(part.fighter as Fighter, p):
			SpellPhysics.ward_contact(self, p, part.fighter as Fighter, at, hit)
			return
		if p.ward_hit and p.ward_f == part.fighter.get_instance_id():
			# (what his Ward turned is never a blow on him: a remainder its box or an overlap test still finds against him is
			# put off him along the contact and goes on)
			p.pos = _outside(p, at, n)
			if p.vel.dot(n) < 0.0:
				p.vel -= n * p.vel.dot(n)
			return
		if p.has_meta(&"unique_pair"):
			var fuel_actor: Variant = p.get_meta(&"unique_pair")
			if p.has_meta(&"stake_for") and (not is_instance_valid(part.fighter) or p.get_meta(&"stake_for")!=part.fighter.get_instance_id()):
				p.state = GONE
				return
			if is_instance_valid(fuel_actor) and fuel_actor.get_meta(&"rolled_receipt","")=="chaos+fire" and fuel_actor.fuel_soaked(part.fighter):
				p.state = GONE
				return
	var law := SpellContact.resolve(p.cls, SpellPhysics.surface_of(col), p.mass_kg, p.vel, pv, ln, M,
		SpellPhysics.action_target(self, p, part.fighter if body else null, at) != null, p.count_mult)
	var brk := breakable_of(col)
	if brk != null and law.ok and prop_grip.is_valid() and prop_grip.call(p, brk, at):
		SpellPhysics.energy_contact(self, p, col, null, at, ln, law)
		p.state = GONE
		return
	if brk != null and law.ok and not p.has_meta(&"ord_clear_needle"):
		add_breakable(p, brk, at, law.J)
		if is_instance_valid(Matter.current):
			Matter.current.contact_prop(brk, at, p.school, p.get_meta("mix") if p.has_meta("mix") else null, p.heat)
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
	var rust_shatter: bool = p.has_meta(&"loose_rust") and is_instance_valid(p.get_meta(&"loose_rust")) and p.get_meta(&"loose_rust").crumble(p,speed) == true
	if rust_shatter:
		res = {"kind":"shatter","pieces":[2,3],"into":p.mat,"blow_k":0.34}
	var kind := String(res.get("kind", "deflect"))
	var peg := false
	if body and p.hits==0 and p.school=="blades" and p.leading in ["edge","point"] and part.has_meta(&"ord_timber_lace") and is_instance_valid(p.caster) and p.caster!=part.fighter and not SpellHits.teammate(p.caster.slot,part.fighter):
		var boot: Variant = part.get_meta(&"ord_timber_lace")
		if is_instance_valid(boot) and (kind not in ["lodge","snap"] or not flesh_at(part,at,dir,sunk_depth(p,part,dir,res))) and boot.caught(part,at,p):
			peg = true
			kind = "lodge"
			res["kind"] = kind
	if not peg and body and kind in ["lodge", "snap"] and not flesh_at(part, at, dir, sunk_depth(p, part, dir, res)):
		# (its collider's box reaches past what is drawn of him there: no flesh, nothing to stick in; it stops and drops)
		kind = "deflect"
		stats.air_lodge += 1
	var first := p.hits == 0   # (its one blow: in flight, or skidding into him after it landed)
	var J := 0.0
	var jdir := law.J.normalized() if law.ok and law.J.length() > 1e-6 else dir
	if body:
		stats.body += 1
		if first:
			J = law.J.length() if law.ok else p.mass_kg * speed * float(res.get("blow_k", 1.0))
			_blow(p, part.fighter as Fighter, part, at, jdir, J, speed)
			p.hits += 1
		elif not rust_shatter and kind in ["lodge", "snap", "shatter"]:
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
	if body and first and kind == "deflect":
		# Keep the incoming direction from the first impact. A second
		# tap against a moving sleeve must not re-launch the same chunk.
		var horizontal := dir.slide(Vector3.UP)
		if horizontal.length() > 0.3:
			p.spent_axis = horizontal.normalized()
	match kind:
		"lodge", "snap":
			_lodge(p, part, at, dir, res)
		"splash":
			_splash(p, part if body else null, at)
		"shatter":
			_shatter(p, at, n, speed, res, law.axis if law.ok and law.kind != "stop" and law.kind != "crown" else n)
		"glance":
			p.state = LOOSE
			var vt := vrel - n * vrel.dot(n)
			if law.ok:
				p.vel = law.v_out   # (it leaves along the mirror, slowed by what it gave: the law)
			elif vrel.dot(n) < 0.0:
				p.vel = vt * rf("loose.glance_keep") + pv
			p.pos = _outside(p, at, n)
		_:
			_deflect(p, at, n, vrel, pv, speed, res, floor_hit, law)
	if p.state == LOOSE and body and not p.spent_axis.is_zero_approx():
		# The response law above is in the moving part's frame. Apply
		# the stop in world space too, after adding its carry speed.
		# Sideways scatter, backspin, gravity and grounded kicks remain.
		var carried := p.vel.dot(p.spent_axis)
		if carried > 0.0:
			p.vel -= p.spent_axis * carried
		if first:
			p.vel = p.vel.limit_length(minf(rf("deflect.stop_share") * speed, rf("deflect.stop_max_mps")))
	_crush_if_pinned(p)
	if p.on_contact.is_valid():
		p.on_contact.call(p, info)
	contacted.emit(p, info)


## How deep a lodging piece's tip sits in `part`: the blow's own depth, but at least lodge.sink_min_share of its length and
## never past lodge.part_depth_share of the part (it reads as IN him, its tail standing out along the way it came).
static func sunk_depth(p: Piece, part: VoxelPart, dir: Vector3, res: Dictionary) -> float:
	var tip := float(res.get("tip_m", p.size_m))
	return maxf(float(res.get("depth_m", 0.0)), minf(rf("lodge.sink_min_share") * tip, part_thickness(part, dir) * rf("lodge.part_depth_share")))


## Whether there is flesh to lodge in where a piece meets `part` at `at` going `dir` (its tip `depth` in): a living voxel
## within lodge.flesh_m of its tip, where the part is drawn (a box corner of the collider, out of the drawn body, is air).
static func flesh_at(part: VoxelPart, at: Vector3, dir: Vector3, depth: float) -> bool:
	if part == null or not is_instance_valid(part):
		return false
	var lp := part.global_transform.affine_inverse() * (at + dir * depth)
	if not part.drawn_at(lp) and part.slab_distance(lp) > rf("lodge.flesh_m"):
		return false
	return part.voxels_within(lp, rf("lodge.flesh_m"), 1).size() > 0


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
	if vn >= 0.0 and not floor_hit:
		# (already leaving it: a part that moves away from a loose stone (he is thrown back) does not take the stone with
		# him; the stone keeps its own way and falls, only put off the face)
		p.pos = _outside(p, at, n)
		p.state = LOOSE
		return
	var vt := vrel - n * vn
	var out := vt * (1.0 - fr) - n * vn * rest
	if floor_hit and p.skid_v >= 0.0 and p.state == FLY:
		# (a slammed chunk skids on along the floor: bible 4.2's earth; what it keeps is the plan's skid)
		var h := Vector3(vrel.x, 0.0, vrel.z)
		out = h.normalized() * minf(h.length(), p.skid_v) + Vector3.UP * (-vn * rest)
	elif not floor_hit:
		# (against a body or a wall: the law's remainder, mirrored over the struck surface and slowed by what it gave; a blunt
		# chunk keeps at most deflect.stop_share of its speed, and drops; it tumbles in crisp 90 degree steps about an axis
		# across the blow (bible 2.2: stone never wobbles))
		if law != null and law.ok:
			# (the law's way off him; never faster than the chunk's own restitution and friction give: it drops at his feet)
			var own := out.length()
			out = law.w_out
			if out.length() > own:
				out = out.normalized() * own
		var cap := minf(rf("deflect.stop_share") * speed, rf("deflect.stop_max_mps"))
		# (it never goes on the way it came: what is left of its speed along its travel is taken away, so a stone that hit
		# the edge of his shin drops beside or before him, never carries on past his back)
		var din := vrel / maxf(speed, 1e-4)
		var on := out.dot(din)
		if on > 0.0:
			out -= din * on * (1.0 + rf("deflect.back_k"))
		# (nor on along the floor the way it came: a stone off the top of his head does not fly on behind him)
		var hd := Vector3(din.x, 0.0, din.z)
		if hd.length() > 0.3:
			hd = hd.normalized()
			var oh := out.dot(hd)
			if oh > 0.0:
				out -= hd * oh * (1.0 + rf("deflect.back_k"))
		if out.length() > cap:
			out = out.normalized() * cap
		if p.spin_axis == Vector3.ZERO or p.hits <= 1:
			var ax := n.cross(vrel.normalized())
			if ax.length() < 0.1:
				ax = n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT)
			p.spin_axis = ax.normalized() * (1.0 if p.id % 2 == 0 else -1.0)
			p.spin_every = rf("deflect.tumble_step_s")
	p.vel = out + pv
	p.pos = _outside(p, at, n)
	p.state = LOOSE
	if floor_hit and absf(p.vel.y) < rf("loose.ground_vy"):
		p.ground = true
		p.vel.y = 0.0


## Where a piece that met something at `at` (normal `n`) is put: just off that face, or, when it was found overlapping
## (or still is there), pushed out along the normal until it overlaps nothing.
func _outside(p: Piece, at: Vector3, n: Vector3) -> Vector3:
	var q := at + n * (reach(p, n) + 0.002) + (_hit_now.get("lead", Vector3.ZERO) as Vector3)
	if not is_inside_tree():
		return q
	var space := get_world_3d().direct_space_state
	var keep := p.pos
	p.pos = q
	if bool(_hit_now.get("overlap", false)) or not overlap(space, p).is_empty():
		q = push_out(space, p, n, at)
		stats.pushed_out += 1
	p.pos = q
	_clear_voxels(space, p)
	q = p.pos
	p.pos = keep
	return q


## A piece put by a part's collider can still lie among that part's living voxels where they are drawn past the box (skin,
## a crater's half-emptied cells): it is stepped out of them, away from the nearest one, until it is clear of them and
## of every collider (sweep.voxel_overlap_m, a few steps of it at most).
func _clear_voxels(space: PhysicsDirectSpaceState3D, p: Piece) -> void:
	var stepm := rf("sweep.voxel_overlap_m")
	for i in 8:
		var vo := _voxel_overlap(p)
		if vo.is_empty():
			return
		var was := p.pos
		p.pos += (vo.normal as Vector3) * stepm
		if not overlap(space, p).is_empty():
			p.pos = was
			return


func _skid(p: Piece, dt: float, space: PhysicsDirectSpaceState3D) -> void:
	# On the floor: no fall, friction slows it to rest; it leaves the floor where the floor ends.
	_ray.from = p.pos
	_ray.to = p.pos + Vector3.DOWN * (reach(p, Vector3.UP) + rf("loose.ground_probe_m"))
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
		p.spent_axis = Vector3.ZERO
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


## Rubble at rest near a wizard who stepped, fell or landed on it is put out of his body (along the push's level way out
## of the part, never down into the floor) and falls again: his body never covers it.
func _rest_clear(p: Piece, space: PhysicsDirectSpaceState3D) -> void:
	var near := false
	for f: Fighter in fighters():
		if f.torso != null and is_instance_valid(f.torso) and f.torso.global_position.distance_to(p.pos) < rf("loose.rest_check_m"):
			near = true
			break
	if not near:
		return
	# A limb can cross the centre between broad checks. Test that every
	# tick, but let shallow contact with a boot or other debris settle
	# on the normal cadence so it does not keep waking loose pieces.
	if (_tick + p.id) % int(r("loose.rest_check_steps")) != 0 and not _centre_in_body(p, space):
		return
	var ov := overlap(space, p, VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE | VoxelPart.LAYER_DEBRIS)
	if ov.is_empty():
		# (his living voxels drawn past a part's box, a boot or a sleeve on it: his body all the same)
		ov = _voxel_overlap(p, rf("loose.rest_voxel_m"))
	if ov.is_empty():
		return
	var col: Object = ov.collider
	var n: Vector3 = ov.normal
	if col is Node3D:
		var away := p.pos - (col as Node3D).global_position
		away.y = 0.0
		var nh := Vector3(n.x, 0.0, n.z)
		n = (nh if nh.length() > 0.2 else away).normalized() if (nh.length() > 0.2 or away.length() > 0.001) else Vector3.RIGHT
	_hit_now = ov
	p.pos = push_out(space, p, n, ov.point)
	p.prev = p.pos
	p.state = LOOSE
	p.ground = false
	p.vel = Vector3.ZERO
	if col is RigidBody3D:
		var lv := (col as RigidBody3D).linear_velocity
		p.vel = Vector3(lv.x, maxf(lv.y, 0.0), lv.z)
	_clear_voxels(space, p)
	p.prev = p.pos
	stats.rest_nudged += 1
	_crush_if_pinned(p)


## A piece that could not be put out of his body (pinned under a wizard who fell on it, between his arm and his side, or
## between him and the floor, with no free way out within its reach): crushed there (loose.pinned_crush), never left
## inside him. Its middle inside a part's collider or among a part's living voxels is inside him.
func _crush_if_pinned(p: Piece) -> void:
	if not bool(r("loose.pinned_crush")) or not (p.state == LOOSE or p.state == FLY) or not is_inside_tree():
		return
	if not _centre_in_body(p, get_world_3d().direct_space_state):
		return
	p.state = GONE
	stats.crushed += 1


func _centre_in_body(p: Piece, space: PhysicsDirectSpaceState3D) -> bool:
	_pq.position = p.pos
	_pq.collision_mask = VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE
	_pq.collide_with_areas = false
	for h: Dictionary in space.intersect_point(_pq, 4):
		if h.collider is VoxelPart:
			return true
	return not _voxel_overlap(p).is_empty()


func _fade(p: Piece, dt: float) -> void:
	p.fade = maxf(0.0, p.fade - p.fade_s * dt)
	if p.fade <= 0.0:
		p.state = GONE


# ------------------------------------------------------------------------------------------------ the blow

func _blow(p: Piece, f: Fighter, part: VoxelPart, at: Vector3, dir: Vector3, J: float, speed := -1.0) -> void:
	var key := "%d|%d" % [p.cast, f.get_instance_id()]
	var e: Dictionary = _pending.get(key, {})
	if e.is_empty():
		e = {"f": f, "part": part, "at": at, "dir": dir, "J": 0.0, "best": -1.0, "p": p, "n": 0, "speed": 1.0, "jv": Vector3.ZERO, "line": [p.pos, p.vel]}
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
		e.line = [p.pos, p.vel]
		e.speed = speed if speed > 0.0 else J / maxf(p.mass_kg, 1e-4)


## The step's blows: one per cast per wizard (blow.merge_frame), at its strongest piece's point, capped at what is left of
## the cast's momentum (blow.cast_cap), through HitQueue.
# A physical rolled throw reaches HitQueue without passing PairCast.strike.
# Preserve its paid identity here. Only a later landed event proves a hit.
func _tag_paid_roll(p: Piece, h: HitEvent, f: Fighter, part: VoxelPart) -> void:
	if p.ward_hit or not p.has_meta(&"school_trial") or not is_instance_valid(p.caster) \
			or part.fighter != f or part.severed or part.missing or h.caster_id != p.caster.slot \
			or h.has_meta(&"pair") or h.has_meta(&"rolled_native") or h.has_meta(&"rolled_cast_id") or h.has_meta(&"rolled_trial"):
		return
	var native: Variant = p.get_meta(&"unique_pair")
	if not is_instance_valid(native):
		return
	var order: String = native.get_meta(&"rolled_receipt", "")
	if (order not in ["earth+chaos", "ice+chaos", "chaos+water"] and not (order=="chaos+fire" and p.has_meta(&"stake_for"))) or native.cast_id != p.cast or native.source != p.caster:
		return
	var paid: Variant = native.get_parent()
	if not is_instance_valid(paid) or paid.actor != native or paid.source != p.caster or paid.cast_id != p.cast \
			or paid.trial_id != native.trial_id or paid.spec.subject + "+" + paid.spec.payload != order \
			or native.ev != paid.ev or not is_instance_valid(paid.ev.caster) or paid.ev.caster.f != p.caster \
			or paid.ev.get_meta(&"unique_pair", -1) != p.cast or not paid.home.room.spent(paid.ev):
		return
	h.set_meta(&"pair", order)
	h.set_meta(&"rolled_native", native.get_instance_id())
	h.set_meta(&"rolled_cast_id", p.cast)
	h.set_meta(&"rolled_trial", native.trial_id)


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
		ev.caster_id = p.caster.slot if is_instance_valid(p.caster) else -1
		if is_instance_valid(p.caster) and p.caster is Creature:
			ev.set_meta(&"attacking_creature", p.caster.get_instance_id())
		ev.kind = p.kind
		ev.school = p.school
		ev.spell_name = p.form
		if p.has_meta(&"school_trial"):
			ev.set_meta(&"school_trial", true)
			ev.set_meta(&"no_auto_ignite", true)
		if p.has_meta(&"fixed_throw"):
			ev.set_meta(&"fixed_throw", true)
		if p.school == "telekinesis":
			ev.set_meta(&"line", e.line)   # (its middle and its way as it met him: Knockback.aimed_part)
		# Keep the contact school and damage. The unique pair can own
		# its motion without also starting an ordinary telekinetic throw.
		if p.school == "telekinesis" and p.has_meta(&"unique_pair") and p.has_meta(&"mark_motion"):
			ev.set_meta(&"mark_motion", p.get_meta(&"mark_motion"))
		ev.point = e.at
		var jv: Vector3 = e.jv
		var way: Vector3 = jv.normalized() if jv.length() > 1e-6 else (e.dir as Vector3)
		ev.normal = -way
		var speed := maxf(float(e.speed), 1.0)
		ev.velocity = way * speed   # (the blow and its chips follow the law's impulse: spell_physics 2.3)
		ev.mass_kg = J / speed
		ev.heat = p.heat
		ev.wet = p.wet
		if J > 0.0 and p.has_meta(&"unique_pair"):
			_tag_paid_roll(p, ev, f, part)
		if J > 0.0 and mark_boost.is_valid():
			J = mark_boost.call(p, f, part, e.at, J, way, ev)
			ev.mass_kg = J / speed
		ev.charge_e = p.charge
		ev.can_sever = p.can_sever
		if not _spells.has(p.cast):
			_spells[p.cast] = {}
		SpellHits.set_cast(ev, _spells[p.cast])   # (its flakes a step after its chunk are the same spell: severed_once, touched)
		if p.has_meta("mix") and is_instance_valid(p.get_meta("mix")):
			var combo: Variant = p.get_meta("mix")
			way = combo.prepare(ev, f, part, e.at, way, J)
			ev.velocity = way * speed
			ev.normal = -way
			if not f.has_meta(&"duel_side") and is_instance_valid(p.caster) and f != p.caster and f.team == p.caster.team:
				J *= Tuning.f("rune.ally_k")
				ev.mass_kg = J / speed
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
## The Breakable a collider belongs to (itself, or a node above it: a masonry piece's shape), or null.
static func breakable_of(col: Object) -> Breakable:
	var n := col as Node
	while n != null:
		if n is Breakable:
			return n as Breakable
		n = n.get_parent()
	return null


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
		if p.has_meta(&"keystone_return"):
			e["rewind_stone"] = p.get_meta(&"keystone_return")
		if mark_boost.is_valid():
			e.mark_piece = p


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
		var strength := jv.length()
		if strength > 0.0 and e.has("mark_piece") and mark_boost.is_valid():
			strength = mark_boost.call(e.mark_piece, b, null, e.at, strength, jv.normalized(), null)
		var direction := jv.normalized() if jv.length() > 1e-6 else Vector3.DOWN
		var rewind_stone: Callable = e.get("rewind_stone", Callable())
		if not rewind_stone.is_valid() or not rewind_stone.call(b, e.at, strength, direction):
			b.struck(e.at, strength, direction)
			if e.has("after_gem") and is_instance_valid(b) and not b.broken:
				var seal_cover: Callable = e.after_gem
				if seal_cover.is_valid():
					seal_cover.call(b)
		stats["breakable"] = int(stats.get("breakable", 0)) + 1
	_brk.clear()


# ------------------------------------------------------------------------------------------------ lodged

func _lodge(p: Piece, part: VoxelPart, at: Vector3, dir: Vector3, res: Dictionary) -> void:
	var tip := float(res.get("tip_m", p.size_m))
	p.depth = sunk_depth(p, part, dir, res)
	var snap := String(res.kind) == "snap"
	var proud := float((r("lodge.proud_max_m") as Dictionary).get(part_group(String(part.part_name)), INF))
	if tip - p.depth > proud:
		# (what stands out of the part is capped by the part's size (a hand, the face): the rest breaks off and falls)
		tip = p.depth + proud
		snap = true
	if snap and tip < p.size_m - 0.005:
		# The tip stays in him, the rest of it breaks off and falls (its own piece, already spent: no blow).
		var rest_len := maxf(p.size_m - tip, 0.0)
		if rest_len > 0.005:
			var q := spawn({"mat": p.mat, "school": p.school, "form": p.form, "cast": p.cast, "size_m": rest_len,
				"mass_kg": p.mass_kg * rest_len / p.size_m, "pos": at - dir * (tip - p.depth + rest_len * 0.5 + p.radius),
				"vel": -dir * rf("lodge.snap_fall_mps"), "basis": p.basis, "cubes": p.cubes, "leading": p.leading})
			q.hits = 1
			q.hit_age = 0.0
			q.state = LOOSE
			# (its drawing: the original's from the break back; the piece's own z runs tail +S/2 .. point -S/2)
			q.cut = Vector2(-p.size_m * 0.5 + tip, p.size_m * 0.5)
			q.shift_z = -tip * 0.5
			fit(q)
			q.outcome = "snapped_off"
			q.caster = p.caster
			_settle_out(q)
		p.cut = Vector2(-p.size_m * 0.5, -p.size_m * 0.5 + tip)
		p.shift_z = (p.size_m - tip) * 0.5
		p.mass_kg *= tip / p.size_m
		p.size_m = tip
		fit(p)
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
	var pv := p.part.linear_velocity if is_instance_valid(p.part) and p.part.is_inside_tree() else p.last_pv
	p.state = LOOSE
	p.ground = false
	p.basis = x.basis.orthonormalized()
	p.prev_basis = p.basis
	# (it leaves from outside him: back along the way it went in, by its depth and its own length, then out of anything
	# it still overlaps; never let go sunk inside the part)
	var back := p.basis.z
	p.pos = x.origin + back * (p.depth + reach(p, back) + 0.005)
	p.prev = p.pos
	p.vel = pv
	p.part = null
	p.out_at = INF
	_lift_out(p)
	if is_inside_tree():
		var space := get_world_3d().direct_space_state
		var ov := overlap(space, p)
		if not ov.is_empty():
			var keep := _hit_now
			_hit_now = ov
			p.pos = push_out(space, p, ov.normal, ov.point)
			_hit_now = keep
			p.prev = p.pos
			stats.pushed_out += 1
		_clear_voxels(space, p)
		p.prev = p.pos
	if counted:
		stats.fell_out += 1


## A piece made in a contact (a shatter's shards, a snapped-off rest) starts outside whatever it would overlap there.
func _settle_out(q: Piece) -> void:
	q.prev = q.pos
	if not is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	var ov := overlap(space, q)
	if not ov.is_empty():
		var keep := _hit_now
		_hit_now = ov
		q.pos = push_out(space, q, ov.normal, ov.point)
		_hit_now = keep
		stats.pushed_out += 1
	_clear_voxels(space, q)
	q.prev = q.pos


## A piece let go inside the floor (its part lay on it) is put on top of it first: loose matter never starts in the world.
func _lift_out(p: Piece) -> void:
	if not is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	_ray.from = p.pos + Vector3.UP * rf("loose.lift_probe_m")
	var rch := reach(p, Vector3.UP)
	_ray.to = p.pos + Vector3.DOWN * rch
	_ray.collision_mask = VoxelPart.LAYER_WORLD
	_ray.exclude = _none
	var h := space.intersect_ray(_ray)
	if not h.is_empty() and (h.position as Vector3).y > p.pos.y - rch:
		p.pos.y = (h.position as Vector3).y + rch + 0.002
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
		fit(q)
		q.pos = at + n * (reach(q, n) + 0.01) + d * 0.02
		_settle_out(q)
		q.outcome = "shard"
		q.caster = p.caster


# ------------------------------------------------------------------------------------------------ housekeeping

## The gone are forgotten; loose pieces past deflect.loose_cap: the oldest at rest fade first.
func _tidy() -> void:
	spent.append_array(pieces.filter(func(p: Piece) -> bool: return p.state == GONE))
	if spent.size() > int(r("sweep.spent_keep")):
		spent = spent.slice(spent.size() - int(r("sweep.spent_keep")))
	pieces = pieces.filter(func(p: Piece) -> bool: return p.state != GONE)
	if not _spells.is_empty():
		var casts := {}
		for q: Piece in pieces:
			casts[q.cast] = true
		for c in _spells.keys():
			if not casts.has(c):
				_spells.erase(c)   # (no piece of that spell left to strike: its record goes with it)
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
	_spells.clear()
	_brk.clear()
