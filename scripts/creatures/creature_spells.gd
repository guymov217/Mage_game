extends Node3D
## Trial-only spell executor. Input comes from Caster.cast, including echoes and
## miscasts. World queries and timed effects run on the director's physics clock.
## Each cast retains its own SpellSpec. Several projectiles can be airborne while
## the player is already drawing a different school.
## The look is the VFX toolkit's, through the one presentation path (SpellPresenter): every cast plays its form's effect
## draw-only (this executor owns the blow and the contact), the Bolt riding the live shot, the impact at the contact.

signal chained(spell_id: int, first: Creature, second: Creature, pulse: HitEvent)
const Chain := preload("res://scripts/creatures/chain_lightning.gd")
const Trace := preload("res://scripts/creatures/creature_trace.gd")
const COVER := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
const BODIES := COVER | VoxelPart.LAYER_BODY
const SOLID := ["earth", "ice", "metal", "blades", "nature", "life", "necromancy", "magnetism"]
const FLUID := ["water", "blood"]
static var SEGMENT := Vector3.ZERO # a Wall panel (creature_spells.json wall_segment_m)

var director
var _cfg: Dictionary = {}
var _casts: Array[CastEvent] = []
var _shots: Array[Dictionary] = []
var _fields: Array[Dictionary] = []
var _summons: Array[Node] = []    # live personal Raise bodies, guards and mouths, in arrival order
var _debris: Array[Dictionary] = []
var _probe := SphereShape3D.new()
var _epoch := 0
var _spell_id := 0
var _events: Dictionary = {}
var _vfx: VfxDirector = null
var pairs: Node = null        # UniquePairs: an ordered pair that owns its whole spell takes its cast from here
var bolt_observer: Callable # optional Atlas HUD coach, observes resolved player shots only


## A released spell can have several copies, contacts or pulses. Resolve
## the player's own stroke once, even if the first hit ends the room.
const Records := preload("res://scripts/ordan/book/cast_record.gd")
var _pending_notes := {}


func _resolve_note(id: int, surface: String) -> void:
	if not _pending_notes.erase(id):
		return
	var ev := event_for(id)
	if ev != null:
		Records.trial(ev,surface)


func _settle_notes(leaving := false) -> void:
	if _pending_notes.is_empty():
		return
	var live := {}
	if not leaving:
		for shot in _shots:
			if not shot.enemy:
				live[shot.id] = true
		for field in _fields:
			if not field.enemy:
				live[field.id] = true
		if is_instance_valid(pairs):
			for c in pairs._alive():
				live[c.trial_id] = true
	for id: int in _pending_notes.keys():
		if not live.has(id):
			_resolve_note(id,"")


func _exit_tree() -> void:
	_settle_notes(true)


func _ready() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures/creature_spells.json"))
	for key in data:
		if data[key] is Dictionary:
			_cfg[key] = data[key].value
	var seg: Array = _cfg.wall_segment_m
	SEGMENT = Vector3(seg[0], seg[1], seg[2])


func clear() -> void:
	_settle_notes(true)
	_epoch += 1
	_casts.clear()
	_events.clear()
	while not _summons.is_empty():
		_retire_summon(_summons.pop_front())
	for s in _shots:
		SpellPresenter.drop(s.get("fx"))
	for f in _fields:
		SpellPresenter.drop(f.get("fx"))
	_shots.clear()
	_fields.clear()
	# Includes small spell fragments lodged on a moving body outside this subtree.
	for piece in _debris:
		_release_piece(piece)
	_debris.clear()
	for item in get_children():
		_dispose(item)


func _dispose(item) -> void:
	if not is_instance_valid(item) or item.is_queued_for_deletion():
		return
	if item is CollisionObject3D:
		item.collision_layer = 0
	for child in item.get_children():
		if child is Breakable:
			child.away()
		elif child is CollisionObject3D:
			child.collision_layer = 0
	item.queue_free()


func launch(ev: CastEvent) -> void:
	if ev != null and ev.spec != null and not (is_instance_valid(pairs) and pairs.launch(ev)):
		_casts.append(ev)


## A pair's cast takes a number like any other spell, so a creature's puzzle can ask which drawing struck it.
func enroll(ev: CastEvent) -> int:
	_spell_id += 1
	_events[_spell_id] = ev
	if not director.finished and director.has_meta("course_step") and ev.stroke != null:
		_pending_notes[_spell_id] = true
	return _spell_id


func landed(id: int) -> void:
	_resolve_note(id, "body")


func hostile(a: Creature, school: String, at: Vector3, power: float) -> void:
	if is_instance_valid(a):
		var start := a.pos()
		if a.has_meta(&"ord_sleeve"):
			var link: Variant = a.get_meta(&"ord_sleeve")
			if is_instance_valid(link):
				var exit: Vector3 = link.launch_point(a, start)
				at += exit - start
				start = exit
		hostile_from(a, start, school, at, power)


func hostile_from(a: Creature, origin: Vector3, school: String, at: Vector3, power: float = 1.0,
		payload: String = "") -> Dictionary:
	if not is_instance_valid(a) or not a.alive:
		return {}
	var direction := origin.direction_to(at)
	if direction.is_zero_approx():
		direction = Vector3.FORWARD
	_shot(origin, direction * float(_cfg.hostile_speed), float(_cfg.hostile_radius),
			school, power, null, _parts(a), 0.0, true, payload, {}, a.get_instance_id())
	return _shots.back()


func event_for(spell_id: int) -> CastEvent:
	return _events.get(spell_id)


func replay(a: Creature, ev: CastEvent, at: Vector3, origin := Vector3.INF) -> void:
	if is_instance_valid(a) and a.alive and ev != null and ev.spec != null:
		_execute(ev, a, at, origin)


func advance(dt: float) -> void:
	# A killing blow can end the room synchronously. Never finish that step in
	# a newly opened room, or advance a reflected shot in its birth step.
	var generation := _epoch
	var flights := _shots.duplicate()
	while not _casts.is_empty():
		_execute(_casts.pop_front())
		if generation != _epoch:
			return
	for s in flights:
		var consumed := _travel(s, dt)
		if generation != _epoch:
			return
		if consumed:
			if not s.enemy and bolt_observer.is_valid():
				bolt_observer.call(s)
			_dispose(s.visual)
			_shots.erase(s)
	for field in _fields.duplicate():
		var expired := _field_step(field, dt)
		if generation != _epoch:
			return
		if expired:
			_end_fx(field)
			_dispose(field.visual)
			_fields.erase(field)
	_settle_notes()
	var loads := {}
	for i in range(_debris.size() - 1, -1, -1):
		var piece: Dictionary = _debris[i]
		piece.life -= dt
		if piece.has("actor") and not _follow_shard(piece):
			piece.life = 0.0
		elif _knocked(piece, dt):
			piece.life = 0.0   # (a hard knock shook it out: lodge.stay "knock")
		if piece.life <= 0.0 or not is_instance_valid(piece.node):
			_release_piece(piece)
			_debris.remove_at(i)
		elif piece.has("actor"):
			loads[piece.body] = float(loads.get(piece.body,0.0)) + float(piece.kg)
	# A fold or drop merge rebuilds dry masses even when the torso is reused.
	for body in loads:
		var kg := float(body.material_kg) + float(loads[body])
		if not is_equal_approx(body.mass,kg):
			body.mass = kg


