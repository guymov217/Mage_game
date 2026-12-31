extends Node
## The School Lab, and every seat of a friends' room. RuneTrap owns the first skid, leg hits, Ward
## duration and immunity. Only the stance motor's braking changes here.
const Glaze := preload("res://scripts/duel/glass_boot_art.gd")
const Impact := preload("res://scripts/duel/school_impact.gd")
var lab
var duel: DuelMatch
var boots := {}
var ready_at := {}


func _ready() -> void:
	lab = get_parent()
	duel = lab.duel
	set_physics_process(false)
	if is_instance_valid(HitQueue.current):
		HitQueue.current.landed.connect(_hit)
	if is_instance_valid(Combat.current):
		Combat.current.hit.connect(_melee)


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
	var row := {"f":f, "trap":trap, "end":duel.clock + left, "factor":1.0, "art":null}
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


func _physics_process(_dt: float) -> void:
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
