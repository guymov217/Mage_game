extends Node
## Two paid, local Beasts/Space Bolts. Gullet runs up a lane and
## either transfers one existing enemy missile or spends its own bite.
## A blinking hunter can try a new angle only after a clean miss.
const Look := preload("res://scripts/duel/gate_beast_art.gd")
const Art := preload("res://scripts/duel/school_fx.gd")
const Scar := preload("res://scripts/duel/gate_scar.gd")
const U := Vector3.UP
const WALL := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
const BLOCK := WALL | VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_CORPSE
var lab
var duel: DuelMatch
var solid: SolidPieces
var cfg: Dictionary
var source: Fighter
var foe: Fighter
var stage := ""
var age := 0.0
var phase_s := 0.0
var gullet := false
var strength := 0.0
var mouth := Vector3.ZERO
var previous := Vector3.ZERO
var mark := Vector3.ZERO
var gate := Vector3.ZERO
var axis := Vector3.FORWARD
var forward := Vector3.FORWARD
var launch := Vector3.ZERO
var exit_live := false
var can_retry := false
var attempts := 0
var bite: SolidPieces.Piece
var fired := {}
var last := {}
var fx: Look
var _shape := SphereShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()


static func matches(ev: CastEvent) -> bool:
	var s := ev.spec
	return s.subject in ["beasts", "space"] and s.payload in ["beasts", "space"] and s.subject != s.payload \
		and s.form == "bolt" and s.quality == RecognitionResult.Quality.CLEAN and s.polarity == RecognitionResult.Polarity.NORMAL \
		and s.copies == 1 and s.bounces == 0 and not s.backfire and not s.homing and s.power > 0.0 \
		and ev.result != null and not ev.result.echo and not Grammar.extras(s).get("echo", false)


func _ready() -> void:
	lab = get_parent()
	duel = lab.duel
	solid = duel.court.solid
	cfg = Tuning.value("lab.gate_beast")
	_query.shape = _shape
	_query.collision_mask = BLOCK
	set_physics_process(false)


func _active() -> bool:
	return lab._active() and is_instance_valid(source) and is_instance_valid(foe) \
		and lab._live(source) and lab._live(foe) and source.state == "stand"


func release(ev: CastEvent, plan: Dictionary, serial: int) -> void:
	if ev.has_meta(&"beast_ticket"):
		return
	ev.set_meta(&"beast_ticket", serial)
	_end()
	source = ev.caster.f
	foe = duel.wizard(1).f
	gullet = ev.spec.subject == "beasts"
	strength = clampf(ev.spec.power, 0.0, 1.0)
	age = 0.0
	attempts = 0
	exit_live = false
	last = {"result":"", "via":"", "returned":0, "attempts":0, "budget":plan.momentum}
	mark = ev.lock_point
	if not _active() or not mark.is_finite() or mark.distance_to(ev.tip) > float(cfg.range_m) \
			or not duel.court._return_bounds().has_point(Vector2(mark.x, mark.z)):
		_end("range")
		return
	mark.y = clampf(mark.y, float(cfg.run_h_m), foe.torso.global_position.y + float(cfg.clearance_m))
	axis = (mark - ev.tip).slide(U).normalized()
	if axis.is_zero_approx() or not lab._clear(ev.tip, mark):
		_end("wall")
		return
	fired = {"cast":serial, "school":"beasts", "size":ev.spec.size_class, "charge":ev.spec.charge,
		"caster":source, "J":plan.momentum, "draw":false, "speed":float(lab.cfg.speed_min),
		"on_contact":_impact, "effects":plan.effects}
	can_retry = (mark - foe.torso.global_position).length() <= float(cfg.reach_m)
	set_physics_process(true)
	solid.blade_walls.append(self)
	if gullet:
		mouth = ev.tip + axis * (float(cfg.mouth_m) + float(cfg.clearance_m))
		mouth.y = float(cfg.run_h_m)
		previous = mouth
		if not lab._clear(ev.tip, mouth):
			_end("wall")
			return
		# Telegraph the destination from the start. Neither the exit nor
		# its angle follows the shooter after the mouth opens.
		forward = _facing()
		gate = foe.torso.global_position - forward * float(cfg.gate_m)
		exit_live = _free_gate(foe.torso.global_position)
		stage = "run"
		phase_s = float(cfg.wait_s)
	else:
		_warn()
	_paint()


func _facing() -> Vector3:
	var pane := DuelWard.of(duel.wizard(1))
	return pane.facing() if is_instance_valid(pane) else -axis


