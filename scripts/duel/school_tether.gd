extends Node
## One Earth, Air or Ice Tether, or Earth Strut, per practice caster. Physics runs on the court's
## clock. TetherFx gets anchor-local endpoints and tension, never controls motion.
const Marks := preload("res://scripts/duel/school_marks.gd")
const Draft := preload("res://scripts/duel/air_draft.gd")
const NAME := "SchoolTether"
var court: Courtyard
var access: Marks
var state := "off"
var fx: SpellFx
var head: SolidPieces.Piece
var source: Wizard
var a: End
var b: End
var spec: SpellSpec
var cfg: Dictionary
var hand := -1
var time_left := 0.0
var window := 0.0
var distance := 0.0
var rest := 0.0
var tension := 0.0
var peak := 0.0
var brace := false
var rigid := false
var _frost_spent := false
var _thaw_at := 0.0
var bend_n := 0.0
var _side := Vector3.ZERO
var tied_count := 0
var last_reason := ""
var _cc_key := 0
var _cc_end := 0.0
var _hold := 0.0
var _lash := 0.0
var _draft_in := 0
var _dashes := 0
var _passing := false
var _ring: TieTimer
var seat := 0
var home: Node      # a friends' room (friends_magic.gd): one of these for each seat, its caster's own reader, tap and mana
var _said_k := 0.0
var _said_at := 0.0


class End:
	var host: Node3D
	var local := Vector3.ZERO
	var normal := Vector3.ZERO
	var fighter: Fighter

	func at() -> Vector3:
		return host.to_global(local)

	func behind(direction: Vector3) -> bool:
		return normal != Vector3.ZERO and (host.global_basis * normal).normalized().dot(direction) < -0.01

	func valid() -> bool:
		if not is_instance_valid(host) or not host.is_inside_tree() or host.is_queued_for_deletion():
			return false
		if host is VoxelPart:
			var part := host as VoxelPart
			return not part.missing and not part.severed and is_instance_valid(fighter) and part.fighter == fighter \
				and fighter.alive and not fighter.untouchable and fighter.state == "stand" and is_instance_valid(fighter.torso)
		return not (host is Breakable and host.broken) and not (host is StaticBody3D and host.has_meta("lake_ice_cell") and host.collision_layer == 0)


class TieTimer extends Control:
	var ratio := 1.0
	var outward := false

	func _draw() -> void:
		var center := get_viewport_rect().size * 0.5
		var radius := clampf(center.y * 0.062, 19.0, 44.0)
		draw_arc(center, radius, 0.0, TAU, 56, Color(0.03, 0.05, 0.12, 0.82), 5.0, true)
		var tint := Color("83ffdf") if outward else Color("ffda87")
		draw_arc(center, radius, -PI / 2, -PI / 2 + TAU * ratio, 56, tint, 3.0, true)
		draw_circle(center + Vector2.from_angle(-PI / 2 + TAU * ratio) * radius, 3.5, Color("fff6dc"))
		# Same key and countdown. Arrow direction, not just hue, tells
		# whether the second point will repel or attract the target.
		for sign_: float in [-1.0,1.0]:
			var at := center + Vector2.RIGHT * (radius + 12.0) * sign_
			var d := Vector2.RIGHT * sign_ * (4.0 if outward else -4.0)
			var mark := PackedVector2Array([at-d+Vector2.UP*6,at+d,at-d+Vector2.DOWN*6])
			draw_polyline(mark,Color("14152a"),5.5,true)
			draw_polyline(mark,tint,2.6,true)


static func attach(c: Courtyard) -> Node:
	if not is_instance_valid(c) or not c.is_inside_tree():
		return null
	var marks := c.get_node_or_null("SchoolMarks") as Marks
	if marks == null or Marks.attach(c) != marks:
		return null
	if c.has_node(NAME):
		return c.get_node(NAME)
	var line := new()
	line.name = NAME
	line.court = c
	line.access = marks
	c.add_child(line)
	c.casting.set_meta(&"tether_gate", line.allowed)
	return line


