extends Node
## One paid, finite Orbit on the local wizard. The displayed bodies
## and the physics share the very same slots. A spent slot cannot strike
## after it has intercepted, even twice in the same physics tick.
const NAME := "SchoolOrbit"
const Draft := preload("res://scripts/duel/air_draft.gd")
const Hour := preload("res://scripts/duel/hour_orbit.gd")
const SCHOOLS := ["ice", "earth", "air", "time"]
# DESIGN, forms.orbit.schools. Earth rotates at 0.7 in the shared OrbitFx.
const AIR_LIMIT_KG := 1.0
const EARTH_TURN_DEG := 10.0
const DRAFT_STEP := 1.0 / 20.0
const MASK := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
var court: Courtyard
var duel: DuelMatch
var fx: SpellFx
var ring: OrbitFx
var source: Fighter
var school: String = ""
var data := {}
var remaining := 0.0
var body_J := 0.0
var strikes := 0
var intercepts := 0
var melted := 0
var last_shard: SolidPieces.Piece
var _pool: ManaPool
var _forming := 0.0
var _cooldown := 0.0
var _exposure := 0.0
var _draft_in := 0.0
var hours: Hour
var time_locks := 0
var seat := 0
var home: Node      # a friends' room (friends_magic.gd): one of these for each seat, its caster's own reader and mana


static func attach(c: Courtyard) -> Node:
	if not is_instance_valid(c) or not c.is_inside_tree() or not is_instance_valid(c.casting) \
			or not is_instance_valid(c.solid) or not c.has_node("DuelSpells") or not _room(c):
		return null
	if c.has_node(NAME):
		return c.get_node(NAME)
	var orbit := new()
	orbit.court = c
	orbit.duel = c.get_parent() as DuelMatch
	orbit.name = NAME
	c.add_child(orbit)
	c.casting.set_meta(&"orbit_gate", orbit.allowed)
	return orbit


static func attach_to(friends: Node, slot: int) -> Node:
	var orbit := new()
	orbit.court = friends.duel.court
	orbit.duel = friends.duel
	orbit.home = friends
	orbit.seat = slot
	orbit.name = "Orbit%d" % slot
	friends.add_child(orbit)
	return orbit


static func _room(c: Courtyard) -> bool:
	var m := c.get_parent() as DuelMatch
	if m == null:
		return c.training or c.get_parent().name == "SpellLab"
	return not m.networked and m.opts.get("school_lab", false) and m.opts.players == 2 \
		and not m.opts.get("replica", false) and m.opts.get("mode") == "bot" \
		and not m.opts.get("ranked", false) and not m.opts.get("coop", false) and not m.opts.get("cup", false)


func _ready() -> void:
	process_physics_priority = court.solid.process_physics_priority - 1
	set_physics_process(false)


func _exit_tree() -> void:
	_clear(false)


func _cs() -> Caster:
	return court.casting if home == null else duel.casters[seat]


func _live() -> bool:
	if home != null:
		return home.playing() and duel.phase == "fight"
	return is_instance_valid(court) and court.is_inside_tree() and not court.is_queued_for_deletion() \
		and _room(court) and (court.get_parent().name != "SpellLab" or not court.get_parent().get("lesson")) \
		and not court.rules.over and not court.casting.pool.final_test \
		and (duel == null or (duel.court == court and not duel.decided and duel.phase == "fight"))


func allowed(r: RecognitionResult) -> bool:
	if not _live() or r == null or r.echo or r.ending != "orbit" or r.glyphs.size() != 1:
		return false
	var g := r.subject()
	return g != null and Grammar.school_of(g) in SCHOOLS and g.polarity == RecognitionResult.Polarity.NORMAL \
		and (Grammar.school_of(g) != "time" or duel != null) \
		and Grammar.judge_quality(r, court.casting.ctx) == RecognitionResult.Quality.CLEAN


