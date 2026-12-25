extends Node
## Trawl, DESIGN §822. One paid C + X Bolt steers one short-lived
## ground well. The well is not another projectile or an aim assist.
const View := preload("res://scripts/duel/school_trawl_art.gd")
const Mix := preload("res://scripts/spells/spell_mix.gd")
const U := Vector3.UP
const WALL := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
const WARN_S := 0.40
const ROLL_S := 1.65
const PULL_S := 0.42
const SPEED := 2.4
const RADIUS := 1.68
const HEART := 0.38
const FADE_S := 0.22
const LIMIT_SCALE := 0.23
var lab
var duel: DuelMatch
var keeper: Fighter
var foe: Fighter
var active := false
var at := Vector3.ZERO
var forward := Vector3.FORWARD
var drift := Vector3.ZERO
var age := 0.0
var last := {}
var loadout: Array[SolidPieces.Piece] = []
var art: View
var _grip := false
var _remaining := 0.0
var _floor_h := 0.2
var _head := PhysicsShapeQueryParameters3D.new()
var _sample := 0.0
var _scan := 0.0
var _goal := Vector3.ZERO
var _fade := 0.0
var _last_serial := -1


static func _single_bolt(ev: CastEvent) -> bool:
	var s := ev.spec
	return s != null and s.form == "bolt" and s.quality == RecognitionResult.Quality.CLEAN \
		and s.polarity == RecognitionResult.Polarity.NORMAL and s.copies == 1 \
		and not s.backfire and not s.homing and s.bounces == 0 and s.power > 0.0 \
		and ev.result != null and not ev.result.echo and not Grammar.extras(s).get("echo", false)


static func matches(ev: CastEvent) -> bool:
	return _single_bolt(ev) and ev.spec.subject == "telekinesis" and ev.spec.payload == "gravity" \
		and ev.result.glyphs.size() == 2 and ev.result.glyphs[0].symbol == "C" and ev.result.glyphs[1].symbol == "anchor"


static func counter(ev: CastEvent) -> bool:
	return _single_bolt(ev) and ev.spec.subject in ["arcane", "levitation"] \
		and ev.spec.payload.is_empty() and ev.result.glyphs.size() == 1


func _ready() -> void:
	lab = get_parent()
	duel = lab.duel
	_floor_h = Tuning.f("rune.step_h_m")
	var box := BoxShape3D.new()
	box.size = Vector3(0.52, 0.56, 0.52)
	_head.shape = box
	_head.collision_mask = WALL
	set_physics_process(false)


func _live() -> bool:
	return is_instance_valid(duel) and not duel.networked and duel.opts.get("school_lab", false) \
		and not duel.opts.get("ranked", false) and duel.opts.players == 2 and lab._active() \
		and is_instance_valid(keeper) and is_instance_valid(foe) and lab._live(keeper) and lab._live(foe) \
		and keeper.slot == 0 and keeper == duel.wizard(0).f and is_instance_valid(duel.cams[0])


func _floor(pos: Vector3) -> Dictionary:
	if not pos.is_finite() or not duel.court._return_bounds().has_point(Vector2(pos.x, pos.z)):
		return {}
	var spot := Vector3(pos.x, 0.0, pos.z)
	var h: Dictionary = lab.get_parent().slide._ray(spot + U * _floor_h, spot - U * _floor_h)
	if h.is_empty() or h.normal.y < 0.9:
		return {}
	_head.transform = Transform3D(Basis.IDENTITY, h.position + U * HEART)
	if not duel.court.get_world_3d().direct_space_state.intersect_shape(_head, 1).is_empty():
		return {}
	return h


# Yield to existing zones instead of deleting someone else's spell.
func _full() -> bool:
	var count := 0
	if lab.kiln != null:
		count += lab.kiln.fields.size()
	if lab.tide != null and lab.tide.stage in ["mark","field"]:
		count += 1
	for node in duel.court.get_node("DuelSpells").get_children():
		if node is Mix and node._zone and node.source == keeper and not node.is_queued_for_deletion():
			count += 1
	return count >= Tuning.i("combo.max_zones_per_player")