static func attach_to(friends: Node, slot: int) -> Node:
	var line := new()
	line.court = friends.duel.court
	line.home = friends
	line.seat = slot
	line.access = friends.marks(slot)
	line.name = "Tether%d" % slot
	friends.add_child(line)
	return line


func _cs() -> Caster:
	return access.duel.casters[seat] if home != null else court.casting


## For the other machines (friends_wire.gd): whose limb, or which prop, or a place in the world, and where on it.
func _wired(point: End) -> Array:
	var part := point.host as VoxelPart
	if part != null:
		return [point.fighter.slot, part.part_name, -1, point.local]
	var prop: int = home.prop_index(point.host)
	return [-1, "", prop, point.local if prop >= 0 else point.at()]


## The whole cord as it now stands ([]: none), for one who has just come.
func row() -> Array:
	if state not in ["waiting", "tied"] or not a.valid() or (b != null and not b.valid()):
		return []
	return [seat, spec.subject, brace, spec.size_class, _wired(a), _wired(b) if b != null else [], rigid]


func _ready() -> void:
	# See this step's swept bolt paths, including Ward outcomes.
	process_physics_priority = court.solid.process_physics_priority + 1
	set_physics_process(false)
	if not court.headless and is_instance_valid(court.hud) and (home == null or (seat == 0 and not access.duel.opts.get("dedicated", false))):
		_ring = TieTimer.new()
		_ring.name = "TetherWindow"
		_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ring.hide()
		court.hud.add_child(_ring)


static func _supported(school: String, polarity: int) -> bool:
	if polarity == RecognitionResult.Polarity.NORMAL:
		return school in ["earth", "air", "ice", "nature"]   # (nature's cord lives in pairs/rootline.gd)
	return school == "earth" and polarity == RecognitionResult.Polarity.REVERSED


func allowed(r: RecognitionResult) -> bool:
	if not access._compatible() or r == null or r.echo or r.ending != "tether" or r.glyphs.size() != 1:
		return false
	var g := r.subject()
	return g != null and _supported(Grammar.school_of(g), g.polarity) \
		and g.dots == 0 and Grammar.judge_quality(r, _cs().ctx) == RecognitionResult.Quality.CLEAN


