extends RefCounted
## A social Earth Raise is a moving step. The caster chooses the line of
## travel at release. A rider may walk or jump clear until the crest.
const Rules := preload("res://scripts/duel/party_rules.gd")


static func enabled(opts: Dictionary) -> bool:
	# DuelMatch only opens the school lab within an offline party.
	return opts.get("party", false) and not opts.get("ranked", false) and not opts.get("cup", false) \
		and not opts.get("teams", false) and not opts.get("coop", false)


static func direct(s: SpellSpec) -> bool:
	return s.form == "raise" and s.subject == "earth" and s.payload.is_empty() \
		and s.polarity == RecognitionResult.Polarity.NORMAL and not s.backfire \
		and s.quality == RecognitionResult.Quality.CLEAN and not Grammar.extras(s).get("echo", false)


static func authority(m: DuelMatch, parent: Node, owner: Fighter) -> bool:
	return is_instance_valid(m) and m.court == parent and enabled(m.opts) and Rules._authority(m) \
		and not m.decided and not m.court.rules.over \
		and m.phase in ["fight", "final_test"] and is_instance_valid(owner) and owner.alive \
		and not m.is_out(owner.slot) and m.wizard(owner.slot).f == owner


## Both sides use the same row clock and original spell lifetime. The
## ordinary Raise rises at 9 m/s, much faster than a capped social jump.
static func configure(fx: RaiseFx, lifetime: float) -> void:
	var tune: Dictionary = Tuning.value("party.spring")
	fx.top_f = fx.rise_f + ceili(fx.height * fx.FPS / float(tune.rise_mps))
	fx.hold_end_f = fx.top_f + roundi(lifetime * fx.FPS)
	fx.end_done_f = fx.hold_end_f + int(RaiseData.dict("raise.frames").end)


## Probe the entire moving cap, not just its centre ray. No slab under a
## lintel, inside another pillar, or under a player who cannot be moved.
static func can_rise(m: DuelMatch, fx: RaiseFx) -> bool:
	var tune: Dictionary = Tuning.value("party.spring")
	var gravity := INF
	for w: Wizard in m.court.wizards:
		var f := w.f
		if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso):
			continue
		gravity = minf(gravity, f.gravity)
		var d := f.torso.global_position - fx.at
		if Vector2(d.x, d.z).length() <= fx.radius and d.y < fx.height + f.torso_y and not ready(m, f):
			return false
	var shape := CylinderShape3D.new()
	shape.radius = fx.radius
	shape.height = fx.height + float(tune.body_clearance_m) + pow(Tuning.f("knockback.vy_max"), 2) / (2.0 * gravity)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, fx.at + Vector3.UP * (shape.height + fx.row_m) * 0.5)
	q.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
	return m.court.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


static func ready(m: DuelMatch, f: Fighter) -> bool:
	return f.alive and f.state == "stand" and not f.torso.freeze and not is_instance_valid(f.grabbed_by) \
		and not f.untouchable and not m.is_out(f.slot) \
		and m.wizard(f.slot).f == f and not Rules.shielded(m, f.slot) \
		and not m.wizard(f.slot).airborne() and not DuelDodge.passing(f) \
		and not DuelWard.held(m.wizard(f.slot)) and not Knockback.guarded(f) \
		and float(RuneTrap._cc_until.get(f.get_instance_id(), -1.0)) <= RuneTrap.clock()


## The stance controller casts under the hips. Check a real shoe too, so
## brushing the cylinder, or passing above it, never earns a second jump.
static func supported(f: Fighter, fx: RaiseFx) -> bool:
	var tune: Dictionary = Tuning.value("party.spring")
	var cap := fx.at + Vector3.UP * fx.top_y
	if not f.on_ground or absf(f.ground_level - cap.y) > fx.row_m:
		return false
	for sole in f.soles():
		var d: Vector3 = sole[1] - cap
		if absf(d.y) <= float(tune.sole_slack_m) and Vector2(d.x, d.z).length() <= fx.radius:
			return true
	return false


static func launch(m: DuelMatch, f: Fighter, axis: Vector3) -> bool:
	var tune: Dictionary = Tuning.value("party.spring")
	var up := minf(float(tune.lift_mps), Tuning.f("knockback.vy_max"))
	var flight := 2.0 * up / f.gravity
	var rules := m.court.get_node_or_null("PartyRules") as Rules
	if rules == null or not Rules._authority(m) or not ready(m, f) or not RuneTrap.claim_control(f, flight):
		return false
	# The same impulse cap, horizontal reel and planted-foot release as the
	# party leap. The guard covers the arc and ordinary post-control immunity.
	var k := m.court.knock
	k.guard[f.get_instance_id()] = k.clock + flight + Tuning.f("defense.cc_immunity_s")
	rules._slide(f, axis, float(tune.forward_mps), INF, up)
	return true
