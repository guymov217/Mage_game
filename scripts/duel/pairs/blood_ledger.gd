extends Node3D
## One room, one physical supply. Fighter settles a real decrease in
## blood after all limb modifiers. It can feed a draw OR fall, never both.
const Tag := &"paired_ledger"
const Growth := preload("res://scripts/duel/pairs/growth.gd")
const UP := Vector3.UP
var home: Node
var cfg: Dictionary
var pool_marks := []
var flows := {}
var pending := {}
var banks := []
var observed := []
var age := 0.0
var next := 0.0
var vox: VoxelShape


static func ensure(host: Node) -> Node:
	var ledger := host.get_node_or_null("PairedBlood")
	if ledger == null:
		var born := new()
		born.name = "PairedBlood"
		born.home = host
		born.cfg = Tuning.value("lab.blood_bank")
		host.add_child(born)
		born._watch()
		return born
	return ledger


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		vox = VoxelShape.new()
		vox.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(vox)


func _watch() -> void:
	for hand: Caster in home.room.hands():
		if not is_instance_valid(hand) or not is_instance_valid(hand.wizard):
			continue
		_track(hand)
		_track(hand.wizard.f)
	for f: Fighter in Growth.bodies():
		if is_instance_valid(f) and home.room.can_hit(f):
			_track(f)


func _track(obj: Node) -> void:
	if not is_instance_valid(obj):
		return
	if obj.has_meta(Tag) and is_instance_valid(obj.get_meta(Tag)):
		return
	observed.append(obj)
	obj.set_meta(Tag, self)


func _exit_tree() -> void:
	for obj: Variant in observed:
		if is_instance_valid(obj) and obj.get_meta(Tag, self) == self and obj.has_meta(Tag):
			obj.remove_meta(Tag)


func _active(c: Variant) -> bool:
	if is_instance_valid(c) and c.has_method(&"drain_open"):
		return c.drain_open()
	return is_instance_valid(c) and not c.retired and not c.closed and not c.is_queued_for_deletion() \
		and is_instance_valid(c.source) and c.source.alive


func register(c: Node) -> void:
	_watch()
	for old: Variant in banks.duplicate():
		if not _active(old):
			banks.erase(old)
		elif old.source == c.source:
			old.spill_reserve("replaced")
			banks.erase(old)
	banks.append(c)


func pay(pen: Caster, ev: CastEvent, due: float) -> float:
	if due <= 0.0 or not home.live() or not home.room.fighting() or ev.caster != pen.wizard \
			or home.room.hand(ev.slot) != pen or ev.has_meta(&"paid_from_bowl") or not is_instance_valid(ev.caster.f):
		return 0.0
	var payer := ev.caster.f
	if not payer.alive or not home.room.can_cast(payer):
		return 0.0
	for own: bool in [true, false]:
		for c: Variant in banks:
			if _active(c) and (c.source == payer) == own and c.can_spend(payer):
				return c.spend(due)
	return 0.0


# Per-wound cups are RefCounted. Ordinary receivers stay live Nodes.
func claim(c: Object, f: Fighter, drop: float) -> void:
	if not is_instance_valid(c) or (not c is Node and (not c.has_method(&"drain_open") or not c.has_method(&"deposit"))):
		return
	if drop <= 0.0 or not _active(c) or not is_instance_valid(f):
		return
	var id := f.get_instance_id()
	if not flows.has(id):
		flows[id] = {}
	flows[id][c] = float(flows[id].get(c, 0.0)) + drop


