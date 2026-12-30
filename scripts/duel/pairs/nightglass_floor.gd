extends "res://scripts/duel/pairs/floor_zone.gd"
## A black glaze has grip until the foot skids. Keep the actual floor cells:
## a running shoe cannot trip on the far side of a curb or on top of a bench.
const Lesson := preload("res://scripts/duel/school_murk.gd")
var warn_until := 0.0
var slipped := {}
var safe_until := {}
var flashed_until := 0.0
var cracked: Array = []


func lay(at: Vector3, reach: float) -> void:
	if not at.is_finite() or cells.size() >= cap or cast.retired or _hot(at):
		return
	pour(at, reach)


func melt(at: Vector3, r: float) -> bool:
	var cut := false
	for k: Vector2i in around(at, r):
		if cast.sees(at + UP * 0.08, place(k) + UP * 0.08):
			cells.erase(k)
			cut = true
	# A front still running out must not refill a cut behind the flame.
	if cut or running():
		cracked.append({"at": at, "r": r, "end": cast.age + 0.6})
	return cut


func _hot(at: Vector3) -> bool:
	for cut: Dictionary in cracked:
		if at.distance_to(cut.at) <= float(cut.r):
			return true
	return false


func _reach(k: Vector2i) -> void:
	if cells.has(k):
		return
	super(k)
	if not cracked.is_empty() and cells.has(k) and _hot(place(k)):
		cells.erase(k)


func advance(dt: float) -> void:
	cracked = cracked.filter(func(c): return cast.age < float(c.end))
	grow(dt)
	for k: Vector2i in cells.keys():
		if float(cells[k].t) >= float(cast.cfg.life_s):
			cells.erase(k)


## Test BEFORE the contact's own shove. A walker must never be knocked over
## just for taking the little hit. The caster can fall on his own trail once
## the spell has left his boots.
func step_on(f: Fighter, foot: Vector3) -> void:
	var id := f.get_instance_id()
	if slipped.has(id) or float(safe_until.get(id, 0.0)) > cast.age or f.state != "stand" or f.in_air() or Knockback.guarded(f) or DuelDodge.passing(f):
		return
	var v := f.torso.linear_velocity.slide(UP)
	var lab: Node = cast.home.lab()
	if lab != null and not f is Creature:
		# The school lane has no group sprint. Read the same actual
		# committed stride and centre-of-mass travel as the lesson.
		var stride := f.last_move.slide(UP)
		if cast.age < warn_until or stride.length() < Lesson.QUICK_STEP or f.keep_feet_t > 0.0 or f.mods.get("unstoppable", false):
			return
		v = Knockback.com_velocity(f).slide(UP)
		if v.dot(stride.normalized()) < Lesson.SLIP_MPS:
			return
	elif v.length() <= float(cast.cfg.slip_mps):
		return
	var k := float(cast.home.room.yields(f))
	var seconds := float(cast.cfg.prone_s)
	if k <= 0.0 or not RuneTrap.claim_control(f, seconds):
		return
	var way := v.normalized()
	if f is Creature:
		f.stagger = maxf(f.stagger, seconds * float(cast.home.room.dazes(f)))
	else:
		f.fall(seconds)
		if f.state != "down":
			return
		if lab != null:
			lab.ready_at[f.slot] = cast.duel.clock + float(lab.cfg.cooldown_s)
			cast.court.knock.downs[id] = f
		# Both feet skate past the hips. The arms are free to flail and
		# nothing keeps pulling him after this impulse.
		for p: VoxelPart in RuneTrap.shins_of(f):
			if not p.freeze:
				p.apply_central_impulse((way + UP * 0.27) * p.mass * float(cast.cfg.kick_mps))
	slipped[id] = true
	f.torso.apply_central_impulse(way * f.torso.mass * float(cast.cfg.skid_mps) * k)
	cast.note("skid", f)
	cast.cue("ice_crack", foot)
	cast.cue("impact_floor", foot)
	cast.splash(foot, UP - way, 12, 2.35, 0.064, cast.Art.DARK)
