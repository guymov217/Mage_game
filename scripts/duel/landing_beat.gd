extends RefCounted
## Let him land (docs/plans/fun_plan_he.md item 2; Guy, 30 Dec: no killcam, the laugh happens live). In an offline party
## room the fight goes on being seen after a knockout until the wizard who went out has come down and lies still, at most
## duel.landing_max_s of the fight's own seconds. What follows the half-second beat follows it here (the match's end and its
## page; in a larger room the next pair of eyes), the live camera turns after him, and the next round keeps its step (DuelMatch).
## It decides nothing: the result is in before any of it. It never exists in a ranked, cup, team, co-op, open or networked
## match (DuelMatch.beat is null there, and every path is the old one).
const PartyThrow := preload("res://scripts/duel/party_throw.gd")
const REAL_STEP := 1.0 / 120.0
const THUD_MPS := 1.6

var m: DuelMatch
var falls := {}          ## slot -> {t, still, done, how, thrown, slam, way, way_t, drop, held}; how: "stood" | "landed" | "rest" | "cap"
var slams: Array = []    ## [{slot, at, normal, speed}]: the walls a dead man was thrown into


static func social(d: DuelMatch) -> bool:
	if not d.opts.get("party", false) or d.networked or d.rector:
		return false
	for key in ["ranked", "cup", "teams", "coop", "open_arena", "replica", "dedicated"]:
		if d.opts.get(key, false):
			return false
	return true


static func attach(d: DuelMatch) -> RefCounted:
	if not social(d):
		return null
	var b := new()
	b.m = d
	d.court.rules.wizard_out.connect(b._out)
	return b


## A headless run keeps its old clock unless it asks (opts.land_wait: true). A film of the old cut asks for it (false).
func waits() -> bool:
	return bool(m.opts.get("land_wait", not m.headless()))


## Whether somebody is still coming down: what follows the beat waits.
func waiting() -> bool:
	return waits() and falls.values().any(func(e: Dictionary) -> bool: return not e.done)


## Whether the view stays with `slot`, who is still falling (PartyRoster: his own eyes until he lies there).
func holds(slot: int) -> bool:
	return waits() and falls.has(slot) and not falls[slot].done


static func on_floor(f: Fighter) -> bool:
	return f.torso.global_position.y - f.ground_level <= Tuning.f("court.practice_landed_m") * f.S


func _out(w: Wizard, why: String) -> void:
	falls[w.slot] = {"t": 0.0, "still": 0.0, "done": why == "ring_out", "how": "", "thrown": false, "slam": false, "way": Vector3.ZERO, "way_t": INF, "drop": 0.0, "held": false}


## One physics step of the match, before its own clock is asked anything.
func step(dt: float) -> void:
	if m.phase == "over":
		_dress()
	for slot: int in falls:
		var e: Dictionary = falls[slot]
		var w := m.wizard(slot)
		if e.done:
			if e.how != "" and m.phase == "over" and waits() and is_instance_valid(w) and is_instance_valid(w.f) and is_instance_valid(w.f.torso):
				_watch(w.f, true)
			continue
		if w == null or not is_instance_valid(w.f) or not is_instance_valid(w.f.torso) or not w.f.torso.is_inside_tree():
			e.done = true
			continue
		# (The wait is for his fall: it is counted from the moment the grip that killed him lets go.)
		e.held = m.court.knock.grips.any(func(g: Dictionary) -> bool: return is_same(g.f, w.f) and g.parts.is_empty() and not g.has("thrown"))
		if not e.held:
			e.t += dt
		_wall(slot, w.f, e, dt)
		_thud(w.f, e)
		e.how = _settled(w, e, dt)
		e.done = e.how != ""
		if not e.done and m.phase == "over" and waits():
			_watch(w.f)


## "" while he is still coming down.
func _settled(w: Wizard, e: Dictionary, dt: float) -> String:
	var f := w.f
	var most := Tuning.f("duel.landing_max_s")
	if on_floor(f) and is_instance_valid(w.hat) and w.hat.airy and not _hat_down(w):
		most += Tuning.f("duel.landing_hat_more_s")
	var late := float(e.t) >= most - 1e-6
	if f.alive and f.state == "stand" and not f.in_air():
		return "stood"        # (his hands are gone, he is on his feet: nothing to land from)
	var low := f.torso.global_position.y - f.ground_level <= Tuning.f("duel.landing_low_m") * f.S
	var still := Tuning.arr("duel.landing_still" if low else "duel.landing_rest")
	e.still = e.still + dt if not e.held and f.torso.linear_velocity.length() < float(still[0]) else 0.0
	if e.still < float(still[1]) - 1e-6 or (not low and e.t < float(still[2])) or (not late and not _hat_down(w)):
		return "cap" if late else ""
	return "landed" if low else "rest"   # (his hat is waited for, and not for ever)


