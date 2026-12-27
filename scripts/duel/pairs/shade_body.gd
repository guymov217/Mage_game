extends "res://scripts/duel/pairs/pair_forms.gd"
## Contact rules shared by two wet shadows. The zone itself is always
## attached to the floor. A Ward contact never seeds either ground effect.
var ray := {}
var posts := []
var rise := Vector3.INF
var _due := 0.0
var _answer := {}


func start() -> void:
	lasting = true
	super()


func busy() -> bool:
	return not posts.is_empty() or rise.is_finite() or not _answer.is_empty()


func targetable(f: Fighter) -> bool:
	return is_instance_valid(f) and f != source and home.can_hit(f) and f.alive and not DuelDodge.passing(f) \
		and (f is Creature or not friend(f)) and not struck.has(f.get_instance_id()) and not blocked.has(f.get_instance_id())


func launch(at: Vector3, way: Vector3, k: float, draw: Callable) -> void:
	var p := throw_body(spec.subject, k * budget, _arrived.bind(k), draw, at, way, float(cfg.strike_mps))
	if p == null:
		return
	p.hits = p.bounces + 1
	p.can_sever = false
	p.g = 0.0
	if spec.form == "burst":
		p.set_meta(&"ice_orbit_share", k)


func _arrived(p: SolidPieces.Piece, hit: Dictionary, k: float) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	if hit.get("fighter") != null:
		touch_body(hit.fighter, hit.part, hit.at, hit.dir, k)
	else:
		on_ground(hit.at, k)
		note("cover", hit.at)


func touch_body(_f: Fighter, _part: VoxelPart, _at: Vector3, _way: Vector3, _k: float) -> void: pass
func on_ground(_at: Vector3, _k: float) -> void: pass
func stream_path(_line: Dictionary) -> void: pass
func stepped(_f: Fighter, _at: Vector3) -> void: pass
func answer(_f: Fighter, _p: VoxelPart, _from: Vector3) -> void: pass


func rune() -> void:
	var a := spot_ahead()
	if a.is_finite():
		set_trap(a, float(cfg.rune_m))
		cue("orb_seat", a)


func imbue() -> void:
	set_coat(_snag)


func _snag(h: HitEvent, part: VoxelPart) -> void:
	if retired or not is_instance_valid(part) or coat <= 0.0:
		return
	coat = 0.0
	_answer = coat_hit(h, part.global_position)
	note("shed", part)


func work(dt: float) -> void:
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.ward_hit and not told.has("ward"):
			note("ward")
	if not _answer.is_empty():
		var reach := float(cfg.reach_m)
		var origin: Vector3 = _answer.at
		for f: Fighter in others():
			if not targetable(f) or not coat_from(f, _answer):
				continue
			var p := brushes(f, origin, reach)
			if p != null and sees(origin, p.global_position):
				answer(f, p, origin)
				break
		_answer.clear()
	if not trap.is_empty():
		var who := sprung(true)
		if who != null and targetable(who) and sees(trap.at + UP * 0.15, skin_at(who, trap.at)):
			var at: Vector3 = trap.at
			trap.clear()
			stepped(who, at)
	ray = stream(dt)
	if not ray.is_empty() and age >= _due:
		_due = age + float(cfg.beat_s)
		stream_path(ray)
	if age >= spec.duration_s:
		posts.clear()


func retire() -> void:
	super()
	held = -1.0
	coat = 0.0
	_answer.clear()
	trap.clear()
	ray.clear()
	posts.clear()
	rise = Vector3.INF
	if ice != null:
		ice.pours.clear()
		ice.let_go()
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE
