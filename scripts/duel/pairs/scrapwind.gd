extends "res://scripts/duel/pairs/pair_forms.gd"
## The gust can bruise bare skin. Only a surviving metal plate attracts
## real loose iron. No invisible weight, fabricated ammo or wand seizure.
const Air := preload("res://scripts/duel/pairs/gale.gd")
const Plate := preload("res://scripts/duel/pairs/weld_joint.gd")
const Scrap := preload("res://scripts/duel/pairs/scrapwind_load.gd")
const Art := preload("res://scripts/duel/pairs/scrapwind_art.gd")
var wind: Air
var marks := []
var posts := []
var jet := {}
var _next := 0.0
var _pending := false
var _reply := Vector3.INF
var count := 0


func start() -> void:
	lasting = true
	wind = Air.new(self, float(cfg.strike_mps))
	wind.on_body = _front
	super()


func release_look() -> Dictionary:
	return {"chunks": Art.STEEL, "sparks": [Art.EDGE], "light": Art.BLUE, "n": 12}


func bolt() -> void:
	wind.blow(ev.tip, ev.aim_dir, float(cfg.bolt_deg), float(cfg.bolt_m), float(cfg.wind_s))
	cue("snow_wind", ev.tip)


func burst() -> void:
	wind.blow(ev.tip, ev.aim_dir, float(cfg.fan_deg), float(cfg.burst_m), float(cfg.wind_s))
	cue("snow_wind", ev.tip)


func nova() -> void:
	wind.blow(source.torso.global_position, flat_aim(), 180.0, float(cfg.nova_m), float(cfg.wind_s))
	cue("snow_wind", ev.tip)


func wall() -> void:
	_pending = true


func raise() -> void:
	_pending = true


func beam() -> void:
	super()
	cue("snow_wind", ev.tip)


func rune() -> void:
	var foot := spot_ahead()
	if foot.is_finite() and sees(ev.tip, foot + UP * 0.22):
		set_trap(foot, float(cfg.rune_m))
		cue("rune_carve", foot)


func imbue() -> void:
	set_coat(_shed)
	_strip(source)
	cue("snow_wind", ev.tip)


func _shed(_h: HitEvent, p: VoxelPart) -> void:
	coat = 0.0
	_reply = p.global_position
	note("shed")


func _strip(f: Fighter) -> void:
	for other: Node in home._alive():
		if other != self and other.has_method(&"shed_scrap"):
			other.shed_scrap(f)


func shed_scrap(f: Fighter) -> void:
	for mark: Dictionary in marks.duplicate():
		if mark.f == f:
			_drop(mark, "shed_plate")


func _front(f: Fighter, dir: Vector3, force: float, _dt: float, g: Dictionary) -> void:
	var at := skin_at(f, g.from)
	var p := brushes(f, at, 2.4) if f is Creature else f.torso
	_blow(f, p, at, dir, force, g.from)


func _blow(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3, k: float, centre: Vector3) -> void:
	if not home.can_hit(f) or not is_instance_valid(p) or p.missing or p.severed or struck.has(f.get_instance_id()) \
			or (not f is Creature and friend(f)) or DuelDodge.passing(f):
		return
	var way := dir.normalized() if not dir.is_zero_approx() else flat_aim()
	if warded(f, way, at, "air"):
		return
	var h := blow(f, p, at, way, budget * float(cfg.hit_k) * k, "air")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	var power := clampf(sqrt(spec.power * k), 0.72, 1.0)
	eats(h, float(cfg.opening_m) * power)
	var along := way.slide(UP).normalized()
	pay_off(f, flat_aim() if along.is_zero_approx() else along, float(cfg.push_mps) * power / maxf(0.1, Tuning.f("knockback.gain_hit")), Art.dust(), "air")
	if spec.form == "wall":
		_strip(f)
	var tile := Plate.worn(f, at, float(cfg.metal_m))
	if tile.is_empty():
		note("bare", f)
		return
	var mark := {"f": f, "tile": tile, "items": [], "from": centre, "dir": way, "end": age + float(cfg.magnet_s),
		"asked": false, "claimed": false, "weight": 0.0}
	marks.append(mark)
	note("magnet", f)
	cue("hand_close", at)
	Scrap.collect(self, mark)


