extends "res://scripts/duel/pairs/razor.gd"
## The first cut borrows the target's weight. Other blades can still
## spend their own shares, but cannot restart or extend the turn.
const Gyro := preload("res://scripts/duel/pairs/top_turn.gd")
const Filigree := preload("res://scripts/duel/pairs/top_art.gd")
var tops := []
var pearls := []
var _tried := {}
var _reply := {}
var _weighted := false


func release_look() -> Dictionary:
	return {"chunks": [Filigree.BRASS, Art.GOLD], "sparks": [Art.HOT, Filigree.LILAC], "light": Filigree.LILAC, "n": 12}


func busy() -> bool:
	return super() or not tops.is_empty() or not pearls.is_empty() or not _reply.is_empty()


func _flash() -> Dictionary:
	return {"kind": "plaster", "colors": [Art.GOLD, Filigree.LILAC], "cold": [Filigree.BRASS, Filigree.MAUVE],
		"emit": 1.4, "fill": 0.06, "size": 0.04, "climb_s": 0.11, "burn_s": 0.18, "linger_s": 0.29, "top": 0.65}


func _impact_colors() -> Array:
	return [Filigree.LILAC, Art.GOLD]


func _drawing() -> Callable:
	return Filigree.flying


func _meets(p: SolidPieces.Piece, hit: Dictionary, k: float, turn: float) -> void:
	_weighted = p.has_meta(&"blunted") or p.has_meta(&"weight")
	super(p, hit, k, turn)
	_weighted = false


func _slice(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float, turn := 0.0) -> void:
	if retired or not is_instance_valid(f) or DuelDodge.passing(f) or (not f is Creature and friend(f)):
		return
	super(f, p, at, way, k, turn)


func strike(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, J: float, school: String, kind := "cut", heat := 0.0) -> HitEvent:
	var h := super(f, part, at, way, J, school, kind, heat)
	var id := f.get_instance_id()
	if h == null or _tried.has(id) or _weighted or retired:
		return h
	_tried[id] = true
	Gyro.start(self, f, part, h.point, way)
	return h


# A coat responds on the next physics step, outside the incoming
# HitQueue drain. It only reaches a nearby attacker on a clear line.
func _snag(h: HitEvent, sleeve: VoxelPart) -> void:
	if retired or coat <= 0.0 or not is_instance_valid(sleeve):
		return
	coat = 0.0
	_reply = {"slot": h.caster_id, "at": sleeve.global_position}
	note("burst_coat", sleeve.global_position)
	splash(sleeve.global_position, -h.velocity.normalized(), 12, 2.9, 0.045, _impact_colors(), 1.27)


func _answer() -> void:
	var sender := _reply
	_reply = {}
	if not is_instance_valid(source) or not source.alive:
		return
	var at: Vector3 = sender.at
	for f: Fighter in others():
		if (not f is Creature and f.slot != sender.slot) or DuelDodge.passing(f):
			continue
		var p := brushes(f, at, float(cfg.reach_m)) if f is Creature else Lips.hand(f, at)
		if p != null and at.distance_to(p.global_position) <= float(cfg.reach_m) and sees(at, p.global_position):
			_slice(f, p, p.global_position, at.direction_to(p.global_position), 1.0)
			note("caught", p.part_name)
			return


func work(dt: float) -> void:
	if retired:
		_reply.clear()
		coat = 0.0
		held = -1.0
	if not _reply.is_empty():
		_answer()
	super(dt)
	for s: Dictionary in tops.duplicate():
		if retired or not Gyro.step(self, s, dt):
			_end(s)
	for bead: Dictionary in pearls.duplicate():
		if age >= float(bead.end):
			pearls.erase(bead)


func _end(s: Dictionary) -> void:
	Gyro.release(s)
	tops.erase(s)
	# On early contact the whole necklace falls where it hung.
	for bead: Dictionary in pearls:
		if bead.id == s.id:
			bead.fall = minf(float(bead.fall), age)
			bead.end = minf(float(bead.end), age + 0.31)
	note("land", s.at)


func felt(school: String, at: Vector3, r: float, energy: float, away: Vector3) -> void:
	super(school, at, r, energy, away)
	if school != "gravity":
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius:
			p.set_meta(&"weight", true)
			note("weighted", at)
	for s: Dictionary in tops.duplicate():
		if (s.at as Vector3).distance_to(at) <= r or (is_instance_valid(s.f) and brushes(s.f, at, r) != null):
			note("grounded", at)
			_end(s)


func paint(out: Array) -> void:
	Filigree.paint(self, out)


func glows() -> Array:
	return Filigree.glows(self)