func land(p: SolidPieces.Piece, hit: Dictionary, k: float) -> void:
	if p.cast <= _last_serial or p.ward_hit or p.has_meta(&"space_crossed") or p.school != "telekinesis" \
			or p.contacts != 1 or not hit.first or hit.get("curtain",false) or k <= 0.0:
		return
	# Even a grazing field body must not skip on for another blow.
	if p.in_flight():
		p.state = SolidPieces.GONE
		p.fade = 0.0
	if hit.body or hit.normal.y < 0.90 or absf(hit.at.y) > _floor_h:
		return
	var h := _floor(hit.at)
	# The courtyard paving itself is breakable, so use its actual
	# upward surface rather than assuming SolidPieces' floor flag.
	if h.is_empty() or h.collider != hit.collider or not is_instance_valid(p.caster) or p.caster.slot != 0:
		return
	keeper = p.caster
	foe = duel.wizard(1).f
	if not _live() or _full() or not lab._clear(keeper.torso.global_position, h.position + U * HEART):
		return
	_stop("replaced")
	_last_serial = p.cast
	at = h.position
	forward = (at - keeper.torso.global_position).slide(U).normalized()
	if forward.is_zero_approx():
		forward = Vector3.FORWARD
	age = 0.0
	active = true
	_sample = 0.0
	_scan = 0.0
	drift = Vector3.ZERO
	_goal = at
	_fade = 0.0
	last = {"cast":p.cast,"start":at,"end":at,"result":"warning","distance":0.0,"claims":0,
		"budget":float(lab.cfg.dv_mps) * Tuning.f("combo.payload_share") * clampf(k,0.0,1.0),
		"spent":0.0,"pieces":0,"delta":Vector3.ZERO,"escape":""}
	if not duel.headless() and DisplayServer.get_name() != "headless":
		art = View.new()
		duel.court.add_child(art)
		art.build(forward, RADIUS, is_instance_valid(duel.court.hud) and duel.court.hud.reduce_motion)
		art.trim(lab.get_parent().slide, at)
		_paint()
	_sound("cast.spark",0.80)
	set_physics_process(true)


