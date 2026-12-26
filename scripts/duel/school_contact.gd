extends Node
## A single paid contact on a real body. One CC claim, then at most one
## short, avoidable reply. No ray damage, delayed status application or
## second hit event. The second school samples the motion it inherits.
const Transfer := preload("res://scripts/duel/mixed_reply.gd")
const Profile := preload("res://scripts/duel/contact_profile.gd")
const Trace := preload("res://scripts/duel/school_contact_art.gd")
const U := Vector3.UP
var lab
var cfg: Dictionary
var pending := {}
var cue: Node3D
var last := {}


func _ready() -> void:
	lab = get_parent()
	cfg = Tuning.value("lab.contact")
	set_physics_process(false)


func _allowed(f: Fighter) -> bool:
	if not lab._active() or not lab._live(f) or f.slot != 1 or f.state != "stand" \
			or not lab._live(lab.duel.wizard(0).f) or Knockback.guarded(f) or Knockback.rune_ward_k(f) < 1.0:
		return false
	var w: Wizard = lab.duel.wizard(f.slot)
	return w.dash_v.is_zero_approx()


func _cancel(why: String) -> void:
	if is_instance_valid(cue):
		cue.queue_free()
	cue = null
	last["outcome"] = why
	pending.clear()
	set_physics_process(false)


func _physics_process(_dt: float) -> void:
	if pending.is_empty():
		return
	if not is_instance_valid(pending.f):
		_cancel("lost")
		return
	var f: Fighter = pending.f
	if not _allowed(f):
		_cancel("protected")
		return
	var pane := DuelWard.of(lab.duel.wizard(f.slot))
	if is_instance_valid(pane) and pane.up:
		_cancel("ward")
		return
	var old: Vector3 = pending.from
	var chest := f.torso.global_position
	if old.distance_to(chest) > float(cfg.escape_m):
		_cancel("escaped")
		return
	# Use the same frame of reference as the arrow at the point of
	# contact. A step sideways can turn a pull or redirect a skid.
	var travel := (chest-old)/float(cfg.escape_m)
	if lab.duel.clock < float(pending.when):
		if is_instance_valid(cue) and not pending.lead.is_zero_approx():
			var expected := Transfer.reply(pending.id,pending.axis,pending.lead,pending.preview,travel)
			if not expected.is_zero_approx():
				cue.set("heading",expected.normalized())
		return
	if not lab._clear(old, chest):
		_cancel("covered")
		return
	var part: VoxelPart = pending.part if is_instance_valid(pending.part) else f.torso
	var sample := Profile.current(lab, f, part, pending.axis, pending.id)
	sample = Transfer.reply(pending.id,pending.axis,pending.lead,sample,travel)
	var wish := Profile.combine(sample, pending.native_request, pending.share)
	var actual := _apply(f, pending.id, wish)
	last["reply"] = actual
	_cancel("resolved" if not actual.is_zero_approx() else "absorbed")


# Pending ownership never moves to a second fighter. A lab admits exactly
# two seats. A second drawing cannot bypass the shared immunity/cooldown.
func start(f: Fighter, part: VoxelPart, axis: Vector3, a: String, b: String, strength: float,
		native_first := Vector3.ZERO, native_last := Vector3.ZERO, payload_only := false) -> bool:
	if not pending.is_empty() or not _allowed(f) or not Profile.mixed(a, b) \
			or lab.duel.clock < float(lab.ready_at.get(f.slot, -1.0)) or not is_finite(strength) or strength <= 0.0:
		return false
	if not RuneTrap.claim_control(f, float(lab.cfg.echo_s)):
		return false
	lab.ready_at[f.slot] = lab.duel.clock + float(lab.cfg.cooldown_s)
	var first := Vector3.ZERO
	var cap := float(lab.cfg.dv_mps) * minf(strength, 1.0)
	var share := float(lab.cfg.share)
	if not payload_only:
		var lead := Profile.current(lab, f, part, axis, a)
		first = _apply(f, a, Profile.combine(lead, native_first, cap * share))
	var delay := float(Profile.definition(b)[2])
	var follow := Profile.current(lab, f, part, axis, b)
	var carried := (first / maxf(0.001, cap*share)).limit_length(1.0)
	var predicted := Transfer.reply(b,axis,carried,follow,Vector3.ZERO)
	var at := f.torso.global_position
	pending = {"f":f, "part":part, "id":b, "when":lab.duel.clock + delay, "from":at, "axis":axis,
		"lead":carried, "preview":follow, "native_request":native_last, "share":cap * (1.0 - share)}
	last = {"a":a, "b":b, "outcome":"pending", "first":first, "reply":Vector3.ZERO, "budget":cap}
	cue = Trace.answer(lab.duel.court, at, b, predicted, delay)
	set_physics_process(true)
	return true


func _apply(f: Fighter, id: String, wish: Vector3) -> Vector3:
	if wish.y > 0.0:
		wish.y = minf(wish.y, maxf(0.0, float(lab.cfg.lift_mps) - Knockback.com_velocity(f).y))
		var chest := f.torso.global_position
		if not lab._clear(chest, chest + U * float(cfg.min_clear_m)):
			wish.y = 0.0
	if wish.is_zero_approx():
		return Vector3.ZERO
	var dv := Knockback._cap(f, wish)
	if dv.is_zero_approx():
		return Vector3.ZERO
	# Weight the impulse at the hands, lower legs or trunk. Attenuate the
	# rest of the body instead of amplifying a small arm, foot or head.
	var zone := String(Profile.definition(id)[1])
	var share := float(cfg.zone_share)
	var total := 0.0
	var attached := 0.0
	for q: VoxelPart in f.parts:
		if not is_instance_valid(q) or q.missing or q.freeze or q.severed:
			continue
		var key := String(q.part_name)
		var focused := (zone == "boots" and (key.begins_with("shin") or key.begins_with("thigh"))) \
				or (zone == "hands" and (key.begins_with("forearm") or key.begins_with("upper"))) \
				or (zone == "chest" and q == f.torso)
		var effort := q.mass * (1.0 if focused else 1.0 - share)
		total += effort
		attached += q.mass
		q.apply_central_impulse(dv * effort)
	if attached <= 0.0:
		return Vector3.ZERO
	var delivered := dv * (total / attached)
	if delivered.y > 0.0:
		f.jump_t = maxf(f.jump_t, 2.0 * delivered.y / f.gravity)
	if not delivered.slide(U).is_zero_approx():
		f.reel(delivered.slide(U), Tuning.f("knockback.reel_s"))
	return delivered