func _drop(mark: Dictionary, why: String) -> void:
	for item: Dictionary in mark.items.duplicate():
		Scrap.release(self, mark, item)
	marks.erase(mark)
	note(why)


func iron_sites(list: Array, ignore: Fighter) -> void:
	for mark: Dictionary in marks:
		if Scrap.live(self, mark) and mark.f != ignore:
			list.append({"at": Scrap.tile_at(mark), "magnet": true, "caster": source})


func spark(at: Vector3, r: float) -> void:
	for mark: Dictionary in marks.duplicate():
		if not Scrap.live(self, mark):
			continue
		var goal := Scrap.tile_at(mark)
		if (at.distance_to(goal) <= r + 0.45 or at.distance_to(mark.f.torso.global_position) <= r + 0.24) and sees(at, goal):
			_drop(mark, "scrambled")
			cue("fuse_spit", goal)


func _unfold() -> void:
	_pending = false
	if spec.form == "raise":
		var foot := spot_ahead()
		if foot.is_finite() and sees(ev.tip, foot + UP):
			posts.append(foot + UP)
	else:
		for foot: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half_m)):
			if sees(ev.tip, foot + UP):
				posts.append(foot + UP)
	cue("snow_wind", ev.tip)


func _scan() -> void:
	if coat > 0.0:
		_strip(source)
	for at: Vector3 in posts:
		for q: Array in near(at, float(cfg.raise_m) if spec.form == "raise" else float(cfg.wall_m)):
			var f: Fighter = q[0]
			var lip := skin_at(f, at)
			var dir := flat_aim() if spec.form == "wall" else (at.direction_to(lip) + UP * 0.64).normalized()
			_blow(f, q[2], lip, dir, 1.0, at)


func work(dt: float) -> void:
	if retired:
		return
	if _pending:
		_unfold()
	if held >= 0.0:
		jet = stream(dt)
		if not jet.is_empty() and is_instance_valid(jet.hit.get("fighter")):
			_blow(jet.hit.fighter, jet.hit.part, jet.to, jet.dir, 1.0, jet.from)
	if not trap.is_empty():
		var f := sprung(true)
		if f != null:
			var at: Vector3 = trap.at + UP * 0.63
			trap.clear()
			wind.blow(at, UP, 180.0, float(cfg.rune_m) + 0.37, float(cfg.wind_s))
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		_shed(null, source.torso)
	if _reply.is_finite():
		wind.blow(_reply, flat_aim(), 180.0, float(cfg.coat_m), float(cfg.wind_s))
		_reply = Vector3.INF
	wind.step(dt)
	if age >= float(cfg.life_s):
		posts.clear()
	if age >= _next:
		_next = age + float(cfg.scan_s)
		_scan()
	for mark: Dictionary in marks.duplicate():
		if age >= float(mark.end) or not Scrap.live(self, mark):
			_drop(mark, "unlatched")
		else:
			Scrap.follow(self, mark, dt)


func busy() -> bool:
	return _pending or _reply.is_finite() or not posts.is_empty() or not marks.is_empty() or not wind.gusts.is_empty()


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for p: Vector3 in posts:
		if near_flat(p, at, float(cfg.raise_m) if spec.form == "raise" else float(cfg.wall_m)):
			return p
	return Vector3.INF


func retire() -> void:
	super()
	for mark: Dictionary in marks.duplicate():
		_drop(mark, "returned")
	posts.clear()
	trap.clear()
	jet.clear()
	wind.gusts.clear()
	_pending = false
	_reply = Vector3.INF
	held = -1.0
	coat = 0.0


func _exit_tree() -> void:
	for mark: Dictionary in marks:
		for item: Dictionary in mark.items.duplicate():
			Scrap.release(self, mark, item)
	super()


func paint(out: Array) -> void:
	Art.paint(self, out)
