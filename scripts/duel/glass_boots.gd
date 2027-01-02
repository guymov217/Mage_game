extends Node
## The School Lab, and every seat of a friends' room. RuneTrap owns the first skid, leg hits, Ward
## duration and immunity. Here the stance motor brakes less, and his legs pay for it (lab.glass_slip): the first step from a
## standstill shoots ahead of him and he windmills to keep his feet; the first stop or turn at a walk takes both feet away
## and he sits down. Once for each pair of boots, and never while Knockback still guards him from the last fall: then he
## only just saves himself. Walking on the way he slides is safe.
const Glaze := preload("res://scripts/duel/glass_boot_art.gd")
const Impact := preload("res://scripts/duel/school_impact.gd")
var lab
var duel: DuelMatch
var boots := {}
var ready_at := {}
var slip: Dictionary = Tuning.value("lab.glass_slip")

signal slipped(f: Fighter, sat: bool)


func _ready() -> void:
	lab = get_parent()
	duel = lab.duel
	set_physics_process(false)
	if is_instance_valid(HitQueue.current):
		HitQueue.current.landed.connect(_hit)
	if is_instance_valid(Combat.current):
		Combat.current.hit.connect(_melee)
	if lab.friends != null:
		slipped.connect(func(f: Fighter, sat: bool) -> void: lab.friends.told.emit(["skid", f.slot, sat]))


func _enabled() -> bool:
	if lab.friends != null:
		return is_instance_valid(duel) and lab._active()
	return is_instance_valid(duel) and not duel.networked and duel.opts.get("school_lab", false) \
		and duel.opts.players == 2 and not duel.opts.get("ranked", false) and lab._active()


func bind_cast(ev: CastEvent, effects: Array) -> void:
	var s := ev.spec
	if not _enabled() or (ev.slot != 0 and lab.friends == null) or not is_instance_valid(ev.caster) or not lab._live(ev.caster.f) \
			or s.backfire or s.quality != RecognitionResult.Quality.CLEAN \
			or s.polarity != RecognitionResult.Polarity.NORMAL or effects.size() != 1 or not is_instance_valid(effects[0]):
		return
	for node in duel.court.get_children():
		if node is RuneTrap and node.school == "alchemy" and node.caster == ev.caster.f \
				and node.fx == effects[0] and node.state == "wait" and not node.is_queued_for_deletion():
			# The rune's own two blunt leg blows have landed by this signal.
			node.pushed.connect(_coat)
			return


func _earth(f: Fighter) -> bool:
	var wearer := duel.wizard(f.slot)
	if not wearer.has_meta(&"ordan_imbue"):
		return false
	var mantle: Variant = wearer.get_meta(&"ordan_imbue")
	return is_instance_valid(mantle) and mantle.school == "earth" and mantle.carrier == "body" and mantle.attached()


func _coat(trap: RuneTrap, f: Fighter, rec: Dictionary) -> void:
	if not _enabled() or not lab._live(f) or not lab._live(trap.caster) or "glassed" not in rec.statuses:
		return
	var id := f.get_instance_id()
	if boots.has(id):
		return
	if SpellHits.teammate(trap.caster.slot, f):
		trap._end_status(f, "glassed")   # (two partners: his own side's rune only shakes him)
		return
	var left := float(RuneTrap.statuses(f).get("glassed", 0.0))
	if left <= 0.0 or RuneTrap.shins_of(f).is_empty() or _earth(f) or duel.clock < float(ready_at.get(id, -1.0)):
		trap._end_status(f, "glassed")
		return
	# One pair per body, including a caster caught in their own burst.
	# Later marks cannot multiply the penalty or extend the first skid.
	var row := {"f":f, "trap":trap, "end":duel.clock + left, "factor":1.0, "art":null,
		"waited":0.0, "up":0.0, "still":false, "stepped":false, "sat":false, "next":0.0, "swing":-1.0}
	boots[id] = row
	if not duel.headless() and DisplayServer.get_name() != "headless":
		var art := Glaze.new()
		duel.court.add_child(art)
		art.fit(f, is_instance_valid(duel.court.hud) and duel.court.hud.reduce_motion)
		row.art = art
	_update(row)
	set_physics_process(true)