func launch(ev: CastEvent, copies: Array) -> SpellFx:
	if ev == null or not access._live() or ev.slot != seat or ev.caster != court.wizards[seat] \
			or not is_instance_valid(ev.caster) or not ev.caster.f.alive or ev.aim_dir.is_zero_approx():
		return null
	var s := ev.spec
	if s == null or s.form != "tether" or s.subject == "nature" or not _supported(s.subject, s.polarity) or s.copies != 1 or s.speed_mps <= 0.0 \
			or not s.payload.is_empty() or s.quality != RecognitionResult.Quality.CLEAN or s.backfire or s.homing \
			or Grammar.extras(s).get("echo", false) or Grammar.extras(s).has("payload2"):
		return null
	var data: Dictionary = Grammar.extras(s).get("tether", {})
	if data.is_empty() or data.brace != (s.polarity==RecognitionResult.Polarity.REVERSED) \
			or data.cords != 1 or float(data.max_length_m) <= 0.0:
		return null
	if s.subject == "ice":
		# The rigid phase belongs to this paid release, never a preview,
		# dropped charge, second callback or spell borrowed from another court.
		if ev != _cs().last_event or ev.has_meta(&"frost_release") \
				or ev.charged_at < 0.0 or ev.fired_at < ev.charged_at \
				or ev.mana_before - ev.mana_after + ev.blood_debt <= 0.0 \
				or not allowed(ev.result) or ev.result.subject().symbol != "triangle":
			return null
		ev.set_meta(&"frost_release", true)
	_end("replace")
	source = ev.caster
	hand = ev.hand
	spec = s
	cfg = data
	brace = data.brace
	rigid = false
	_frost_spent = false
	bend_n = 0.0
	_side = Vector3.ZERO
	_hold = 0.0
	_draft_in = 0
	_dashes = 0
	_passing = false
	peak = 0.0
	distance = 0.0
	tension = 0.0
	head = SolidPieces.Piece.new()
	head.form = "tether"
	head.caster = source.f
	head.school = s.subject
	head.pos = ev.tip
	head.vel = ev.aim_dir.normalized() * s.speed_mps
	head.g = 0.0
	head.basis = SolidPieces.basis_fwd(head.vel)
	head.radius = NfData.by_size("nf.tether.head_m", s.size_class) * 0.5
	head.mass_kg = Tuning.f("spell.missile_mass_kg") * (Tuning.f("spell.mass_floor") + float(Grammar.element(s.subject).mass)) \
		* float(Tuning.arr("spell.size_mass")[s.size_class]) * float(cfg.head_power)
	var to := ev.tip + head.vel.normalized() * float(cfg.max_length_m)
	var opts := SpellPresenter.opts_of(s, ev.tip, to, {"form":"tether", "draw_only":true, "tip":source.tip})
	fx = SpellPresenter.director(court).play(opts)
	if brace:
		fx.set_meta(&"earth_strut",true)
	fx.set_meta(&"tether_head", head.pos)
	fx.impact_f = 1 << 30
	fx.at_release()
	fx.advance(1.0 / TetherFx.FPS, false, head.pos)
	copies.append(fx)
	if home != null:
		home.told.emit(["cord", seat, s.subject, brace, s.size_class, head.pos, head.vel])
	state = "fly"
	set_physics_process(true)
	return fx


func _fly(dt: float) -> void:
	var space := court.get_world_3d().direct_space_state
	var motion := (head.vel * dt).limit_length(maxf(0.0, float(cfg.max_length_m) - distance))
	var hit := court.solid.overlap(space, head)
	if hit.is_empty():
		hit = court.solid.sweep(space, head, motion)
	if hit.is_empty():
		head.age += dt
		head.pos += motion
		fx.set_meta(&"tether_head", head.pos)
		distance += motion.length()
		if distance + 0.00001 >= float(cfg.max_length_m):
			_end("range")
		return
	var at: Vector3 = hit.point
	a = _anchor(hit.collider, at, head.vel.normalized(), hit.normal)
	if a == null:
		_end("blocked")
		return
	head.pos = at
	fx.to = at
	fx.normal = hit.normal if not hit.normal.is_zero_approx() else -head.vel.normalized()
	fx.surface = SpellPresenter.surface_of(a.host)
	fx.set_meta(&"nf_host", a.host)
	(fx.nf as TetherFx)._latch()
	fx.physical_contact.emit(fx.surface)
	_bite(at)
	if not a.valid():
		_end("lost")
		return
	state = "waiting"
	window = cfg.second_end_s
	time_left = spec.duration_s
	if home != null:
		home.told.emit(["cord_a", seat] + _wired(a))
	_cs().set_meta(&"tether_tap", _tap)
	if is_instance_valid(_ring):
		_ring.outward = brace
		_ring.ratio = 1.0
		_ring.show()
		_ring.queue_redraw()


func _anchor(collider: Object, at: Vector3, incoming: Vector3, normal: Vector3) -> End:
	var end := End.new()
	var part := collider as VoxelPart
	if part != null:
		var f := part.fighter as Fighter
		if not is_instance_valid(f) or f == source.f or not f.alive or f.untouchable or DuelDodge.passing(f) \
				or (home != null and SpellHits.teammate(seat, f)):
			return null
		if DuelWard.covers(f, incoming):
			DuelWard.take(f, float(Tuning.arr("defense.ward_bolt_damage")[0]) * Tuning.f("tether.head_power"), at, head.school)
			return null
		end.fighter = f
		end.host = part
	elif collider == court.floor_body:
		end.host = court.floor_body
	elif home != null and collider is StaticBody3D and collider.has_meta("lake_ice_cell"):
		end.host = collider          # (the frozen lake is a floor to hold on to, for as long as it is frozen)
	elif collider is RigidBody3D and (collider.collision_layer & Breakable.LAYER_RUBBLE) != 0:
		end.host = collider
	else:
		end.host = SolidPieces.breakable_of(collider)
	if not end.valid():
		return null
	end.local = end.host.to_local(at)
	if end.host is StaticBody3D:
		end.normal = end.host.global_basis.inverse() * normal
	return end


