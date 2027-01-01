extends Node
## He straightens his hat (docs/plans/fun_plan_he.md N4; party.fun straight_hat): on a key, never by itself, a wizard who
## stands raises his EMPTY hand to the brim (the wide sleeve slides down to his elbow, so that one sees the fingers), sets the
## hat straight, looks up at it a moment, and stands still, as if nothing had happened.
## No hat: the same hand, on the air where it was. No hand to do it with: he looks up at it.
## It gives nothing and stops nothing. A step, a stroke, the Ward, a dash, a jump or any blow or push ends it at once: the
## arm is asked for its mark every step (Wizard.drive_input -> mark), and there is none the step he does anything else.
## The referee's alone. Guests see his arm in the pose they get anyway, and the hat's tilt with it (DuelPose "sit").
const Gag := preload("res://scripts/duel/social_gag.gd")
const META := &"ord_hat_hand"

signal ended(why: String)

var wizard: Wizard
var input: CasterInput
var t := -1.0            ## seconds into it; < 0: he is not at it
var side := ""           ## the hand he does it with ("": neither can)
var last := ""           ## how the last one ended: "done" or what cut it short (tests)
var bare := 0.0          ## how far his sleeve has slid down the raised arm (0..1, drawn only)
var bared := ""          ## of which arm
var from := Vector2.ZERO ## the hat's tilt when the hand came to it
var pats := 0            ## (tests) how often his hand came down on a bare head


static func attach(w: Wizard, ci: CasterInput) -> Node:
	if not Gag.on("straight_hat", w) or w.f == null:
		return null
	var g := new()
	g.name = "HatGesture_" + w.name
	g.wizard = w
	g.input = ci
	ci.hat_pressed.connect(g.ask)
	ci.ward_button.connect(g._ward)
	ci.dodge_pressed.connect(g._dash)
	ci.jump_pressed.connect(g.stop.bind("jump"))
	w.f.hit_taken.connect(g._blow)
	Knockback.current.pushed.connect(g._pushed)
	if w.hat != null:
		w.hat.slips = true
	w.add_child(g)
	return g


## Whether this room has it, for whoever draws its text (a guest's copy has no gesture of its own to ask).
static func offered(m: DuelMatch) -> bool:
	return m.opts.get("party", false) and not m.opts.get("ranked", false) and Gag.Rules.gag("straight_hat") \
		and not (m.opts.get("cup", false) or m.opts.get("coop", false))


## The key. Nothing happens while he is busy.
func ask() -> bool:
	if t >= 0.0 or busy() != "":
		return false
	side = CastBody.other(wizard.wand_side())
	if not CastBody.hand_there(wizard, side) or wizard.f.arm_broken(side) or wizard.hauled.has(side):
		side = ""
	t = 0.0
	from = wizard.hat.tilt if _hat_on() else Vector2.ZERO
	wizard.f.set_meta(META, self)
	return true


## What else he is doing ("": nothing).
func busy() -> String:
	if not is_instance_valid(wizard) or not is_instance_valid(wizard.f) or not is_instance_valid(input):
		return "gone"
	var f := wizard.f
	if not f.alive or f.state != "stand" or not f.on_ground or wizard.airborne() or f.reel_t > 0.0:
		return "fell"
	if input.drawing or wizard.aim_point != null or input.swap_t >= 0.0:
		return "wand"
	if wizard.move_world.length_squared() > 1e-6 or wizard.dash_v.length_squared() > 0.0:
		return "step"
	var ward := DuelWard.of(wizard)
	if ward != null and (ward.button or ward.up):
		return "ward"
	if not input.holds.is_empty():
		return "hold"
	if f.has_meta(&"lift_brim") or f.has_meta(&"wipe_ink") or f.has_meta(&"ord_book") or not RuneTrap.takes(f).is_empty():
		return "hand"
	return ""


func _hat_on() -> bool:
	return is_instance_valid(wizard.hat) and not wizard.hat.flown and is_instance_valid(wizard.hat.mi)


func _pushed(f: Fighter, _info: Dictionary) -> void:
	if is_instance_valid(wizard) and is_same(f, wizard.f):
		stop("push")