func _execute(ev: CastEvent, source: Creature = null, target := Vector3.ZERO, origin := Vector3.INF) -> void:
	var spec := ev.spec
	var enemy := source != null
	var tip := origin if origin.is_finite() else (source.pos() if enemy else ev.tip)
	var personal: bool = not enemy and not director.finished and director.has_meta("course_step") and ev.stroke!=null
	if spec.backfire:
		if personal:
			Records.trial(ev,"")
		if not enemy:
			# (the school blows up at the wand: SpellFx's backfire variant, bible 3.3)
			SpellPresenter.play(_fx(), "bolt", SpellPresenter.opts_of(spec, tip, tip + ev.aim_dir, {"draw_only": true, "view": "caster"}))
			director.strike_at(tip, spec.subject, spec.power, spec.payload)
		return
	_spell_id += 1
	if not enemy:
		_events[_spell_id] = ev
		if personal:
			_pending_notes[_spell_id] = true
	var generation := _epoch
	var focus := target if enemy else ev.lock_point
	var axis := tip.direction_to(target) if enemy else ev.aim_dir
	if not enemy and spec.form == "bolt" and ev.stroke != null:
		# After a stroke that ends low his wand hangs by his shins. A spell as wide as a fist that began there broke on the ice he
		# stands on or on the chips at his feet, whatever he aimed at: it begins no lower than his belt.
		# From there it is aimed anew at what the crosshair lies on (else it would pass above it by as much), and whatever had turned
		# the shot aside turns it as far now.
		var belt := maxf(tip.y,director.player().y-float(_cfg.belt_m))
		var was := tip.direction_to(focus)
		if belt > tip.y and focus.is_finite() and tip.distance_to(focus) > 0.3:
			tip.y = belt
			var now := tip.direction_to(focus)
			var bend := axis.normalized().angle_to(was)
			axis = now if bend < 0.001 else Quaternion(was,axis.normalized())*now
	var led := {}   # (what is sent off inside the gold ring goes to its middle, along the line that was found open, not lobbed over it)
	if not enemy and spec.form == "bolt" and ev.stroke != null and is_instance_valid(director.clue):
		led = director.clue.lead(tip,focus,spec.speed_mps,spec.radius_m*float(_cfg.bolt_core))
		if not led.is_empty():
			tip = led.from
			focus = led.to
			axis = tip.direction_to(focus)
	if not enemy and spec.form=="bolt" and director.yard.name=="Observatory":
		axis = preload("res://scripts/creatures/storm_boss.gd").bend(director.active,tip,axis)
	if enemy and not origin.is_finite() and source.has_meta(&"ord_sleeve") and spec.form in ["bolt","beam","burst"]:
		var link: Variant = source.get_meta(&"ord_sleeve")
		if is_instance_valid(link):
			var start: Vector3 = link.launch_point(source,tip)
			focus += start-tip
			tip = start
	if enemy and source.has_meta(&"ord_lit_half") and spec.form in ["bolt","beam","burst"]:
		var lamp_side: Variant = source.get_meta(&"ord_lit_half")
		if is_instance_valid(lamp_side):
			axis = lamp_side.tilt(source,axis,"")
			focus = tip + axis*tip.distance_to(focus)
	var shooter: Fighter = source if enemy else director.wizard.f
	# All dots point at the same dictionary. Its first contact consumes
	# the opportunity even when there is no second creature within range.
	var hop := {}
	if not enemy and spec.subject == "lightning" and Chain.eligible(director, ev):
		hop.armed = true
	for i in spec.copies:
		var offset := spec.spread_deg * (float(i) - (spec.copies - 1) * 0.5)
		var aim := axis.rotated(Vector3.UP, deg_to_rad(offset)).normalized()
		var distance := tip.distance_to(focus)
		match spec.form:
			"bolt":
				var carry: Vector3 = Grammar.extras(spec).get("carry_lateral", Vector3.ZERO)
				var velocity: Vector3 = aim * spec.speed_mps + (carry.rotated(Vector3.UP,PI) if enemy else carry)
				var g := 0.0
				if spec.arc and led.is_empty():
					g = float(_cfg.arc_gravity)
					velocity.y += 0.5 * g * distance / maxf(spec.speed_mps, 0.1)
				elif not led.is_empty() and led.over > 0.0:
					var flight := distance / maxf(spec.speed_mps, 0.1)
					g = 8.0 * float(led.over) / (flight * flight)   # (over what lies low between them, and down on the marked place)
					velocity.y += 0.5 * g * flight
				var r := spec.radius_m * float(_cfg.bolt_core)
				_shot(_clear(tip, velocity, r), velocity, r, spec.subject, spec.power, spec, _parts(shooter), g, enemy, spec.payload, hop, source.get_instance_id() if enemy else 0)
				if not led.is_empty() and not _shots.is_empty() and _shots.back().id == _spell_id:
					_shots.back().led = focus
					if director.clue.step.has("slot"):
						director.clue.sent[_spell_id] = int(director.clue.step.slot)
			"burst":
				_burst(tip, aim, spec, source)
			"beam", "nova", "imbue":
				_field(spec, tip, aim, source, origin)
			"wall", "raise", "rune":
				# Only place on this side of the first obstruction.
				var dest := tip + aim * distance
				var hit := _ray(tip, dest)
				if not hit.is_empty():
					dest = hit.position
				var foot := Vector3(dest.x, 0.0, dest.z)
				var facing := Vector3(aim.x, 0.0, aim.z).normalized()
				if facing.is_zero_approx():
					facing = Vector3.FORWARD
				if spec.form != "rune":
					foot -= facing * (SEGMENT.z * 0.5)
				_field(spec, foot, facing, source)
		if generation != _epoch:
			return


func _parts(f: Fighter) -> Array[RID]:
	var ids: Array[RID] = []
	for p in f.parts:
		if is_instance_valid(p) and p is CollisionObject3D:
			ids.append(p.get_rid())
	return ids


func _ray(start: Vector3, finish: Vector3, mask: int = COVER, skip: Array[RID] = []) -> Dictionary:
	if start.is_equal_approx(finish):
		return {}
	var query := PhysicsRayQueryParameters3D.create(start, finish, mask, skip)
	query.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(query)


## The camera lock and both moving and sustained spells use the same trace.
## Keep wizard limbs and masonry in Jolt. Creature proxies are replaced by
## a sweep through only the live cells of each articulated mesh.
func raycast(start: Vector3, finish: Vector3) -> Dictionary:
	return _sweep(start, finish-start, 0.0, [], false)


## A wizard thrown to the floor has his wand on it: what leaves the wand away from the stone does not land in that stone.
func _clear(tip: Vector3, way: Vector3, radius: float) -> Vector3:
	if radius <= 0.0:
		return tip
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = VoxelPart.LAYER_WORLD
	_probe.radius = radius
	query.shape = _probe
	query.transform = Transform3D(Basis.IDENTITY, tip)
	var rest := get_world_3d().direct_space_state.get_rest_info(query)
	if rest.is_empty() or (rest.normal as Vector3).dot(way) <= 0.0:
		return tip
	var normal: Vector3 = rest.normal
	return tip + normal * maxf(0.0, radius + 0.01 - (tip - (rest.point as Vector3)).dot(normal))


func _sweep(start: Vector3, delta: Vector3, radius: float, skip: Array, enemy: bool) -> Dictionary:
	if delta.is_zero_approx():
		return {}
	var targets: Array = director.active.duplicate()
	targets.append_array(director.fallen)
	var ignored: Array[RID] = []
	ignored.assign(skip)
	for a: Creature in targets:
		if is_instance_valid(a):
			ignored.append_array(_parts(a))
	for f in _fields:
		if f.enemy == enemy and f.has("curtain"):
			ignored.append(f.curtain.get_rid())
	var hit := _world_hit(start,delta,radius,ignored,enemy)
	var limit := float(hit.get("fraction",1.0))
	if not enemy and director.visitors:
		var guest: Dictionary = director.visitors.raycast(start,start+delta,radius)
		if not guest.is_empty() and (hit.is_empty() or guest.fraction < limit):
			hit = guest
			limit = guest.fraction
	for a: Creature in targets:
		if not is_instance_valid(a) or a.is_queued_for_deletion() or skip.has(a.torso.get_rid()):
			continue
		if a.alive and a.cid == "ink_whale" and a.memory.get("mode","") != "breach":
			if enemy or not director.Boss.Whale.rising_target(a):
				continue
		var local := Trace.actor(a,start,delta,radius,limit)
		if not local.is_empty() and (hit.is_empty() or local.fraction < limit):
			hit = local
			limit = hit.fraction
	return hit


