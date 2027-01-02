extends Node3D
## A live Raise is anchored to the struck floor. The visual and the cover share the
## same height on every step. A crater removes flagstone, never bedrock.
## DESIGN "Raise", destruction.md section 8, spell_vfx_bible.md section 4.6.
const Surface := preload("res://scripts/spells/spell_surface.gd")
const Spring := preload("res://scripts/duel/party_spring.gd")
var spring_axis := Vector3.ZERO
var spring_end_f := 0
var fx: RaiseFx
var spec: SpellSpec
var support: Breakable
var column: Breakable
var caster: Fighter
var landed := false
var lifted := {}
var seen := {}
var mode: Dictionary
var trial := false
var blade_at := Vector3.ZERO
var blade_cuts := 0
var next_cut := 0.0
var guarding := false
var ordered  # Local School Lab only. Owns one marked field in place of stand-in cover.
var coupling  # Other ordered school pairs. A native subject retains its mechanics.
var retired := false
var friends: Node  # A friends' room (friends_magic.gd): how long and how often a man may be lifted there.
var sheet := Vector2i(-1, -1)   # The cell of the lake it stands on, in such a room.


static func play(court: Node3D, ev: CastEvent, director: VfxDirector, base: Dictionary) -> SpellFx:
	var from := ev.tip
	var dest := ev.lock_point
	var hit := court.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, dest, VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE))
	if not hit.is_empty():
		dest = hit.position
		if (hit.normal as Vector3).y < 0.5:
			dest += (hit.normal as Vector3) * ev.spec.radius_m
	if not is_instance_valid(director):
		return null
	dest = aside(court, from, dest, director.floor_y)
	var fx := spawn(court, ev.spec, from, dest, director, base)
	if fx == null and (not dest.is_finite() or paving(court, dest, director.floor_y).is_empty()):
		give_back(court, ev)
	return fx


## The paving under `at`, or {} where something else stands on it (a bell, a column, rubble).
static func paving(court: Node3D, at: Vector3, floor_y: float) -> Dictionary:
	var over := Vector3(at.x, floor_y, at.z)
	var ray := PhysicsRayQueryParameters3D.create(over + Vector3.UP * RaiseData.f("raise.row_m"), over + Vector3.DOWN * Tuning.f("floor.crater_depth_m"), VoxelPart.LAYER_WORLD)
	ray.hit_from_inside = true     # (a thing taller than the ray's start stands there too)
	var hit := court.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit if not hit.is_empty() and (_sheet(court, hit) or hit.collider is FloorLayer or (hit.collider is Breakable and hit.collider.family == "tile")) else {}


## The frozen lake is a floor too where the academy's book is open. What stands on a sheet goes with it when it melts.
static func _sheet(court: Node3D, ground: Dictionary) -> bool:
	return ground.collider.has_meta("lake_ice_cell") and court.has_node(^"FriendsMagic")


## Where a paid Raise really comes up: the place aimed at, or the nearest free paving beside it (toward the caster first).
static func aside(court: Node3D, from: Vector3, at: Vector3, floor_y: float) -> Vector3:
	if not at.is_finite() or not paving(court, at, floor_y).is_empty():
		return at
	var back := (from - at).slide(Vector3.UP).normalized()
	for far: float in Tuning.arr("raise.aside_m"):
		for turn: float in [0.0, 60.0, -60.0, 120.0, -120.0, 180.0]:
			var spot := at + back.rotated(Vector3.UP, deg_to_rad(turn)) * far
			if not paving(court, spot, floor_y).is_empty():
				return spot
	return at


## Paid, and no place for it: the mana comes back to his hand.
static func give_back(court: Node3D, ev: CastEvent) -> void:
	var m := court.get_parent() as DuelMatch
	if m == null or ev.slot < 0 or ev.slot >= m.casters.size() or not is_instance_valid(m.casters[ev.slot]):
		return
	var pool: ManaPool = (m.casters[ev.slot] as Caster).pool
	pool.mana = minf(Tuning.f("mana.max"), pool.mana + maxf(0.0, ev.mana_before - ev.mana_after))


