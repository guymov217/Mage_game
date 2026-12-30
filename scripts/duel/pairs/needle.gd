extends "res://scripts/duel/pairs/pair_forms.gd"
## One optical path for each pulse. Stop at the actual solid, Ward, smoke
## screen or moving wisp. A mirage bends both the hot point and its trace.
const PathRay := preload("res://scripts/duel/pairs/light_path.gd")
const Optic := preload("res://scripts/duel/pairs/burning_ray.gd")
const Contacts := preload("res://scripts/duel/pairs/pair_contacts.gd")
var streaks := []
var dark := []
var _pulse := 0.0
var prisms := 0


func focus(_hit: Dictionary, _at: Vector3, _dir: Vector3, _k: float) -> void: pass


func bolt() -> void:
	shine(ev.tip, ev.aim_dir)


func burst() -> void:
	for i in range(-1, 2):
		shine(ev.tip, ev.aim_dir.rotated(UP, i * deg_to_rad(float(cfg.burst_deg))), 1.0 / 3.0)


func busy() -> bool:
	return not streaks.is_empty()


func shade(at: Vector3, r: float) -> void:
	dark.append({"at":at, "r":r, "ends":age + float(cfg.get("shadow_s", 0.82))})
	note("shade", at)


func work(dt: float) -> void:
	streaks = streaks.filter(func(s): return age < float(s.born) + float(cfg.get("streak_s", 0.16)))
	dark = dark.filter(func(s): return age < float(s.ends))
	if held < 0.0:
		return
	held += dt
	if retired or held > spec.duration_s or not is_instance_valid(source) or not source.alive or (ev.held_fn.is_valid() and not bool(ev.held_fn.call())):
		held = -1.0
		return
	if age >= _pulse:
		_pulse = age + float(cfg.beat_s)
		var tip := ev.caster.tip()
		var point: Vector3 = ev.aim_fn.call() if ev.aim_fn.is_valid() else ev.lock_point
		shine(tip, tip.direction_to(point), float(cfg.saw_k))


func _light_target(f: Fighter) -> bool:
	return is_instance_valid(f) and f != source and home.can_hit(f) and (f is Creature or not friend(f)) \
		and not blocked.has(f.get_instance_id()) and not DuelDodge.passing(f)


func strand(a: Vector3, b: Vector3, skin: Fighter = null) -> bool:
	if a.is_equal_approx(b):
		return true
	var intercept := Optic._shadow(self, a, b)
	var deflect: Vector3 = intercept.at
	if deflect.is_finite():
		Contacts.light(self, a, deflect)
		Contacts.intercept(self, intercept.piece, a, deflect)
		streaks.append({"a":a, "b":deflect, "born":age})
		streaks.append({"a":deflect, "b":deflect + (UP - a.direction_to(b) * 0.38).normalized() * 0.77, "born":age})
		note("deflected", deflect)
		return false
	Contacts.light(self, a, b, skin)
	streaks.append({"a":a, "b":b, "born":age})
	return true