func _world_hit(start: Vector3, delta: Vector3, radius: float, skip: Array[RID], enemy: bool) -> Dictionary:
	var mask := (BODIES if enemy else COVER) | SpellLayers.LAYER_SPELL
	var world := get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = mask
	query.collide_with_areas = true
	if radius > 0.0:
		_probe.radius = radius
		query.shape = _probe
	while true:
		var hit := {}
		if radius > 0.0:
			query.transform = Transform3D(Basis.IDENTITY, start)
			query.motion = Vector3.ZERO
			query.margin = 0.0
			query.exclude = skip
			# cast_motion ignores starting overlaps.
			var fraction := 0.0
			var info := world.get_rest_info(query)
			if info.is_empty():
				query.motion = delta
				var times := world.cast_motion(query)
				if times.size() < 2 or times[0] >= 1.0:
					return {}
				query.motion = Vector3.ZERO
				fraction = times[1]
				query.transform = Transform3D(Basis.IDENTITY, start + delta * fraction)
				query.margin = 0.0001
				info = world.get_rest_info(query)
			if not info.is_empty():
				hit = {"collider":instance_from_id(info.collider_id), "position":info.point,
						"normal":info.normal,"fraction":fraction,"rid":info.rid,"shape":info.shape}
		if hit.is_empty():
			var ray := PhysicsRayQueryParameters3D.create(start, start+delta, mask, skip)
			ray.collide_with_areas = true
			ray.hit_from_inside = true
			hit = world.intersect_ray(ray)
			if hit.is_empty():
				return {}
			hit.fraction = start.distance_to(hit.position)/delta.length()
		if not enemy or not hit.collider is Area3D or not (hit.collider.has_meta("pool_owner") or hit.collider.has_meta("spell_mark") or hit.collider.has_meta("root_owner")):
			return hit
		# A whale can shoot from a pool without catching its own attack.
		skip.append(hit.rid)
	return {}


func _shot(origin: Vector3, velocity: Vector3, radius: float, school: String, power: float,
		spec: SpellSpec, ignored: Array[RID], gravity := 0.0, enemy := false, payload := "", hop := {}, beast_id := 0) -> void:
	var color := Caster.school_color(school)
	var target = null
	if spec != null and spec.homing and not enemy:
		var best := 0.6
		for a: Creature in director.active:
			var alignment := velocity.normalized().dot(origin.direction_to(a.pos()))
			if alignment > best:
				best = alignment
				target = a
	var s := {"pos": origin, "v": velocity, "radius": radius, "school": school, "power": power,
			"spec": spec, "id": _spell_id, "enemy":enemy, "beast_id":beast_id, "payload": payload, "exclude": ignored, "target": target, "gravity": gravity, "visual": null,
			"color": color, "left": Tuning.f("aim.max_range_m"), "bounces": spec.bounces if spec != null else 0}
	if not hop.is_empty():
		s.hop = hop
	# The Bolt's look rides this live shot (SpellPresenter): its body is drawn where the shot is each frame, its impact
	# where the shot's sweep meets something (_travel); the caster's own or the foe's incoming (threat).
	var to := origin + velocity.normalized() * Tuning.f("aim.max_range_m") if not velocity.is_zero_approx() else origin + Vector3.FORWARD
	var extra := {"draw_only": true, "ride": func() -> Vector3: return s.pos, "threat": enemy, "view": "victim" if enemy else "caster"}
	var o := SpellPresenter.opts_of(spec, origin, to, extra) if spec != null else SpellPresenter.opts_bare(school, origin, to, extra)
	if spec == null and not payload.is_empty() and SpellPresenter.fx_school(payload) != o.school:
		o["variant"] = "mix:" + SpellPresenter.fx_school(payload)
	if not enemy and spec != null and not spec.backfire and spec.quality != RecognitionResult.Quality.CRUMBLE:
		var look := SpellPresenter.trial_signature(school, payload, radius)
		if not look.is_empty():
			o["trial_signature"] = look
	s["fx"] = SpellPresenter.play(_fx(), "bolt", o)
	_shots.append(s)


func _turn(current: Vector3, toward: Vector3, step: float) -> Vector3:
	var cross := current.cross(toward)
	if cross.is_zero_approx():
		return current
	return current.rotated(cross.normalized(), minf(step, current.angle_to(toward)))


func _travel(s: Dictionary, dt: float) -> bool:
	if s.has("master_leaf") and director.Boss.Atlas.counter_page(director,s):
		if is_instance_valid(s.get("fx")):
			s.fx.spent()
		return true
	var spec: SpellSpec = s.spec
	var enemy: bool = s.enemy
	var v: Vector3 = s.v
	var start: Vector3 = s.pos
	if is_instance_valid(s.target) and s.target.alive:
		var toward: Vector3 = preload("res://scripts/duel/pairs/shadow_twin.gd").offer(director.wizard.f,s.target,start,s.target.pos(),int(s.id))
		v = _turn(v, toward - start, float(_cfg.homing_turn) * dt)
	if enemy and spec != null and spec.homing:
		var seeker_id := int(s.get("beast_id",0))
		var viewer: Creature = instance_from_id(seeker_id) as Creature if seeker_id!=0 and is_instance_id_valid(seeker_id) else null
		var phantom: Vector3 = preload("res://scripts/duel/pairs/shadow_twin.gd").offer(viewer if viewer!=null and viewer.has_meta(&"ord_delusion") else null,director.wizard.f,start,director.player(),int(s.id))
		v = _turn(v, phantom - start, float(_cfg.homing_turn)*dt)
	if s.has("led") and is_instance_valid(director.clue):
		# The marked place swings on while the spell is on its way: it bends after it, a little.
		var mark: Vector3 = director.clue.focus()
		if mark.is_finite() and mark.distance_to(s.led) < 1.6 and (float(s.gravity) == 0.0 or mark.distance_to(start) < 3.0) and mark.y > 1.0:
			v = _turn(v,mark-start,float(_cfg.lead_turn)*dt)
	if not enemy and director.has_effect("gravity"):
		for a: Creature in director.active:
			if a.cid == "star_grain":
				var towards := a.pos() - start
				var tangent := towards.cross(Vector3.UP)
				var pull := float(_cfg.star_pull) * (float(_cfg.star_pull_homing_mult) if spec.homing else 1.0)
				v += (towards.normalized() + tangent.normalized()) * pull * dt / maxf(1.0, towards.length() * 0.5)
	var step := v * dt + Vector3.DOWN * (0.5 * float(s.gravity) * dt * dt)
	s.v = v + Vector3.DOWN * float(s.gravity) * dt
	s.left -= step.length()
	if s.left <= 0.0 or step.is_zero_approx():
		if s.get("fx") != null and is_instance_valid(s.fx):
			s.fx.spent()
		return true
	# A dash carries him through an aimed shot, as in a duel (defense.dodge_iframes_s).
	var skip: Array = s.exclude + _parts(director.wizard.f) if enemy and DuelDodge.passing(director.wizard.f) else s.exclude
	var hit := _sweep(start, step, s.radius, skip, enemy)
	if hit.is_empty():
		s.pos = start + step
		return false
	var p: Vector3 = hit.position
	var normal: Vector3 = hit.normal
	var body = hit.collider
	var direction := step.normalized()
	var fx: SpellFx = s.get("fx") if s.get("fx") != null and is_instance_valid(s.fx) else null
	var face := normal if not normal.is_zero_approx() and normal.dot(direction) < 0.0 else -direction
	var arc := {}
	if not enemy and s.has("hop") and s.hop.erase("armed"):
		arc = Chain.choose(self, hit, spec, v.length())
	# Story's ordinary missiles use this sweep, never DuelSpells.released.
	# Only the paid, unreplayed inverted S reaching its own first surface peels a transmutation.
	if not enemy and s.school == "alchemy" and is_instance_valid(pairs) and pairs.live() and not hit.has("visitor"):
		var bead_event: CastEvent = event_for(s.id)
		if bead_event != null and bead_event.spec == spec and pairs.room.paid(bead_event) and preload("res://scripts/duel/pairs/alchemy_bead.gd").reverse(bead_event):
			pairs.alchemy_contact(p)
	if hit.has("visitor"):
		if not enemy:
			_resolve_note(s.id,"body")
		director.visitors.impact(hit.visitor, spec, spec.power, hit.position)
		if fx:
			fx.strike(p, face, "body", body)
		return true
	elif body is VoxelPart:
		if enemy and body.fighter == director.wizard.f:
			if fx:
				fx.strike(p, face, "body", body)
			s.landed = _strike_wizard(start, s.school, s.power, s.payload, hit, v, spec, int(s.get("beast_id", 0)))
			if s.landed and s.has("master_leaf"):
				var hand: String = director.wizard.wand_side()
				var arm: Dictionary = director.wizard.f.arm.get(hand,{})
				if body in [arm.get("fore"),arm.get("upper")]:
					director.disrupt("tremor",2.0,0.02)
		elif enemy and body.fighter is Creature:
			# A stray hostile shot hits the creature in its way like any spell would.
			if fx:
				fx.strike(p, face, "body", body)
			_stray(hit, s.school, s.power, s.payload, direction, v.length())
		elif not enemy and body.fighter is Creature:
			var box: bool = body.fighter.model_id == "foldling_box" and spec.subject == "earth" and spec.form == "bolt" \
					and spec.size_class == RecognitionResult.Size.LARGE and body.fighter.alive
			if fx and not box:
				fx.strike(p, face, "body", body)   # (the impact first: a killing blow may end the room in _contact)
			var generation := _epoch
			var primary := 1.0 - float(arc.get("share", 0.0))
			if _contact(body.fighter, spec, spec.power, p, direction, s.id, hit, v.length(), primary):
				# A folded box returns the intact stone on the actual face normal.
				if normal.is_zero_approx() or normal.dot(direction) >= 0.0:
					normal = -direction
				s.v = v.bounce(normal) * float(_cfg.box_restitution)
				s.pos = p + normal * (float(s.radius) + 0.002)
				if fx:
					fx.graze(p, normal, s.v.normalized())   # (the stone glances off the box and flies back: the look rides on)
				s.enemy = true
				s.exclude = _parts(hit.actor)
				s.target = null
				s.bounces = 0
				return false
			elif fx and box:
				fx.strike(p, face, "body", body)
			elif not arc.is_empty() and generation == _epoch:
				Chain.discharge(self, hit.actor, p, arc, spec, v.length(), s.id)
		elif fx:
			fx.strike(p, face, "body", body)
		return true
	if not enemy:
		_resolve_note(s.id,"ground" if body is Area3D else SpellPresenter.surface_of(body))
	if body is Area3D:
		if fx:
			fx.strike(p, face, "floor")
		if not enemy and body.has_method("chill_fold"):
			body.chill_fold(spec)
		elif not enemy and body.has_method("pop_seed"):
			body.pop_seed(spec)
		_pool(body, spec, p, 0 if enemy else int(s.id),v)
		return true
	if int(s.bounces) > 0 and normal.length_squared() > 0.8:
		_cover(body, p, direction, s.school, s.power)
		s.bounces -= 1
		s.v = v.bounce(normal.normalized())
		s.pos = p + normal * (float(s.radius) + 0.012)
		if fx:
			fx.graze(p, normal, s.v.normalized())
		return false
	if fx:
		fx.strike(p, face, SpellPresenter.surface_of(body))
	if not enemy and s.school=="necromancy" and director.yard.name=="MothHall" and normal.y>0.65:
		director.Boss.Mother.on_floor(director,body,p,s.id)
	if not enemy and s.school=="nature" and director.yard.name=="AtlasHall" and normal.y>0.65:
		director.Boss.Atlas.on_floor(director,body,p,s.id)
	_cover(body, p, direction, s.school, s.power)
	if s.school in SOLID or s.school in FLUID:
		_scatter(s.school, p, normal)
	return true


