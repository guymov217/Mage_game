extends "res://scripts/duel/pairs/pair_forms.gd"
## Shared optical contacts. Flame, spray and wind supply different
## matter and maintain their own reveal conditions after the flash.
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const Flash := preload("res://scripts/duel/pairs/glare_flash.gd")
const Art := preload("res://scripts/duel/pairs/glare_art.gd")
var waves := []
var screens := []
var lit := {}
var dark := []
var jet := {}
var reply := {}
var arc_mult := 1.0
var _next := 0.0
var _beam_tick := 0.0
var _muted := -1.0
var _seen := {}


func start() -> void:
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks":Art.palette(spec.subject),"sparks":[Art.SUN,Art.WHITE],"light":Art.SUN,"n":13}


func eligible(f: Fighter) -> bool:
	return is_instance_valid(f) and f != source and home.can_hit(f) and (f is Creature or not friend(f)) \
		and not blocked.has(f.get_instance_id()) and not DuelDodge.passing(f)


func contact(f: Fighter, part: VoxelPart, at: Vector3, dir: Vector3, k := 1.0) -> bool:
	if not eligible(f) or not is_instance_valid(part) or part.severed or part.missing or struck.has(f.get_instance_id()):
		return false
	var d := flat_aim() if dir.is_zero_approx() else dir.normalized()
	if warded(f, d, at, spec.subject):
		return false
	var h := blow(f, part, at, d, budget * float(cfg.hit_k) * k, spec.subject)
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * sqrt(k))
	var way := d.slide(UP).normalized()
	var speed := float(cfg.push_mps) * clampf(sqrt(k * spec.power), 0.72, 1.03) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(f, flat_aim() if way.is_zero_approx() else way, speed, Art.mark(spec.subject), spec.subject)
	on_body(f, part, h.point)
	return true


func on_body(_f: Fighter, _part: VoxelPart, _at: Vector3) -> void:
	pass


func in_shade(at: Vector3) -> bool:
	for e: Dictionary in dark:
		if at.distance_to(e.at) <= float(e.r):
			return true
	for q: Node in home._alive():
		if q != self and not q.retired and q.spec.subject == "shadow" and q.obscures(at, at + UP * 0.06):
			return true
	return false


func shine(at: Vector3, r: float) -> void:
	if age < _muted or in_shade(at):
		return
	var secs := float(cfg.flash_s) * Tuning.f("combo.payload_share") * clampf(spec.power, 0.72, 1.12)
	Flash.flash(self, at, r, secs, arc_mult)
	waves.append({"at":at,"r":r,"born":age})
	for c: Node in home._alive():
		if c != self and not c.retired and ("illusion" in [c.spec.subject, c.spec.payload]):
			c.felt("light", at, r, 0.0, ev.tip)
	cue("snow_glint", at)
	note("spark", at)


func keep(f: Fighter, span: float) -> void:
	if not is_instance_valid(f) or not is_instance_valid(f.torso):
		return
	var id := f.get_instance_id()
	if not lit.has(id):
		lit[id] = {"f":f, "born":age, "end":age + span, "view":null}
		Reveal.mark(self, f)
		note("revealed", f)
	else:
		lit[id].end = maxf(float(lit[id].end), age + span)


func hide_mark(id: int) -> void:
	if not lit.has(id):
		return
	var e: Dictionary = lit[id]
	if is_instance_valid(e.f):
		Reveal.clear(self, e.f)
	if is_instance_valid(e.view):
		e.view.queue_free()
	lit.erase(id)
	note("unlit")


func _update_marks() -> void:
	for id: int in lit.keys():
		var f: Variant = lit[id].f
		if not is_instance_valid(f) or not f.alive or age >= float(lit[id].end):
			hide_mark(id)


func bolt() -> void:
	var p := throw_body(spec.subject, budget, _land, Art.flare if spec.subject == "fire" else Art.jet, ev.tip, ev.aim_dir, float(cfg.bolt_mps))
	if p != null:
		p.can_sever = false
		p.hits = p.bounces + 1
	cue("wildfire_catch" if spec.subject == "fire" else "snow_wind", ev.tip)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	if hit.get("fighter") != null:
		contact(hit.fighter, hit.part, hit.at, hit.dir)
	var at: Vector3 = hit.at + hit.normal * 0.14
	if not p.has_meta(&"glare_deflected"):
		shine(at, float(cfg.flash_m))
		leave(at, at, "bolt")