func _free(point: Vector3, radius: float) -> bool:
	_shape.radius = radius
	_query.transform = Transform3D(Basis.IDENTITY, point)
	return duel.court.get_world_3d().direct_space_state.intersect_shape(_query, 1).is_empty()


func _free_gate(target: Vector3) -> bool:
	return duel.court._return_bounds().has_point(Vector2(gate.x, gate.z)) \
		and lab._clear(target, gate) and _free(gate, float(cfg.clearance_m))


func _warn() -> void:
	var retry := attempts > 0
	if retry:
		mark = foe.torso.global_position
	var side := -1.0 if retry else 1.0
	forward = _facing().rotated(U, side * deg_to_rad(float(cfg.flank_deg)))
	gate = mark - forward * float(cfg.gate_m)
	if not lab._clear(source.torso.global_position, mark):
		_end("wall")
		return
	if not _free_gate(mark):
		_denied()
		return
	exit_live = true
	stage = "warn"
	phase_s = float(cfg.again_s if retry else cfg.warn_s)
	mouth = gate
	_cue(gate, false)


# The gate failed the existing exit check. Record only a visible wall
# contact, end the cast immediately, and let the wall artwork fade alone.
func _denied() -> void:
	var stamp := Scar.contact(lab, source, foe, mark, gate, float(cfg.clearance_m))
	_end("wall")
	if stamp.is_empty():
		return
	last.scar = stamp
	if DisplayServer.get_name() != "headless":
		var detail := Scar.new()
		duel.court.add_child(detail)
		detail.begin(stamp.at, stamp.normal)


func _physics_process(dt: float) -> void:
	age += dt
	phase_s -= dt
	if not _active() or age > float(cfg.time_s):
		_end("expired")
		return
	match stage:
		"run":
			previous = mouth
			if phase_s <= 0.0:
				var next := mouth + axis * float(cfg.run_mps) * dt
				if not lab._clear(mouth, next) or not _grounded(next):
					_end("wall")
					return
				mouth = next
			if (mark - mouth).dot(axis) <= float(cfg.strike_m) and phase_s <= 0.0:
				_bite()
		"warn":
			if phase_s <= 0.0:
				if not _free_gate(mark):
					_denied()
					return
				_bite()
		"bite":
			if bite == null or not bite.in_flight() or bite.ward_hit:
				_end("stopped")
				return
			mouth = bite.pos
			if phase_s <= 0.0 and bite.state == SolidPieces.FLY:
				_retire_bite()
				if not gullet and attempts == 1 and can_retry and mark.distance_to(foe.torso.global_position) <= float(cfg.reach_m):
					_warn()
				else:
					_end("escaped")
					return
		"flash":
			if phase_s <= 0.0:
				_end("spent")
				return
	_paint()


func _grounded(at: Vector3) -> bool:
	var down := Vector3(at.x, -Tuning.f("rune.step_h_m"), at.z)
	var hit: Dictionary = lab.get_parent().slide._ray(at, down)
	return not hit.is_empty() and absf(hit.position.y) <= Tuning.f("rune.step_h_m")


func _bite() -> void:
	if gullet:
		solid.blade_walls.erase(self)
		exit_live = false
	var here := source.torso.global_position
	if mouth.distance_to(mark) < float(cfg.clearance_m) or not lab._clear(mouth, mark) \
			or Geometry3D.get_closest_point_to_segment(here, mouth, mark).distance_to(here) < float(cfg.mouth_m):
		_end("wall")
		return
	stage = "bite"
	launch = mouth
	fired["from"] = launch
	fired["to"] = mark
	bite = SpellPhysics.bolt(fired)
	if bite == null:
		_end("lost")
		return
	attempts += 1
	last.attempts = attempts
	bite.set_meta(&"school_trial", true)
	bite.set_meta(&"space_crossed", true)
	bite.kind = "cut"
	lab.last_body = bite
	phase_s = (launch.distance_to(mark) + float(cfg.clearance_m)) / float(fired.speed)


func _impact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if stage != "bite" or p != bite or p.cast != fired.cast or not hit.first:
		return
	var ward: bool = p.ward_hit or bool(hit.get("ward", false))
	_retire_bite()
	if ward or hit.get("curtain", false) or not hit.body or hit.fighter != foe or hit.part.severed or not _active():
		_end("ward" if ward else "stopped")
		return
	mouth = hit.at
	# A bite owns one physical impact. A short ballistic pop replaces
	# the space drop here, so the defender keeps both aim and footing.
	if lab.contact._allowed(foe) and lab.contact.pending.is_empty() and not DuelDodge.passing(foe):
		var kick := U if gullet else forward * float(cfg.kick_k)
		lab._move(foe, kick * strength * float(lab.cfg.dv_mps))
	Art.Impact.play(duel.court, mouth, "beasts" if gullet else "space", "space" if gullet else "beasts", 0.43, 0.66)
	_flash("bite" if gullet else "flank")