func _pool(area: Area3D, spec: SpellSpec, p: Vector3, serial := 0, velocity := Vector3.ZERO) -> void:
	if area.has_meta("lesson_target") and spec != null and director.mystery:
		if director.mystery.has_method("strike"):
			director.mystery.strike(area.get_meta("lesson_target"),spec,p,velocity)
			return
		director.mystery.hit(area.get_meta("lesson_target"), spec)
		return
	if area.has_meta("root_owner") and spec != null:
		var had: Array = director.clue.before()
		director.Boss.root_hit(area, spec, p, serial)
		director.clue.judge(had, p, serial)
		return
	if area.has_meta("spell_mark") and spec != null:
		var had: Array = director.clue.before()
		(area.get_meta("spell_mark") as Callable).call(spec, p)   # (a thing of a boss's own, that any of his spells may meet)
		director.clue.judge(had, p, serial)
		return
	if area.has_meta("pool_owner") and spec != null:
		var whale = area.get_meta("pool_owner")
		if is_instance_valid(whale) and whale.alive:
			if whale.memory.has("vault"):
				director.Boss.Whale.seal(whale,area,spec,p,serial)
			else:
				director.pool_hit(whale, area, spec.subject, spec.payload, p)


func _cover(body, at: Vector3, direction: Vector3, school: String, power: float) -> void:
	if body is Breakable and not body.broken:
		var share: Dictionary = _cfg.cover_share
		var factor := float(share.solid) if school in SOLID else float(share.other)
		if school == "fire" and body.kind in ["wood", "ice"]:
			factor = float(share.fire_on_wood_ice)
			# The seed's living trellis ignites from one Fire impact.
			# Only the new sprout has this response, not ordinary props.
			if body.has_meta("greenheart_screen") and power>0.0:
				power = maxf(power,1.0)
		body.struck(at, Tuning.f("cover.strong_hit_J") * factor * power, direction)
	elif body is RigidBody3D and not body.freeze:
		body.apply_impulse(direction * float(_cfg.loose_push_Ns) * power, at - body.global_position)


## A creature's attack touched the wizard where the sweep met him. As on a creature, solid
## matter never passes through or vanishes: a shard or small stone lodges in the struck part,
## a great chunk (or anything the Ward stops) bounces off in pieces, and fluids splash.
func _strike_wizard(origin: Vector3, school: String, power: float, payload: String, hit: Dictionary,
		velocity: Vector3, spec: SpellSpec, beast_id := 0) -> bool:
	var landed: bool = director.strike_at(origin, school, power, payload, null, hit, velocity, spec, beast_id)
	if landed and school == "water" and not director.active.is_empty() and director.active[0].memory.has("vault"):
		director.disrupt("ink",2.0,0.14)
	if not hit.has("position"):
		return landed
	var p: Vector3 = hit.position
	var travel := velocity if not velocity.is_zero_approx() else p - origin
	var normal: Vector3 = hit.get("normal", Vector3.ZERO)
	if normal.is_zero_approx() or normal.dot(travel) > 0.0:
		normal = -travel.normalized()
	var chunk := spec != null and spec.form == "bolt" and spec.size_class == RecognitionResult.Size.LARGE
	if school in SOLID:
		if chunk or not landed:
			_scatter(school, p, normal)
		else:
			var part: VoxelPart = director._host_of(hit.collider, int(hit.get("shape", -1)))
			var kg := float(_cfg.shard_kg[clampi(spec.size_class, 0, 2)]) if spec != null else float(_cfg.hostile_shard_kg)
			_lodge_wizard(part, p, school, kg)
	elif school in FLUID:
		_scatter(school, p, normal)
	return landed


## A hostile shot that meets another creature instead of the wizard hits it as matter does.
func _stray(hit: Dictionary, school: String, power: float, payload: String, direction: Vector3, speed: float) -> void:
	var other = hit.get("actor")
	if not other is Creature or not is_instance_valid(other):
		return
	if school in SOLID:
		_scatter(school, hit.position, -direction)
	director.impact(other, school, "bolt", power, hit.position, direction, payload, hit.get("part", ""), 0, null, speed)


## A shard stuck in the wizard rides the struck part (a child of its body) until it falls away.
func _lodge_wizard(part: VoxelPart, at: Vector3, school: String, kg: float) -> void:
	if not is_instance_valid(part):
		return
	var node := Node3D.new()
	part.add_child(node)
	node.global_position = at
	var entry := {"node": node, "body": null, "kg": kg, "life": float(_cfg.fragment_s), "wizard": part}
	_stay(entry, school, "bolt", kg)
	_debris.append(entry)
	_cap_lodged(entry)
	if not director.yard.headless:
		var sz := pow(kg / float(_cfg.gravel_kg), 1.0 / 3.0)
		var dims: Array = _cfg.lodged_size_m
		_box(node, Vector3.ZERO, Vector3(dims[0], dims[1], dims[2]) * sz, Caster.school_color(school), float(_cfg.lodged_glow))
		node.rotate_x(float(_cfg.lodged_tilt_rad))


func lodged_on_wizard() -> int:
	var n := 0
	for piece in _debris:
		if piece.has("wizard") and is_instance_valid(piece.node):
			n += 1
	return n


