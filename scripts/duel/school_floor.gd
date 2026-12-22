extends RefCounted
## Ordinary ordered mixes only. The two gravity studies keep their own
## instrument. Single glyphs, doubles, replica casts and pits never enter.
const Profile := preload("res://scripts/duel/contact_profile.gd")
const Flight := preload("res://scripts/duel/paper_birds.gd")
const Trace := preload("res://scripts/duel/school_contact_art.gd")
const Rising := preload("res://scripts/spells/duel_raise.gd")
const U := Vector3.UP
var lab
var trap: RuneTrap
var rise: Rising
var a: String
var b: String
var axis := Vector3.FORWARD
var cfg: Dictionary
var replaces := false
var spent := false
var armed := false
var ready_f := 0
var lines := []
var width := 0.0
var art: Trace
var bird: Flight


static func bind_cast(local, ev: CastEvent, effects: Array) -> void:
	var s := ev.spec
	if not Profile.mixed(s.subject, s.payload) or s.backfire or s.quality != RecognitionResult.Quality.CLEAN \
			or s.polarity != RecognitionResult.Polarity.NORMAL or s.form not in ["rune","raise"] \
			or effects.size() != 1 or not is_instance_valid(effects[0]) or ev.slot != 0 or not is_instance_valid(ev.caster):
		return
	var duel: DuelMatch = local.duel
	if not is_instance_valid(duel) or not duel.opts.get("school_lab", false) or duel.networked \
			or not local._active() or not local._live(ev.caster.f) or not is_instance_valid(local.contact):
		return
	for node in duel.court.get_children():
		if node.is_queued_for_deletion():
			continue
		if s.form == "rune" and node is RuneTrap:
			if node.fx != effects[0] or node.caster != ev.caster.f or node.state != "wait":
				continue
		elif s.form == "raise" and node is Rising:
			if node.fx != effects[0] or node.caster != ev.caster.f or node.spec != s or node.trial:
				continue
		else:
			continue
		if node.ordered == null and node.coupling == null:
			node.coupling = new()
			node.coupling._arm(local, node, ev)
		return


func _arm(local, node: Node3D, ev: CastEvent) -> void:
	lab = local
	a = ev.spec.subject
	b = ev.spec.payload
	cfg = Tuning.value("lab.contact")
	axis = ev.aim_dir.slide(U).normalized()
	if axis.is_zero_approx():
		axis = Vector3.FORWARD
	trap = node as RuneTrap
	if trap != null:
		trap.tripped.connect(_warn)
		return
	rise = node as Rising
	# The low gust and diving crane each own a single sweep. Suppress the
	# native updraft as well as the ordinary mixed response in this case.
	if Flight.accepts(a, b, ev.spec.power) and not rise.fx.reversed \
			and not lab.duel.opts.get("ranked", false) and not lab.duel.opts.get("coop", false):
		bird = Flight.new()
		replaces = true
		bird.arm(self)
		return
	replaces = a not in Profile.NATIVE
	if not replaces:
		return
	# No collision geometry from the substitute school. Retain the dive,
	# relief, cast lifecycle, maximum summons and destructible support.
	var fx := rise.fx
	ready_f = maxi(fx.rise_f, fx.fire_f + ceili(float(cfg.field_warn_s) * fx.FPS))
	fx.hold_end_f = maxi(ready_f, fx.top_f) + ceili(float(cfg.field_fade_s) * fx.FPS)
	fx.end_done_f = fx.hold_end_f + int(RaiseData.dict("raise.frames").end)


func _live(f: Fighter) -> bool:
	return is_instance_valid(lab) and lab._active() and lab._live(f) and f.slot == 1 \
			and lab._live(lab.duel.wizard(0).f)


func can_float(f: Fighter) -> bool:
	if not _live(f) or f.state != "stand" or Knockback.guarded(f) or Knockback.rune_ward_k(f) < 1.0:
		return false
	var chest := f.torso.global_position
	return lab._clear(chest, chest + U * float(cfg.min_clear_m))


func float_time() -> float:
	return float(lab.cfg.echo_s)


func _warn(_which: RuneTrap, f: Fighter) -> void:
	if _live(f):
		var sample := Profile.current(lab, f, f.torso, axis, b)
		Trace.answer(lab.duel.court, trap.global_position + U * 0.24, b, sample, Tuning.f("rune.warning_s"))


# The subject still owns its body zone, hold, tier, foot checks and
# control ledger. The payload bends the existing vector under that cap.
static func bend(base: Vector3, payload: Vector3, fraction: float) -> Vector3:
	return base.limit_length(1.0).lerp(payload.limit_length(1.0), fraction)


func rune_bias(f: Fighter, way: Vector3, lift: float) -> Vector3:
	var flat := way.slide(U).normalized()
	var base := flat * sqrt(maxf(0.0, 1.0 - lift * lift)) + U * lift
	if not _live(f) or Knockback.rune_ward_k(f) < 1.0 or Knockback.guarded(f):
		return base
	var shins := RuneTrap.shins_of(f)
	var limb: VoxelPart = shins[0] if not shins.is_empty() else f.torso
	var payload := Profile.current(lab, f, limb, axis, b)
	var result := bend(base, payload, 1.0 - float(lab.cfg.share))
	trap.record["payload_motion"] = result
	return result


# A native Raise keeps the authentic column, jet, updraft or seeking
# blades. Apply a single secondary response on first genuine foe contact.
func rider(f: Fighter) -> void:
	if spent or not _live(f):
		return
	spent = true
	lab.contact.start(f, f.torso, axis, a, b, rise.spec.power, Vector3.ZERO, Vector3.ZERO, true)


func _mark() -> void:
	armed = true
	var span := clampf(rise.fx.radius, float(cfg.field_min_m), float(cfg.field_max_m))
	width = span * float(cfg.field_edge)
	var anchor := rise.global_position + U * float(cfg.trace_m)
	for seg: Array in Profile.path(a, axis, span):
		# A wall can remove a branch. The same retained branches are
		# passed to the renderer and contact test.
		if lab._clear(anchor, anchor + seg[0]) and lab._clear(anchor, anchor + seg[1]):
			lines.append(seg)
	if DisplayServer.get_name() != "headless":
		art = Trace.new()
		rise.add_child(art)
		art.mark(lab.duel.court, a, b, lines, width)


func tick_raise() -> void:
	var fx := rise.fx
	if is_instance_valid(fx._col):
		fx._col.visible = false
	if fx.f < fx.strike_f:
		return
	if bird != null:
		bird.tick(self)
		return
	if not armed:
		_mark()
	if art != null:
		art.field_frame(float(fx.f - fx.strike_f) / maxf(1.0, ready_f - fx.strike_f),
			float(fx.f - ready_f) / fx.FPS / float(cfg.field_fade_s))
	if spent or fx.f < ready_f:
		return
	spent = true
	if not lab._active() or not lab._live(rise.caster):
		return
	var foe: Fighter = lab.duel.wizard(1).f
	if not _live(foe):
		return
	var at := rise.global_position
	for foot: Vector3 in RuneTrap.feet_of(foe):
		if absf(foot.y - at.y) > Tuning.f("rune.step_h_m") or not Profile.inside(lines, foot - at, width):
			continue
		var point := Vector3(foot.x, at.y + float(cfg.trace_m), foot.z)
		if lab._clear(at + U * float(cfg.trace_m), point) and lab._clear(point, foe.torso.global_position):
			var shins := RuneTrap.shins_of(foe)
			var limb: VoxelPart = shins[0] if not shins.is_empty() else foe.torso
			lab.contact.start(foe, limb, axis, a, b, rise.spec.power)
			return