func _bite(at: Vector3) -> void:
	var impulse := head.mass_kg * head.vel.length()
	if a.fighter != null:
		var ev := HitEvent.new()
		ev.caster_id = source.slot
		ev.spell_name = "tether"
		ev.school = head.school
		ev.point = at
		ev.normal = fx.normal
		ev.velocity = head.vel
		ev.mass_kg = head.mass_kg
		ev.can_sever = false
		court.hits.push(ev, a.fighter, a.host as VoxelPart, impulse, null, fx.id)
	elif a.host is Breakable:
		(a.host as Breakable).struck(at, impulse, head.vel.normalized())
	elif a.host is RigidBody3D:
		(a.host as RigidBody3D).apply_central_impulse(head.vel * head.mass_kg)


func _tap(stroke: Stroke, lock: Vector3) -> bool:
	if state != "waiting" or not access._live() or hand != stroke.hand or not a.valid():
		return false
	if StrokeFeatures.new(stroke).max_excursion >= Tuning.f("casting.echo_move_max_frac"):
		_self_tie()
		return false # This is a new drawing. The ordinary recognition path keeps it.
	# The camera locked the point on press. Trace from the wand as well so a
	# shoulder camera looking over a low wall cannot pin through that wall.
	var from := source.tip()
	var ray := PhysicsRayQueryParameters3D.create(from, lock + from.direction_to(lock) * 0.06,
		SolidPieces.mask(), (court.caster.cam if home == null else access.duel.cams[seat]).own_rids())
	var hit := court.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or (hit.position as Vector3).distance_to(lock) > 0.12:
		_end("miss")
		return true
	var at: Vector3 = hit.position
	if not _in_reach(at):
		_end("range")
		return true
	var other := _anchor(hit.collider, at, from.direction_to(at), hit.normal)
	if other == null or other.host == a.host or (home != null and a.fighter != null and other.fighter != null) or (a.fighter != null and a.fighter == other.fighter):
		_end("blocked")
	else:
		_tie(other, false)
	return true


func _in_reach(point: Vector3) -> bool:
	return a.at().distance_to(point) <= float(cfg.max_length_m) + head.radius


func _self_tie() -> void:
	var end := End.new()
	end.fighter = source.f
	end.host = source.f.torso
	if not end.valid() or not _in_reach(end.at()):
		_end("range")
		return
	_tie(end, true)


func _close_window() -> void:
	window = 0.0
	_cs().remove_meta(&"tether_tap")
	if is_instance_valid(_ring):
		_ring.hide()


