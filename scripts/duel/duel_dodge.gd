class_name DuelDodge
extends Node
## The dash (docs/DESIGN.md "הגנה והתחמקות": זינוק; docs/tech/duel_core.md, package B): Shift throws him defense.dodge_m 3 m
## along his move (backwards standing still) in defense.dodge_s, an impulse program on his whole body (each part's flat speed
## driven to the dash's, his feet told to go its way: Wizard.dash_v; then braked to defense.dodge_exit_k of it), never a
## teleport; for defense.dodge_iframes_s 0.3 the MANUALLY AIMED spells pass through him (a bolt's sweep, a whip, a beam's
## contact: request R3, asked through Knockback.dodge_check = passing); areas and blasts (Burst, Nova, a payload's blast),
## debris and falls still land (DESIGN: a dash answers aimed spells, a jump answers blasts); never Fighter.untouchable;
## defense.dodge_charges 2 charges, each back after defense.dodge_recharge_s 3; a dash mid-stroke cancels the stroke at no mana
## cost (CasterInput.cancel("dodge"): Caster FREE_CANCEL); it does not cancel a charged spell (its time runs on); not in the air,
## not down, not under ice's rune root (RuneTrap.takes "dodge").
## Also the duel's other body inputs: Space (CasterInput.jump_pressed) jumps (Wizard.jump; DuelWard lowers the Ward), and every
## step the limp (CastBody.walk_k: a medium leg cut) is written into CasterInput.walk_mods["limp"].
## DashFx makes the dust at his feet. SoundCues plays the dash on the same frame.

const DashFx := preload("res://scripts/ordan/vfx/dash_fx.gd")

signal dodged(w: Wizard, dir: Vector3)

static var by_fighter: Dictionary = {}   ## Fighter instance id -> DuelDodge

var wizard: Wizard
var input: CasterInput
var charges := 2
var refill: Array = []             ## per spent charge: the seconds it has been refilling
var pass_until := -1.0             ## the clock until which spells pass through him
var clock := 0.0
var dash_until := -1.0             ## the clock until which the dash drives his body
var dash_dir := Vector3.ZERO
var dash_from := Vector3.ZERO      ## his trunk where the dash began (the program steers the distance covered to defense.dodge_m)
var dashes: Array = []             ## {t, dir, from, cancelled_stroke}
var jumps := 0
var cues: Array = []
var _fid := 0
var _end_due := false


static func attach(w: Wizard, ci: CasterInput) -> DuelDodge:
	var d := DuelDodge.new()
	d.name = "DuelDodge_" + w.name
	d.wizard = w
	d.input = ci
	d.charges = Tuning.i("defense.dodge_charges")
	if w.f != null:
		d._fid = w.f.get_instance_id()
		by_fighter[d._fid] = d
	if ci != null:
		ci.dodge_pressed.connect(d.dodge)
		ci.jump_pressed.connect(d._on_jump)
	w.get_parent().add_child(d)
	Knockback.dodge_check = DuelDodge.passing
	return d


static func of(w: Wizard) -> DuelDodge:
	if w == null or not is_instance_valid(w) or w.f == null:
		return null
	return of_fighter(w.f)


static func of_fighter(f: Fighter) -> DuelDodge:
	if f == null or not is_instance_valid(f):
		return null
	var d: Variant = by_fighter.get(f.get_instance_id())
	return d if d is DuelDodge and is_instance_valid(d) else null


## Whether aimed spells pass through `f` now (his dash's frames). Only SolidPieces' bolt sweeps and beam_contact ask this
## (docs/tech/duel_core.md R3, through Knockback.dodge_check); HitQueue.push_area and blasts never do.
static func passing(f: Fighter) -> bool:
	var d := of_fighter(f)
	return d != null and d.clock < d.pass_until


