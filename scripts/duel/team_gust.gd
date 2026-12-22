extends Node
## DESIGN "קבוצות" and "אוויר + עשן או אדים". Only two clean paid
## allied Air Bolts through the SAME live mixed screen can part it.
## TeamCast still owns the aim, order, clock, fees and single reaction.
const Mix := preload("res://scripts/spells/spell_mix.gd")
const MASK := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
var _m: DuelMatch
var _armed := 0
var _current := {}
var _partner := {}
var _shots: Array[Dictionary] = []
var _pairs: Array[Array] = []


static func enabled(m: DuelMatch) -> bool:
	return m.opts.get("teams", false) and m.score.size() in [4, 6] and not m.opts.get("ranked", false) \
		and not m.opts.get("cup", false) and not m.opts.get("coop", false) and not m.opts.get("party", false) \
		and not m.opts.get("school_lab", false) and not m.opts.get("open_arena", false)


func bind(m: DuelMatch) -> void:
	_m = m
	name = "TeamGust"
	process_physics_priority = 6 # SolidPieces has swept (5), HitQueue has not yet applied (10).
	set_physics_process(false)
	var spells := m.court.get_node("DuelSpells") as DuelSpells
	spells.add_child(self)
	spells.released.connect(_released)


func _live(slot: int) -> bool:
	return not _m.decided and not _m.court.rules.over and _m.phase in ["fight", "final_test"] \
		and not _m.is_out(slot) and _m.wizard(slot).f.alive


## Called on the two individual readings, before composition replaces
## the second spec. DuelSpells emits released only after making the FX.
func arm(ev: CastEvent, opener := {}) -> Dictionary:
	var s := ev.spec
	if s.subject != "air" or s.form != "bolt" or s.copies != 1 or s.polarity != RecognitionResult.Polarity.NORMAL \
			or ev.mana_before <= ev.mana_after or ev.blood_debt > 0.0 or ev.fired_at < 0.0 \
			or _m.casters[ev.slot].last_event != ev or not _live(ev.slot):
		return {}
	_armed = ev.get_instance_id()
	_current = {"slot": ev.slot, "time": _m.clock, "id": -1, "stop": false, "touch": {}}
	_partner = opener
	return _current


func _released(ev: CastEvent, copies: Array) -> void:
	if _armed == 0 or ev == null or ev.get_instance_id() != _armed:
		return
	_armed = 0
	var shot := _current
	var other := _partner
	_current = {}
	_partner = {}
	if copies.size() != 1 or not copies[0] is SpellFx or not _live(ev.slot):
		return
	var fx := copies[0] as SpellFx
	if fx.school != "air" or fx.form != "bolt" or fx.get_meta(&"caster_fighter", null) != ev.caster.f:
		return
	if not other.is_empty():
		# Same-school spells deliberately omit school2 from the art.
		var mix := fx.get_meta("mixed_cast", null) as Mix
		if other.id < 0 or not _live(other.slot) or other.slot != ev.get_meta("shared_with", -1) \
				or ev.spec.payload != "air" or mix == null or mix.key != "air+air":
			return
		_pairs.append([other, shot])
	elif not fx.school2.is_empty() or fx.has_meta("mixed_cast"):
		return
	shot.id = fx.id
	shot.fx = weakref(fx)
	_shots.append(shot)
	set_physics_process(true)


static func centre(field: Dictionary, age: float, cfg: Dictionary) -> Vector3:
	var at: Vector3 = field.at
	if field.shape == "corridor":
		at = at.lerp(field.to, 0.5)
	return at + Vector3.UP * Mix.Look.steam_lift(age, cfg)


static func clear_line(court: Courtyard, a: Vector3, b: Vector3) -> bool:
	if a.is_equal_approx(b):
		return true
	var q := PhysicsRayQueryParameters3D.create(a, b, MASK)
	q.hit_from_inside = true
	return court.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## No predicted hit at a lock point. Inspect only the original live
## projectile, never a splash, a ricochet, a held wand or a stopped shot.
func _sweep(shot: Dictionary) -> void:
	var fx := (shot.fx as WeakRef).get_ref() as SpellFx
	if not is_instance_valid(fx) or fx.done or not _live(shot.slot):
		shot.stop = true
		return
	var p := fx.piece as SolidPieces.Piece
	if p == null or p.state == SolidPieces.WAIT_WARD:
		return
	if p.state != SolidPieces.FLY or p.ward_hit or p.contacts != 0 or p.cast != shot.id \
			or p.school != "air" or p.form != "bolt" or p.caster != _m.wizard(shot.slot).f:
		shot.stop = true
		return
	if p.prev.is_equal_approx(p.pos):
		return
	for mix in get_parent().get_children():
		if not mix is Mix or mix.is_queued_for_deletion() or mix.kind not in ["steam_cloud", "steam_lane"]:
			continue
		for field: Dictionary in mix.active:
			var age := float(mix.age) - float(field.born)
			if float(field["until"]) <= mix.age or not Mix.field_obscures(mix.kind, field, age, mix.cfg, p.prev, p.pos):
				continue
			var at := centre(field, age, mix.cfg)
			# Straddling a thin wall with the edge of a cloud never
			# permits the shooters to cut it from behind cover.
			if not clear_line(_m.court, p.pos, at) or not clear_line(_m.court, fx.from, at):
				continue
			shot.touch = {"mix": weakref(mix), "field": field, "time": _m.clock}
			shot.stop = true
			return


func _finish(a: Dictionary, b: Dictionary) -> bool:
	if not _live(a.slot) or not _live(b.slot):
		return true
	if not a.stop or not b.stop:
		return false
	if a.touch.is_empty() or b.touch.is_empty() or not is_same(a.touch.field, b.touch.field) \
			or absf(float(a.touch.time) - float(b.touch.time)) > Tuning.f("teams.shared_s") + 1e-6:
		return true
	var mix := (a.touch.mix as WeakRef).get_ref() as Mix
	var field: Dictionary = a.touch.field
	if not is_instance_valid(mix) or mix.is_queued_for_deletion() or float(field["until"]) <= mix.age:
		return true
	# The existing field expiration path emits its reliable clear on
	# every guest. No extra hit, control, charge, projectile or refund.
	field["until"] = mix.age
	_m._log("team_gust", {"first": a.slot, "second": b.slot, "screen": mix.kind})
	return true


func _physics_process(_dt: float) -> void:
	if not is_instance_valid(_m) or _m.court != get_parent().get_parent() or not enabled(_m) or _m.opts.get("replica", false):
		_shots.clear()
		_pairs.clear()
		set_physics_process(false)
		return
	for i in range(_shots.size() - 1, -1, -1):
		var shot := _shots[i]
		_sweep(shot)
		if shot.stop:
			_shots.remove_at(i)
	for i in range(_pairs.size() - 1, -1, -1):
		if _finish(_pairs[i][0], _pairs[i][1]):
			_pairs.remove_at(i)
	if _shots.is_empty():
		set_physics_process(false)