## His hat may be the last to land.
func _hat_down(w: Wizard) -> bool:
	var h := w.hat
	if is_instance_valid(h) and h.airy and is_instance_valid(h.body_):
		return h.still_t > 0.1
	return not is_instance_valid(h) or not is_instance_valid(h.body_) or h.body_.sleeping \
		or h.body_.linear_velocity.length() < Tuning.f("duel.landing_hat_mps")


## A lethal throw meets the wall like any other: the stone's own answer, his recoil and his hat (PartyThrow), nothing of
## it a blow. A thrown man who still lives is Knockback's own (_flights); a dead one it does not follow into a wall.
func _wall(slot: int, f: Fighter, e: Dictionary, dt: float) -> void:
	var id := f.get_instance_id()
	var fl: Dictionary = m.court.knock.flights.get(id, {})
	if e.held or fl.has("thrower"):
		e.thrown = true
	e.slam = e.slam or fl.has("slammed")
	if e.slam or not e.thrown or f.alive or float(e.drop) == INF:
		return     # (once he is down it is a skid, not a throw)
	# (A corpse leaves the grip at the bolt's own push, slower than a steered throw: it meets the stone at 2 m/s.)
	var least := Tuning.f("duel.landing_wall_mps")
	# The solver has already stopped him when the contact is read, and a hand may meet the stone before the trunk:
	# his fastest way across the ground in the last 0.11 s is what he came with (as Knockback._flights keeps it).
	var hit := PartyThrow.contact(f, e.way, null, least, false, true) if e.way != Vector3.ZERO else {}
	if not hit.is_empty():
		e.slam = true
		slams.append({"slot": slot, "at": hit.at, "normal": hit.normal, "speed": hit.speed})
		PartyThrow.rebound(f, hit.normal, hit.speed)
		PartyThrow.show_slam(hit.at, hit.normal, hit.speed)
		return
	var v := f.torso.linear_velocity
	e.way_t += dt
	if Vector2(v.x, v.z).length() >= least and (e.way_t > 0.11 or v.length() >= (e.way as Vector3).length()):
		e.way = v
		e.way_t = 0.0
	elif e.way_t > 0.11:
		e.way = Vector3.ZERO


## A living man's fall is heard (Knockback._land); a dead one came down without a sound. Once, by how fast he dropped.
func _thud(f: Fighter, e: Dictionary) -> void:
	var vy := f.torso.linear_velocity.y
	if f.alive or float(e.drop) == INF:
		return
	if on_floor(f) and float(e.drop) > THUD_MPS and -vy < 0.5 * float(e.drop):
		var at := Vector3(f.torso.global_position.x, f.ground_level + 0.03, f.torso.global_position.z)
		Sfx.play("thud", at, clampf(float(e.drop) / 6.0, 0.35, 1.0))
		Knockback._puff(at)
		e.drop = INF
		return
	e.drop = maxf(float(e.drop), -vy)


## Decided is decided: whoever still stands bleeds no more, not from a late splinter either. (He may walk
## about; his wounds stay as they are.)
func _dress() -> void:
	for w: Wizard in m.court.wizards:
		if is_instance_valid(w) and is_instance_valid(w.f) and w.f.alive:
			for p: VoxelPart in w.f.parts:
				if is_instance_valid(p):
					p.bleed = 0.0
					p.artery = 0.0


## The player's own eyes follow the man who is flying, when he is about to leave the picture: a turn of the live camera
## on top of the mouse, never a cut, and none at all with reduced motion. Down: only while the eye still steps aside.
func _watch(f: Fighter, down := false) -> void:
	var cam := m.get_viewport().get_camera_3d() as MagisterCam
	if cam == null or not m.cams.has(cam) or m.court.prefers_reduced_motion() or not is_instance_valid(cam.wizard) or cam.wizard.f == f:
		return
	cam.sight = f
	var to := f.torso.global_position - cam.global_position
	if to.length() < 0.5 or (down and cam.settled()):
		return
	var free := Tuning.arr("duel.landing_view_deg")
	var step_ := deg_to_rad(Tuning.f("duel.landing_turn_dps")) * REAL_STEP
	var dy := wrapf(atan2(to.x, to.z) - cam.yaw, -PI, PI)
	var dp := asin(clampf(to.y / to.length(), -1.0, 1.0)) - cam.pitch
	cam.yaw = wrapf(cam.yaw + _past(dy, deg_to_rad(float(free[0])), step_), -PI, PI)
	cam.pitch = clampf(cam.pitch + _past(dp, deg_to_rad(float(free[1])), step_), deg_to_rad(Tuning.f("camera.pitch_min_deg")), deg_to_rad(Tuning.f("camera.pitch_max_deg")))


static func _past(off: float, free: float, most: float) -> float:
	var over := maxf(0.0, absf(off) - free)
	return signf(off) * minf(over * 0.12, most)
