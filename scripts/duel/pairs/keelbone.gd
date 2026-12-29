extends "res://scripts/duel/pairs/drowned_wade.gd"
## Necromancy first. A bone harpoon splashes even on a bare floor.
## Only a cold, unspent bone can get up and walk away from that splash.
const Hands := preload("res://scripts/duel/pairs/bone_hands.gd")
const Arc := preload("res://scripts/duel/pairs/arc_path.gd")
const Bone := preload("res://scripts/duel/pairs/keelbone_art.gd")
var wet_body := true
var prints := []
var hook := {}
var _stride_next := 0.0
var _claws := 0
var _recover := 0.0
var _jolted := {}
var _scan_coat := 0.0


func release_look() -> Dictionary:
	return {"chunks": Bone.RIBS, "sparks": Art.SEA, "light": Art.SEA[1], "n": 12}


func bolt() -> void:
	_shot(Bone.harpoon)
	cue("bone_click", ev.tip)


func beam() -> void:
	super()
	cue("rain_blown", ev.tip)


func burst() -> void:
	_cast_now = true


func nova() -> void:
	_cast_now = true


func wall() -> void:
	_cast_now = true


func raise() -> void:
	_cast_now = true


func rune() -> void:
	_rune()


func imbue() -> void:
	set_coat(_coat)
	Rain.soak(self, source)
	cue("bone_click", ev.tip)


func weight() -> float:
	return Tuning.f("combo.drowned.mass_mult") if wet_body else 1.0


func wet_strike() -> bool:
	return wet_body


func opening() -> void:
	var base := feet_point()
	match spec.form:
		"burst":
			var f := _wash(ev.tip, float(cfg.burst_m), true)
			_wave(base, float(cfg.burst_m))
			var at := ground(skin_at(f, ev.tip)) if is_instance_valid(f) else base
			at_impact(at, f)
		"nova":
			var f := _wash(base + UP, float(cfg.nova_m))
			_wave(base, float(cfg.nova_m))
			if is_instance_valid(f):
				_warn(f)
			_print(base)
		"raise":
			var spot := spot_ahead()
			if spot.is_finite() and sees(ev.tip, spot + UP * 0.86):
				_wave(spot, float(cfg.raise_m))
				_wash(spot + UP * 0.86, float(cfg.raise_m))
				at_impact(spot, null)
		"wall":
			_curtain()
			if not lines.is_empty():
				var centre: Vector3 = lines[floori(lines.size() * 0.5)]
				var at := ground(centre + flat_aim() * 0.44)
				if at.is_finite() and sees(centre + UP * 0.27, at + UP * 0.27):
					_print(at)


func at_impact(place: Vector3, victim: Fighter) -> void:
	if not place.is_finite() or _raised:
		return
	_print(place)
	if spec.form == "rune":
		_wave(place, float(cfg.rune_m))
		if is_instance_valid(victim):
			_warn(victim)
		return
	var bone := Hands.nearest(self, place, float(cfg.bone_m))
	if bone.is_empty():
		note("bare", place)
		return
	var foot := ground(bone.at)
	# Reserve a real summon slot before consuming anything.
	if not _can_raise(foot) or not Hands.spend(bone):
		note("no_room")
		return
	note("gathered", bone.at)
	_rise(foot, Tuning.f("necromancy.skeleton_J"))


func planted(at: Vector3) -> void:
	_print(at)
	_stride_next = float(cfg.step_m)
	cue("bone_click", at)


func _prune() -> void:
	prints = prints.filter(func(pool): return float(pool.left) > 0.0 and pool in home.water_floor.pools)


func _print(at: Vector3) -> void:
	_prune()
	if not at.is_finite() or (not prints.is_empty() and at.distance_to(prints.back().at) < 0.18):
		return
	while prints.size() >= int(cfg.trail_n):
		home.water_floor.pools.erase(prints.pop_front())
	var pool := _pool(at)
	if pool.is_empty():
		return
	prints.append(pool)
	note("footprints", int(told.get("footprints", 0)) + 1)


