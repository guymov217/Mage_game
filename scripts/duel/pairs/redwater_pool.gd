extends "res://scripts/duel/pairs/wet_trace.gd"
## The same measured floor cells as Wet Line, with a second, short-lived
## record of actual sole contacts. A sighting, a trace or an illusion is
## never a source of steps. Airborne travel lays no mark.
var prints: Array = []
var shoes := {}
var arc := {}
var flashed := -INF
var _drying: Array = []
var _charged := {}
var _next := 0.0


const Contacts := preload("res://scripts/duel/pairs/pair_contacts.gd")


func _init(owner: Node3D, speed := 3.4) -> void:
	super(owner, speed)
	cap = int(owner.cfg.cell_cap)
	rise = float(owner.cfg.step_m)
	width = float(owner.cfg.jet_m)


func _blocked(k: Vector2i) -> bool:
	if cast.ice != null and cast.ice.cells.has(k):
		return true
	for s: Dictionary in _drying:
		if s.keys_hit.has(k):
			return true
	return false


func _reach(k: Vector2i) -> void:
	if not _blocked(k):
		super(k)


func splash(foot: Vector3, r: float) -> void:
	if not foot.is_finite() or cells.size() >= cap or _blocked(key_of(foot)):
		return
	pour(foot, r)
	if not cast.told.has("puddle"):
		cast.note("puddle", foot)


func dry(at: Vector3, r: float) -> void:
	var gone := {}
	for k: Vector2i in around(at, r):
		if cast.sees(at + UP * 0.12, place(k) + UP * 0.12):
			gone[k] = true
			cells.erase(k)
			arc.erase(k)
	if not gone.is_empty():
		_drying.append({"keys_hit": gone, "end": cast.age + 0.48})
		cast.note("dried", gone.size())
		cast.cue("steam_hiss", at)


func freeze(at: Vector3, r: float) -> void:
	var patch := network(at, r, float(cast.cfg.chain_m))
	if patch.is_empty():
		return
	if cast.ice == null:
		cast.make_ice(float(cast.cfg.ice_s))
	for k: Vector2i in patch:
		var cell: Dictionary = cells[k]
		cell.t = 0.0
		cast.ice.cells[k] = cell
		cells.erase(k)
		arc.erase(k)
	cast.note("frozen", patch.size())
	cast.cue("ice_grow", at)


## Follow a connected patch from the point the real lightning touched.
## The seat and current belong to the lightning. No periodic damage.
func charge(at: Vector3, r: float, seat: int) -> void:
	var patch := network(at, r, float(cast.cfg.chain_m))
	if patch.is_empty():
		return
	arc = patch
	flashed = cast.age
	cast.note("conducted", arc.size())
	for f: Fighter in cast.Growth.bodies():
		if not cast.home.can_hit(f) or _charged.has(f.get_instance_id()) or not feet_in(f, arc):
			continue
		var p: VoxelPart = cast.leg(f)
		var J := minf(float(cast.left_for(f)), float(cast.budget) * float(cast.cfg.arc_k))
		if not is_instance_valid(p) or J < 0.05:
			continue
		var id := f.get_instance_id()
		_charged[id] = true
		cast._given[id] = float(cast._given.get(id, 0.0)) + J
		var h := HitEvent.new()
		h.caster_id = seat
		h.school = "lightning"
		h.spell_name = cast.spec.name
		h.kind = "burn"
		h.point = p.global_position - UP * p.half_ext.y
		h.velocity = UP * float(cast.cfg.strike_mps)
		h.normal = -UP
		h.mass_kg = J / float(cast.cfg.strike_mps)
		h.charge_e = float(cast.cfg.charge)
		h.can_sever = false
		h.set_meta(&"school_trial", true)
		h.set_meta(&"no_auto_ignite", true)
		h.set_meta(&"bone_safe", true)
		if not cast.home.room.strike(cast, f, h, J) and is_instance_valid(HitQueue.current):
			HitQueue.current.push(h, f, p, J, h.point, -1, UP)
		cast.note("shocked", f)