static func traction(step: Vector3, velocity: Vector3) -> float:
	# Let a runner regain speed by following the slide. Stopping, turning
	# across it or going into reverse is where the glass betrays them.
	if step.slide(Vector3.UP).dot(velocity.slide(Vector3.UP)) > 0.0:
		return 1.0
	return float(RuneTrap.row_of("alchemy").params.glass_friction)


func _update(row: Dictionary) -> void:
	var f: Fighter = row.f
	var factor := traction(f.last_move, f.torso.linear_velocity)
	if factor != row.factor:
		f.mods.accel *= factor / float(row.factor)
		row.factor = factor
	if is_instance_valid(row.art):
		row.art.paint(f, factor < 1.0, float(row.end) - duel.clock)


## The glass waits while he lies (up to wait_s): it is there for his steps.
func _feet(row: Dictionary, dt: float) -> void:
	var f: Fighter = row.f
	if float(row.swing) >= 0.0:
		row.swing += dt
		if f.state == "stand":
			f.set_meta(&"glass_arms", TAU * float(slip.round_hz) * float(row.swing))
		else:
			RuneTrap.flail(f, row.swing, 1.0, false, dt)
		if row.swing > float(slip.swing_s):
			row.swing = -1.0
			f.remove_meta(&"glass_arms")
	if f.state != "stand":
		row.up = 0.0
		if float(row.waited) < float(slip.wait_s) and is_instance_valid(row.trap):
			row.waited += dt
			row.end += dt
			row.trap._set_status(f, "glassed", float(row.end) - duel.clock)
		return
	if not f.on_ground or duel.wizard(f.slot).airborne() or f.reel_t > 0.0 or f.keep_feet_t > 0.0 or DuelDodge.passing(f) \
			or is_instance_valid(f.grabbed_by) or bool(f.mods.get("unstoppable", false)) or RuneTrap.takes(f).has("step"):
		return
	row.up += dt
	if float(row.up) < float(slip.rest_s) or duel.clock < float(row.next):
		return
	var stride := f.last_move.slide(Vector3.UP)
	var v := Knockback.com_velocity(f).slide(Vector3.UP)
	if stride.length() < 0.3 and v.length() < float(slip.still_mps):
		row.still = true
	elif row.still and not row.stepped and stride.length() >= 0.3:
		row.stepped = true
		_save(row, stride.normalized())
	elif traction(stride, v) < 1.0 and v.length() >= float(slip.slip_mps):
		row.stepped = true
		if not row.sat and not Knockback.guarded(f) and RuneTrap.claim_control(f, float(slip.sit_s)):
			_sit(row, v.normalized())
		else:
			_save(row, v.normalized())


## One foot runs away, he leans back over it and his arms go round: on his feet still.
func _save(row: Dictionary, way: Vector3) -> void:
	var f: Fighter = row.f
	row.next = duel.clock + float(slip.again_s)
	row.swing = 0.0
	f.reel(way * float(slip.save_mps), float(slip.save_s), 0.0, way.cross(Vector3.UP) * deg_to_rad(float(slip.lean_deg)), float(slip.save_s) * 1.3, 0.35)
	var ahead: VoxelPart = null
	for p: VoxelPart in RuneTrap.shins_of(f):
		if ahead == null or p.global_position.dot(way) > ahead.global_position.dot(way):
			ahead = p
	if ahead != null and not ahead.freeze:
		ahead.apply_central_impulse((way + Vector3.UP * float(slip.lift)) * ahead.mass * float(slip.foot_mps))
	_heard(f, false)


## Both feet go on without him.
func _sit(row: Dictionary, way: Vector3) -> void:
	var f: Fighter = row.f
	f.fall(float(slip.sit_s))
	if f.state != "down":
		return
	row.sat = true
	row.next = duel.clock + float(slip.again_s)
	row.swing = 0.0
	f.slack_arms(float(slip.swing_s), 0.2, 0.15)
	if is_instance_valid(duel.court.knock):
		duel.court.knock.downs[f.get_instance_id()] = f
	var kick := (way + Vector3.UP * float(slip.lift)) * float(slip.kick_mps)
	var carried := Vector3.ZERO
	for name_: String in ["shinL", "shinR", "thighL", "thighR"]:
		var p: VoxelPart = f.by_name.get(name_)
		if is_instance_valid(p) and not p.severed and not p.missing and not p.freeze:
			var push := kick * p.mass * (1.0 if name_.begins_with("shin") else 0.6)
			p.apply_central_impulse(push)
			carried += push
	# What the legs gain the trunk gives: nobody pushed him.
	f.torso.apply_central_impulse(-carried.slide(Vector3.UP) * float(slip.back_k))
	_heard(f, true)