func _tie(other: End, self_pull: bool) -> void:
	b = other
	rest = a.at().distance_to(b.at())
	if rest < float(cfg.min_length_m) or (_fixed(a) and _fixed(b)):
		_end("static")
		return
	if _blocked():
		_end("blocked")
		return
	if brace:
		# A stone piston can never trap a player for the four-second
		# lifetime of a chain. Start this clock only when both ends engage.
		var span := b.at()-a.at()
		_side = span.cross(Vector3.UP).normalized()
		if _side.is_zero_approx():
			_end("vertical")
			return
		if a.fighter!=null or b.fighter!=null:
			time_left = minf(time_left,float(cfg.rigid_max_s))
	var dodge := DuelDodge.of(source)
	var cost := Tuning.i("tether.grapple_dodge_cost")
	if self_pull and (dodge == null or not dodge.can_dash() or dodge.charges < cost):
		_end("no_dash")
		return
	# A two-seat offline court has at most one opponent. Only that opponent
	# enters the control clock. The caster's movement costs a dash instead.
	var foe := a.fighter if a.fighter != null else b.fighter
	if foe != null and foe != source.f:
		if home != null:
			time_left = minf(time_left, float(Tuning.value("party.magic").tether_most_s))
		if DuelDodge.passing(foe) or not RuneTrap.claim_control(foe, time_left):
			_end("immune")
			return
		_cc_key = foe.get_instance_id()
		_cc_end = float(RuneTrap._cc_until[_cc_key])
	if self_pull:
		dodge.charges -= cost
		for i in cost:
			dodge.refill.append(0.0)
	_close_window()
	(fx.nf as TetherFx).anchor_b(b.host, b.at())
	if home != null:
		home.told.emit(["cord_b", seat] + _wired(b))
	_lash = float(NfData.dict("nf.tether.latch").lash_frames) / TetherFx.FPS
	state = "tied"
	tied_count += 1


func _fixed(point: End) -> bool:
	return point.fighter == null and (not point.host is RigidBody3D or (point.host as RigidBody3D).freeze)


func _blocked() -> bool:
	var from := a.at()
	var to := b.at()
	var axis := from.direction_to(to)
	if from.distance_squared_to(to) < 0.01:
		return false
	# A hit on wood replaces the board's original box with individual
	# chunk shapes. Do not let the new relief obscure its own hook. Keep
	# both anchors on their visible side, including after a body circles.
	if a.behind(axis) or b.behind(-axis):
		return true
	var omit: Array[RID] = []
	for point: End in [a, b]:
		if point.host is CollisionObject3D:
			omit.append((point.host as CollisionObject3D).get_rid())
	var span := axis * 0.04
	# Observe other cover, including newly raised walls and fallen blocks.
	# Never pull a body through a column because both anchors were visible.
	var ray := PhysicsRayQueryParameters3D.create(from + span, to - span, VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE, omit)
	ray.hit_from_inside = true
	var space := court.get_world_3d().direct_space_state
	var hit := space.intersect_ray(ray)
	# A chipped board can leave a loose voxel chunk overlapping the barb.
	# Ignore that one chip, then test the rest of the entire span again.
	if not hit.is_empty() and a.host is Breakable and hit.collider is Breakable.Piece \
			and from.distance_to(hit.position) <= head.radius:
		omit.append(hit.rid)
		ray.exclude = omit
		hit = space.intersect_ray(ray)
	# A page caught in the stream is cargo. Trace on to the wall behind
	# it. A pile of fragments is still cover, with a bounded ray budget.
	if spec.subject == "air":
		for i in 4:
			if hit.is_empty() or not hit.collider is Breakable.Piece or not _loose(hit.collider) or hit.collider not in Breakable.pieces:
				break
			omit.append(hit.rid)
			ray.exclude = omit
			hit = space.intersect_ray(ray)
	return not hit.is_empty()

func _dodging() -> bool:
	var passing := (a.fighter != null and DuelDodge.passing(a.fighter)) or (b.fighter != null and DuelDodge.passing(b.fighter))
	if passing and not _passing:
		_dashes += 1
	_passing = passing
	if not passing:
		return false
	if spec.size_class <= Tuning.i("tether.dodge_snaps_max_size") or _dashes > 1:
		_end("dodge")
	else:
		# One great chain survives a dash. Let the burst of speed finish
		# before it tightens again, without resetting the short-hold clock.
		if rigid:
			_thaw()
		var gap := a.at().distance_to(b.at())
		rest = minf(rest,gap) if brace else minf(float(cfg.max_length_m),maxf(rest,gap))
		(fx.nf as TetherFx).set_pull(0.0, 0.0)
	return true