func launch(ev: CastEvent, copies: Array) -> SpellFx:
	if not _live() or ev == null or ev.slot != seat or not is_instance_valid(ev.caster) \
			or ev.caster != court.wizards[seat] or not ev.caster.f.alive:
		return null
	var s := ev.spec
	if s == null or s.form != "orbit" or s.subject not in SCHOOLS or not s.payload.is_empty() \
			or s.quality != RecognitionResult.Quality.CLEAN or s.polarity != RecognitionResult.Polarity.NORMAL \
			or s.backfire or s.homing or Grammar.extras(s).get("echo", false) or (ev.result != null and ev.result.echo):
		return null
	var d: Dictionary = Grammar.extras(s).get("orbit", {})
	if d.is_empty() or d.get("control") != (s.subject == "time") or d.bodies < 3 or d.bodies > 5 or s.duration_s <= 0.0:
		return null
	if s.subject == "time":
		# First controlling Orbit. Only the paid, clean instant release
		# of the current local reader can arm its control.
		var costs: Dictionary = Grammar.extras(s).get("cost_parts", {})
		if duel == null or ev != _cs().last_event or ev.has_meta(&"hour_release") \
				or ev.result == null or ev.result.glyphs.size() != 1 or ev.result.ending != "orbit" \
				or ev.result.subject().symbol != "hourglass" or ev.result.subject().polarity != RecognitionResult.Polarity.NORMAL \
				or ev.mana_before - ev.mana_after + ev.blood_debt <= 0.0 \
				or not is_equal_approx(float(costs.get("control",0.0)),Tuning.f("combo.tier_cost_control")):
			return null
		ev.set_meta(&"hour_release",true)
	_clear(false)
	source = ev.caster.f
	school = s.subject
	_draft_in = 0.0
	data = d
	# Grammar's mass includes size, charge and the capped channels.
	# Dots divide the same 1.5 medium-speed Bolt equivalents among more shards.
	body_J = s.mass_kg * float(Tuning.arr("spell.bolt_speed_mps")[1]) * float(d.body_power) / maxf(s.power, 0.001)
	var opts := SpellPresenter.opts_of(s, ev.tip, ev.tip + ev.aim_dir, {
		"form":"orbit", "view":"caster", "caster_fighter":source, "draw_only":true})
	fx = SpellPresenter.director(court).play(opts)
	fx.set_meta(&"nf_centre", centre)
	fx.set_meta(&"nf_copies", int(d.bodies) - 3)
	fx.at_release()
	fx.advance(1.0 / OrbitFx.FPS, false, ev.tip)
	ring = fx.nf as OrbitFx
	if school == "time":
		Hour.dress(ring)
	var form := NfData.dict("nf.orbit.form")
	_forming = (float(form.fly_frames) + (int(d.bodies) - 1) * float(form.stagger_frames)) / OrbitFx.FPS
	_cooldown = 0.0
	_exposure = 0.0
	remaining = s.duration_s
	_pool = _cs().pool
	_pool.orbit_regen = float(d.regen_mult)
	court.solid.blade_walls.append(self)
	set_physics_process(true)
	if home != null:
		home.told.emit(["ring", seat, school, int(d.bodies), s.size_class, float(fx.charge), remaining])
	copies.append(fx)
	return fx


func centre() -> Vector3:
	if is_instance_valid(source) and is_instance_valid(source.torso):
		return source.torso.global_position
	return Vector3.ZERO


func left() -> int:
	if ring == null:
		return 0
	var count := 0
	for b: Dictionary in ring.bodies:
		if b.state in ["wait", "fly", "circle"]:
			count += 1
	return count


func _clear(fade: bool) -> void:
	if home != null and school != "":
		home.told.emit(["ring_end", seat, fade])
	if _pool != null:
		_pool.orbit_regen = 1.0
		_pool = null
	if is_instance_valid(court) and is_instance_valid(court.solid):
		court.solid.blade_walls.erase(self)
	if is_instance_valid(fx) and not fx.done and not is_queued_for_deletion():
		if fade and ring != null and ring.state == "circling":
			if left() > 0:
				ring._expire()
			# An interception dart already in flight finishes its own tail.
		else:
			fx.finish_now()
	ring = null
	school = ""
	fx = null
	remaining = 0.0
	set_physics_process(false)