func shine(origin: Vector3, dir: Vector3, k := 1.0, reach := -1.0, panes := 0) -> Dictionary:
	if retired or dir.is_zero_approx() or k <= 0.0:
		return {}
	var far := float(cfg.beam_m) if reach < 0.0 else reach
	var route := PathRay.trace(self, origin, origin + dir.normalized() * far)
	var turn: Vector3 = route.turn
	if turn.is_finite():
		if not strand(origin, turn):
			return {}
		far -= origin.distance_to(turn)
		origin = turn
		if not route.get("eaten",false):
			note("mirage", turn)
	var end: Vector3 = route.to
	var hit: Dictionary = route.hit
	var f: Fighter = hit.get("fighter")
	# The ray can touch the pane without exposing its owner. Previously
	# blocked bodies cannot be cleansed by a later pulse of the same cast.
	var target := _light_target(f)
	if not strand(origin, end, f if target and not hit.get("ward", false) else null):
		return {}
	# An ordinary clear endpoint can raise a Thermal there. A beam
	# swallowed by gravity does not get to heat the floor under the well.
	if route.get("eaten",false):
		return {}
	if f != null and (not target or warded(f, route.dir, end, "light")):
		return {}
	if preload("res://scripts/duel/pairs/ruby_socket.gd").redirect(self,origin,end,k):
		return {}
	if not hit.is_empty() and f == null and panes < 6:
		var glass := hit.get("collider") as CollisionObject3D
		var piece := SolidPieces.breakable_of(glass) if glass != null else null
		if glass != null and Optic._clear(self, glass, piece):
			far -= origin.distance_to(end) + 0.006
			note("window", end)
			if far > 0.01:
				return shine(end + route.dir * 0.006, route.dir, k, far, panes + 1)
			return {}
		var left := far - origin.distance_to(end) - 0.008
		var normal := Optic._mirror(piece,end)
		if left > 0.04 and not normal.is_zero_approx():
			var bounce := (route.dir as Vector3).bounce(normal).normalized()
			note("reflected", end)
			return shine(end + bounce * 0.008, bounce, k * 0.87, left, panes + 1)
		if left > 0.04 and glass != null and (glass.has_meta(&"pair_ice") or (piece != null and piece.kind in ["ice","crystal"])):
			if prisms < 3:
				prisms += 1
				cue("prism_split", end)
				note("split", end)
				for i in range(-1,2):
					var bend := (route.dir as Vector3).rotated(UP,i * deg_to_rad(float(cfg.get("spread_deg", 8.0))))
					shine(end + bend * 0.008, bend, k / 3.0, left, panes + 1)
				prisms -= 1
			return route
	focus(hit, end, route.dir, k)
	return route


func skin_hit(f: Fighter, p: VoxelPart, dir: Vector3, k: float, tint: Color, kind := "burn", force := Vector3.ZERO) -> HitEvent:
	if not is_instance_valid(f) or f == source or not home.can_hit(f) or not is_instance_valid(p) or p.missing or p.severed or DuelDodge.passing(f):
		return null
	var way := dir.normalized() if not dir.is_zero_approx() else flat_aim()
	if warded(f,way,p.global_position,"light"):
		return null
	var first := not struck.has(f.get_instance_id())
	var h := blow(f,p,p.global_position,way,budget * k,"light",kind)
	if h != null:
		h.set_meta(&"bone_safe",true)
		h.set_meta(&"school_trial",true)
		eats(h, float(cfg.get("pit_m", 0.038)))
		if first:
			var shove := way.slide(UP)
			if not force.is_zero_approx():
				shove = force
			var look := {"kind":"plaster", "colors":[Color("fffbe0"),tint], "fill":0.084, "emit":1.26, "climb_s":0.11, "burn_s":0.2, "linger_s":0.34}
			pay_off(f, shove.normalized() if shove.length() > 0.05 else flat_aim(), maxf(Tuning.f("combo.min_body_impact"),float(cfg.recoil_mps)), look, "light")
			note("pit", p)
	return h


func paint_light(out: Array, tint: Color) -> void:
	for line: Dictionary in streaks:
		var a: Vector3 = line.a
		var b: Vector3 = line.b
		var u := clampf((age - float(line.born)) / float(cfg.get("streak_s", 0.16)), 0.0, 1.0)
		var n := clampi(ceili(a.distance_to(b) / 0.061), 1, 240)
		for i in n:
			var at := a.lerp(b, float(i) / n)
			out.append(VoxelShape.cube(at, lerpf(0.073,0.017,u), Color("fffbe0").lerp(tint,u), 1.66 - 1.16 * u))
			if i % 9 == 1:
				out.append(VoxelShape.cube(at + UP * (0.04 + u * 0.19), 0.049 * (1.0 - u), tint, 1.41))