func _contact(a: Creature, spec: SpellSpec, power: float, p: Vector3, direction: Vector3,
		cast_id: int, hit: Dictionary, speed := 0.0, share := 1.0) -> bool:
	if not is_instance_valid(a) or (not a.alive and not director.fallen.has(a)):
		return false
	_resolve_note(cast_id,"body")
	var part: String = hit.get("part", "")
	var chunk := spec.subject == "earth" and spec.form == "bolt" and spec.size_class == RecognitionResult.Size.LARGE
	var rebound := chunk and a.alive and a.model_id == "foldling_box"
	var ink := spec.subject == "earth" and a.cid == "ink_drops"
	a.memory.chunk_hit = chunk
	# A shell can take this blow before it reaches the joint. Wait for
	# this exact contact before charging the wearer for a lodged stone.
	var defer_joint: bool = a.has_meta(&"ord_puck_skin") and not chunk and spec.subject in SOLID and spec.form in ["bolt", "burst", "beam"] and not a.memory.get("storm",false)
	var verdict := {}
	var watch := Callable()
	if defer_joint:
		watch = func(_event: HitEvent, target: Creature, _part: VoxelPart, result: Dictionary, trial: int) -> void:
			if target == a and trial == cast_id:
				verdict["ice"] = result.get("blocked", false) and result.get("armor_mat") == "ice"
		director.impact_landed.connect(watch)
	if spec.subject in SOLID and spec.form in ["bolt", "burst", "beam"] and not ink and not (a.alive and a.memory.get("storm",false)):
		if chunk and not rebound:
			_scatter(spec.subject, p, -direction)
		elif not rebound and not defer_joint:
			_lodge(a, a.body_for(part), p, spec, part)
	elif spec.subject in FLUID:
		_scatter(spec.subject, p, -direction)
	director.impact(a, spec.subject, spec.form, power, p, direction, spec.payload, part, cast_id, spec, speed, share)
	if defer_joint:
		director.impact_landed.disconnect(watch)
		if verdict.get("ice", false):
			_scatter(spec.subject, p, -direction)
			return false
		if not ink and is_instance_valid(a) and a.alive:
			_lodge(a, a.body_for(part), p, spec, part)
	# A drop scatters synchronously. Its original actor keeps the largest
	# portion, potentially with an entirely new cell grid and rigid bodies.
	if ink:
		if is_instance_valid(a) and a.alive:
			_lodge(a, a.torso, p, spec, part)
		else:
			_scatter(spec.subject, p, -direction)
	return rebound


func _burst(tip: Vector3, aim: Vector3, spec: SpellSpec, source: Creature = null) -> void:
	var angle := deg_to_rad(float(_cfg.cone_degrees))
	var reach := spec.radius_m
	var generation := _epoch
	var targets: Array = director.active.duplicate()
	targets.append_array(director.fallen)
	var contacts: Array = []   # (where the cone really landed: BurstFx draws its strikes there)
	if source == null and director.visitors:
		contacts.append_array(director.visitors.burst(tip,aim,spec,angle,reach))
		if not contacts.is_empty():
			_resolve_note(_spell_id,"body")
	if source != null:
		var diff: Vector3 = director.player() - tip
		if diff.length() <= reach and diff.normalized().dot(aim) >= cos(angle):
			var hit := _sweep(tip, diff, 0.0, _parts(source), true)
			if hit.get("collider") is VoxelPart and hit.collider.fighter == director.wizard.f:
				contacts.append({"at": hit.position, "surface": "body"})
				_strike_wizard(tip, spec.subject, spec.power, spec.payload, hit, Vector3.ZERO, spec, source.get_instance_id())
		targets.clear()
	for a: Creature in targets:
		if not is_instance_valid(a) or a.is_queued_for_deletion():
			continue
		var diff := a.pos() - tip
		var radius := float(a.cfg.radius)
		var near := maxf(0.0, diff.length() - radius)
		if near > reach or (diff.dot(aim) + radius < diff.length() * cos(angle)):
			continue
		# Shoot the closest visible part of each target in the cone. A nearer
		# wall or body occludes that sample, never damage through solid cover.
		var towards: Array[Vector3] = [aim, diff.normalized()]
		for body: VoxelPart in a.parts:
			towards.append(tip.direction_to(body.global_position))
		for dir in towards:
			if dir.dot(aim) < cos(angle):
				continue
			var hit := _sweep(tip, dir*reach, 0.0, [], false)
			if hit.get("actor") != a:
				continue
			contacts.append({"at": hit.position, "surface": "body"})
			_contact(a, spec, spec.power*(1.0-float(_cfg.burst_falloff)*float(hit.fraction)),hit.position,dir,_spell_id,hit)
			if generation != _epoch:
				return
			break
	var cover := _sweep(tip, aim*reach, 0.0, _parts(source) if source else [], source != null)
	if source == null and spec.subject == "air" and aim.y < 0.0 and not cover.is_empty() and cover.position.y <= 0.35 and not cover.collider is Area3D and not cover.has("actor"):
		director.Boss.updraft(director.active, spec, cover.position)
	if not cover.is_empty() and not cover.has("actor"):
		if not cover.collider is VoxelPart:
			_resolve_note(_spell_id,"ground" if cover.collider is Area3D else SpellPresenter.surface_of(cover.collider))
			contacts.append({"at": cover.position, "surface": SpellPresenter.surface_of(cover.collider)})
		if cover.collider is Area3D:
			_pool(cover.collider, spec, cover.position)
		elif not cover.collider is VoxelPart:
			_cover(cover.collider, cover.position, aim, spec.subject, spec.power)
	if generation == _epoch:
		_burst_look(tip, aim, reach, spec, source, contacts)


## The Burst's cone (BurstFx), its strikes drawn where the cone landed (`contacts`).
func _burst_look(tip: Vector3, aim: Vector3, reach: float, spec: SpellSpec, source: Creature, contacts: Array) -> void:
	SpellPresenter.play(_fx(), "burst", SpellPresenter.opts_of(spec, tip, tip + aim * reach, {"draw_only": true, "contacts": contacts,
		"threat": source != null, "view": "victim" if source != null else "caster"}))


## A story Raise lives under its field anchor. Bone guards and mouths
## live directly in the yard. Register the actual bodies, not the cast
## that might later create one. A failed placement costs no live slot.
func summon_space() -> bool:
	for i in range(_summons.size() - 1, -1, -1):
		var body: Variant = _summons[i]
		if is_instance_valid(body) and not body.is_queued_for_deletion() and body.has_meta(&"raised_by") \
				and body.is_inside_tree() and not body.get_parent().is_queued_for_deletion():
			continue
		_summons.remove_at(i)
		_retire_summon(body)
	return _summons.size() < Tuning.i("duel.max_summons")


func register_summon(body: Node) -> void:
	if body.get_meta(&"raised_by", -1) != director.wizard.f.get_instance_id() or body in _summons:
		return
	if not summon_space():
		_retire_summon(_summons.pop_front())
	_summons.append(body)


func _retire_summon(body: Variant) -> void:
	if not is_instance_valid(body):
		return
	var anchor: Node = body.get_parent()
	if not body.is_queued_for_deletion():
		body.retire()    # also frees any live grip, collision and Raise effect
	# A retired Rising may still be under its anchor until the frame ends.
	for field in _fields:
		if field.visual == anchor:
			_dispose(anchor)
			_fields.erase(field)
			return


func _field(spec: SpellSpec, at: Vector3, axis: Vector3, source: Creature = null, origin := Vector3.INF) -> void:
	var root := _anchor(at)
	var kind := spec.form
	var field := {"id": _spell_id, "enemy": source != null, "source": source, "beast_id": source.get_instance_id() if source != null else 0, "visual": root, "spec": spec, "axis": axis, "next": 0.0,
			"origin": origin, "life": spec.duration_s, "center": at, "panels": [], "reach": spec.radius_m}
	# A replayed Ray which actually left through this opening follows
	# its live exit until sealed. A field placed remotely keeps its anchor.
	if kind == "beam" and source != null and not origin.is_finite() and source.has_meta(&"ord_sleeve") and not at.is_equal_approx(source.pos()):
		field["sleeve"] = source.get_meta(&"ord_sleeve")
		field["start"] = at
	if kind in ["wall", "rune"] or (kind == "raise" and field.enemy):
		var cap := int(_cfg.rune_cap) if kind == "rune" else Tuning.i("duel.max_walls")
		if kind == "raise":
			cap = Tuning.i("duel.max_summons")
		var same: Array[Dictionary] = []
		for prev in _fields:
			if prev.spec.form == kind and prev.enemy == field.enemy:
				same.append(prev)
		if same.size() >= cap:
			_end_fx(same.front())
			_dispose(same.front().visual)
			_fields.erase(same.front())
	match kind:
		"wall":
			_wall(field)
			if director.mystery:
				director.mystery.wall(field)
	field["fx"] = _field_look(field, at, axis, source)
	if kind == "beam" and field.fx is BeamFx and is_instance_valid(director.yard.sound):
		var owner_name := String(source.name) if source != null else String(director.wizard.name)
		director.yard.sound.attach_beam(spec, field.fx, owner_name)
	if kind == "raise" and source == null:
		if not is_instance_valid(field.fx):
			_dispose(root)
			return
		for body: Node in root.get_children():
			if body.has_meta(&"raised_by"):
				register_summon(body)
	_fields.append(field)
	if kind in ["wall","raise","rune","imbue"]:
		_resolve_note(field.id,{"wall":"wall","raise":"ground","rune":"rune","imbue":"weapon"}[kind])
	if kind == "raise" and source == null and field.fx != null and spec.subject in ["life","necromancy"]:
		director.Boss.Whale.raise_lid(director.active,at,spec)


