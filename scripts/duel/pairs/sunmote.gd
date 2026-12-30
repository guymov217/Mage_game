extends "res://scripts/duel/pairs/pair_forms.gd"
## Light then Levitation. The needle leaves a pinpoint, the body lifts,
## then the lamps, sparks and other spell lights push the dust away.
const Contacts := preload("res://scripts/duel/pairs/pair_contacts.gd")
const Needle := preload("res://scripts/duel/pairs/burning_ray.gd")
const Silk := preload("res://scripts/duel/pairs/scythe_silk.gd")
const Drift := preload("res://scripts/duel/pairs/sunmote_drift.gd")
const Art := preload("res://scripts/duel/pairs/sunmote_art.gd")
var silk := Silk.new()
var dark := []
var rays := []
var motes := []
var posts := []
var lights := []
var lamps := []
var sun := Vector3.INF
var _check := 0.0
var _sample := 0.0


func start() -> void:
	silk.setup(home, court)
	lamps = Drift.fixtures(court)
	super()


func release_look() -> Dictionary:
	return {"chunks": [Art.PLUM, Art.LILAC], "sparks": [Art.GOLD, Art.WHITE], "light": Art.WHITE, "n": 14}


func busy() -> bool:
	return not motes.is_empty() or not rays.is_empty() or not posts.is_empty() or not lights.is_empty() or sun.is_finite()


func trace(a: Vector3, b: Vector3, k: float) -> void:
	if rays.size() >= 48:
		rays.pop_front()
	rays.append({"a": a, "b": b, "born": age, "k": k})


func bolt() -> void:
	Needle.fire(self, ev.tip, ev.aim_dir, by_size("reach_m"), 1.0)
	cue("prism_ray", ev.tip)


func burst() -> void:
	for i in [-1, 0, 1]:
		var dir := ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.burst_deg)) * i)
		Needle.fire(self, ev.tip, dir, by_size("reach_m") * 0.63, 1.0 / 3.0)
		# Three moving sources diverge from the fan, each on the near
		# side of whatever its ray struck.
		var at := ev.tip + dir * 1.15
		if sees(ev.tip, at):
			lights.append({"at": at, "vel": dir, "until": age + 0.83})
	cue("prism_split", ev.tip)


func beam() -> void:
	super()
	cue("prism_ray", ev.tip)


func wall() -> void:
	var mid := spot_ahead()
	if not mid.is_finite():
		return
	for foot: Vector3 in row(int(cfg.wall_n), spec.radius_m):
		if sees(mid + UP * 0.29, foot + UP * 0.29):
			posts.append(foot)
	lasting = not posts.is_empty()
	cue("wall_rise", mid)


func nova() -> void:
	var at := source.torso.global_position
	var radius := maxf(float(cfg.nova_m), spec.radius_m)
	for target: Array in near(at, radius):
		_touch(target[0], at, target[2])
	lights.append({"at": at, "vel": Vector3.ZERO, "until": age + 0.46, "nova": radius})
	cue("prism_split", at)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, spec.radius_m)
		cue("rune_carve", at)


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(at + UP * 0.1, at + UP * float(cfg.hover_m)):
		sun = at + UP * float(cfg.hover_m)
		lasting = true
		cue("charge_hum_rise", sun)


func imbue() -> void:
	if _lift(source, flat_aim(), 1.0):
		set_coat(_answer)
		cue("charge_hum_rise", source.torso.global_position)


func _answer(h: HitEvent, p: VoxelPart) -> void:
	if not retired and coat > 0.0 and is_instance_valid(p):
		# No automatic second strike. The drifting caster sheds light.
		splash(p.global_position, -h.velocity.normalized(), 13, 1.95, 0.047, Art.GLINT, 0.66)
		note("shed", p)


# The optical sweep shares Burning Glass's mirror, banner, ice and pane
# contacts. Wood and cloth stop a mote ray without leaving a burning seed.
func board(_b: Breakable, at: Vector3, _d: Vector3, _k: float) -> void:
	home.scar.mark(at, 0.09, "char")
	note("cover", at)


func banner(_cloth: Dictionary, at: Vector3, _d: Vector3, _k: float) -> void:
	splash(at, UP, 8, 0.85, 0.034, Art.GLINT, 0.33)
	note("cover", at)


func _touch(f: Fighter, from: Vector3, p: VoxelPart = null) -> void:
	if struck.has(f.get_instance_id()) or DuelDodge.passing(f):
		return
	var at := skin_at(f, from)
	if not sees(from, at):
		return
	if p == null:
		p = brushes(f, at, 0.47) if f is Creature else f.torso
	trace(from, at, 0.72)
	focus(f, p, at, from.direction_to(at), 1.0)


func focus(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float, _hat_cell := -1) -> void:
	if f == source or not home.can_hit(f) or DuelDodge.passing(f) or not is_instance_valid(p) or p.missing or p.severed:
		return
	if d.is_zero_approx():
		d = flat_aim()
	if spec.form in ["bolt", "beam", "burst"] and warded(f, d, at, "light"):
		return
	if struck.has(f.get_instance_id()):
		# The next illuminated sample can steer this same body. It cannot
		# renew the control clock, cut another pit or lift him a second time.
		if spec.form == "beam":
			for m: Dictionary in motes:
				if m.f == f:
					m.dir = d
					m.ray_until = age + float(cfg.beam_hold_s)
		return
	var h := blow(f, p, at, d, budget * float(cfg.hit_k) * k, "light", "burn", float(cfg.heat) * k)
	if h == null:
		return
	Contacts.light(self, at - d.normalized() * Contacts.BEAM_M, at, f)
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	var scale := clampf(sqrt(k * spec.power), 0.43, 1.0)
	eats(h, float(cfg.groove_m) * scale)
	var flat := d.slide(UP).normalized()
	if flat.is_zero_approx():
		flat = flat_aim()
	_lift(f, d, scale)
	var dv := float(cfg.recoil_mps) * scale / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(f, (flat + UP * 0.19).normalized(), dv, Art.dust(), "light")
	note("pit", h.point)