func dispel(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not active or not _live() or p.school not in ["arcane","levitation"] or p.ward_hit \
			or p.caster != keeper or p.cast <= _last_serial or p.has_meta(&"space_crossed") or not hit.first:
		return
	var point: Vector3 = hit.at + hit.normal * 0.04
	if point.distance_to(at + U * HEART) <= RADIUS and lab._clear(point, at + U * HEART):
		_finish(p.school)


func _physics_process(dt: float) -> void:
	if not _live():
		_stop("lost")
		return
	if not active:
		_fade += dt
		if _fade >= FADE_S:
			_stop("")
		else:
			_paint()
		return
	age += dt
	if age >= WARN_S + ROLL_S:
		_finish("dropped")
		return
	if age < WARN_S:
		_paint()
		return
	# Sampling the player's actual crosshair does not change the camera.
	# Never use the target wizard's position to guide the well.
	if age >= _sample:
		_sample = age + 1.0 / 30.0
		var ray: Dictionary = duel.cams[0].aim_hit()
		var point: Vector3 = ray.point
		_goal = Vector3(point.x, at.y, point.z) if ray.collider != null and point.is_finite() else at
	var slice := minf(dt, age - WARN_S)
	var candidate := at.move_toward(_goal, SPEED * slice)
	var h := _floor(candidate)
	if h.is_empty() or absf(h.position.y - at.y) > 0.09 \
			or not lab._clear(at + U * HEART, h.position + U * HEART) \
			or not lab._clear(keeper.torso.global_position, h.position + U * HEART):
		_finish("covered")
		return
	drift = (h.position - at).slide(U) / maxf(0.00001, slice)
	last.distance += (h.position - at).slide(U).length()
	at = h.position
	last.end = at
	last.result = "rolling"
	if age >= _scan:
		_scan = age + 0.08
		if _full():
			_finish("zone_limit")
			return
		_gather()
		if is_instance_valid(art):
			art.trim(lab.get_parent().slide, at)
	_carry()
	_pull(slice)
	_paint()


func _inside() -> bool:
	if not foe.on_ground or duel.wizard(1).airborne():
		return false
	for foot: Vector3 in RuneTrap.feet_of(foe):
		if absf(foot.y - at.y) <= _floor_h and foot.slide(U).distance_to(at.slide(U)) <= RADIUS \
				and lab._clear(at + U * _floor_h, foot + U * _floor_h):
			return true
	return false


func _pull(dt: float) -> void:
	if last.claims != 0 and not _grip:
		return
	if not _inside() or not lab._clear(at + U * HEART, foe.torso.global_position):
		_free_grip("left")
		return
	var ward := DuelWard.of(duel.wizard(1))
	if (is_instance_valid(ward) and ward.up) or not lab.contact._allowed(foe) \
			or not lab.contact.pending.is_empty() or DuelDodge.passing(foe):
		_free_grip("guarded")
		return
	var to := (at - foe.torso.global_position).slide(U) + drift * 0.18
	if not _grip:
		if to.length() < 0.10 or duel.clock < float(lab.ready_at.get(1, -1.0)):
			return
		if not RuneTrap.claim_control(foe, PULL_S):
			return
		last.claims = 1
		lab.ready_at[1] = duel.clock + float(lab.cfg.cooldown_s)
		_grip = true
		_remaining = PULL_S
		foe.mods.accel *= LIMIT_SCALE
	# One bounded horizontal pull, integrated in time. The player may
	# still jump, guard or dash out. No HitEvent, teleport or second grab.
	var amount := float(last.budget) * (0.5 if _remaining == PULL_S else 0.0)
	amount += float(last.budget) * 0.5 * minf(dt,_remaining) / PULL_S
	amount = minf(amount,maxf(0.0,float(last.budget) - float(last.spent)))
	var dv := Knockback._cap(foe,to.normalized() * amount).limit_length(amount)
	for part: VoxelPart in foe.parts:
		if is_instance_valid(part) and not part.severed and not part.missing and not part.freeze:
			part.apply_central_impulse(dv * part.mass)
	last.spent += dv.length()
	last.delta += dv
	_remaining -= dt
	if _remaining <= 0.0:
		_free_grip("released")


func _free_grip(reason: String) -> void:
	if _grip:
		if is_instance_valid(foe):
			foe.mods.accel /= LIMIT_SCALE
		last.escape = reason
	_grip = false
	_remaining = 0.0


func _loose(p: SolidPieces.Piece) -> bool:
	return p.state in [SolidPieces.REST, SolidPieces.LOOSE] and not p.energy \
		and not p.ward_hit and p.fade_s <= 0.0 and p.cast != _last_serial


func _gather() -> void:
	if last.pieces >= int(lab.cfg.max_props):
		return
	var heart := at + U * HEART
	for p: SolidPieces.Piece in duel.court.solid.pieces:
		if not _loose(p) or p in loadout or p.vel.length() > 4.0 or p.pos.distance_to(heart) > RADIUS \
				or not lab._clear(heart,p.pos):
			continue
		# Only the old rubble moves. Never restore a spell's damage,
		# contact callback, cast count, bounce budget or lifetime.
		p.hits = maxi(p.hits, 1)
		p.bounces = 0
		loadout.append(p)
		last.pieces += 1
		if last.pieces == 1:
			_sound("spell.earth.impact",0.78)
		if last.pieces >= int(lab.cfg.max_props):
			return


func _carry() -> void:
	for i in range(loadout.size()-1,-1,-1):
		var p := loadout[i]
		if not _loose(p) or not lab._clear(at + U * HEART, p.pos):
			loadout.remove_at(i)
			continue
		var offset := Vector3.RIGHT.rotated(U, float(i) * 2.4 + age * 3.0) * 0.22
		var socket := at + U * (HEART + 0.09 * float(i % 3)) + offset
		p.state = SolidPieces.LOOSE
		p.ground = false
		p.rest_t = 0.0
		p.vel = (drift + (socket - p.pos) * 8.0).limit_length(4.8)


func _drop() -> void:
	for p in loadout:
		if _loose(p):
			p.vel = p.vel.slide(U) * 0.10
	loadout.clear()


func _sound(event: String, pitch: float) -> void:
	if is_instance_valid(duel.court.sound):
		var note := duel.court.sound.play(event,at,"trawl",-7.0)
		if is_instance_valid(note):
			note.set("pitch_scale",pitch)


func _paint() -> void:
	if is_instance_valid(art):
		art.paint(at,age,clampf(age/WARN_S,0.0,1.0),_grip,loadout.size(),_fade/FADE_S)


func _finish(reason: String) -> void:
	last.result = reason
	_free_grip(reason)
	_drop()
	active = false
	if not is_instance_valid(art):
		_stop("")
	else:
		_paint()


func _stop(reason: String) -> void:
	_free_grip(reason)
	_drop()
	if not last.is_empty() and not reason.is_empty() and active:
		last.result = reason
	active = false
	if is_instance_valid(art):
		art.queue_free()
	art = null
	set_physics_process(false)


func _exit_tree() -> void:
	_stop("lost")