## The field's look through the one presentation path (SpellPresenter): the Beam (BeamFx, its contact the executor's own
## sweep, _beam), the Wall's curtain (WallFx; earth and ice are the Breakable panels, _wall), the Nova (NovaFx: the wave
## at the cast, then the school's aura on the caster while the field pulses), the Rune (RuneFx: it dives, carves and waits,
## and bursts when _field_step fires it). Raise is the panels; Imbue goes through the form hooks (no ImbueFx yet).
func _field_look(field: Dictionary, at: Vector3, axis: Vector3, source: Creature) -> SpellFx:
	var spec: SpellSpec = field.spec
	var enemy := source != null
	var tip: Vector3 = (field.origin as Vector3) if (field.origin as Vector3).is_finite() else (source.pos() if enemy else director.hand())
	var base := {"draw_only": true, "threat": enemy, "view": "victim" if enemy else "caster"}
	var d := _fx()
	match spec.form:
		"beam":
			tip = field.get("start", tip)
			base.merge({"hold_s": spec.duration_s, "tip": func() -> Vector3: return field.get("start", tip),
				"aim_fn": func(_t: float) -> Vector3: return (field.get("start", tip) as Vector3) + (field.axis as Vector3) * 10.0,
				"contact_fn": func(_o: Vector3, _dir: Vector3, max_m: float) -> Dictionary: return field.get("contact", {"hit": false,
					"point": (field.get("start", tip) as Vector3) + (field.axis as Vector3) * max_m, "normal": -(field.axis as Vector3), "surface": "none", "collider": null})})
			return SpellPresenter.play(d, "beam", SpellPresenter.opts_of(spec, tip, tip + axis * 10.0, base))
		"raise":
			if not enemy:
				base["caster_fighter"] = director.wizard.f
			return preload("res://scripts/spells/duel_raise.gd").spawn(field.visual, spec, tip, at, d, base)
		"wall":
			if not (field.has("curtain")):
				return null   # (earth, ice: the Breakable panels are the wall)
			var o := SpellPresenter.opts_of(spec, tip, at, base)
			if not (String(o.school) in SpellPresenter.CURTAIN):
				o["school"] = "fire"   # (a school whose stand-in is solid matter: the generic curtain)
			o["meta"] = {"wall_hold_s": spec.duration_s, "wall_preview": false}
			return SpellPresenter.play(d, "wall", o)
		"rune":
			var o := SpellPresenter.opts_of(spec, tip, at, base)
			o["meta"] = {"rune_auto": false, "rune_wait_s": spec.duration_s, "rune_preview": false}
			return SpellPresenter.play(d, "rune", o)
		"nova":
			if enemy:
				return null
			var feet := Vector3(director.player().x, 0.0, director.player().z)
			var tg := []
			for a: Creature in director.active:
				if is_instance_valid(a) and a.alive and Vector2(a.pos().x - feet.x, a.pos().z - feet.z).length() <= spec.radius_m + float(a.cfg.radius):
					tg.append({"name": a.cid, "pos": Vector3(a.pos().x, 0.0, a.pos().z), "radius": float(a.cfg.radius), "surface": "body"})
			var wave := SpellPresenter.opts_of(spec, tip, tip + axis, base)
			wave.merge({"origin": feet, "targets": tg})
			SpellPresenter.play(d, "nova", wave)
			var aura := SpellPresenter.opts_of(spec, tip, tip + axis, base)
			aura.merge({"aura": true, "wizard": director.wizard, "hold_s": spec.duration_s})
			return SpellPresenter.play(d, "nova", aura)
		"imbue":
			if enemy:
				return null
			var o := SpellPresenter.opts_of(spec, tip, tip + axis, base)
			o.merge({"wizard": director.wizard, "hold_s": spec.duration_s})
			return SpellPresenter.play(d, "imbue", o)
	return SpellPresenter.play(d, spec.form, SpellPresenter.opts_of(spec, tip, at, base)) if spec.form in SpellPresenter.UNBUILT else null


## A field's look ends with it: a held beam retracts, a curtain comes down its own way, a waiting glyph goes out.
func _end_fx(field: Dictionary) -> void:
	var fx: SpellFx = field.get("fx")
	if fx == null or not is_instance_valid(fx) or fx.done:
		return
	match String(field.spec.form):
		"beam":
			SpellPresenter.release_beam(fx)
		"wall":
			if fx.wall == null:
				SpellPresenter.drop(fx)   # (gone before its first frame: nothing drawn yet)
			elif fx.wall.break_f < 0:
				fx.wall.start_break(false, Vector3.ZERO)
		"rune":
			if fx.rune == null:
				SpellPresenter.drop(fx)
			elif fx.rune.trig_f < 0 and not fx.rune.expired:
				fx.rune._expire()
		_:
			pass   # (the aura and the hooks run their own time out)


func _fx() -> VfxDirector:
	if _vfx == null or not is_instance_valid(_vfx):
		_vfx = SpellPresenter.director(director.yard)
	return _vfx


func _wall(field: Dictionary) -> void:
	var spec: SpellSpec = field.spec
	var root: Node3D = field.visual
	var axis: Vector3 = field.axis
	root.rotation.y = atan2(axis.x, axis.z)
	var solid := spec.subject in SOLID and spec.subject != "blades"
	var panels := maxi(1, roundi(2.0 * spec.radius_m / SEGMENT.x))
	field.reach = 0.5 * panels * SEGMENT.x
	if solid:
		var kind := "ice" if spec.subject == "ice" else "stone"
		var sz := Vector3(SEGMENT.x, SEGMENT.y, float(_cfg.ice_wall_depth_m) if kind == "ice" else SEGMENT.z)
		for i in panels:
			var x := (float(i) - (panels - 1) * 0.5) * SEGMENT.x
			var wall := Breakable.make(root, "sp_wall_" + kind, kind, Vector3.RIGHT * x, 0.0,
					Courtyard._box(sz), Vector3.UP * sz.y * 0.5, [], {}, not director.yard.headless, spec.power)
			wall.solid_rubble = true
			field.panels.append(wall)
	else:
		# A curtain intercepts projectiles but lets actors cross its live field.
		var curtain := Area3D.new()
		field.curtain = curtain
		curtain.collision_layer = SpellLayers.LAYER_SPELL
		curtain.collision_mask = 0
		var shape := CollisionShape3D.new()
		shape.shape = Courtyard._box(Vector3(field.reach * 2, SEGMENT.y, 0.24))
		curtain.add_child(shape)
		root.add_child(curtain)
		curtain.position.y = SEGMENT.y * 0.5   # (its look: WallFx, _field_look)


