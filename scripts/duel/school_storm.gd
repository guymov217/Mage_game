extends Node
## A paid trial Bolt has already made its one swept strike. The second
## glyph either travels out from that spot or waits on the struck body.
## Neither mode adds another HitEvent. One pending reaction per caster.
const Art := preload("res://scripts/duel/school_fx.gd")
const Look := preload("res://scripts/duel/school_storm_art.gd")
const UP := Vector3.UP
const HAND_M := 0.09
var lab
var duel: DuelMatch
var source: Fighter
var foe: Fighter
var stage := ""
var last := {}
var origin := Vector3.ZERO
var axis := Vector3.FORWARD
var age := 0.0
var radius := 0.0
var tried := false
var strength := 0.0
var fx: Look
var limits := PackedFloat32Array()
var glass := {}
var _hand := PhysicsShapeQueryParameters3D.new()


static func matches(ev: CastEvent) -> bool:
	var s := ev.spec
	return s != null and s.subject in ["lightning", "sound"] and s.payload in ["lightning", "sound"] and s.subject != s.payload \
		and s.form == "bolt" and s.quality == RecognitionResult.Quality.CLEAN and s.polarity == RecognitionResult.Polarity.NORMAL \
		and s.copies == 1 and not s.homing and s.bounces == 0 and not s.backfire and s.power > 0.0 \
		and ev.result != null and ev.result.glyphs.size() == 2 and not ev.result.echo \
		and ev.result.glyphs[0].symbol == ("Z" if s.subject == "lightning" else "three_arcs") \
		and ev.result.glyphs[1].symbol == ("Z" if s.payload == "lightning" else "three_arcs") \
		and not Grammar.extras(s).get("echo", false) and not Grammar.extras(s).has("payload2")


func _ready() -> void:
	lab = get_parent()
	duel = lab.duel
	duel.court.solid.contacted.connect(_contact)
	var sphere := SphereShape3D.new()
	sphere.radius = HAND_M
	_hand.shape = sphere
	set_physics_process(false)


func _live() -> bool:
	return is_instance_valid(duel) and lab._active() and not duel.opts.get("ranked", false) and duel.opts.players == 2 \
		and is_instance_valid(source) and is_instance_valid(foe) \
		and lab._live(source) and lab._live(foe)


func _allowed() -> bool:
	return lab.contact._allowed(foe) and lab.contact.pending.is_empty() and not DuelDodge.passing(foe) \
		and not DuelWard.held(duel.wizard(1)) and duel.clock >= float(lab.ready_at.get(1, -1.0))


func land(p: SolidPieces.Piece, hit: Dictionary, ticket: Dictionary, effects: Dictionary) -> void:
	if p.contacts != 1 or p.ward_hit or hit.get("ward", false) or p.has_meta(&"space_crossed") \
			or p.caster != duel.wizard(0).f or (hit.body and hit.fighter != duel.wizard(1).f):
		return
	# Even a grazing energy shot has spent its only sweep.
	if p.in_flight():
		p.state = SolidPieces.GONE
		p.fade = 0.0
	if p.cast <= int(last.get("cast", -1)) or (p.school == "sound" and not hit.body):
		return # Static cannot be planted on the ground.
	_end("replaced")
	source = p.caster
	foe = duel.wizard(1).f
	if not _live():
		return
	age = 0.0
	radius = 0.0
	tried = false
	origin = hit.at + hit.normal * 0.055
	axis = (hit.dir as Vector3).slide(UP).normalized()
	if axis.is_zero_approx():
		axis = Vector3.FORWARD
	last = {"cast":p.cast, "budget":ticket.budget, "lead":p.p0, "reserve":ticket.reserve, "brittle":0.0,
		"result":"", "contact":"", "delay":0.0, "impulse":Vector3.ZERO, "slow_s":0.0}
	if p.school == "lightning":
		strength = effects.sound
		if hit.body:
			# Apply the first school's charge, not its extra launch impulse.
			lab._conduct(foe, hit.part, hit.at, float(effects.lightning))
		stage = "flash"
		_scan()
		_cue("cast.spark", origin, 1.16)
	else:
		strength = effects.lightning
		stage = "charged"
		_cue("cast.spark", origin, 1.32)
	set_physics_process(true)
	_paint()