func _physics_process(dt: float) -> void:
	remaining -= dt
	if not _live() or not is_instance_valid(source) or not source.alive or not is_instance_valid(source.torso) \
			or not is_instance_valid(fx) or fx.done or SolidPieces.current != court.solid:
		_clear(false)
		return
	if remaining <= 0.0:
		_clear(true)
		return
	_forming -= dt
	if _forming > 0.0:
		return
	# At low render rates the physics clock can reach deployment before
	# the last visual slot has arrived. Finish the fly-out exactly once.
	if ring.state == "forming":
		var target_f := int(ring.bodies.back().born_f) + int(NfData.dict("nf.orbit.form").fly_frames)
		fx.advance(float(target_f - fx.f) / OrbitFx.FPS, false, centre())
	if ring.state != "circling":
		_clear(false)
		return
	ring.expire_f = 1 << 30 # the paid spec includes duration modifiers
	if school == "air":
		_draft_in -= dt
		if _draft_in <= 0.0:
			_draft_in = DRAFT_STEP
			# Each moving whirlwind clears its own reach. Empty slots,
			# the centre of the circle and spent darts are not gusts.
			for b: Dictionary in ring.bodies:
				if b.state == "circle" and _clear_line(centre(), b.at):
					Draft.clear(court, b.at, b.at, float(data.intercept_reach_m))
	_beams(dt)
	_cooldown -= dt
	if ring == null or _cooldown > 0.0:
		return
	for w: Wizard in court.wizards:
		if is_instance_valid(w) and _foe(w.f) and w.f.alive and not w.f.untouchable \
				and is_instance_valid(w.f.torso) and not DuelDodge.passing(w.f):
			_strike(w.f.torso.global_position)
			if ring == null or _cooldown > 0.0:
				break


func _foe(f: Fighter) -> bool:
	return is_instance_valid(f) and f != source and f.team != source.team and not SpellHits.teammate(source.slot, f)


func _clear_line(a: Vector3, b: Vector3) -> bool:
	if a.is_equal_approx(b):
		return true
	var ray := PhysicsRayQueryParameters3D.create(a, b, MASK)
	ray.hit_from_inside = true
	return court.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _strike(target: Vector3) -> void:
	if centre().distance_to(target) > float(data.ring_radius_m) + float(data.strike_reach_m):
		return
	var b := ring._nearest(target)
	if b.is_empty() or not _clear_line(centre(), target) or not _clear_line(b.at, target):
		return
	var at: Vector3 = b.at
	var axis := at.direction_to(target)
	if axis.is_zero_approx():
		axis = centre().direction_to(target)
	var cubes := Hour.clock_face(ring.body_m * 0.58) if school == "time" else OrbitFx.body_cubes(school, ring.body_m, fx.f, fx.id * 8 + int(b.k), fx.pal)
	# A real short-range missile. Its geometry can miss a moving target,
	# hit cover, lodge, shatter or meet a raised Ward. No homing or second hit.
	last_shard = SpellPhysics.bolt({"cast":fx.id, "school":school, "caster":source, "from":at, "to":at + axis,
		"size":0, "charge":fx.charge, "J":body_J, "cubes":cubes, "on_contact":_impact})
	if last_shard == null:
		return
	# SpellPhysics.ward_contact reads this original key for the cost cap.
	last_shard.set_meta(&"ice_orbit_share", Tuning.f("orbit.total_power") / float(data.bodies))
	last_shard.kind = "stab" if school == "ice" else ("push" if school == "air" else "blunt")
	last_shard.can_sever = false
	if school == "time":
		# Suppress the temporal class's generic delayed second hit.
		last_shard.set_meta(&"school_trial", true)
		last_shard.set_meta(&"hour_tick", true)
	last_shard.heat = 0.0 # the ice strike is a stab, never repeated slow
	strikes += 1
	_cooldown = float(data.strike_interval_s)
	_spend(b, target, true)


func _impact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if p.school == "time" and p.has_meta(&"hour_tick") and not hit.get("ward", false):
		# energy_contact has already queued the law's impulse. A live
		# glance can otherwise hit the next limb on the following step.
		# This spent tick leaves only its visual scatter.
		p.state = SolidPieces.GONE
		p.fade = 0.0
	if not is_inside_tree() or not hit.get("first", false) or hit.get("ward", false):
		return
	var at: Vector3 = hit.at
	if p.school == "time":
		_time_contact(p, hit, at)
		return
	SpellPresenter.director(court).play({"school":p.school, "form":"hit", "size":0, "from":p.prev,
		"to":at, "normal":hit.normal, "surface":"body" if hit.body else "stone",
		"k":float(NfData.dict("nf.orbit.strike").burst_k)})