func _field_step(field: Dictionary, dt: float) -> bool:
	var spec: SpellSpec = field.spec
	field.life -= dt
	field.next -= dt
	if spec.form == "beam":
		return _beam(field, dt)
	if spec.form in ["nova", "imbue"]:
		if field.enemy and not is_instance_valid(field.source):
			return true
		field.center = field.source.pos() if field.enemy else director.player()
		if spec.form == "imbue" and not field.enemy:
			if not is_instance_valid(field.fx) or field.fx.done:
				return true
			if field.fx.has_method("contact_origin"):
				field.center = field.fx.contact_origin()
		field.visual.global_position = field.center
		field.visual.rotate_y(dt * 1.8)
		_ask_room(field,dt)
	if spec.form == "raise":
		if not is_instance_valid(field.fx) or field.fx.done:
			return true
		if field.fx.reversed or field.fx.top_y <= 0.0:
			return field.life <= 0.0
		_ask_room(field,dt)
	if field.next > 0.0:
		return field.life <= 0.0
	var generation := _epoch
	var center: Vector3 = field.center
	var fired := false
	if not field.enemy and director.visitors:
		fired = director.visitors.field_hit(field)
	if not field.enemy and spec.form == "rune" and director.mystery and director.mystery.has_method("rune"):
		fired = director.mystery.rune(field)
	var axis: Vector3 = field.axis
	var right := Vector3.UP.cross(axis)
	var targets: Array = [null] if field.enemy else director.active.duplicate()
	for a: Creature in targets:
		if not field.enemy and (not is_instance_valid(a) or not a.alive):
			continue
		if not field.enemy and a.cid == "ink_whale" and a.memory.get("mode","") != "breach":
			continue
		var pos: Vector3 = director.player() if field.enemy else a.pos()
		var diff := pos - center
		var radius := float(_cfg.wizard_field_radius_m) if field.enemy else float(a.cfg.radius)
		var height := float(_cfg.wizard_field_height_m) if field.enemy else 0.5 * a.extent.y
		var direction := diff.normalized()
		var power := spec.power
		match spec.form:
			"raise":
				if Vector2(diff.x, diff.z).length() > float(field.fx.radius) + radius or diff.y - height > float(field.fx.top_y):
					continue
				direction = Vector3.UP
				power *= float(_cfg.beam_power)
			"wall":
				if absf(diff.dot(axis)) > SEGMENT.z * 0.5 + radius or absf(diff.dot(right)) > field.reach + radius:
					continue
				if diff.y - height > SEGMENT.y:
					continue
				if not field.panels.is_empty():
					var idx := clampi(floori((diff.dot(right) + float(field.reach)) / SEGMENT.x), 0, field.panels.size()-1)
					if not is_instance_valid(field.panels[idx]) or field.panels[idx].broken:
						continue
				direction = axis if diff.dot(axis) >= 0.0 else -axis
				power *= float(_cfg.beam_power)
			"rune":
				# The dangling bookmark catches the flame below the floating book.
				if not field.enemy and a.memory.has("atlas") and "fire" in [spec.subject,spec.payload] and a.memory.stage == 0:
					pos = director.Boss.Atlas.ribbon(a)
					diff = pos - center
					if Vector2(diff.x,diff.z).length() > spec.radius_m + 0.6:
						continue
				elif Vector2(diff.x, diff.z).length() > spec.radius_m + radius or diff.y - height > 0.14:
					continue
				if not _ray(center + Vector3.UP * 0.1, pos).is_empty():
					continue
				if spec.subject in ["earth", "air"]:
					direction = (direction + Vector3.UP * 1.5).normalized()
				elif spec.subject == "telekinesis":
					direction = -direction
				fired = true
			_:
				if diff.length() > spec.radius_m + radius or not _ray(center, pos).is_empty():
					continue
				power *= float(_cfg.beam_power)
		if field.enemy:
			director.strike_at(center, spec.subject, power, spec.payload, null, {}, Vector3.ZERO, null, int(field.get("beast_id", 0)))
		else:
			var origin := center
			if spec.form == "wall":
				origin += right * clampf(diff.dot(right),-field.reach,field.reach)
				origin.y = clampf(pos.y,0.0,SEGMENT.y)
			var ray := pos - origin
			if ray.is_zero_approx():
				ray = axis
			var contact := Trace.actor(a,origin,ray.normalized()*(ray.length()+radius),0.0)
			if contact.is_empty():
				continue
			var lfx: SpellFx = field.get("fx")
			if lfx != null and is_instance_valid(lfx) and spec.form in ["nova", "imbue"]:
				lfx.graze(contact.position, -direction)   # (the field's pulse lands on him: the school's impact there)
			_contact(a, spec, power, contact.position, direction, field.id, contact)
		if generation != _epoch:
			return true
	if fired:
		var rfx: SpellFx = field.get("fx")
		if rfx != null and is_instance_valid(rfx) and rfx.rune != null:
			# (the glyph bursts: RuneFx's trigger and burst, bible 4.5; carved or not, it goes now)
			if rfx.f >= rfx.rune.carved_f:
				rfx.rune.trip()
			elif rfx.rune.trig_f < 0:
				rfx.rune.trig_f = rfx.rune.carved_f + 1
			field.erase("fx")   # (its own burst and after play on; the field is done)
		return true
	if spec.form != "rune":
		field.next = float(_cfg.pulse_s)
	return field.life <= 0.0


## A campaign puzzle reads the live fields itself (scripts/creatures/puzzles/puzzle.gd).
func _ask_room(field: Dictionary, dt: float) -> void:
	if not field.enemy and director.mystery and director.mystery.has_method("field"):
		director.mystery.field(field,dt)


func _beam(field: Dictionary, dt: float) -> bool:
	var spec: SpellSpec = field.spec
	var enemy: bool = field.enemy
	if enemy:
		if not is_instance_valid(field.source) or not field.source.alive:
			return true
	else:
		if director.drawing() or director.warded() or director.caster.pool.mana <= 0.0:
			return true
		var per_second := float(Grammar.extras(spec).get("beam_mana_per_s", spec.mana_cost))
		director.drain(per_second * dt / spec.copies)
	var start: Vector3 = field.source.pos() if enemy else director.hand()
	if field.origin.is_finite():
		start = field.origin
	var focus: Vector3 = director.player() if enemy else director.yard.magister.aim_hit().point
	if enemy and field.has("sleeve"):
		var link: Variant = field.sleeve
		if is_instance_valid(link) and field.source.has_meta(&"ord_sleeve") and field.source.get_meta(&"ord_sleeve") == link:
			var mouth: Vector3 = link.launch_point(field.source, start)
			focus += mouth - start
			start = mouth
		else:
			field.erase("sleeve")
	var toward := start.direction_to(focus)
	var axis := _turn(field.axis, toward, deg_to_rad(Tuning.f("beam.follow_deg_per_s")) * dt)
	field.axis = axis
	var travel := axis * Tuning.f("aim.max_range_m")
	var skip: Array = _parts(field.source) if enemy else []
	var hit := _sweep(start, travel, spec.radius_m * float(_cfg.beam_core), skip, enemy)
	var p: Vector3 = hit.get("position", start + travel)
	# (BeamFx draws from here to where this sweep met something: the executor's contact is the picture's)
	field["start"] = start
	var hn: Vector3 = hit.get("normal", -axis)
	field["contact"] = {"hit": not hit.is_empty(), "point": p, "normal": hn if not hn.is_zero_approx() else -axis,
		"surface": SpellPresenter.surface_of(hit.get("collider")) if not hit.is_empty() else "none", "collider": hit.get("collider")}
	if field.next <= 0.0 and not hit.is_empty():
		field.next = float(_cfg.pulse_s)
		var body = hit.collider
		var power := spec.power * float(_cfg.beam_power)
		if not enemy:
			_resolve_note(field.id,"ground" if body is Area3D else SpellPresenter.surface_of(body))
		if hit.has("visitor"):
			director.visitors.impact(hit.visitor, spec, power, hit.position)
		elif body is VoxelPart:
			if enemy and body.fighter == director.wizard.f:
				_strike_wizard(start, spec.subject, power, spec.payload, hit, Vector3.ZERO, spec, int(field.get("beast_id", 0)))
			elif enemy and body.fighter is Creature:
				_stray(hit, spec.subject, power, spec.payload, axis, 0.0)
			elif not enemy and body.fighter is Creature:
				_contact(body.fighter, spec, power, p, axis, field.id, hit)
		elif body is Area3D:
			_pool(body, spec, p)
		else:
			_cover(body, p, axis, spec.subject, power)
	return field.life <= 0.0