func _physics_process(dt: float) -> void:
	if not _live():
		_end("lost")
		return
	age += dt
	if stage == "charged":
		if age >= Tuning.f("combo.static.hold_s"):
			_end("dry")
			return
		_static_contact()
	else:
		_front()
	_paint()


# A thin moving front, not a growing area. Ward, dodge and cover spend
# the crossing even if the target stays put and lowers the shield.
func _front() -> void:
	var warning := Tuning.f("combo.thunder.warning_s")
	if age <= warning:
		return
	if stage == "flash":
		stage = "front"
		_cue("spell.sound.cast", origin, 0.68)
	var previous := radius
	var reach := float(lab.cfg.radius_m)
	radius = minf(reach, (age - warning) * Tuning.f("combo.thunder.speed_mps"))
	var chest := foe.torso.global_position
	var away := (chest - origin).slide(UP)
	var dist := away.length()
	if not tried and dist <= radius:
		tried = true
		last.delay = age
		if dist + 0.08 < previous or absf(chest.y - origin.y) > float(lab.contact.cfg.min_clear_m):
			last.contact = "miss"
		elif not lab._clear(origin, chest):
			last.contact = "cover"
		elif not _allowed():
			last.contact = "protected"
		else:
			var dir := away.normalized() if dist > 0.20 else axis
			var wish := dir * float(lab.cfg.dv_mps) * strength
			if lab._move(foe, wish):
				last.contact = "boom"
				last.impulse = wish
				Art.Impact.play(duel.court, chest, "sound", "")
			else:
				last.contact = "immune"
	if not glass.is_empty() and radius >= float(glass.dist):
		_strike_glass()
	if radius >= reach:
		_end("passed")


# Snapshot only for drawing and a single brittle candidate. All gameplay
# sight lines are traced again at the moment the ring arrives.
func _scan() -> void:
	limits.clear()
	var best := float(lab.cfg.radius_m)
	for i in Look.N:
		var dir := Vector3.RIGHT.rotated(UP, float(i) * TAU / Look.N)
		var reach := float(lab.cfg.radius_m)
		var hit: Dictionary = lab.get_parent().slide._ray(origin, origin + dir * reach)
		if not hit.is_empty():
			reach = origin.distance_to(hit.position)
			if reach < best and float(last.reserve) >= Breakable.J_MIN:
				var b := SolidPieces.breakable_of(hit.collider)
				if b != null and not b.broken and b.kind in ["ice", "glass"]:
					best = reach
					glass = {"body":b, "dist":reach, "at":hit.position, "dir":dir}
		limits.append(reach)


func _strike_glass() -> void:
	if is_instance_valid(glass.body) and not glass.body.broken:
		var hit: Dictionary = lab.get_parent().slide._ray(origin, glass.at + glass.dir * 0.06)
		if not hit.is_empty() and SolidPieces.breakable_of(hit.collider) == glass.body:
			glass.body.struck(hit.position, float(last.reserve), glass.dir)
			last.brittle = last.reserve
	glass.clear()


func _contact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if stage.is_empty() or not _live() or not hit.first or p.ward_hit or hit.get("curtain", false) or hit.get("ward", false):
		return
	if stage in ["flash", "front"] and p.school == "air" and p.form == "bolt":
		var at: Vector3 = hit.at + hit.normal * 0.055
		if absf(at.distance_to(origin) - radius) < float(lab.contact.cfg.field_min_m) and lab._clear(at, origin):
			Art.Impact.play(duel.court, at, "air", "")
			_end("dispelled")
		return
	if stage != "charged" or not hit.body or hit.fighter != foe or hit.part.severed:
		return
	if p.cls in ["metal", "edge"]:
		_discharge(hit.part, "metal")
	elif p.school == "water":
		_discharge(hit.part, "water")


