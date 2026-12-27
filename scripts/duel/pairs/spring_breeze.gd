extends "res://scripts/duel/pairs/seed_bed.gd"
## A moving warm front. The pressure is for the adversary, the single
## fresh stitch for friends, and the sap for the actual timber it passes.
const Wind := preload("res://scripts/duel/pairs/gale.gd")
const Wood := preload("res://scripts/duel/pairs/spring_wood.gd")
const Art := preload("res://scripts/duel/pairs/spring_breeze_art.gd")
var wind: Wind
var wood := Wood.new()
var hedges := []
var buds := []
var healed := {}
var refresh_at := 0.0
var coat_dirty := false
var rune_ready := {}
var answers := {}


func start() -> void:
	wind = Wind.new(self, float(cfg.front_mps))
	super()


func release_look() -> Dictionary:
	return {"chunks":Art.BUDS, "sparks":[Art.SILK, Art.GOLD], "light":Art.SILK, "n":12}


func _gust(at: Vector3, way: Vector3, half: float, length: float) -> void:
	var g := wind.blow(at, way, half, length, float(cfg.front_s))
	g.aimed = true
	if g.n == 1:
		cue("snow_wind", at)


func bolt() -> void:
	_gust(ev.tip, ev.aim_dir, float(cfg.half_deg), float(cfg.range_m))


func burst() -> void:
	_gust(ev.tip, ev.aim_dir, float(cfg.burst_deg), float(cfg.burst_m))


func nova() -> void:
	_gust(source.torso.global_position, flat_aim(), 180.0, float(cfg.nova_m))


func wall() -> void:
	lasting = true
	hedges = row(int(cfg.wall_n), float(cfg.wall_half_m))
	scan_at = float(cfg.arm_s)


func raise() -> void:
	lasting = true
	var foot := spot_ahead()
	if foot.is_finite():
		hedges.append(foot)
		scan_at = float(cfg.arm_s)
		cue("root_creep", foot)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, float(cfg.rune_m))
		cue("rune_carve", at)


func imbue() -> void:
	lasting = true
	set_coat(_answer)
	_heal(source)


func _answer(h: HitEvent, _part: VoxelPart) -> void:
	coat_dirty = true
	answers = coat_hit(h, source.torso.global_position)
	coat = 0.0
	note("shed")


func _coat() -> void:
	if not coat_dirty:
		return
	coat_dirty = false
	_heal(source)
	var a: Vector3 = answers.at
	# A short exhale in the direction of a real assailant. The stitch
	# on the owner has its own one-cut budget, even across this blow.
	for item: Array in near(a, float(cfg.nova_m)):
		if coat_from(item[0], answers) and not Suture.friendly(self, item[0]):
			_gust(a, a.direction_to((item[2] as VoxelPart).global_position), 29.0, float(cfg.nova_m))
			break
	answers = {}


func _heal(f: Fighter) -> void:
	if not Suture.friendly(self, f) or healed.has(f.get_instance_id()) or not Suture.has_wound(f):
		return
	var latest: VoxelPart
	var rank := -1
	for p: VoxelPart in Suture.wounds(f):
		var serial := int(p.get_meta(&"life_cut_order", 0))
		if serial > rank and not SpellHits.cauterized(p):
			rank = serial
			latest = p
	if latest == null or spec.power * Tuning.f("combo.payload_share") <= 0.0 or not Suture.close(latest):
		return
	healed[f.get_instance_id()] = true
	note("sealed", latest)
	greened(latest.global_position, "stitch")
	cue("root_creep", latest.global_position)


func _touch(f: Fighter, p: VoxelPart, dir: Vector3) -> void:
	if not eligible(f) or not is_instance_valid(p):
		return
	if Suture.friendly(self, f):
		_heal(f)
	elif impact(f, p, p.global_position, dir, Art.mark(), false):
		splash(p.global_position, UP, 7, 1.8, 0.052, Art.BUDS, 0.51)


func _fronts() -> void:
	var bodies := others()
	for g: Dictionary in wind.gusts:
		for f: Fighter in bodies:
			var id := f.get_instance_id()
			if g.met.has(id) or struck.has(id) or healed.has(id) or not eligible(f):
				continue
			for at: Vector3 in meets_at(f, g.from, g.dir, float(g.far)):
				var cell := wind.at(g, at)
				if float(cell[0]) <= 0.0 or not sees(g.from, at):
					continue
				var p := brushes(f, at, 0.45) if f is Creature else f.torso
				_touch(f, p, cell[1])
				g.met[id] = true
				break


