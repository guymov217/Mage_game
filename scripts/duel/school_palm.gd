extends Node
## Gravity then Telekinesis, data/interactions.json gravity>telekinesis.
## A real paving contact marks one fixed palm. No second projectile, no
## lateral throw, no attack on a replacement hand or repeated control.
const View := preload("res://scripts/duel/school_palm_art.gd")
const U := Vector3.UP
const WARNING := 0.60
const HOLD := 0.72
const REACH := 1.42
const HEIGHT := 2.95
const LINGER := 0.17
var lab
var duel: DuelMatch
var source: Fighter
var foe: Fighter
var active := false
var stage := ""
var last := {}
var at := Vector3.ZERO
var age := 0.0
var art: View
var _input_hand: CasterInput
var _hand := -1
var _arm: VoxelPart
var _surface := RID()
var _height := 0.2
var _cast := -1
var _power := 0.0
var _until := -1.0
var _pose := []
var _fid := 0
var _aim := Vector3.INF
var _print := Vector3.ZERO


static func matches(ev: CastEvent) -> bool:
	var s := ev.spec
	return s != null and s.subject == "gravity" and s.payload == "telekinesis" \
		and s.form == "bolt" and s.quality == RecognitionResult.Quality.CLEAN \
		and s.polarity == RecognitionResult.Polarity.NORMAL and s.copies == 1 and s.power > 0.0 \
		and not s.backfire and not s.homing and s.bounces == 0 and ev.result != null \
		and not ev.result.echo and not Grammar.extras(s).get("echo", false) \
		and ev.result.glyphs.size() == 2 and ev.result.glyphs[0].symbol == "anchor" and ev.result.glyphs[1].symbol == "C"


func _ready() -> void:
	lab = get_parent()
	duel = lab.duel
	_height = Tuning.f("rune.step_h_m")
	set_physics_process(false)


func _live() -> bool:
	return is_instance_valid(duel) and not duel.networked and duel.opts.get("school_lab",false) \
		and not duel.opts.get("ranked",false) and duel.opts.players == 2 and lab._active() \
		and is_instance_valid(source) and is_instance_valid(foe) and lab._live(source) and lab._live(foe) \
		and source == duel.wizard(0).f and foe == duel.wizard(1).f and is_instance_valid(_input_hand) \
		and _input_hand.wizard == duel.wizard(1)


func _ground(point: Vector3) -> Dictionary:
	if not point.is_finite() or not duel.court._return_bounds().has_point(Vector2(point.x,point.z)):
		return {}
	var flat := point.slide(U)
	var h: Dictionary = lab.get_parent().slide._ray(flat+U*_height, flat-U*_height)
	if h.is_empty() or h.normal.y < 0.90:
		return {}
	return h


func _open(point: Vector3) -> bool:
	return lab._clear(point+U*0.07,point+U*HEIGHT)


func land(p: SolidPieces.Piece, hit: Dictionary, k: float) -> void:
	if p.school != "gravity" or p.cast <= _cast or not hit.first or p.contacts != 1 or p.ward_hit \
			or hit.get("curtain",false) or p.has_meta(&"space_crossed") or not is_instance_valid(p.caster) \
			or p.caster.slot != 0 or k <= 0.0:
		return
	# Stop a grazing remainder. A body already received its ordinary
	# direct contact and must never buy a second, delayed hit.
	if p.in_flight():
		p.state = SolidPieces.GONE
		p.fade = 0.0
	if hit.body or hit.normal.y < 0.9 or absf(hit.at.y) > _height:
		return
	var h := _ground(hit.at)
	if h.is_empty() or h.collider != hit.collider:
		return
	_reset("replaced")
	_cast = p.cast
	source = p.caster
	foe = duel.wizard(1).f
	_input_hand = duel.inputs[1]
	if not _live():
		return
	_hand = _input_hand.wand_hand()
	at = h.position
	_surface = h.rid
	_print = at
	_power = clampf(k,0.0,1.0)*Tuning.f("combo.payload_share")
	last = {"cast":_cast,"at":at,"hand":_hand,"result":"warning","claims":0,
		"delay":-1.0,"arm":0,"impulse":Vector3.ZERO,"budget":p.p0 * Tuning.f("combo.payload_share")}
	if not _open(at):
		last.result = "roof"
		return
	active = true
	stage = "warning"
	age = 0.0
	if not duel.headless() and DisplayServer.get_name() != "headless":
		art = View.new()
		duel.court.add_child(art)
		var axis := (at - source.torso.global_position).slide(U).normalized()
		art.setup(axis if not axis.is_zero_approx() else Vector3.FORWARD,REACH,HEIGHT,
			is_instance_valid(duel.court.hud) and duel.court.hud.reduce_motion)
		_paint()
	_note("cast.spark",0.93)
	set_physics_process(true)