func deflect(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or p.pos.distance_to(at) > r + p.radius or p.has_meta(&"glare_deflected"):
			continue
		var side := p.vel.normalized().cross(UP)
		var sign_ := -1.0 if side.dot(p.pos - at) < 0.0 else 1.0
		p.set_meta(&"glare_deflected", true)
		p.vel = (p.vel.normalized() + side * sign_ * 0.63).normalized() * p.vel.length() * 0.72
		note("deflected", p.pos)


func leave(_a: Vector3, _b: Vector3, _kind: String) -> void:
	pass


func _area(a: Vector3, r: float, fan: bool) -> void:
	for item: Array in near(a, r):
		var p: VoxelPart = item[2]
		var d := a.direction_to(p.global_position)
		if fan and d.slide(UP).dot(flat_aim()) < cos(deg_to_rad(float(cfg.burst_deg))):
			continue
		contact(item[0], p, p.global_position, d)
	shine(a + flat_aim() * (r * 0.4 if fan else 0.0), r * (0.75 if fan else 1.0))
	leave(a, a + flat_aim() * r if fan else a, "burst" if fan else "nova")


func burst() -> void:
	_area(source.torso.global_position, float(cfg.burst_m), true)


func nova() -> void:
	_area(source.torso.global_position, float(cfg.nova_m), false)


func wall() -> void:
	var row_ := row(int(cfg.wall_n), float(cfg.wall_half))
	if row_.is_empty():
		return
	var a: Vector3 = row_[0] + UP * 0.78
	var b: Vector3 = row_[-1] + UP * 0.78
	screens.append({"a":a, "b":b, "r":float(cfg.gate_m), "kind":"wall", "born":age, "end":age + float(cfg.span_s), "fired":false})
	leave(a, b, "wall")


func raise() -> void:
	var p := spot_ahead()
	if p.is_finite():
		var a := p + UP * 0.91
		screens.append({"a":a, "b":a, "r":float(cfg.pillar_m), "kind":"raise", "born":age, "end":age + float(cfg.span_s), "fired":false})
		leave(a, a, "raise")


func rune() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		set_trap(foot, float(cfg.rune_m))
		cue("rune_carve", foot)


func imbue() -> void:
	set_coat(_shed)
	cue("snow_glint", ev.tip)


func _shed(h: HitEvent, _p: VoxelPart) -> void:
	coat = 0.0
	reply = coat_hit(h, source.torso.global_position)
	note("shed")


func _coat() -> void:
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		reply = coat_grab(source.grabbed_by, source.torso.global_position)
		if not reply.is_empty():
			coat = 0.0
			note("shed")
	if reply.is_empty():
		return
	var a: Vector3 = reply.at
	for item: Array in near(a, float(cfg.coat_m)):
		var f: Fighter = item[0]
		if coat_from(f, reply):
			var p: VoxelPart = item[2]
			contact(f, p, p.global_position, a.direction_to(p.global_position))
			break
	shine(a, float(cfg.coat_m))
	leave(a, a, "imbue")
	reply.clear()


func _ray(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or age < _beam_tick:
		return
	_beam_tick = age + float(cfg.beam_tick)
	if (spec.subject=="light" or spec.payload=="light") and not in_shade(jet.to) and preload("res://scripts/duel/pairs/ruby_socket.gd").redirect(self,jet.from,jet.to,1.0):
		return
	if jet.hit.get("fighter") != null:
		contact(jet.hit.fighter, jet.hit.part, jet.to, jet.dir)
	if not _seen.has("ray"):
		_seen.ray = true
		shine(jet.to, float(cfg.flash_m))
	leave(jet.from, jet.to, "beam")


func _panel(e: Dictionary) -> void:
	if age - float(e.born) < float(cfg.arm_s):
		return
	for f: Fighter in others():
		var a: Vector3 = e.a
		if e.a != e.b:
			a = Geometry3D.get_closest_point_to_segment(f.torso.global_position, e.a, e.b)
		var p := brushes(f, a, float(e.r)) if f is Creature else f.torso
		if p == null or (not f is Creature and a.distance_to(p.global_position) > float(e.r) + 0.25):
			continue
		if sees(a, p.global_position):
			contact(f, p, p.global_position, a.direction_to(p.global_position))
	# Resolve the first crossing before flashing. A covered target is
	# already in blocked when the light checks for a visible face.
	if not e.fired:
		e.fired = true
		shine((e.a + e.b) * 0.5, maxf(float(e.r), float(cfg.flash_m)))


func shade(at: Vector3, r: float) -> void:
	dark.append({"at":at,"r":r + 0.38,"end":age + float(cfg.dull_s)})
	if dark.size() > 16:
		dark.pop_front()
	if at.distance_to(ev.tip) <= r:
		_muted = age + float(cfg.dull_s)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius:
			p.set_meta(&"glare_deflected", true)
	waves = waves.filter(func(q): return at.distance_to(q.at) > r)
	note("dim", at)


func work(dt: float) -> void:
	if retired:
		return
	waves = waves.filter(func(q): return age - float(q.born) < 0.37)
	dark = dark.filter(func(q): return age < q.end)
	screens = screens.filter(func(q): return age < q.end)
	if held >= 0.0:
		_ray(dt)
	if not trap.is_empty():
		var f := sprung(true)
		if f != null:
			var a: Vector3 = trap.at + UP * 0.73
			trap.clear()
			var p := brushes(f, a, float(cfg.rune_m) + 0.52)
			if p != null and sees(a, p.global_position):
				contact(f, p, p.global_position, UP)
			shine(a, float(cfg.flash_m))
			leave(a, a, "rune")
	if coat > 0.0 or not reply.is_empty():
		_coat()
	if age >= _next:
		_next = age + float(cfg.scan_s)
		for e: Dictionary in screens:
			_panel(e)
		scan()
		_update_marks()


func scan() -> void:
	pass


func busy() -> bool:
	return not lit.is_empty() or not waves.is_empty() or not screens.is_empty() or not reply.is_empty()


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for e: Dictionary in screens:
		var p: Vector3 = e.a if e.a == e.b else Geometry3D.get_closest_point_to_segment(at, e.a, e.b)
		if near_flat(p, at, float(e.r)):
			return p
	return Vector3.INF


func retire() -> void:
	super()
	for id: int in lit.keys():
		hide_mark(id)
	screens.clear()
	waves.clear()
	trap.clear()
	jet.clear()
	reply.clear()
	held = -1.0
	coat = 0.0


func _exit_tree() -> void:
	for e: Dictionary in lit.values():
		if is_instance_valid(e.f):
			Reveal.clear(self, e.f)
	super()


func paint(out: Array) -> void:
	Art.paint(self, out)