static func spawn(parent: Node3D, s: SpellSpec, tip: Vector3, at: Vector3, d: VfxDirector, base: Dictionary) -> SpellFx:
	if not is_instance_valid(d) or not at.is_finite():
		return null
	var m := DuelMatch.current
	var owner_f: Fighter = base.get("caster_fighter")
	var spring: bool = is_instance_valid(m) and parent == m.court and Spring.enabled(m.opts) \
		and Spring.direct(s) and not base.get("draw_only", false)
	if spring and not Spring.authority(m, parent, owner_f):
		return null
	# Start above the floor, below a roof. A raised pillar never rests on
	# another pillar, a lintel, a passage outside the arena, or rubble.
	var ground := paving(parent, at, d.floor_y)
	if ground.is_empty():
		return null
	var home := parent.get_node_or_null("FriendsMagic")
	if s.subject == "necromancy":
		for bed: Node in parent.get_tree().get_nodes_in_group(&"ord_burial"):
			if not bed.is_queued_for_deletion() and (bed.court == parent or bed.court.is_ancestor_of(parent)) and bed.is_buried(ground.position):
				return null
	var reverse := s.polarity != RecognitionResult.Polarity.NORMAL
	var o := SpellPresenter.opts_of(s, tip, ground.position, base)
	o["reversed"] = reverse and s.subject != "blades"
	var effect := SpellPresenter.play(d, "raise", o) as RaiseFx
	if effect == null:
		return null
	effect.at = ground.position
	if is_instance_valid(owner_f):
		var all := []
		for child in parent.get_children():
			if child.has_meta("raised_by") and child.get_meta("raised_by") == owner_f.get_instance_id() and not child.is_queued_for_deletion():
				all.append(child)
		if all.size() >= Tuning.i("duel.max_summons"):
			all.front().retire()
	var live := new()
	live.name = "Rising"
	live.spec = s
	live.fx = effect
	live.caster = owner_f
	live.trial = bool(base.get("draw_only", false))
	live.friends = home
	if _sheet(parent, ground):
		live.sheet = ground.collider.get_meta("lake_ice_cell")
	live.guarding = reverse and s.subject == "blades"
	live.blade_at = effect.at
	if is_instance_valid(owner_f):
		live.set_meta("raised_by", owner_f.get_instance_id())
	live.mode = (RaiseData.dict("raise.lab").physics as Dictionary).get(effect.school, {})
	live.support = ground.collider as Breakable
	live.landed = is_instance_valid(live.support) and not effect.reversed
	# The lab's short hold and bottomless demonstration pit are presentation
	# defaults. This stage knows the live spell's duration and actual bedrock.
	var lifetime := s.duration_s
	if effect.school == "blades":
		lifetime = Tuning.f("blades.raise_s")
	if effect.reversed:
		var bed := Tuning.f("court.bedrock_y_m")
		effect.height = clampf(effect.at.y - bed, 0.0, Tuning.f("floor.crater_depth_m"))
		effect.rows_total = maxi(1, roundi(effect.height / effect.row_m))
		effect.top_f = effect.rise_f + maxi(1, ceili(effect.height * effect.FPS / float(RaiseData.dict("raise.pit").sink_mps)))
	if spring:
		var line := effect.at - owner_f.torso.global_position
		line.y = 0.0
		live.spring_axis = Spring.Rules.facing(m, owner_f.slot) if line.length() < effect.radius else line.normalized()
		Spring.configure(effect, lifetime)
		live.spring_end_f = effect.top_f + roundi(float(Tuning.value("party.spring").crest_s) * effect.FPS)
		effect.set_meta("party_spring", true)
	else:
		effect.hold_end_f = effect.top_f + roundi(lifetime * effect.FPS)
		effect.end_done_f = effect.hold_end_f + int(RaiseData.dict("raise.frames").end)
	parent.add_child(live)
	live.global_position = effect.at
	return effect