func _cut(dt: float) -> bool:
	var rope := fx.nf as TetherFx
	rope.a_world = a.at()
	rope.b_world = b.at()
	# A draft has no links to break. A wall still blocks it in _blocked.
	if spec.subject == "air":
		return false
	# Blades only scratch stone. Ice can also be sliced or melted by
	# a Fire Bolt, even when its kinetic energy is below fracture energy.
	var ice := spec.subject == "ice"
	for p: SolidPieces.Piece in court.solid.pieces:
		if p.state != SolidPieces.FLY or p.form != "bolt" or p.ward_hit or p.contacts != 0:
			continue
		var melt := ice and p.school == "fire"
		var slice := ice and p.kind == "cut"
		if not (melt or slice or p.kind == "blunt"):
			continue
		var hard := melt or slice or 0.5 * p.mass_kg * p.vel.length_squared() >= Tuning.f("tether.cut_J")
		# A cross strike can buckle the rigid rod even below the stone
		# fracture energy. Resolve its transverse impulse over this step.
		var bend := false
		if brace and not hard:
			var axis := rope.a_world.direction_to(rope.b_world)
			var transverse := (p.vel - axis * axis.dot(p.vel)).length()
			bend = p.mass_kg * transverse >= dt * _bend_limit()
		if (not hard and not bend) or p.prev.is_equal_approx(p.pos):
			continue
		var r := p.radius + float(NfData.by_size("nf.tether.head_m", spec.size_class)) * 0.2
		var prev := rope.a_world
		for i in 6:
			var next := rope.point_at(float(i + 1) / 6.0)
			var pair := Geometry3D.get_closest_points_between_segments(prev, next, p.prev, p.pos)
			if pair[0].distance_squared_to(pair[1]) <= r * r:
				var u := (i + prev.distance_to(pair[0]) / maxf(prev.distance_to(next), 0.001)) / 6.0
				if ice and (melt or not slice):
					_end("melt" if melt else "shatter", u)
				else:
					_end("bend" if bend else "cut", u)
				return true
			prev = next
	return false


func _bend_limit() -> float:
	return float(cfg.break_n) * Tuning.f("tether.brace_bend_break")


func _load_kg(point: End) -> float:
	if _fixed(point):
		return INF
	return Knockback.body_mass(point.fighter) if point.fighter != null else (point.host as RigidBody3D).mass


func _loose(piece: Breakable.Piece) -> bool:
	return not piece.freeze and not piece.sleeping and piece.mass <= 1.0 \
		and not piece.is_queued_for_deletion() and court.is_ancestor_of(piece) and piece != a.host and piece != b.host \
		and not piece.has_meta(&"cover") and not piece.has_meta(MixObjects.BUSY)


## Air has no sag. The moving end draws a straight jet toward the heavier
## one. Only loose, light fragments within the stream catch its draft.
func _draft(force: float, dt: float) -> void:
	if _draft_in > 0:
		_draft_in -= 1
		return
	_draft_in = Tuning.i("matter.tick_every") - 1
	var start := a.at()
	var end := b.at()
	var radius := head.radius * 2.0
	Draft.clear(court, start, end, radius)
	var axis := start.direction_to(end) if _load_kg(a) <= _load_kg(b) else end.direction_to(start)
	# One step's impulse shared by all scraps per matter tick. A pulled
	# book cannot exceed reel speed or borrow a second pull as an anchor.
	var budget := force * dt
	for node in Breakable.pieces:
		if not is_instance_valid(node) or not node is Breakable.Piece:
			continue
		var piece := node as Breakable.Piece
		if not _loose(piece):
			continue
		var pos := piece.global_position
		if Geometry3D.get_closest_point_to_segment(pos, start, end).distance_squared_to(pos) > radius * radius:
			continue
		var dv := float(cfg.reel_mps) - piece.linear_velocity.dot(axis)
		if dv <= 0.0:
			continue
		var impulse := minf(piece.mass * dv, budget)
		piece.apply_central_impulse(axis * impulse)
		budget -= impulse
		if budget <= 0.0:
			break