func _time_contact(p: SolidPieces.Piece, hit: Dictionary, at: Vector3) -> void:
	if not _live() or duel == null or p.caster != source or not is_instance_valid(source) or not source.alive \
			or not p.has_meta(&"hour_tick") or p.ward_hit or p.contacts != 1 or p.has_meta(&"space_crossed") \
			or hit.get("curtain",false):
		return
	p.remove_meta(&"hour_tick")
	var f := hit.get("fighter") as Fighter
	var part := hit.get("part") as VoxelPart
	if not hit.body or (home == null and f != duel.wizard(1).f) or not _foe(f) or not is_instance_valid(part) \
			or part.missing or part.severed or part.fighter != f:
		Hour.Impact.play(court,at,"time","",0.24,0.45)
		return
	var magic: Node = court.get_node_or_null("PartyMagic") if home == null else home
	if magic == null or not is_instance_valid(magic.lab):
		return
	var lab = magic.lab
	var free: bool = lab.contact._allowed(f) and lab.contact.pending.is_empty() if home == null else home.at_rest(f)
	if not free or DuelDodge.passing(f) \
			or f.slow_timer > 0.0 or duel.clock < float(lab.ready_at.get(f.slot,-1.0)) \
			or not RuneTrap.claim_control(f,Hour.SECOND):
		return
	lab.ready_at[f.slot] = duel.clock + float(lab.cfg.cooldown_s)
	f.slow(Hour.SECOND,Hour.PACE)
	time_locks += 1
	var cue = Hour.Impact.play(court,at,"time","",Hour.SECOND,0.82)
	if is_instance_valid(cue):
		cue.follow = f.torso


func _spend(b: Dictionary, at: Vector3, strike: bool) -> void:
	if home != null:
		home.told.emit(["ring_spend", seat, int(b.k), at, strike])
	ring.spend_body(b, at, strike)
	if left() == 0:
		_clear(true)


## Use the same swept segment as a blade curtain or a portal. SolidPieces
## already clips this segment to the first physical collision and sorts
## candidates along the path. Loose props are not spell missiles.
func crossing(_start: Vector3, _motion: Vector3, _kind: String, _reach := 0.0) -> Dictionary:
	return {}


func cross_piece(p: SolidPieces.Piece, motion: Vector3) -> Dictionary:
	if ring == null or _forming > 0.0 or ring.state != "circling" or p.state != SolidPieces.FLY \
			or p.form not in ["bolt", "burst"] or p.ward_hit or p.contacts > 0 or p.has_meta(&"orbit_intercept") \
			or not _foe(p.caster) or not _live():
		return {}
	return _cross(p.pos, motion)


func _cross(start: Vector3, motion: Vector3) -> Dictionary:
	var length := motion.length()
	var radius := float(data.ring_radius_m)
	var reach := float(data.intercept_reach_m)
	var c := centre()
	if length < 0.00001 or start.distance_to(c) > radius + reach + length:
		return {}
	# Walk the swept centre towards a circular tube, never stepping farther
	# than its current clearance. High arcs and shots below the ring miss.
	var axis := motion / length
	var dist := 0.0
	for i in 20:
		var at := start + axis * dist
		var offset := at - c
		var radial := Vector2(offset.x, offset.z).length() - radius
		var gap := Vector2(radial, offset.y).length() - reach
		if gap <= 0.001:
			var b := ring._nearest(at)
			if b.is_empty() or not _clear_line(c, at) or not _clear_line(b.at, at):
				return {}
			return {"curtain":self, "fraction":dist / length, "at":at, "shard":b}
		dist += gap
		if dist > length:
			break
	return {}


