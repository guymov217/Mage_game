extends RefCounted
## No blackout and no global hide(). A bitten viewer sees every world layer
## and only its own private layer. Put the wizard meshes on the other seats'
## private layers, leaving the actual pen, orb, Ward and flying pieces alone.
## Restore each original layer as the spot ends, even on an early teardown.
var viewers := {}
var _meshes := {}
var _w: Wizard
var _source_id: int
var _bits := 0
var _next := 0.0


func _init(owner: Wizard) -> void:
	_w = owner
	_source_id = owner.f.get_instance_id()


func take(f: Fighter, cam: Camera3D, until: float) -> void:
	var id := f.get_instance_id()
	viewers[id] = {"f": f, "cam": cam, "end": until, "bit": 0 if f is Creature else MagisterCam.caster_layer(f.slot)}
	if f is Creature:
		f.set_meta(&"blind_spot_from", _source_id)
		_lose_target(f)
	else:
		_sync()


## An attack already in progress keeps its aim. The next attempt to
## acquire a target goes through CreatureBrain's ordinary search.
func _lose_target(a: Creature) -> void:
	if a.brain == null or not is_instance_valid(_w) or (a.moves != null and a.moves.busy()):
		return
	if a.brain.target == _w.f:
		a.brain.target = null


func drop(id: int) -> void:
	if not viewers.has(id):
		return
	var f: Fighter = viewers[id].f
	var bit := int(viewers[id].bit)
	viewers.erase(id)
	if is_instance_valid(f) and f.get_meta(&"blind_spot_from", 0) == _source_id:
		f.remove_meta(&"blind_spot_from")
	if bit != 0:
		_sync()


func clear() -> void:
	for id: int in viewers.keys():
		drop(id)
	_restore()


func advance(t: float) -> void:
	if not is_instance_valid(_w) or not is_instance_valid(_w.f) or not _w.f.alive:
		clear()
		return
	for id: int in viewers.keys():
		var s: Dictionary = viewers[id]
		var f: Fighter = s.f
		if t >= float(s.end) or not is_instance_valid(f) or not f.alive:
			drop(id)
		elif f is Creature:
			_lose_target(f)
	if _bits != 0 and t >= _next:
		_next = t + 0.10
		_sync()


## BotEyes asks about the actual torso before taking a body snapshot.
## A shot or trace beyond or in front of him is still a valid sighting.
func obscures(eye: Vector3, at: Vector3) -> bool:
	if _bits == 0 or not is_instance_valid(_w) or not is_instance_valid(_w.f) or not is_instance_valid(_w.f.torso):
		return false
	if not at.is_equal_approx(_w.f.torso.global_position):
		return false
	for s: Dictionary in viewers.values():
		if is_instance_valid(s.cam) and eye.is_equal_approx(s.cam.global_position):
			return true
	return false


static func _apply_layers(g: GeometryInstance3D, bits: int) -> void:
	if g.layers == bits:
		return
	var drawn := g.visible
	g.hide()
	g.layers = bits
	g.visible = drawn


func _restore() -> void:
	for m: Dictionary in _meshes.values():
		if is_instance_valid(m.geo):
			_apply_layers(m.geo, m.was)
	_meshes.clear()
	_bits = 0


func _visit(root: Node, fresh: Dictionary) -> void:
	if not is_instance_valid(root) or root.is_queued_for_deletion():
		return
	if root is GeometryInstance3D and root.layers != 0:
		var id := root.get_instance_id()
		if not _meshes.has(id):
			_meshes[id] = {"geo": root, "was": root.layers}
		fresh[id] = true
		_apply_layers(root, _bits)
	for child: Node in root.get_children():
		_visit(child, fresh)


func _sync() -> void:
	var excluded := 0
	for s: Dictionary in viewers.values():
		excluded |= int(s.bit)
	if excluded == 0 or not is_instance_valid(_w) or not is_instance_valid(_w.f):
		_restore()
		return
	_bits = 0
	for i in MagisterCam.CASTER_COUNT:
		_bits |= MagisterCam.caster_layer(i) & ~excluded
	var fresh := {}
	for p: VoxelPart in _w.f.parts:
		if is_instance_valid(p) and not p.severed and not p.missing:
			_visit(p, fresh)
	if is_instance_valid(_w.hat) and not _w.hat.flown:
		_visit(_w.hat.mi, fresh)
	if _w.held_wand() != null:
		_visit(_w._wand_draw, fresh)
	for id: int in _meshes.keys():
		if fresh.has(id):
			continue
		var m: Dictionary = _meshes[id]
		if is_instance_valid(m.geo):
			_apply_layers(m.geo, m.was)
		_meshes.erase(id)