## What the HUD's dash diamonds show: {charges, max, refill: [0..1 per spent charge]}.
func state() -> Dictionary:
	var r := []
	for x in refill:
		r.append(clampf(float(x) / maxf(Tuning.f("defense.dodge_recharge_s"), 1e-6), 0.0, 1.0))
	return {"charges": charges, "max": Tuning.i("defense.dodge_charges"), "refill": r}


## Whether a dash may start now.
func can_dash() -> bool:
	if charges <= 0 or dashing() or wizard == null or not is_instance_valid(wizard):
		return false
	var f := wizard.f
	if f == null or not is_instance_valid(f) or not f.alive or f.state != "stand" or (wizard.airborne() and not f.has_meta(&"freefall_first")) or f.has_meta(&"caked_leg"):
		return false
	if f.has_meta(&"ball_chain_owner"):
		return false
	if f.has_meta(&"ord_drag_root") or f.has_meta(&"ord_iron_lift"):
		return false
	return not RuneTrap.takes(f).has("dodge")


func dashing() -> bool:
	return clock < dash_until


## Shift: dash along `dir` (world, flat; zero: backwards from where he faces). Returns whether it went.
func dodge(dir: Vector3) -> bool:
	if not can_dash():
		return false
	if wizard.f.has_meta(&"psychic_step") and wizard.f.get_meta(&"psychic_step").panic_jump():
		if not wizard.jump():
			return false
		jumps += 1
		return true
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length() < 1e-3:
		var y := wizard.face_yaw
		flat = -Vector3(sin(y), 0.0, cos(y))   # ("או אחורה כשעומדים")
	# Freefall alone exposes the lip for a sideways escape on the first descent.
	if wizard.f.has_meta(&"freefall_first") and absf(flat.normalized().dot(wizard.f.get_meta(&"freefall_first"))) > 0.7:
		return false
	if wizard.f.has_meta(&"ord_frenzy"):
		var blood_chase := wizard.f.get_meta(&"ord_frenzy") as Node
		if is_instance_valid(blood_chase):
			flat = blood_chase.approach(wizard.f,flat)
			if flat.is_zero_approx():
				return false
	dash_dir = flat.normalized()
	charges -= 1
	refill.append(0.0)
	var cut := false
	if input != null and input.drawing:
		input.cancel("dodge")   # (mid-stroke: the stroke is dropped, no mana: Caster.FREE_CANCEL)
		cut = true
	dash_until = clock + Tuning.f("defense.dodge_s")
	pass_until = clock + Tuning.f("defense.dodge_iframes_s")
	_end_due = true
	var f := wizard.f
	f.keep_feet_t = maxf(f.keep_feet_t, Tuning.f("defense.dodge_s") + Tuning.f("defense.dodge_keep_feet_s"))
	wizard.dash_v = dash_dir * _speed()
	dash_from = f.torso.global_position
	dashes.append({"t": clock, "dir": dash_dir, "from": dash_from, "cancelled_stroke": cut})
	_cue("dash")
	DashFx.dust(wizard, dash_dir)
	dodged.emit(wizard, dash_dir)
	return true


func _speed() -> float:
	return Tuning.f("defense.dodge_m") / maxf(Tuning.f("defense.dodge_s"), 1e-3)


func _on_jump() -> void:
	if wizard != null and is_instance_valid(wizard) and not dashing() and wizard.jump():
		jumps += 1