func _standing() -> void:
	var reach := float(cfg.raise_m if spec.form == "raise" else cfg.gate_m)
	for base: Vector3 in hedges:
		var at := base + UP * 0.89
		for item: Array in near(at, reach):
			var p: VoxelPart = item[2]
			var dir := at.direction_to(p.global_position).slide(UP).normalized()
			if spec.form == "wall":
				dir = flat_aim() if dir.dot(flat_aim()) >= 0.0 else -flat_aim()
			else:
				dir = (dir + dir.cross(UP) * 0.49).normalized()
			_touch(item[0], p, dir)
	if trap.is_empty() or age < float(trap.arm):
		return
	# The first ally spends the stitch. A rival can take a single
	# pressure hit without consuming a friend's waiting heal.
	var in_patch := {}
	for f: Fighter in others():
		if f.in_air() or not on_bed(f, trap.at, float(trap.r)):
			continue
		var id := f.get_instance_id()
		in_patch[id] = true
		if not rune_ready.has(id) or struck.has(id):
			continue
		_touch(f, leg(f), flat_aim())
		note("sprung", f)
		if Suture.friendly(self, f):
			trap = {}
			break
	rune_ready = in_patch


func greened(at: Vector3, why: String) -> void:
	if buds.size() < 24:
		buds.append({"at":at, "start":age, "cut":why == "stitch"})
		splash(at + UP * 0.04, UP, 5, 1.35, 0.055, Art.BUDS, 0.43)
	note(why, at)


## Plants are checked at the crown projected down to the planted point.
## Reach the bark from its near face without looking through the trunk.
func over_plant(at: Vector3, width: float) -> bool:
	if age >= float(cfg.arm_s):
		for base: Vector3 in hedges:
			var r := float(cfg.raise_m if spec.form == "raise" else cfg.gate_m)
			var d := (at - base).slide(UP)
			if d.length() <= r + width * 0.5 and absf(base.y - at.y) < 2.6:
				if sees(base + UP * 0.77, at + UP * 0.42 - d.normalized() * width * 0.58):
					return true
	for g: Dictionary in wind.gusts:
		var a: Vector3 = g.from
		var way: Vector3 = g.dir
		var run := (at - a).slide(UP).length()
		var height := a.y if g.ring else a.y + way.y * run / maxf(0.25, way.slide(UP).length())
		if height < at.y - 0.82 or height > at.y + 2.62:
			continue
		var crown := Vector3(at.x, maxf(height, at.y + 0.19), at.z)
		var surface := crown + crown.direction_to(a) * width * 0.61
		if float(wind.at(g, crown)[0]) > 0.0 and sees(a, surface):
			return true
	return false


func work(dt: float) -> void:
	buds = buds.filter(func(q): return age - float(q.start) < 0.76)
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	_coat()
	if held >= 0.0:
		jet = stream(dt)
		if not jet.is_empty() and age >= beat_at:
			beat_at = age + float(cfg.beat_s)
			_gust(jet.from, jet.dir, float(cfg.beam_deg), float(cfg.beam_m))
	if age > minf(spec.duration_s, float(cfg.hedge_s)):
		hedges.clear()
	if (not hedges.is_empty() or not trap.is_empty()) and age >= scan_at:
		scan_at = age + float(cfg.scan_s)
		_standing()
	if not wind.gusts.is_empty():
		wind.step(dt)
		_fronts()
	if age >= refresh_at and (not hedges.is_empty() or not wind.gusts.is_empty()):
		refresh_at = age + float(cfg.refresh_s)
		wood.pass_over(self)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "fire":
		wood.scorch(at, r)
		buds = buds.filter(func(q): return at.distance_to(q.at) > r)
	if school != "earth":
		return
	for g: Dictionary in wind.gusts.duplicate():
		if float(wind.at(g, at)[0]) > 0.0 or at.distance_to(g.from) < r:
			wind.gusts.erase(g)
			beat_at = age + float(cfg.beat_s)
			note("blocked_front")
	hedges = hedges.filter(func(p): return at.distance_to(Geometry3D.get_closest_point_to_segment(at, p, p + UP * 1.7)) > r)
	if not trap.is_empty() and near_flat(trap.at, at, r):
		trap = {}


func retire() -> void:
	super()
	hedges.clear()
	wind.gusts.clear()
	coat_dirty = false
	answers = {}


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for base: Vector3 in hedges:
		if near_flat(base, at, float(cfg.raise_m if spec.form == "raise" else cfg.gate_m)):
			return base
	return Vector3.INF


func busy() -> bool:
	return coat_dirty or not (wind.gusts.is_empty() and hedges.is_empty() and buds.is_empty())


func paint(out: Array) -> void:
	Art.draw(self, out)


func glows() -> Array:
	var lights := []
	for q: Dictionary in buds.slice(0, 2):
		lights.append({"at":q.at + UP * 0.37, "c":Art.TIP, "e":0.48, "r":1.35})
	return lights