## How long a lodged piece stays: its material's lodge.stay rule (data/solid_matter.json), as in a wizard in the duel
## (SolidPieces._lodge, CLAUDE.md "SPELL MATTER IS SOLID"; "CREATURES REACT TO EVERY SPELL": solid matter lodges in it as in
## a wizard): "knock", it stays until its part takes a push of hold_dv m/s or more (after lodge.knock_grace_s: the blow that
## lodged it never shakes it out), as stone, metal and bone do; "timed", it melts or works out after s_per_cm x its size in
## cm, held to s (ice, thorns). The material: the first of the school's matter for the form, then of the school's own, that
## lodges at all. A school with none keeps the trial's own fragment_s.
func _stay(entry: Dictionary, school: String, form: String, kg: float) -> void:
	var mats: Array = (SolidMatter.form_matter(school, form) as Array).duplicate()
	mats.append_array(SolidMatter.school(school).get("materials", []) as Array)
	for m: String in mats:
		var lodge: Dictionary = SolidMatter.material(m).get("lodge", {})
		if lodge.is_empty():
			continue
		var stay: Dictionary = lodge.get("stay", {})
		entry.mat = m
		entry.lodge_age = 0.0
		if String(stay.get("mode", "knock")) == "timed":
			var s: Array = stay.s
			var dims: Array = _cfg.lodged_size_m
			var cm := float(dims[1]) * pow(kg / float(_cfg.gravel_kg), 1.0 / 3.0) * 100.0
			entry.life = clampf(float(stay.get("s_per_cm", 0.0)) * cm, float(s[0]), float(s[1]))
		else:
			entry.life = INF
			entry.hold_dv = float(stay.get("hold_dv", float(SolidMatter.rule("lodge.knock_dv_default"))))
		return


## lodge.max_per_wizard (data/solid_matter.json): one more piece in the same body (a creature, or the wizard) and the oldest
## falls out, as in the duel (SolidPieces._limits).
func _cap_lodged(entry: Dictionary) -> void:
	var cap := int(SolidMatter.rule("lodge.max_per_wizard"))
	var owner_of := func(e: Dictionary) -> Variant:
		if e.has("actor"):
			return e.actor
		if e.has("wizard") and is_instance_valid(e.wizard):
			return (e.wizard as VoxelPart).get_parent()
		return null
	var mine: Variant = owner_of.call(entry)
	if mine == null:
		return
	var same := _debris.filter(func(e: Dictionary) -> bool: return float(e.life) > 0.0 and is_same(owner_of.call(e), mine))
	for i in maxi(0, same.size() - cap):
		(same[i] as Dictionary).life = 0.0


## A lodged piece with a knock stay: true when the body it rides took a push of its hold_dv this step (its velocity's change
## in one step), past lodge.knock_grace_s after it lodged (SolidPieces._ride's own test).
func _knocked(piece: Dictionary, dt: float) -> bool:
	if not piece.has("hold_dv"):
		return false
	var body: Variant = piece.get("body") if piece.get("body") != null else piece.get("wizard")
	if not is_instance_valid(body) or not (body is RigidBody3D):
		return false
	var v: Vector3 = (body as RigidBody3D).linear_velocity
	var last: Vector3 = piece.get("last_v", v)
	piece.last_v = v
	piece.lodge_age = float(piece.get("lodge_age", 0.0)) + dt
	return float(piece.lodge_age) > float(SolidMatter.rule("lodge.knock_grace_s")) and (v - last).length() > float(piece.hold_dv)


## The stone belongs to the struck joint, not the scene or the torso.
## Carry it by persistent page coordinates if the paper changes form.
func _lodge(a: Creature, body: VoxelPart, at: Vector3, spec: SpellSpec, part: String) -> void:
	var node := Node3D.new()
	add_child(node)
	node.global_position = at
	var kg := float(_cfg.gravel_kg)
	if spec.form == "bolt":
		kg = float(_cfg.shard_kg[clampi(spec.size_class,0,2)])
	var earth := spec.subject == "earth"
	if earth:
		a.memory.load_kg = float(a.memory.get("load_kg",0.0)) + kg
	body.mass += kg
	var entry := {"node":node, "body":body,"kg":kg,"actor":a,"earth":earth,
			"model":a.model_id, "part":part, "school":spec.subject,
			"cell":Vector3i(-1,-1,-1),"life":float(_cfg.fragment_s),"paper_id":-1}
	_stay(entry, spec.subject, spec.form, kg)
	if earth and a.cid in ["ink_drops","foldling_crane"]:
		entry.life = INF
	_debris.append(entry)
	_cap_lodged(entry)
	if not director.yard.headless:
		var sz := pow(kg/float(_cfg.gravel_kg),1.0/3.0)
		var dims: Array = _cfg.lodged_size_m
		_box(node, Vector3.ZERO, Vector3(dims[0], dims[1], dims[2])*sz, Caster.school_color(spec.subject),float(_cfg.lodged_glow))
		node.rotate_x(float(_cfg.lodged_tilt_rad))


func transfer_load(consumed: Creature, survivor: Creature) -> void:
	for piece in _debris:
		if piece.get("actor") != consumed:
			continue
		if piece.earth:
			survivor.memory.load_kg = float(survivor.memory.get("load_kg",0.0)) + float(piece.kg)
			consumed.memory.load_kg = maxf(0.0,float(consumed.memory.get("load_kg",0.0)) - float(piece.kg))
		piece.actor = survivor
		piece.cell = Vector3i(-1,-1,-1)
		piece.body = survivor.torso
		piece.body.mass += float(piece.kg)


func _follow_shard(piece: Dictionary) -> bool:
	if not is_instance_valid(piece.actor) or piece.actor.is_queued_for_deletion() or not is_instance_valid(piece.node):
		return false
	var a: Creature = piece.actor
	var art = a.visual
	var paper := a.model_id.begins_with("foldling_")
	var cell: Vector3i = piece.cell
	if cell.x < 0 or (a.cid == "ink_drops" and piece.model != a.model_id):
		# Resolve after chip() so it lies in a surviving torn edge.
		cell = a._nearest(piece.node.global_position, piece.part)
		if not art.cells.has(cell):
			cell = a._nearest(piece.node.global_position)
		if not art.cells.has(cell):
			return false
		if paper:
			piece.paper_id = art.paper_id(cell)
		piece.cell = cell
	elif paper:
		cell = art.paper_key(piece.paper_id)
	if not art.cells.has(cell):
		_scatter(piece.school,piece.node.global_position,Vector3.UP)
		return false
	var body := a.body_for(art.part_name_at(cell))
	if is_instance_valid(piece.body) and piece.body != body and piece.model == a.model_id:
		piece.body.mass = maxf(0.001, maxf(piece.body.material_kg, piece.body.mass - piece.kg))
	piece.model = a.model_id
	piece.body = body
	piece.node.global_position = a.torso.to_global(art.posed_point(cell))
	return true


func _scatter(school: String, at: Vector3, normal: Vector3) -> void:
	var fluid := school in FLUID
	var side := normal.cross(Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT).normalized()
	var kind := "fluid" if fluid else "solid"
	var speeds: Array = _cfg.scatter_speed_mps
	for i in int(_cfg.scatter_count[kind]):
		var shard := RigidBody3D.new()
		var size := float(_cfg.scatter_size_m[kind])
		shard.mass = float(_cfg.scatter_kg[kind])
		shard.collision_layer = VoxelPart.LAYER_DEBRIS
		shard.collision_mask = BODIES
		shard.continuous_cd = true
		var shape := CollisionShape3D.new()
		shape.shape = Courtyard._box(Vector3.ONE * size)
		shard.add_child(shape)
		add_child(shard)
		shard.global_position = at + normal * size
		shard.linear_velocity = normal * float(speeds[0]) + side * float(speeds[1]) * (1.0 if i%2 else -1.0) + Vector3.UP * (float(speeds[2]) * i)
		shard.angular_velocity = Vector3(2, 3, -4)
		if not director.yard.headless:
			_box(shard, Vector3.ZERO, Vector3.ONE * size, Caster.school_color(school), 0.15)
		_debris.append({"node": shard, "life": float(_cfg.drop_s) if fluid else float(_cfg.fragment_s)})


func _release_piece(piece: Dictionary) -> void:
	if is_instance_valid(piece.get("body")):
		# Refolding or merging may already have reset the body to its dry mass.
		piece.body.mass = maxf(0.001, maxf(piece.body.material_kg, piece.body.mass - piece.kg))
	if is_instance_valid(piece.get("actor")) and piece.earth:
		var memory: Dictionary = piece.actor.memory
		memory.load_kg = maxf(0.0,float(memory.get("load_kg",0.0))-float(piece.kg))
	_dispose(piece.node)


func _anchor(at: Vector3) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.global_position = at
	n.reset_physics_interpolation()
	return n


func _box(parent: Node3D, at: Vector3, dimensions: Vector3, color: Color, intensity: float) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if intensity > 0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = intensity
	mesh.material = mat
	var part := MeshInstance3D.new()
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.mesh = mesh
	parent.add_child(part)
	part.position = at
	return part