func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if ring == null or not _live() or cut.shard.state != "circle" or p.has_meta(&"orbit_intercept"):
		return false
	# One crossing per incoming body. Strong shots must not pay the same
	# toll again every physics step or when leaving on the far side.
	p.set_meta(&"orbit_intercept", true)
	# Spending the last body can clear the live ring before the turn.
	var element := school
	if element == "earth" and p.school == "air":
		# Carry the dislodged block out of its slot. Only the animation
		# leaves the circle. The incoming Air still has its entire budget.
		var lift: Vector3 = cut.at + Vector3.UP * 0.55 + p.vel.normalized() * 0.22
		_spend(cut.shard, lift if _clear_line(cut.at, lift) else cut.at, false)
		return false
	_spend(cut.shard, cut.at, false)
	if element == "time":
		if p.school == "chaos":
			# Chaos breaks one tick and travels on unchanged.
			melted += 1
			Hour.Impact.play(court,cut.at,"chaos","",0.23,0.52)
			return false
		if hours == null:
			hours = Hour.new()
			add_child(hours)
		hours.delay(court,p,cut.at,body_J)
		sped(p)
		intercepts += 1
		return true
	if element == "ice" and p.school == "fire":
		melted += 1
		return false
	intercepts += 1
	var incoming := p.mass_kg * p.vel.length()
	if element == "air" and p.mass_kg < AIR_LIMIT_KG and incoming <= body_J:
		# A live projectile rises over the caster and can still meet
		# overhead stone. Preserve its shooter, speed and momentum.
		var forward := p.vel.slide(Vector3.UP).normalized()
		var up := (forward + Vector3.UP * 1.6).normalized()
		_turn(p, cut.at, up * p.vel.length())
		sped(p)
		return true
	if incoming > body_J or element == "air":
		# A heavy, slow shot may already be below the Air share. Leave
		# a small positive remainder in that case. Air never blocks.
		var keep := (incoming - body_J) / incoming if incoming > body_J else 0.05
		p.mass_kg *= keep
		p.heat *= keep
		p.wet *= keep
		p.charge *= keep
		if element == "earth":
			var side := Vector3.UP.cross(p.vel).dot((cut.at as Vector3) - centre())
			var angle := deg_to_rad(EARTH_TURN_DEG) * (-1.0 if side < 0.0 else 1.0)
			_turn(p, cut.at, p.vel.rotated(Vector3.UP, angle))
			sped(p)
			return true
		return false # same heading and sweep, with only the surviving budget
	p.pos = cut.at
	p.state = SolidPieces.GONE
	p.outcome = "intercept"
	p.contacts += 1
	p.hit_age = p.age
	var hit := {"at":p.pos, "body":false, "ward":true, "curtain":true, "kind":"intercept",
		"normal":-p.vel.normalized(), "floor":false, "J":0.0, "first":true, "part":null,
		"fighter":null, "collider":null, "dir":p.vel.normalized(), "speed":p.vel.length()}
	if p.on_contact.is_valid():
		p.on_contact.call(p, hit)
	court.solid.contacted.emit(p, hit)
	return true


## The others draw a shot by themselves: they are told of its new way and speed.
func sped(p: SolidPieces.Piece) -> void:
	if home != null:
		home._turned(p, p.pos)


## Stop this sweep at the contact point, not at the old target. SolidPieces
## resumes the new heading on its next tick and checks real cover again.
static func _turn(p: SolidPieces.Piece, at: Vector3, velocity: Vector3) -> bool:
	p.pos = at
	p.vel = velocity
	p.basis = SolidPieces.basis_fwd(velocity)
	if velocity.y > 0.0:
		p.ground = false
	return true


## The beam reaches its natural contact regardless of the ring. Eat one
## shard per continuous exposure window and reset when aim moves away.
func _beams(dt: float) -> void:
	for effect: SpellFx in fx.director.effects:
		var beam := effect as BeamFx
		if beam == null or beam.done or beam.f >= beam.stop_f or beam.front <= 0.0 \
				or not beam.has_meta(&"caster_fighter") or not _foe(beam.get_meta(&"caster_fighter")):
			continue
		var cut := _cross(beam._origin, beam.beam_dir * beam.front)
		if cut.is_empty():
			continue
		_exposure += dt
		var interval := Tuning.f("orbit.beam_eat_s")
		if _exposure >= interval:
			_exposure -= interval
			melted += 1
			_spend(cut.shard, cut.at, false)
		return
	_exposure = 0.0