func dispel(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not active or not _live() or p.school not in ["arcane","levitation"] or p.ward_hit \
			or p.caster != source or p.cast <= _cast or p.has_meta(&"space_crossed") or not hit.first:
		return
	var centre := at if stage == "warning" else _print
	var point: Vector3 = hit.at + hit.normal*0.04
	if point.distance_to(centre) <= REACH and lab._clear(point,centre+U*0.09):
		_finish(p.school)


func _arm_here() -> bool:
	if not is_instance_valid(_arm) or _arm.freeze or _arm.missing or _arm.severed or _arm.hanging:
		return false
	var pos := _arm.global_position
	var base := Vector3(pos.x,at.y,pos.z)
	return pos.y < at.y + HEIGHT and base.distance_to(at) <= REACH \
		and lab._clear(at+U*_height,base+U*_height) and _open(base)


func _available() -> bool:
	return _hand >= 0 and _input_hand.wand_hand() == _hand and _input_hand.holds_wand(_hand) \
		and CastBody.hand_there(duel.wizard(1),CastBody.side_of(_hand))


func _strike() -> void:
	last.delay = age
	if not _available():
		_finish("switched")
		return
	_arm = foe.arm[CastBody.side_of(_hand)].fore
	# An open Ward can catch the incoming marker, but cannot turn
	# the palm coming straight down once the paving has been marked.
	if foe.state != "stand" or not foe.on_ground or duel.wizard(1).airborne() \
			or DuelDodge.passing(foe) or not _arm_here():
		_finish("evaded")
		return
	if not _input_hand.can_cast or (_input_hand.trial_guard and not _input_hand.ward_held()) \
			or not _input_hand.holds.is_empty() \
			or _input_hand.held_from("draw") or not lab.contact.pending.is_empty() \
			or duel.clock < float(lab.ready_at.get(1,-1.0)) or Knockback.guarded(foe) \
			or not RuneTrap.claim_control(foe,HOLD):
		_finish("protected")
		return
	lab.ready_at[1] = duel.clock+HOLD+float(lab.cfg.cooldown_s)
	last.claims = 1
	last.arm = _arm.get_instance_id()
	stage = "pressed"
	last.result = stage
	age = 0.0
	_print = _arm.global_position
	# Only the forearm receives momentum. The normal joint solver and
	# the existing kneel pose take the weight, never a body teleport.
	var speed := minf(float(lab.cfg.dv_mps)*_power, maxf(0.0,3.0+_arm.linear_velocity.y))
	var impulse := Vector3.DOWN * minf(float(last.budget),speed*_arm.mass)
	_arm.apply_central_impulse(impulse)
	last.impulse = impulse
	_pin()
	_note("spell.earth.impact",1.18)


func _pin() -> void:
	# Use the two channels already consumed by CasterInput.held_from
	# and Wizard.drive_input. 'silenced' takes only draw. The other
	# hand, Ward, turn, cancellation and an existing charge stay intact.
	_fid = foe.get_instance_id()
	var now := RuneTrap.clock()
	_until = now + HOLD
	if not RuneTrap._status.has(_fid):
		RuneTrap._status[_fid] = {}
	RuneTrap._status[_fid]["silenced"] = _until
	if not RuneTrap._reacts.has(_fid):
		RuneTrap._reacts[_fid] = {}
	var row: Dictionary = RuneTrap._reacts[_fid]
	if not row.has("kneel") or float(row.kneel[1]) <= now:
		_pose = [now,_until,Vector3.ZERO]
		row.kneel = _pose
	if _input_hand.drawing:
		_input_hand.cancel("held")
	if not _input_hand.charged() and _input_hand.wizard.aim_point == null:
		_aim = _print - U * 1.5
		_input_hand.wizard.aim_point = _aim


func _free_arm() -> void:
	if _fid == 0:
		return
	# Do not erase another control's later deadline or another kneel.
	var flags: Dictionary = RuneTrap._status.get(_fid,{})
	if flags.get("silenced",-1.0) == _until:
		flags.erase("silenced")
	var row: Dictionary = RuneTrap._reacts.get(_fid,{})
	if not _pose.is_empty() and is_same(row.get("kneel"),_pose):
		row.erase("kneel")
	if _aim.is_finite() and is_instance_valid(_input_hand) and is_instance_valid(_input_hand.wizard) \
			and _input_hand.wizard.f == foe and _input_hand.wizard.aim_point is Vector3 \
			and _input_hand.wizard.aim_point == _aim:
		_input_hand.wizard.aim_point = null
	_fid = 0
	_until = -1.0
	_pose = []
	_aim = Vector3.INF


func _physics_process(dt: float) -> void:
	if not _live():
		_reset("lost")
		return
	age += dt
	if stage == "release":
		if age >= LINGER:
			_reset("")
		else:
			_paint()
		return
	if not _open(at) or _ground(at).get("rid",RID()) != _surface:
		_finish("roof")
		return
	if stage == "warning":
		if age + 0.00001 >= WARNING:
			_strike()
	elif stage == "pressed":
		if not _available():
			_finish("switched")
		elif age >= HOLD or RuneTrap.clock() >= _until:
			_finish("released")
		elif not _arm_here() or DuelDodge.passing(foe) or duel.wizard(1).airborne():
			_finish("evaded")
		else:
			_print = _arm.global_position
	_paint()


func _note(event: String, pitch: float) -> void:
	if is_instance_valid(duel.court.sound):
		var note := duel.court.sound.play(event,at,"palm",-7.0)
		if is_instance_valid(note):
			note.set("pitch_scale",pitch)


func _paint() -> void:
	if is_instance_valid(art):
		var span := WARNING if stage=="warning" else (HOLD if stage=="pressed" else LINGER)
		art.pose(at,_print,stage,clampf(age/span,0.0,1.0))


func _finish(reason: String) -> void:
	last.result = reason
	active = false
	_free_arm()
	stage = "release"
	age = 0.0
	if not is_instance_valid(art):
		_reset("")
	else:
		_paint()


func _reset(reason: String) -> void:
	if not reason.is_empty() and not last.is_empty() and active:
		last.result = reason
	_free_arm()
	active = false
	stage = ""
	_arm = null
	if is_instance_valid(art):
		art.queue_free()
	art = null
	set_physics_process(false)


func _exit_tree() -> void:
	_reset("lost")