func _lift(f: Fighter, d: Vector3, scale: float) -> bool:
	if not home.can_hit(f) or Knockback.guarded(f):
		return false
	var yield_k := float(home.room.yields(f))
	var seconds := float(cfg.hang_s) * Tuning.f("combo.payload_share") * float(home.room.dazes(f))
	if self.get_meta(&"rolled_receipt","")=="chaos+levitation":
		seconds *= preload("res://scripts/duel/pairs/wing_weight.gd").factor(self,f)
		if seconds<=0.0:
			return false
	var pos := f.torso.global_position
	var above := f.head.global_position if is_instance_valid(f.head) and not f.head.severed else pos
	if yield_k <= 0.0 or not sees(above, above + UP * (0.22 + float(cfg.lift_m))) or not RuneTrap.claim_control(f, seconds):
		return false
	var beam_s := float(cfg.beam_hold_s) if spec.form == "beam" else 0.42
	motes.append({"f": f, "born": age, "ends": age + seconds, "at": pos, "start": pos, "scale": scale * yield_k,
		"dir": d, "ray_until": age + beam_s, "force": Vector3.ZERO, "vel": Vector3.ZERO,
		"from": [], "last": Vector3.ZERO, "shade": false, "sample": -1.0})
	note("lifted", f)
	cue("snow_glint", pos)
	return true


func _cross() -> void:
	for f: Fighter in others():
		if struck.has(f.get_instance_id()):
			continue
		if sun.is_finite():
			if flat_gap(f, sun) <= float(cfg.rise_m) and absf(f.torso.global_position.y - sun.y) < float(cfg.rise_m):
				_touch(f, sun)
			continue
		for foot: Vector3 in posts:
			if flat_gap(f, foot) <= float(cfg.wall_m) and absf(f.torso.global_position.y - foot.y) <= float(cfg.wall_height_m):
				_touch(f, foot + UP * 1.23)
				break


func work(dt: float) -> void:
	if retired:
		return
	rays = rays.filter(func(row): return age - float(row.born) < float(cfg.ray_s))
	dark = dark.filter(func(row): return age < float(row.ends))
	# Like charges in the three flying sparks, each pair of lights
	# separates equally before either is advanced this step.
	for i in lights.size():
		for j in range(i + 1, lights.size()):
			var apart: Vector3 = lights[i].at - lights[j].at
			if apart.length() < 1.1 and sees(lights[i].at, lights[j].at):
				var dv := apart.normalized() * dt * float(cfg.accel_mps2) * (1.1 - apart.length())
				lights[i].vel += dv
				lights[j].vel -= dv
	for point: Dictionary in lights.duplicate():
		var to: Vector3 = point.at + point.vel * dt
		if age >= float(point.until) or not sees(point.at, to):
			lights.erase(point)
		else:
			point.at = to
	if age >= spec.duration_s:
		posts.clear()
		sun = Vector3.INF
	var line := stream(dt)
	if not line.is_empty() and age >= _sample:
		_sample = age + float(cfg.sample_s)
		Needle.fire(self, line.from, line.dir, float(cfg.beam_m), 1.0)
	var stepper := sprung()
	if stepper != null:
		var from: Vector3 = trap.at + UP * 0.17
		if sees(from, skin_at(stepper, from)):
			trap.clear()
			_touch(stepper, from)
	if (sun.is_finite() or not posts.is_empty()) and age >= _check:
		_check = age + float(cfg.check_s)
		_cross()
	for m: Dictionary in motes.duplicate():
		if not Drift.step(self, m, dt):
			_down(m)


func _down(m: Dictionary) -> void:
	motes.erase(m)
	if is_instance_valid(m.f) and m.f == source:
		coat = 0.0
	note("land", m.at)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired or school != "gravity":
		return
	for m: Dictionary in motes.duplicate():
		if not is_instance_valid(m.f) or not home.can_hit(m.f):
			continue
		var p := brushes(m.f, at, r)
		if p != null and sees(at, p.global_position):
			_down(m)
			splash(at, Vector3.DOWN, 11, 2.04, 0.05, Art.GLINT, 0.65)
			note("gravity", at)


func shade(at: Vector3, r: float) -> void:
	dark.append({"at": at, "r": r, "ends": age + float(cfg.haze_s)})
	for m: Dictionary in motes:
		m.sample = -1.0
	note("shade", at)


func shine_on(c: Node, m: Dictionary) -> void:
	Drift.field(self, c, m)


func hazard(at: Vector3) -> Vector3:
	if sun.is_finite() and near_flat(sun, at, float(cfg.rise_m)):
		return sun.slide(UP)
	for post: Vector3 in posts:
		if near_flat(post, at, float(cfg.wall_m)):
			return post
	return Vector3.INF


func retire() -> void:
	super()
	coat = 0.0
	held = -1.0
	trap.clear()
	motes.clear()
	posts.clear()
	rays.clear()
	lights.clear()
	dark.clear()
	sun = Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	var out := []
	if sun.is_finite():
		out.append({"at": sun, "c": Art.WHITE, "e": 3.0, "r": 3.9})
	for m: Dictionary in motes:
		if out.size() == 3:
			break
		out.append({"at": m.at, "c": Art.LILAC, "e": 1.29, "r": 1.75})
	return out