func _blow(_f: Fighter, _res: Dictionary) -> void:
	stop("blow")


func _dash(_dir: Vector3) -> void:
	stop("dash")


func _ward(down: bool) -> void:
	if down:
		stop("ward")


func stop(why: String) -> void:
	if t < 0.0:
		return
	t = -1.0
	last = why
	if is_instance_valid(wizard) and is_instance_valid(wizard.f):
		wizard.f.remove_meta(META)
		wizard.f.gaze = null
	ended.emit(why)


func _physics_process(dt: float) -> void:
	if t < 0.0:
		return
	var why := busy()
	if why != "":
		stop(why)
		return
	t += dt
	var at: Dictionary = Tuning.value("party.hat_hand")
	if t >= _length():
		stop("done")
		return
	# Done with it, he looks up whether it sits; then ahead again.
	var after := t - float(at.reach_s) - float(at.set_s)
	wizard.f.gaze = _head() * Vector3(0.0, 1.4, 0.9) if after > -0.3 * float(at.set_s) and after < float(at.look_s) else null
	if side == "":
		wizard.f.gaze = _head() * Vector3(0.0, 1.4, 0.9)   # (where it was)
		return
	var down := float(at.reach_s) + float(at.set_s) * 0.6
	if not _hat_on() and t >= down and t - dt < down:
		pats += 1   # nothing there but his own head: a dry pat
		if SoundDirector.current != null:   # (Sfx is hushed while the director is there)
			SoundDirector.current.play("body.flesh_hit", wizard.f.head.global_position, wizard.name + "_hat", float(at.pat_db))
	if _hat_on():
		# The hand takes it past straight and back: a small firm tug.
		var k := clampf((t - float(at.reach_s)) / float(at.set_s), 0.0, 1.0)
		wizard.hat.tilt = from * (1.0 - smoothstep(0.0, 0.6, k)) + Vector2(0.0, _out() * deg_to_rad(float(at.tug_deg)) * sin(PI * k))


## The sleeve, each frame it is drawn: down as the hand goes up, and up over the hand again after it.
func _process(dt: float) -> void:
	var up := t >= 0.0 and side != "" and t > 0.4 * float(Tuning.value("party.hat_hand").reach_s) \
		and t < _length() - 0.12
	if up:
		bared = side
	if bare == 0.0 and not up:
		return
	bare = move_toward(bare, 1.0 if up else 0.0, dt / float(Tuning.value("party.hat_hand").cuff_s))
	if is_instance_valid(wizard):
		WizardLook.sleeves_back(wizard, cuff())


## Which sleeve and how far, in one number for the pose a guest gets (WizardLook.sleeves_back).
func cuff() -> float:
	return smoothstep(0.0, 1.0, bare) * (1.0 if bared == "R" else -1.0)


static func _length() -> float:
	var at: Dictionary = Tuning.value("party.hat_hand")
	return float(at.reach_s) + float(at.set_s) + float(at.still_s)


func _out() -> float:
	return -1.0 if side == "R" else 1.0


func _head() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, wizard.f.yaw), wizard.f.head.global_position)


## Where his empty hand is wanted now, as Fighter's arm mark ({} when he is not at it): the brim's front corner on that side,
## worked back through Fighter.hand_target_local.
func mark() -> Dictionary:
	if t < 0.0 or side == "" or busy() != "":
		return {}
	var f := wizard.f
	var at: Dictionary = Tuning.value("party.hat_hand")
	var brim: Array = at.brim_m
	var k := clampf((t - float(at.reach_s)) / float(at.set_s), 0.0, 1.0)
	var spot := Vector3(_out() * float(brim[0]), float(brim[1]) + float(at.tug_m) * sin(PI * k), float(brim[2])) * f.S
	var d: Vector3 = Quaternion(Vector3.UP, f.yaw).inverse() * (_head() * spot - f.torso.global_position) - (f.shoulder[side] as Vector3)
	var out := {"x": -(d.x / f.S - (0.1 if side == "R" else -0.1)) / 0.5, "y": (d.y / f.S + 0.08) / 0.42}
	out.tuck = clampf((0.52 - d.z / f.S) / 0.32, 0.0, 1.0)
	return out