func advance(dt: float) -> void:
	_drying = _drying.filter(func(s): return float(s.end) > cast.age)
	grow(dt)
	if cast.age - flashed > float(cast.cfg.arc_s):
		arc.clear()
	# Expire footprints on their own clock, even between rain samples.
	while not prints.is_empty() and cast.age - float(prints[0].born) >= float(cast.cfg.print_s):
		prints.pop_front()
	if cast.age < _next:
		return
	_next = cast.age + float(cast.cfg.drip_s)
	for k: Vector2i in cells.keys():
		if float(cells[k].t) >= float(cast.cfg.life_s) or preload("res://scripts/duel/pairs/salt_ground.gd").here(cast, place(k)):
			cells.erase(k)
			arc.erase(k)
	for id: int in shoes.keys():
		if cast.age >= float(shoes[id].until):
			shoes.erase(id)
	if cells.is_empty() and shoes.is_empty():
		return
	for f: Fighter in cast.Growth.bodies():
		if cast.home.can_hit(f):
			_step(f)


func _soles(f: Fighter) -> Array:
	if not f is Creature:
		return RuneTrap.feet_of(f)
	# Sample the two lowest pads of a real beast, not the torso's
	# projection. A bird sailing over the pool has no step to leave.
	var pads := []
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing or p.severed:
			continue
		var foot := p.global_position - UP * p.half_ext.y
		if pads.is_empty() or foot.y < (pads[0] as Vector3).y:
			pads.push_front(foot)
		elif pads.size() < 2 or foot.y < (pads[1] as Vector3).y:
			pads.insert(1, foot)
		if pads.size() > 2:
			pads.pop_back()
	return pads


func _step(f: Fighter) -> void:
	if preload("res://scripts/duel/pairs/salt_ground.gd").boots(cast, f):
		return
	if f.in_air() or DuelDodge.passing(f) or f.state != "stand":
		return
	var id := f.get_instance_id()
	var soles := _soles(f)
	for i in soles.size():
		var foot: Vector3 = soles[i]
		var k := key_of(foot)
		if cells.has(k) and absf(foot.y - float(cells[k].y)) <= float(cast.cfg.foot_m):
			if not shoes.has(id):
				shoes[id] = {"until": 0.0, "last": {}, "place": f.torso.global_position}
				cast.wet_boots(f)
				Contacts.wet(cast, f, foot + UP * 0.035)
				cast.note("tracked", f)
			shoes[id].until = cast.age + float(cast.cfg.track_s)
	if not shoes.has(id):
		return
	var item: Dictionary = shoes[id]
	var at := f.torso.global_position
	var dir := (at - (item.place as Vector3)).slide(UP)
	if dir.length() > 1.65:
		item.last.clear()  # a teleport never paints a connecting line
	item.place = at
	if dir.length_squared() <= 0.000025 and not item.last.is_empty():
		return
	for i in soles.size():
		var foot: Vector3 = soles[i]
		if item.last.has(i) and foot.distance_to(item.last[i]) < float(cast.cfg.stride_m):
			continue
		var floor_at: Vector3 = cast.ground(foot + UP * 0.045, 0.35)
		if not floor_at.is_finite() or absf(floor_at.y - foot.y) > float(cast.cfg.foot_m):
			continue
		var way: Vector3 = dir.normalized() if dir.length_squared() > 0.000025 else cast.flat_aim()
		item.last[i] = floor_at
		prints.append({"at": floor_at, "way": way, "id": id, "side": i, "beast": f is Creature, "born": cast.age})
		while prints.size() > int(cast.cfg.prints_max):
			prints.pop_front()
		if not cast.told.has("print"):
			cast.note("print", floor_at)


func empty() -> bool:
	return cells.is_empty() and not running() and shoes.is_empty() and prints.is_empty()


func clear() -> void:
	arc.clear()
	prints.clear()
	shoes.clear()
	cells.clear()
	pours.clear()