func lost(f: Fighter, actual: float) -> void:
	var id := f.get_instance_id()
	var asks: Dictionary = flows.get(id, {})
	flows.erase(id)
	if not home.live() or not f.alive or not is_instance_valid(f.torso) or not home.room.can_hit(f):
		return
	var rest := actual
	for c: Variant in asks:
		if _active(c):
			var accepted := float(c.deposit(minf(rest, float(asks[c]))))
			rest -= accepted
			# A scoop can fill the vessel first. Credit the first actual
			# transfer from a body separately, after its loss is settled.
			# A bank owns its own receipt. A feeding wing stores the blood
			# but its parent spell owns the same one-time transfer notice.
			if accepted > 0.0:
				var spell: Variant = c if c.has_method("note") else c.pair
				if is_instance_valid(spell) and not spell.told.has("drawn_from"):
					spell.note("drawn_from", f)
	if rest <= 0.0:
		return
	var drop: Dictionary = pending.get(id, {"at": f.torso.global_position, "v": 0.0})
	drop.v = float(drop.v) + rest
	drop.at = f.torso.global_position
	drop["donor"] = id
	pending[id] = drop
	if f.has_meta(&"ord_luminous_blood"):
		var lamp := f.get_meta(&"ord_luminous_blood") as Node
		if is_instance_valid(lamp):
			lamp.shed(f, rest)


# Crystallised ground belongs to this room, even after the grit crumbles.
var ruby_beds := []


func sealed_spill(at: Vector3) -> bool:
	for q: Dictionary in ruby_beds:
		if absf(q.at.y-at.y)>0.49 or (at-q.at).slide(UP).length()>float(q.r):
			continue
		var line := PhysicsRayQueryParameters3D.create(q.at+UP*0.13,at+UP*0.13,VoxelPart.LAYER_WORLD|Breakable.LAYER_RUBBLE)
		if q.at.distance_to(at)<0.02 or get_world_3d().direct_space_state.intersect_ray(line).is_empty():
			return true
	return false


func crystal_bed(at: Vector3,r: float) -> void:
	for q: Dictionary in ruby_beds:
		if q.at.distance_to(at)+r<=float(q.r)+0.021:
			return
	ruby_beds.append({"at":at,"r":r})


func _pool(q: Dictionary) -> void:
	var top: Vector3 = q.at + UP * 0.04
	var ray := PhysicsRayQueryParameters3D.create(top, top - UP * 5.2, VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or (hit.normal as Vector3).y < 0.57:
		return
	var at: Vector3 = hit.position + UP * 0.033
	if sealed_spill(at):
		return
	for patch: Dictionary in pool_marks:
		if patch.get("donor",0)==q.get("donor",0) and at.distance_to(patch.at) < 0.39:
			patch.v = minf(Tuning.f("combo.tk_blood.store_max"), float(patch.v) + float(q.v))
			return
	pool_marks.append({"at": at, "v": float(q.v), "end": age + float(cfg.dab_s), "donor":q.get("donor",0)})
	if pool_marks.size() > int(cfg.dabs):
		pool_marks.pop_front()


func scoop(c: Node, at: Vector3, r: float) -> void:
	if not _active(c):
		return
	for patch: Dictionary in pool_marks.duplicate():
		if at.distance_to(patch.at) > r or not c.sees(at + UP * 0.12, patch.at + UP * 0.09):
			continue
		var take := float(c.deposit(float(patch.v)))
		if take <= 0.0:
			break
		c.trail(patch.at)
		c.note("pool", take)
		patch.v = maxf(0.0, float(patch.v) - take)
		if patch.v <= 0.00001:
			pool_marks.erase(patch)


func _physics_process(dt: float) -> void:
	age += dt
	if age < next:
		return
	next = age + 0.17
	_watch()
	banks = banks.filter(_active)
	observed = observed.filter(func(o): return is_instance_valid(o))
	pool_marks = pool_marks.filter(func(q): return age < float(q.end))
	for q: Dictionary in pending.values():
		_pool(q)
	pending.clear()
	if not is_instance_valid(vox):
		return
	var out := []
	for q: Dictionary in pool_marks:
		var w := clampf(0.025 + sqrt(float(q.v)) * 0.042, 0.026, 0.125)
		for j in 8:
			var d := Vector3.RIGHT.rotated(UP, 2.41 * j)
			var at: Vector3 = q.at + d * sqrt(float(j)) * w * 0.67
			out.append(VoxelShape.cube(at, w * (1.0 if j < 4 else 0.74), Color("861237") if j else Color("c01f41"), 0.04, 1.0, 0.8))
	vox.set_cubes(out)