func stepping(_distance: float) -> void:
	if not wet_body or stride < _stride_next:
		return
	_stride_next += float(cfg.step_m)
	_print(body.global_position)


func _warn(f: Fighter) -> void:
	if attempts >= Tuning.i("combo.summon_control_hits") or not _eligible(f):
		return
	attempts += 1
	var at := ground(f.torso.global_position)
	if not at.is_finite():
		return
	_print(at)
	# Rune and Nova grow hands from the floor without a walking body.
	# Fix both tracks at the warning point so a moving foot can slip out.
	var side := facing.cross(UP)
	var hooks := []
	for sign_: float in [-1.0,1.0]:
		var finger := PalmSweep.new()
		add_child(finger)
		finger.draw_back(at + UP*0.14 + side*sign_*0.39,at + UP*0.49 + side*sign_*0.10,0.105)
		hooks.append(finger)
	hook = {"f": f, "at": at, "end": age + float(cfg.warn_s), "hooks":hooks}
	note("hands", f)
	cue("hand_out", at)


func active_effect() -> bool:
	return not hook.is_empty() or not prints.is_empty()


func can_swing() -> bool:
	return age >= _recover and _claws < int(cfg.claw_n)


func meet(f: Fighter, at: Vector3, touch: Dictionary) -> void:
	var part: VoxelPart = touch.part
	var target: Vector3 = touch.at
	var dir: Vector3 = touch.way
	_recover = age + float(cfg.claw_s)
	if attempts <= Tuning.i("combo.summon_control_hits") and wet_body:
		if not struck.has(f.get_instance_id()) and not _slap(f, part, target, dir, float(cfg.slap_k), "water"):
			return
		_dunk(f, at, touch)
	else:
		_claws += 1
		if _slap(f, part, target, dir, float(cfg.claw_k), "water" if wet_body else "necromancy"):
			note("claw", _claws)
			cue("bone_click", target)


func _dunk(f: Fighter, at: Vector3, touch: Dictionary) -> void:
	var part: VoxelPart = touch.part
	var point: Vector3 = touch.at
	if not wet_body or not _eligible(f) or f.in_air() or not is_instance_valid(part) or part.fighter != f \
			or part.severed or part.missing or not sees(at + UP * 0.56, point) \
			or flat_gap(f, at) > float(cfg.reach_m) or warded(f, facing, point, "necromancy"):
		note("escaped")
		return
	var seconds := float(cfg.dunk_s) * float(home.room.dazes(f))
	if not _claim(f, seconds):
		note("immune")
		return
	Rain.soak(self, f)
	var floor_ := ground(f.torso.global_position)
	if floor_.is_finite():
		_print(floor_)
		_wave(floor_, float(cfg.pool_m))
	if f is Creature:
		f.stagger = maxf(f.stagger, seconds)
	else:
		f.fall(seconds)
		if f.state != "down":
			note("braced")
			return
		# Pull the limb the fingers actually hooked. A light ankle must not
		# receive a torso-sized kick. The same short control limit still applies.
		var front := Vector3(sin(f.yaw), 0, cos(f.yaw))
		var force := (front - UP * 0.52).normalized() * minf(part.mass, f.torso.mass) * float(cfg.tip_mps)
		part.apply_impulse(force, point - part.global_position)
	cue("bubble_pop", point)
	note("dunk_at", point)
	note("dunk", f)