func _pull(point: End, direction: Vector3, impulse: float, dt: float) -> void:
	if _fixed(point) or impulse <= 0.0:
		return
	# Give the body a common horizontal impulse by mass. No teleport, no
	# change to input, posture, Ward, turning, airborne state or vertical speed.
	if point.fighter != null:
		var f := point.fighter
		var mass := maxf(0.1, Knockback.body_mass(f))
		var along := f.torso.linear_velocity.dot(direction)
		var dv := minf(impulse / mass, maxf(0.0, float(cfg.reel_mps) - along))
		# Fighter.control recentres the hips over idle feet every step.
		# Let the feet follow the speed the capped impulse has ALREADY
		# produced. Never add speed via the stance or overrule a walk or hit.
		if f.last_move.is_zero_approx() and f.on_ground and f.reel_t <= dt + 0.00001:
			var carried := clampf(along, 0.0, float(cfg.reel_mps))
			f.reel_v = direction * carried
			f.reel_s = dt
			f.reel_t = 2.0 * dt
			for step: Variant in f.feet.values():
				if step != null and not step.swing:
					step.anchor += direction * (carried * dt)
		for part: VoxelPart in f.parts:
			if is_instance_valid(part) and not part.severed and not part.missing and not part.freeze:
				part.apply_central_impulse(direction * dv * part.mass)
	else:
		var body := point.host as RigidBody3D
		var cap := maxf(0.0, float(cfg.reel_mps) - body.linear_velocity.dot(direction))
		body.apply_central_impulse(direction * minf(impulse, body.mass * cap))


func _freeze() -> void:
	_frost_spent = true
	rigid = true
	_thaw_at = time_left - float(cfg.rigid_max_s)
	fx.set_meta(&"ice_rigid", true)
	if home != null:
		home.told.emit(["cord_pull", seat, 0.5, true])
	fx._cue("impact", (fx.nf as TetherFx).mid())


func _thaw() -> void:
	rigid = false
	fx.remove_meta(&"ice_rigid")
	if home != null:
		home.told.emit(["cord_pull", seat, 0.2, false])
	var p := (fx.nf as TetherFx).mid()
	fx._spawn("ice.impact", "thaw", p, Vector3.UP, fx.mult * 0.35, "")
	fx._cue("tether_snap", p)