func _retire_bite() -> void:
	if bite != null and (bite.in_flight() or bite.state == SolidPieces.LOOSE):
		bite.state = SolidPieces.GONE
		bite.fade = 0.0
	bite = null


# The standard sweep clips motion to earlier physical cover and sorts
# every registered portal, blade curtain and orbit by intercept fraction.
func crossing(_start: Vector3, _motion: Vector3, _kind: String, _reach := 0.0) -> Dictionary:
	return {}


func cross_piece(p: SolidPieces.Piece, motion: Vector3) -> Dictionary:
	if stage not in ["run", "warn"] or p.state != SolidPieces.FLY or p.form != "bolt" \
			or p.caster != foe or p.contacts > 0 or p.ward_hit or p.has_meta(&"space_crossed") or not _active():
		return {}
	if p.school in ["arcane", "psychic"]:
		var pt := Geometry3D.get_closest_point_to_segment(mouth, p.pos, p.pos + motion)
		if pt.distance_to(mouth) <= float(cfg.mouth_m):
			return {"curtain":self, "fraction":p.pos.distance_to(pt) / maxf(0.0001, motion.length()), "dispel":true}
		return {}
	if stage != "run" or not exit_live or p.school == "space" or p.vel.dot(axis) >= 0.0 \
			or p.vel.length() * p.mass_kg > float(last.budget) + 0.001:
		return {}
	var d := (p.pos - previous).dot(axis)
	var closed := (mouth - previous - motion).dot(axis)
	if closed <= 0.0 or d < 0.0 or d > closed:
		return {}
	var fraction := d / closed
	var at := p.pos + motion * fraction
	var offset := at - previous.lerp(mouth, fraction)
	var radius := maxf(p.radius, p.half.length())
	if offset.length() + radius > float(cfg.mouth_m) or not lab._clear(at, mouth):
		return {}
	return {"curtain":self, "fraction":fraction, "at":at, "offset":offset, "radius":radius}


func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if not _active() or stage not in ["run", "warn"] or p.caster != foe:
		return false
	if cut.get("dispel", false):
		_end("dispelled")
		return false
	if stage != "run" or not exit_live or p.has_meta(&"space_crossed"):
		return false
	var rotation := Basis(U, (-axis).signed_angle_to(forward, U))
	var radius := maxf(0.02, cut.radius)
	var end: Vector3 = gate + rotation * cut.offset + forward * radius
	if not _free_gate(foe.torso.global_position) or not _free(end, radius) or not lab._clear(gate, end):
		_end("blocked")
		return false
	p.set_meta(&"space_crossed", true)
	p.pos = end
	p.prev = end
	p.basis = rotation * p.basis
	p.prev_basis = p.basis
	p.vel = rotation * p.vel
	p.spin_axis = rotation * p.spin_axis
	last.returned = p.get_instance_id()
	_cue(gate, true)
	_flash("gulp")
	return true


func _cue(point: Vector3, popped: bool) -> void:
	if is_instance_valid(duel.court.sound):
		duel.court.sound.play("spell.air.impact" if popped else "spell.air.cast", point,
			"portal_out" if popped else "portal_in", -6.0)


func _flash(via: String) -> void:
	stage = "flash"
	phase_s = float(cfg.fade_s)
	last.via = via
	solid.blade_walls.erase(self)
	for id: String in fired.effects:
		lab.reacted.emit(id, mouth, fired.effects[id])


func _paint() -> void:
	if stage.is_empty() or DisplayServer.get_name() == "headless":
		return
	if fx == null:
		fx = Look.new()
		duel.court.add_child(fx)
	fx.draw_beast(gullet, stage, age, phase_s, mouth, axis if gullet else forward, gate, exit_live, mark, cfg)


func _end(why := "") -> void:
	if not last.is_empty():
		last.result = why
	stage = ""
	if is_instance_valid(solid):
		solid.blade_walls.erase(self)
	_retire_bite()
	if is_instance_valid(fx):
		fx.queue_free()
	fx = null
	set_physics_process(false)


func _exit_tree() -> void:
	_end("closed")