func _physics_process(dt: float) -> void:
	clock += dt
	# charges refill one at a time, each after defense.dodge_recharge_s
	if not refill.is_empty():
		refill[0] = float(refill[0]) + dt
		if float(refill[0]) >= Tuning.f("defense.dodge_recharge_s"):
			refill.remove_at(0)
			charges = mini(charges + 1, Tuning.i("defense.dodge_charges"))
	if wizard == null or not is_instance_valid(wizard) or wizard.f == null or not is_instance_valid(wizard.f):
		return
	if input != null:
		var k := CastBody.walk_k(wizard)
		if k < 1.0:
			input.walk_mods["limp"] = k
		else:
			input.walk_mods.erase("limp")
	if dashing():
		# (closed on the distance: what is left of defense.dodge_m over what is left of defense.dodge_s, so friction and his
		# feet never shorten it; held under defense.dodge_speed_cap_k x the plain dash speed)
		var moved := (wizard.f.torso.global_position - dash_from).dot(dash_dir)
		var left_s := maxf(dash_until - clock, dt)
		var v := clampf((Tuning.f("defense.dodge_m") - moved) / left_s, 0.0, _speed() * Tuning.f("defense.dodge_speed_cap_k"))
		var go := _clear(dash_dir * v, dt)
		# (his feet go where he can go; stopped at a wall he is still in his dash, which dash_v tells the others)
		wizard.dash_v = go if go.length() > 0.05 else dash_dir * 0.05
		_drive(go, 1.0)
	elif _end_due:
		_end_due = false
		wizard.dash_v = Vector3.ZERO
		_drive(_clear(dash_dir * _speed() * Tuning.f("defense.dodge_exit_k"), dt), 1.0)


## `v` without what would carry his trunk nearer than defense.dodge_wall_m to something solid in this step: straight at a wall he
## stops before it, at a slant he goes on along it, and in a corner he stops. Felt for at the hip and the chest, in front and at
## both shoulders.
func _clear(v: Vector3, dt: float) -> Vector3:
	var keep := Tuning.f("defense.dodge_wall_m")
	var t := wizard.f.torso
	var space := t.get_world_3d().direct_space_state
	var own: Array[RID] = []
	for p in wizard.f.parts:
		if is_instance_valid(p):
			own.append(p.get_rid())
	for turn in 2:
		if v.length() < 0.05:
			return Vector3.ZERO
		var way := v.normalized()
		var side := way.cross(Vector3.UP) * keep * 0.5
		var near := INF
		var normal := Vector3.ZERO
		for up: float in [-0.35, 0.15]:
			for off: Vector3 in [Vector3.ZERO, side, -side]:
				var from := t.global_position + Vector3.UP * up
				var q := PhysicsRayQueryParameters3D.create(from + off, from + off + way * (keep * 2.0 + v.length() * dt), VoxelPart.LAYER_WORLD, own)
				var hit := space.intersect_ray(q)
				if hit.is_empty() or absf(hit.normal.y) > 0.6:
					continue
				var n := Vector3(hit.normal.x, 0.0, hit.normal.z).normalized()
				# how far his middle is from that wall, straight at it
				var gap: float = (from - (hit.position as Vector3)).dot(n) - keep
				if gap < near:
					near = gap
					normal = n
		var into := -v.dot(normal)
		if normal == Vector3.ZERO or into * dt <= near:
			return v
		v += normal * (into - maxf(near, 0.0) / dt)
	return Vector3.ZERO


## Every part of him that is still on him to flat velocity `v` (its own fall kept): the dash's impulse program.
func _drive(v: Vector3, k: float) -> void:
	for p: VoxelPart in wizard.f.parts:
		if not is_instance_valid(p) or p.severed or p.freeze:
			continue
		var lv := p.linear_velocity
		var dv := Vector3(v.x - lv.x, 0.0, v.z - lv.z) * k
		p.apply_central_impulse(dv * p.mass)


func _cue(cue: String) -> void:
	cues.append({"cue": cue, "t": clock})
	var d := VfxDirector.current
	if d != null and is_instance_valid(d) and d.cues != null and wizard.f != null and wizard.f.torso != null:
		d.cues.schedule(cue, d.frame, wizard.f.torso.global_position, hash([cue, _fid, dashes.size()]))


func _exit_tree() -> void:
	if wizard != null and is_instance_valid(wizard):
		wizard.dash_v = Vector3.ZERO
	if by_fighter.get(_fid) == self:
		by_fighter.erase(_fid)