func _reel(dt: float) -> void:
	if not b.valid():
		_end("lost")
		return
	# time_left keeps counting through a surviving dash. Even a great
	# cord cannot restart the rigid phase when it reels in a second time.
	if rigid and time_left <= _thaw_at + 0.000001:
		_thaw()
	if _dodging():
		return
	if _blocked():
		_end("cover")
		return
	_lash -= dt
	if _lash > 0.0 or _cut(dt):
		return
	var delta := b.at() - a.at()
	var gap := delta.length()
	var limit := float(cfg.max_length_m)
	if gap > limit + head.radius:
		_end("range")
		return
	var smallest := float(cfg.min_length_m)
	var travel := float(cfg.reel_mps)*dt
	rest = minf(limit,rest+travel) if brace else maxf(smallest,rest-travel)
	var flat := Vector3(delta.x, 0.0, delta.z)
	if not brace and rest <= smallest:
		_hold += dt
		if _hold >= float(cfg.short_hold_max_s):
			_end("loose")
			return
		# Do not spend the only second of resistance while a heavy body
		# is still catching up with the reel. This is the existing horizontal
		# stopping distance, including a high hook over a floor anchor.
		if spec.subject == "ice" and not _frost_spent and flat.length() <= smallest + head.radius:
			_freeze()
	# Size-dependent spring constant. A stretch of a quarter of its full
	# length breaks the chain, well before a blocked pull could pin a body.
	var spring := float(cfg.break_n) / maxf(smallest,limit*0.25)
	var stress := 0.0
	if brace:
		# Compression only. A moving target can outrun the piston. Sidestepping
		# loads it transversely from its original line instead of steering it.
		if gap >= limit:
			_end("extended")
			return
		bend_n = absf(delta.dot(_side))*spring
		if bend_n >= _bend_limit():
			_end("bend")
			return
		stress = bend_n / _bend_limit()
	tension = maxf(rest-gap if brace else gap-rest,0.0) * spring
	if tension > float(cfg.break_n):
		_end("strain")
		return
	# The tether pulls horizontally. Its ordinary solver stops at the
	# minimum horizontal span, so resist a charge inside that same span.
	# Build to the existing force cap over one head diameter of travel.
	# Never pin a torso or apply vertical force, even on a high hook.
	var repel := rigid and flat.length() < smallest
	if repel:
		tension = minf(float(cfg.pull_n), (smallest-flat.length()) * float(cfg.pull_n) / (2.0 * head.radius))
	var load_k := maxf(stress,tension/float(cfg.break_n))
	(fx.nf as TetherFx).set_pull(load_k,0.0 if brace or rigid else maxf(rest-gap,0.0))
	_said_at -= dt
	if home != null and absf(load_k - _said_k) > 0.12 and _said_at <= 0.0:
		_said_k = load_k
		_said_at = 0.1
		home.told.emit(["cord_pull", seat, clampf(load_k, 0.0, 2.0), rigid])
	if flat.is_zero_approx() or (flat.length() <= smallest and not repel) or tension <= 0.0:
		return
	var force := minf(tension, float(cfg.pull_n)) * (1.0 if repel else flat.length() / gap)
	peak = maxf(peak, force)
	if spec.subject == "air":
		_draft(force, dt)
	var direction := -flat.normalized() if brace or repel else flat.normalized()
	_pull(a,direction,force*dt,dt)
	_pull(b,-direction,force*dt,dt)


func _physics_process(dt: float) -> void:
	if not access._live() or not is_instance_valid(source) or not source.f.alive or not is_instance_valid(fx) or fx.done:
		_end("closed")
		return
	if state == "fly":
		_fly(dt)
		return
	if not a.valid():
		_end("lost")
		return
	time_left -= dt
	if time_left <= 0.0:
		_end("expired")
	elif state == "waiting":
		if a.fighter != null and DuelDodge.passing(a.fighter):
			_end("dodge")
			return
		window -= dt
		if is_instance_valid(_ring):
			_ring.ratio = clampf(window / float(cfg.second_end_s), 0.0, 1.0)
			_ring.queue_redraw()
		if window <= 0.0:
			_self_tie()
	elif state == "tied":
		_reel(dt)


func _end(reason: String, where := 0.5) -> void:
	if state == "off":
		return
	if state == "waiting":
		_close_window()
	if _cc_key != 0:
		# Release only our own reservation. A break moves the immunity window
		# to now, without changing any newer claim made by another system.
		if float(RuneTrap._cc_until.get(_cc_key, -1.0)) == _cc_end:
			RuneTrap._cc_until[_cc_key] = RuneTrap.clock() + Tuning.f("defense.cc_immunity_s")
		_cc_key = 0
	if rigid:
		rigid = false
		if is_instance_valid(fx):
			fx.remove_meta(&"ice_rigid")
	if is_instance_valid(fx) and not fx.done:
		var line := fx.nf as TetherFx
		if line != null and line.state in ["latched", "tied"]:
			if reason in ["expired", "loose", "closed", "replace", "extended"]:
				line._end()
			else:
				line.snap(where)
		else:
			fx.finish_now()
	if home != null:
		home.told.emit(["cord_end", seat, state in ["waiting", "tied"] and reason not in ["expired", "loose", "closed", "replace", "extended"], where])
	last_reason = reason
	state = "off"
	fx = null
	head = null
	a = null
	b = null
	source = null
	spec = null
	set_physics_process(false)