# A hand has to reach the real collider. A floor under the boots never
# grounds the charge. Either wizard can make contact in a close fight.
func _hand_touch(f: Fighter, other: Fighter) -> String:
	var space := duel.court.get_world_3d().direct_space_state
	for side: String in ["L","R"]:
		if not f.hand_works(side):
			continue
		var at := f.hand_world(side)
		_hand.transform = Transform3D(Basis.IDENTITY, at)
		_hand.collision_mask = VoxelPart.LAYER_BODY
		if f == foe and side != duel.wizard(1).wand_side():
			_hand.collision_mask |= VoxelPart.LAYER_WORLD
		for touch in space.intersect_shape(_hand, 12):
			var col: Object = touch.collider
			if col is Breakable and not col.broken and col.kind in ["stone","marble"] \
					and col.node not in duel.court.ids("floor"):
				return "stone"
			if col is VoxelPart and col.fighter == other and not col.severed and not col.missing \
					and lab._clear(at, col.global_position):
				return "touch"
	return ""


func _static_contact() -> void:
	var close := source.torso.global_position.distance_squared_to(foe.torso.global_position) <= 4.0
	var hand := _hand_touch(foe, source)
	if hand == "stone":
		Art.Impact.play(duel.court, foe.torso.global_position, "earth", "")
		_end("grounded")
		return
	for part: VoxelPart in foe.parts:
		if is_instance_valid(part) and not part.missing and not part.severed and float(duel.court.matter.read(part).wet) > 0.05:
			_discharge(part, "wet")
			return
	if foe.on_ground and not duel.wizard(1).airborne():
		var slide = lab.get_parent().slide
		for patch: Dictionary in slide._patches:
			if patch.kind == "water" and float(patch.expires) > duel.clock and slide._touches(patch, RuneTrap.feet_of(foe)):
				_discharge(foe.torso, "puddle")
				return
	if close and (hand == "touch" or _hand_touch(source, foe) == "touch"):
		_discharge(foe.torso, "touch")


func _discharge(part: VoxelPart, via: String) -> void:
	last.contact = via
	last.delay = age
	var span := float(lab.cfg.echo_s)
	if not _allowed() or foe.slow_timer > 0.0 or not RuneTrap.claim_control(foe, span):
		_end("protected")
		return
	lab.ready_at[foe.slot] = duel.clock + float(lab.cfg.cooldown_s)
	# One brief stumble. No caster stun, ragdoll, repeat action or hit.
	foe.slow(span, 1.0 - strength)
	last.slow_s = span
	duel.court.matter.add_part(part, "charge", strength)
	ClothLayer.scorch(foe, part, part.global_position, strength)
	Art.Impact.play(duel.court, part.global_position, "lightning", "")
	_cue("spell.lightning.impact", part.global_position, 0.89)
	_end("discharged")


func _cue(id: String, at: Vector3, pitch: float) -> void:
	if is_instance_valid(duel.court.sound):
		var note := duel.court.sound.play(id, at, "storm", -5.5)
		if is_instance_valid(note):
			note.set("pitch_scale", pitch)


func _paint() -> void:
	if stage.is_empty() or DisplayServer.get_name() == "headless":
		return
	if fx == null:
		fx = Look.new()
		add_child(fx)
	fx.global_position = foe.torso.global_position if stage == "charged" else origin
	fx.paint(stage, age, radius, limits)


func _end(why: String) -> void:
	if not stage.is_empty():
		last.result = why
	stage = ""
	if is_instance_valid(fx):
		fx.queue_free()
	fx = null
	glass.clear()
	set_physics_process(false)