func _heard(f: Fighter, sat: bool) -> void:
	slipped.emit(f, sat)
	skid(duel, f, sat)


static func skid(m: DuelMatch, f: Fighter, sat: bool) -> void:
	if is_instance_valid(m.court.sound):
		m.court.sound.play("spell.ice.cast", f.torso.global_position - Vector3.UP * 0.9, "skid%d" % f.slot, -5.0 if sat else -9.0)


func _physics_process(dt: float) -> void:
	var fighting := _enabled()
	for id: int in boots.keys():
		var row: Dictionary = boots[id]
		if not is_instance_valid(row.f):
			_release(id)
			continue
		var f: Fighter = row.f
		if not fighting or not lab._live(f) or duel.clock >= float(row.end) or not RuneTrap.has_status(f, "glassed") \
				or RuneTrap.shins_of(f).is_empty() or _earth(f):
			_release(id)
		else:
			_update(row)
			_feet(row, dt)


func rinse(target: Fighter, at: Vector3, floor_hit: bool) -> bool:
	if boots.is_empty() or not _enabled():
		return false
	# A direct hit cleans just that body. A floor hit must actually reach
	# a sole, so firing into a wall behind a runner never dispels it.
	var cleaned := false
	for id: int in boots.keys():
		if not is_instance_valid(boots[id].f):
			continue
		var f: Fighter = boots[id].f
		if not lab._live(f):
			continue
		if target == f:
			_release(id)
			return true
		if target != null or not floor_hit:
			continue
		var trap: RuneTrap = boots[id].trap
		if not is_instance_valid(trap):
			continue
		for foot: Vector3 in RuneTrap.feet_of(f):
			if foot.distance_to(at) <= trap.R and lab._clear(at, foot + Vector3.UP * Tuning.f("rune.step_h_m")):
				_release(id)
				cleaned = true
				break
	return cleaned


func _hit(ev: HitEvent, f: Fighter, part: VoxelPart, _res: Dictionary) -> void:
	# For a blast ev.point is its centre, not the contacted ankle.
	if boots.is_empty() or ev.kind != "blunt" or ev.radius_m > 0.0 or ev.momentum() <= 0.0 \
			or (ev.school == "alchemy" and ev.spell_name == "rune"):
		return
	_shatter(f, part, ev.point)


func _melee(info: Dictionary) -> void:
	if not boots.is_empty() and info.get("type") == "blunt" and float(info.J) > 0.0:
		_shatter(info.char, info.part, info.p)


func _shatter(f: Fighter, part: VoxelPart, at: Vector3) -> void:
	if not is_instance_valid(f) or not boots.has(f.get_instance_id()) or not _enabled() or not lab._live(f) \
			or not is_instance_valid(part) or part not in RuneTrap.shins_of(f) \
			or part.to_local(at).y > -part.half_ext.y * Tuning.f("rune.blow_h"):
		return
	# The real blow already chips voxels. The shell cannot deal a second
	# wound or recursively enqueue another hit.
	_release(f.get_instance_id())
	Impact.play(duel.court, at, "ice", "alchemy", 0.36, 0.5)
	if is_instance_valid(duel.court.sound):
		duel.court.sound.play("world.column_crack", at, "glass%d" % f.slot, -6.0)


func _release(id: int) -> void:
	var row: Dictionary = boots[id]
	boots.erase(id)
	if is_instance_valid(row.f):
		row.f.mods.accel /= float(row.factor)
		row.f.remove_meta(&"glass_arms")
		if is_instance_valid(row.trap):
			row.trap._end_status(row.f, "glassed")
	if is_instance_valid(row.art):
		row.art.queue_free()
	if is_instance_valid(duel):
		ready_at[id] = duel.clock + float(lab.cfg.cooldown_s)
	if boots.is_empty():
		set_physics_process(false)


func _exit_tree() -> void:
	for id: int in boots.keys():
		_release(id)