func retire() -> void:
	if retired:
		return
	retired = true
	if is_instance_valid(column) and not column.broken:
		column.away()
	if is_instance_valid(fx):
		SpellPresenter.drop(fx)
	queue_free()


func _exit_tree() -> void:
	if is_instance_valid(fx) and not fx.is_queued_for_deletion() and fx.is_inside_tree():
		SpellPresenter.drop(fx)


func _physics_process(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(fx) or fx.done or fx.f >= fx.end_done_f:
		retire()
		return
	if sheet.x >= 0 and not get_parent().get_node("LakeIce").frozen(sheet):
		retire()
		return
	if ordered != null or (coupling != null and coupling.replaces):
		if landed and (not is_instance_valid(support) or support.broken):
			retire()
		elif ordered != null:
			ordered.tick_raise(dt)
		else:
			coupling.tick_raise()
		return
	if fx.f < fx.rise_f:
		return
	if fx.reversed:
		if not landed:
			landed = true
			_break_floor()
		return
	if fx.school == "blades":
		_blade(dt)
		return
	if mode.get("mode") == "solid":
		if landed and (not is_instance_valid(support) or support.broken):
			retire()
			return
		if not spring_axis.is_zero_approx() and not is_instance_valid(column) and fx.top_y > 0.0:
			var m := DuelMatch.current
			if not Spring.authority(m, get_parent(), caster) or not Spring.can_rise(m, fx):
				retire()
				return
		_cover()
	if not spring_axis.is_zero_approx():
		if fx.f >= fx.top_f and fx.f <= spring_end_f and fx.f < fx.hold_end_f:
			_spring()
		return
	if not trial and fx.top_y > 0.0 and fx.f < fx.hold_end_f:
		_riders(dt)


func _spring() -> void:
	if not is_instance_valid(column) or column.broken:
		return
	var m := DuelMatch.current
	if not Spring.authority(m, get_parent(), caster):
		return
	for w: Wizard in m.court.wizards:
		var f := w.f
		if not is_instance_valid(f) or not is_instance_valid(f.torso) or lifted.has(f.get_instance_id()):
			continue
		if Spring.supported(f, fx) and Spring.launch(m, f, spring_axis):
			lifted[f.get_instance_id()] = true


func _cover() -> void:
	if fx._shattered:
		if is_instance_valid(column) and not column.broken:
			column.broke.disconnect(_shattered)
			column.away()
		return
	var top := fx.top_y
	if top <= 0.0:
		return
	var h := top
	if fx.school == "telekinesis":
		h = float(fx.sh.slab_rows) * fx.row_m
	var middle := Vector3.UP * (top - h * 0.5)
	if not is_instance_valid(column):
		var cy := CylinderShape3D.new()
		cy.radius = fx.radius
		cy.height = h
		var kind := "ice" if fx.school == "ice" else "stone"
		column = Breakable.make(self, "sp_raise_" + kind, kind, Vector3.ZERO, 0.0, cy, middle, [], {}, false, spec.power)
		# The live stepped mesh is the skin. Never swap it for wall-shaped chunks.
		column.has_chunk_model = false
		column.broke.connect(_shattered)
		column.name = "RaisedCover"
	else:
		var cy := column.whole_shape.shape as CylinderShape3D
		if not is_equal_approx(cy.height, h):
			cy.height = h
		column.whole_shape.position = middle
	var span := Vector3(fx.radius * 2.0, h, fx.radius * 2.0)
	column.local_box = AABB(middle - span * 0.5, span)


func _shattered(_which: Breakable) -> void:
	if not retired and is_instance_valid(fx) and not fx.done:
		if fx.school == "ice" and not fx._shattered:
			fx._shatter()
		retire()


func _break_floor() -> void:
	if not is_instance_valid(support) or support.broken or fx.height <= 0.0:
		return
	# Open the real tile. Its graph drops unsupported props and breaks runes.
	# The unbreakable FloorLayer is still present after the ring fades.
	support.struck(fx.at, maxf(fx.J, sqrt(support.hp / Breakable.DAMAGE_K) + Breakable.J_MIN), Vector3.DOWN)


func _riders(dt: float) -> void:
	var height := fx.at.y + fx.top_y
	var ice: bool = fx.school == "ice" and mode.get("mode") == "solid"
	var contacts := {}
	if ice:
		if not is_instance_valid(column) or column.broken or not is_instance_valid(column.whole_shape):
			return
		# Use the same rising cylinder as cover. A jumping wizard clears
		# the tip until a real foot or other body part meets the ice.
		contacts = Surface.overlaps(get_world_3d().direct_space_state,
			column.whole_shape.shape, column.whole_shape.global_transform)
	for f: Fighter in SolidPieces.fighters():
		if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso):
			continue
		var pos := f.torso.global_position
		var offset := pos - fx.at
		if Vector2(offset.x, offset.z).length() > fx.radius:
			continue
		var feet := pos.y - f.torso_y
		if feet > height + fx.row_m or pos.y < fx.at.y:
			continue
		var id := f.get_instance_id()
		if ice and not contacts.has(id):
			continue
		if mode.get("mode") == "solid":
			# Carry only those in the footprint at emergence, never someone
			# who jumped onto the already stationary column.
			if fx.f < fx.top_f and not lifted.has(id):
				lifted[id] = true
				_lift(f, fx.height * fx.FPS / float(fx.top_f - fx.rise_f))
		elif mode.get("mode") == "updraft":
			if friends != null:
				if friends.carried(f, dt):
					_lift(f, float(Tuning.value("party.magic").raise.wind_mps), float(mode.accel) * dt * 2.0)
				continue
			_lift(f, float(mode.v_up), float(mode.accel) * dt)
		elif mode.get("mode") == "push" and not lifted.has(id):
			if fx.f < fx.rise_f + int(mode.after_f):
				continue
			lifted[id] = true
			if friends != null and not friends.thrown_up(f):
				continue
			_lift(f, float(mode.v_up) if friends == null else float(Tuning.value("party.magic").raise.geyser_mps))
		if not seen.has(id):
			seen[id] = true
			if coupling != null:
				coupling.rider(f)
			var hit: Dictionary = RaiseData.dict("raise.lab").hit_J
			if hit.has(fx.school) and not (friends != null and is_instance_valid(caster) and SpellHits.teammate(caster.slot, f)):
				_hit(f, float(hit[fx.school]) * spec.power, Vector3.UP, contacts.get(id, {}))