func cast_step(_dt: float) -> void:
	if not prints.is_empty():
		_prune()
	if coat > 0.0 and age >= _scan_coat:
		_scan_coat = age + float(cfg.renew_s) * 0.25
		Rain.soak(self, source)
	if not hook.is_empty():
		if not is_instance_valid(hook.f) or not _eligible(hook.f):
			_clear_hook()
			return
		var progress := clampf(1.0 - float(hook.end - age) / float(cfg.warn_s),0.0,1.0)
		for finger: PalmSweep in hook.hooks:
			var touch := finger.swing(progress,hook.f)
			if not touch.is_empty():
				var victim: Fighter = hook.f
				var at: Vector3 = hook.at
				_clear_hook()
				note("hook_contact",touch.part)
				_dunk(victim,at,touch)
				return
		if age >= float(hook.end):
			_clear_hook()
			note("escaped")


func _clear_hook() -> void:
	for finger: PalmSweep in hook.get("hooks",[]):
		if is_instance_valid(finger):
			finger.queue_free()
	hook.clear()


func hit_by(school: String, _kind: String, impulse: float, at: Vector3) -> void:
	if not is_instance_valid(body):
		return
	match school:
		"life":
			_release("dusted")
		"fire":
			if wet_body:
				wet_body = false
				frozen_to = 0.0
				note("dry", at)
				cue("steam_hiss", at)
		"ice":
			if wet_body and frozen_to <= age:
				frozen_to = age + float(cfg.freeze_s)
				hand.cancel()
				_wind = 0.0
				reach = 0.0
				note("frozen", at)
		"lightning":
			conduct(at, 0.34, -1)
		_:
			hp -= impulse / weight()
			if hp <= 0.0 or (frozen_to > age and impulse > 1.0):
				_release("broken")


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired or school not in ["fire", "ice", "life"] or not is_instance_valid(body):
		return
	var foot := body.global_position
	var nearest := Geometry3D.get_closest_point_to_segment(at, foot + UP * 0.16, foot + UP * 1.77)
	if nearest.distance_to(at) <= r + 0.38 and sees(at, nearest):
		hit_by(school, "", 0.0, at)


func conduct(at: Vector3, r: float, _seat: int) -> void:
	if retired or not is_instance_valid(body) or not wet_body:
		return
	_prune()
	var foot := body.global_position
	var linked := (foot + UP * 0.87).distance_to(at) <= r + 0.64 and sees(foot + UP * 0.87, at)
	for pool: Dictionary in prints:
		if at.distance_to(pool.at) <= r + float(pool.r) and sees(pool.at + UP * 0.16, at + UP * 0.16):
			linked = true
			break
	if not linked or _jolted.has(body.get_instance_id()):
		return
	_jolted[body.get_instance_id()] = true
	paused_to = age + float(cfg.stun_s)
	hand.cancel()
	_wind = 0.0
	reach = 0.0
	note("grounded", at)
	cue("fuse_spit", at)
	for f: Fighter in others():
		if not _eligible(f) or not Arc.wet(self, f) or _jolted.has(f.get_instance_id()):
			continue
		var close := flat_gap(f, foot) <= float(cfg.live_m) and sees(foot + UP * 0.35, f.torso.global_position)
		for pool: Dictionary in prints:
			if flat_gap(f, pool.at) <= float(cfg.live_m) and sees(pool.at + UP * 0.25, f.torso.global_position):
				close = true
				break
		var secs := float(cfg.stun_s) * float(home.room.dazes(f))
		if close and _claim(f, secs):
			_jolted[f.get_instance_id()] = true
			if f is Creature:
				f.stagger = maxf(f.stagger, secs)
			else:
				f.stagger = maxf(f.stagger, secs)
				f.slow(secs, 0.51)
			note("jolt", f)


func pry_grip(f: Fighter) -> bool:
	if hook.is_empty() or hook.f != f:
		return false
	_clear_hook()
	note("rescued", f)
	return true


func released(why: String, at: Vector3) -> void:
	if why not in ["retired", "evicted"]:
		splash(at + UP, UP, 15, 1.97, 0.066, Bone.RIBS)
		cue("bone_click", at)


func retire() -> void:
	super()
	_clear_hook()
	prints.clear()


func paint(out: Array) -> void:
	Art.paint(self, out, true)
	Bone.paint(self, out)
