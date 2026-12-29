extends "res://scripts/duel/pairs/cord.gd"
## The feeder bends and can be severed anywhere along the visible cord.
## It samples the old wound only. Extra bleeding never becomes a permanent
## multiplier on a limb or an additional injury after the cord breaks.
const Art := preload("res://scripts/duel/pairs/leech_art.gd")
var spell: Node3D
var victim: Fighter
var limb: VoxelPart
var knot: Node3D
var seat := Vector3.ZERO
var initial := 0.0
var span := 0.0
var clock := 0.0
var beats := 0
var flow_time := 0.0


static func wet(p: VoxelPart) -> bool:
	return is_instance_valid(p) and not p.severed and not p.missing and not SpellHits.cauterized(p) and p.bleed + p.artery > 0.0


static func nearest(f: Fighter, at: Vector3, legs := false) -> VoxelPart:
	var best: VoxelPart
	var gap := INF
	for p: VoxelPart in f.parts:
		if not wet(p):
			continue
		if legs and not f is Creature and not (p.part_name.begins_with("shin") or p.part_name.begins_with("thigh")):
			continue
		var d := at.distance_squared_to(p.global_position)
		if d < gap:
			gap = d
			best = p
	return best


static func close(p: VoxelPart, amount: float) -> float:
	if not wet(p):
		return 0.0
	if amount > 0.0 and preload("res://scripts/duel/pairs/life_suture.gd").extract(p):
		return 0.0
	var ordinary := minf(p.bleed, amount)
	var arterial := minf(p.artery, amount - ordinary)
	p.bleed -= ordinary
	p.artery -= arterial
	return ordinary + arterial


func attach(c: Node3D, target: Fighter, p: VoxelPart, grip: Node3D) -> void:
	spell = c
	owner_f = c.source
	victim = target
	limb = p
	knot = grip
	var fraction := maxf(0.01, 1.0 - float(c.home.room.limits().share))
	initial = (p.bleed + p.artery) * clampf(float(c.share.get("blood", 0.0)) / fraction, 0.0, 1.0)
	var side := p.to_local(_root()).normalized()
	seat = side * p.half_ext
	span = _root().distance_to(_bite()) + float(c.cfg.slack_m)
	grow_s = float(c.cfg.travel_s)
	thick = 0.062
	slack = 0.17
	from_fn = _root
	to_fn = _bite
	skin = Art.vine
	crossed.connect(_crossed)
	c.add_child(self)


func _root() -> Vector3:
	return spell.ev.caster.tip()


func _bite() -> Vector3:
	return limb.to_global(seat)


func snap(why: String, i := 12) -> void:
	if not alive():
		return
	part(i, false)
	if is_instance_valid(knot):
		knot.release(why)
	spell.note(why, pos[cut_i])
	spell.cue("wildfire_catch" if why == "burnt" else "vine_snap", pos[cut_i])


func _crossed(p: SolidPieces.Piece, _at: Vector3, i: int) -> void:
	if p.school == "fire":
		snap("burnt", i)
	elif p.school == "blades" or p.kind == "cut":
		snap("cut", i)


func intercept(a: Vector3, b: Vector3, r: float, why: String) -> void:
	if not alive():
		return
	for i in range(1, N):
		var near_by := Geometry3D.get_closest_points_between_segments(pos[i - 1], pos[i], a, b)
		if near_by[0].distance_to(near_by[1]) <= r and spell.sees(near_by[0], near_by[1]):
			snap(why, i)
			return


func mend(at: Vector3, r: float) -> void:
	if alive() and wet(limb) and limb.global_position.distance_to(at) <= r and spell.sees(at, _bite()):
		close(limb, limb.bleed + limb.artery)
		snap("mended", N - 2)


func advance(dt: float) -> void:
	if alive():
		if not is_instance_valid(knot) or knot.done or not wet(limb) or not spell.home.can_hit(victim):
			snap("released")
		elif not is_instance_valid(owner_f) or not owner_f.alive or not is_instance_valid(spell.ev.caster) or not spell.home.live():
			snap("lost")
		elif _root().distance_to(_bite()) > span or not spell.sees(_root(), _bite()):
			snap("torn")
	step(dt)
	if not alive() or reach < 1.0:
		return
	var to := _root() - _bite()
	pull = clampf(to.length() / maxf(span, 0.1), 0.0, 1.0)
	# The selected limb feels a small spring. The shared Grip owns its
	# one control window. There is no whole-body haul or second hit.
	if not limb.freeze:
		var force := float(spell.cfg.tension_mps2) * pull * float(spell.home.room.yields(victim))
		limb.apply_central_impulse(to.normalized() * limb.mass * force * dt)
	var pulse := float(spell.cfg.pulse_s)
	clock += dt
	flow_time += dt * minf(initial, limb.bleed + limb.artery)
	if clock >= pulse:
		_drink()
		clock = 0.0
		flow_time = 0.0


func _drink() -> void:
	# One extra pulse of this wound's flow, bounded independently of
	# other wounds and of anyone else caught by a Wall or Nova.
	var factor := maxf(0.0, Tuning.f("blades.serrated_bleed_mult") - 1.0)
	var left := maxf(0.0, float(spell.cfg.cap_blood) - float(spell.drunk))
	var extra := victim.blood_lost(flow_time * factor, 1.0)
	var loss := minf(left, minf(extra, maxf(0.0, victim.blood - 1.0)))
	if loss <= 0.0:
		snap("spent")
		return
	beats += 1
	victim.blood -= loss
	spell.drunk += loss
	spell.note("drank", spell.drunk)
	spell.cue("mud_suck", _bite())
	var heal := loss * float(spell.cfg.drain_ratio)
	var gain := minf(heal, maxf(0.0, 100.0 - owner_f.blood))
	owner_f.blood += gain
	spell.returned += gain
	spell.note("returned", spell.returned)
	var cut := nearest(owner_f, _root())
	if cut != null:
		spell.closed += close(cut, heal * float(spell.cfg.close_k))
		spell.note("clotted", spell.closed)
	if loss >= left:
		snap("spent")