func _lift(f: Fighter, speed: float, step := INF) -> void:
	if friends != null:
		# His feet leave the floor as in a jump of his own: else his legs draw him down again within a hand's breadth of it.
		f.jump_t = maxf(f.jump_t, 2.0 * speed / f.gravity if step == INF else 0.15)
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var dv := minf(step, speed - p.linear_velocity.y)
		if dv > 0.0:
			p.apply_central_impulse(Vector3.UP * p.mass * dv)


func _hit(f: Fighter, impulse: float, direction: Vector3, contact: Dictionary) -> void:
	if not is_instance_valid(HitQueue.current):
		return
	var h := HitEvent.new()
	h.caster_id = caster.slot if is_instance_valid(caster) else -1
	h.spell_name = "raise"
	h.school = spec.subject
	h.kind = "cut" if fx.school == "blades" else spec.damage_kind
	h.heat = spec.heat
	h.wet = spec.wet
	# Fire and water are area effects. Ice and the hunting blade carry
	# an actual body contact from the physical query.
	var part: VoxelPart = contact.get("part", f.torso)
	h.point = contact.get("at", part.global_position)
	h.part = String(part.part_name)
	h.normal = -direction
	h.can_sever = false
	h.velocity = direction * Tuning.f("spell.raise_speed_mps")
	h.mass_kg = impulse / h.velocity.length()
	HitQueue.current.push(h, f, part, impulse, h.point, fx.id, direction)


## Blades spend one summon slot. The reverse patrol follows its owner and
## catches a single soft projectile touching the moving edge.
func _blade(dt: float) -> void:
	if fx.f < fx.top_f or not is_instance_valid(fx._col):
		blade_at = fx.at + Vector3.UP * fx.top_y
		return
	if fx.f >= fx.hold_end_f or (guarding and (not is_instance_valid(caster) or not caster.alive)):
		retire()
		return
	if trial:
		return
	if guarding:
		var angle := fx.t * TAU * Tuning.f("orbit.rev_per_s")
		blade_at = caster.torso.global_position + Vector3(cos(angle), 0, sin(angle)) * float(Tuning.arr("orbit.ring_radius_m")[spec.size_class])
		_intercept(dt)
	else:
		_seek(dt)
	if not retired:
		fx._col.global_position = blade_at
		fx._col.rotation.y = fx.t * TAU * float(VfxData.school("blades", "motion").spin_rps)


func _intercept(dt: float) -> void:
	if not is_instance_valid(SolidPieces.current):
		return
	for p: SolidPieces.Piece in SolidPieces.current.pieces:
		if p.caster == caster or p.form != "bolt" or not p.in_flight() or p.cls not in ["liquid", "plasma", "gust", "brittle"]:
			continue
		var at := Geometry3D.get_closest_point_to_segment(blade_at, p.pos, p.pos + p.vel * dt)
		if at.distance_to(blade_at) > Tuning.f("orbit.intercept_reach_m") or not _clear(blade_at, at):
			continue
		p.state = SolidPieces.GONE
		p.outcome = "intercept"
		if p.on_contact.is_valid():
			p.on_contact.call(p, {"at": at, "body": false, "ward": true, "kind": "intercept", "normal": -p.vel.normalized(), "floor": false, "J": 0.0})
		retire()
		return


func _clear(a: Vector3, b: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(a, b, VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)).is_empty()


func _seek(dt: float) -> void:
	var victim: Fighter
	var near := INF
	for f: Fighter in SolidPieces.fighters():
		if not is_instance_valid(f) or f == caster or not f.alive or not is_instance_valid(f.torso):
			continue
		if is_instance_valid(caster) and (f.team == caster.team or SpellHits.teammate(caster.slot, f)):
			continue
		var d := f.torso.global_position.distance_to(blade_at)
		if preload("res://scripts/duel/pairs/scent_hunt.gd").prefer(f, caster, victim, d, near) and _clear(blade_at, f.torso.global_position):
			near = d
			victim = f
	if victim == null:
		return
	var target := victim.torso.global_position
	var dir := blade_at.direction_to(target)
	var step := dt * Tuning.f("spell.raise_speed_mps")
	if near > Tuning.f("orbit.strike_reach_m"):
		blade_at = blade_at.move_toward(target, step)
		return
	var surface := Surface.first(get_world_3d().direct_space_state, blade_at, target, victim)
	if surface.is_empty():
		return
	var reach := minf(Tuning.f("orbit.strike_reach_m"), fx.body_m * 0.5)
	if blade_at.distance_to(surface.at) > reach:
		blade_at = blade_at.move_toward(surface.at, step)
		return
	if fx.t < next_cut:
		return
	next_cut = fx.t + Tuning.f("orbit.strike_interval_s")
	if not DuelWard.area_take(victim, blade_at, 1.0 / Tuning.i("blades.raise_cuts"), spec.charge, "blades"):
		_hit(victim, fx.J / Tuning.i("blades.raise_cuts"), dir if not dir.is_zero_approx() else Vector3.UP, surface)
		if coupling != null:
			coupling.rider(victim)
	blade_cuts += 1
	if blade_cuts >= Tuning.i("blades.raise_cuts"):
		retire()
