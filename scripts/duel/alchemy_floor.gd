extends Node
## Alchemy changes the actual floor under the runner's feet. The cell
## lattice belongs to the arena, so a partial overlap has a stable edge.
const Inlay := preload("res://scripts/duel/alchemy_floor_art.gd")
const Spring := preload("res://scripts/duel/spring_pair.gd")
const Murk := preload("res://scripts/duel/school_murk.gd")
const Mix := preload("res://scripts/spells/spell_mix.gd")
const Slide := preload("res://scripts/duel/party_slide.gd")
const U := Vector3.UP
var lab
var duel: DuelMatch
var slide: Slide
var cfg: Dictionary
var cell: float
var step: float
var radius: float
var fields: Array[Dictionary] = []
var top := {}
var riders := {}
var falls := {}
var mix_birth := {}
var refresh_at := 0.0
var last := {}


static func single(ev: CastEvent) -> bool:
	var s := ev.spec
	return s.form == "bolt" and s.quality == RecognitionResult.Quality.CLEAN and s.power > 0.0 \
		and s.copies == 1 and not s.homing and s.bounces == 0 and not s.backfire \
		and ev.result != null and not ev.result.echo and not Grammar.extras(s).get("echo", false)


static func accepts(ev: CastEvent) -> bool:
	var s := ev.spec
	return s.subject == "alchemy" and s.payload in ["ice", "earth"] and single(ev) \
		and ev.result.glyphs.size() == 2 and s.polarity == RecognitionResult.Polarity.NORMAL \
		and ev.result.glyphs[1].polarity == RecognitionResult.Polarity.NORMAL


func _ready() -> void:
	lab = get_parent()
	duel = lab.duel
	slide = lab.get_parent().slide
	cfg = Tuning.value("lab.alchemy_floor")
	cell = float(cfg.cell_m)
	step = Tuning.f("rune.step_h_m")
	radius = Tuning.f("alchemy.disc_m")
	slide.floor_mask = covers
	duel.court.solid.contacted.connect(_counter)
	process_physics_priority = 11
	set_physics_process(false)


# Low ballistic solution at the original launch speed. SolidPieces
# integrates the arc and checks the whole sweep, including lintels.
func lob(p: SolidPieces.Piece, goal: Vector3, budget: float) -> void:
	duel.court.solid.set_cast_cap(p.cast, budget)
	var d := goal - p.pos
	if not d.is_finite() or d.length() < 0.50 or d.normalized().dot(p.vel.normalized()) < 0.999:
		return
	var g := minf(float(cfg.arc_mps2), 0.45 * p.vel.length_squared() / d.length())
	var a := p.vel.length_squared() - g * d.y
	var disc := a * a - g * g * d.length_squared()
	if disc <= 0.0:
		return
	var t := sqrt(2.0 * d.length_squared() / (a + sqrt(disc)))
	p.g = g
	p.vel = d / t + U * (0.5 * g * t)
	p.basis = SolidPieces.basis_fwd(p.vel.normalized())


func _sample(at: Vector3) -> Dictionary:
	var h := slide._ray(at + U * step, at - U * step)
	if h.is_empty() or h.normal.y < 0.9 or absf(h.position.y) > step:
		return {}
	return h


func _landing(p: SolidPieces.Piece, hit: Dictionary) -> Dictionary:
	# Flagstones are Breakables. A generic floor flag alone misses
	# them, whereas trusting the height alone accepts chair legs.
	if not lab._active() or not lab._live(p.caster) or p.ward_hit or not hit.first or hit.body \
			or hit.normal.y < 0.71 or hit.get("curtain", false) or p.has_meta(&"space_crossed"):
		return {}
	var h := _sample(hit.at)
	if h.is_empty() or h.collider != hit.collider or not _inside(h.position):
		return {}
	return h


func _inside(at: Vector3) -> bool:
	return duel.court._return_bounds().has_point(Vector2(at.x, at.z))


func _key(at: Vector3) -> Vector2i:
	return Vector2i(roundi(at.x / cell), roundi(at.z / cell))


func _linked(a: Vector3, b: Vector3) -> bool:
	return lab._clear(a + U * step, b + U * step)


func land(p: SolidPieces.Piece, hit: Dictionary, payload: String, power: float, spring := {}) -> void:
	var h := _landing(p, hit)
	last = {"cast":p.cast, "result":"blocked"}
	# A glancing alchemy bead cannot bounce into another paid surface.
	p.state = SolidPieces.GONE
	p.fade = 0.0
	_lay(p, h, "glass" if payload == "ice" else "stone", power, spring)


# One lattice and one zone cap. Frost can cover an alchemical tile
# or be paved over without either application erasing the older layer.
func _lay(p: SolidPieces.Piece, h: Dictionary, material: String, power: float, spring := {}) -> void:
	if h.is_empty():
		return
	var point: Vector3 = h.position
	var tiles := {}
	var root := _key(point)
	# A hanging bumper shares the zone cap and supporting flagstone.
	# It never masks the surface underneath a passing wizard.
	var hanging: bool = spring.get("hanging",false)
	var n := -1 if hanging else ceili(radius / cell)
	for x in range(-n, n + 1):
		for z in range(-n, n + 1):
			var k := root + Vector2i(x, z)
			var pos := Vector3(k.x * cell, point.y, k.y * cell)
			if pos.distance_squared_to(point) > radius * radius or not _inside(pos):
				continue
			var ground := _sample(pos)
			if not ground.is_empty() and _linked(point, ground.position):
				tiles[k] = {"at":ground.position, "rid":ground.rid}
	if tiles.is_empty() and not hanging:
		return
	var area := {"cast":p.cast, "source":p.caster, "kind":material, "point":point, "host":h.rid,
		"tiles":tiles, "spent":{}, "born":duel.clock, "end":duel.clock + float(cfg.life_s), "warm":0.0,
		"factor":clampf(power * Tuning.f("combo.payload_share"), 0.0, 1.0), "art":null}
	if not spring.is_empty():
		var device := Spring.new()
		add_child(device)
		if not device.arm(area, spring):
			device.queue_free()
			return
		area.kind = "bumper" if hanging else "board"
		area.device = device
		area.art = device.look
		area.end = device.expires
	elif material in Murk.LAYERS:
		Murk.dress(self, area)
	elif not duel.headless() and DisplayServer.get_name() != "headless":
		var picture := Inlay.new()
		duel.court.add_child(picture)
		picture.setup(point, radius, cell, material == "glass")
		area.art = picture
	fields.append(area)
	_trim()
	_rebuild()
	set_physics_process(true)
	if area.has("device"):
		last = area.device.last
		return
	last = {"cast":p.cast, "result":material, "at":point}
	if material in Murk.LAYERS:
		_note("spell.ice.impact", point, 0.78 if material == Murk.FOG else 1.22)
		return
	_note("cast.spark" if material == "glass" else "spell.earth.impact", point, 1.38 if material == "glass" else 0.76)


# Native spell fields enumerate only sibling mixes. Enforce their
# two-zone limit across both kinds here, only while this lab has tiles.
func _trim() -> void:
	if fields.is_empty():
		return
	var slots: Array = []
	var current := {}
	var owner: Fighter = fields[0].source
	for node in duel.court.get_node("DuelSpells").get_children():
		if not (node is Mix) or not node._zone or node.source != owner or node.is_queued_for_deletion():
			continue
		var id := node.get_instance_id()
		current[id] = mix_birth.get(id, duel.clock - node.age)
		slots.append({"born":current[id], "mix":node})
	mix_birth = current
	for field in fields:
		slots.append({"born":field.born, "cast":field.cast})
	if slots.size() <= Tuning.i("combo.max_zones_per_player"):
		return
	slots.sort_custom(func(a, b): return a.born < b.born)
	while slots.size() > Tuning.i("combo.max_zones_per_player"):
		var old: Dictionary = slots.pop_front()
		if old.has("mix"):
			old.mix.retire()
		else:
			_remove(old.cast, "replaced")


func _valid_tile(tile: Dictionary) -> bool:
	var h := _sample(tile.at)
	return not h.is_empty() and h.rid == tile.rid


func _rebuild() -> void:
	top.clear()
	refresh_at = duel.clock + float(cfg.refresh_s)
	for field in fields:
		for key: Vector2i in field.tiles:
			var tile: Dictionary = field.tiles[key]
			if _valid_tile(tile) and _linked(field.point, tile.at):
				top[key] = field
	for field in fields:
		if not is_instance_valid(field.art):
			continue
		var visible := PackedVector3Array()
		for key: Vector2i in field.tiles:
			if top.has(key) and top[key].cast == field.cast:
				visible.append(field.tiles[key].at)
		field.art.show_tiles(visible)


func surface(foot: Vector3) -> Dictionary:
	var key := _key(foot)
	var layer: Dictionary = top.get(key, {})
	if layer.is_empty():
		return {}
	var tile: Dictionary = layer.tiles[key]
	var at: Vector3 = tile.at
	if absf(foot.y - at.y) > step or not _linked(layer.point, Vector3(foot.x, at.y, foot.z)) or not _valid_tile(tile):
		return {}
	return layer


func covers(foot: Vector3) -> bool:
	return not surface(foot).is_empty()


func peel(p: SolidPieces.Piece, hit: Dictionary) -> bool:
	var h := _landing(p, hit)
	if h.is_empty():
		return false
	var layer := surface(h.position)
	if layer.is_empty() or layer.kind in Murk.LAYERS:
		return false
	_remove(layer.cast, "restored")
	return true


func _counter(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if fields.is_empty() or p.form != "bolt" or p.school not in ["sound", "fire", "light"] or not is_instance_valid(p.caster):
		return
	var h := _landing(p, hit)
	if h.is_empty():
		return
	var layer := surface(h.position)
	if layer.is_empty():
		return
	if layer.kind in Murk.LAYERS:
		Murk.counter(self, layer, p.school, h.position)
		return
	if layer.kind != "glass" or p.school == "light":
		return
	if p.school == "sound":
		_remove(layer.cast, "shattered")
	elif duel.clock >= float(layer.warm):
		layer.warm = duel.clock + float(cfg.melt_s)
		if is_instance_valid(layer.art):
			layer.art.melt(float(cfg.melt_s))
		_note("spell.fire.impact", h.position, 1.21)
		last = {"cast":layer.cast, "result":"molten"}


func _remove(id: int, why: String) -> void:
	for i in fields.size():
		var field: Dictionary = fields[i]
		if field.cast != id:
			continue
		for fid: int in riders.keys():
			if riders[fid].cast == id:
				_release(fid)
		fields.remove_at(i)
		if is_instance_valid(field.art):
			field.art.finish(why == "shattered")
		if why in ["shattered", "restored"]:
			_note("world.column_crack" if why == "shattered" else "cast.spark", field.point, 1.47 if why == "shattered" else 0.71)
		last = {"cast":id, "result":why}
		if field.has("device"):
			field.device.stop(why)
			last = field.device.last
		_rebuild()
		return


func _note(event: String, at: Vector3, pitch: float) -> void:
	if is_instance_valid(duel.court.sound):
		var voice := duel.court.sound.play(event, at, "alchemy", -6.5)
		if is_instance_valid(voice):
			voice.set("pitch_scale", pitch)


func _release(id: int) -> void:
	var f := instance_from_id(id) as Fighter
	if is_instance_valid(f):
		f.mods.accel /= float(riders[id].grip)
	riders.erase(id)


func _footing(w: Wizard) -> Dictionary:
	if is_instance_valid(w.f) and w.f.has_meta(&"stone_soles"):
		return {}
	for foot: Vector3 in RuneTrap.feet_of(w.f):
		var layer := surface(foot)
		if not layer.is_empty() and (layer.kind == "glass" or layer.kind in Murk.LAYERS) and duel.clock >= float(layer.warm):
			return layer
	return {}


func _step(w: Wizard) -> void:
	var f := w.f
	var id := f.get_instance_id()
	var layer := {}
	if not w.airborne() and f.on_ground:
		layer = _footing(w)
		if not layer.is_empty() and layer.kind == "glass" and float(falls.get(id, 0.0)) >= float(cfg.fall_mps):
			_remove(layer.cast, "shattered")
			layer = {}
		falls.erase(id)
	else:
		falls[id] = maxf(float(falls.get(id, 0.0)), -f.torso.linear_velocity.y)
	if layer.is_empty() or not slide._standing(w) or RuneTrap.has_status(f, "glassed") or Knockback.rune_ward_k(f) < 1.0:
		if riders.has(id):
			_release(id)
		return
	if riders.has(id):
		if riders[id].cast == layer.cast and duel.clock < float(riders[id].until):
			return
		_release(id)
	if layer.spent.has(id) or slide._riders.has(id) or lab.duel.clock < float(lab.ready_at.get(f.slot, -1.0)):
		return
	if layer.kind in Murk.LAYERS:
		if not lab.contact.pending.is_empty():
			return
		if layer.kind == Murk.BLACK:
			Murk.cross(self, layer, f)
			return
	var duration := minf(float(cfg.skid_s), float(layer.end) - duel.clock)
	if not RuneTrap.claim_control(f, duration):
		return
	var grip := lerpf(1.0, float(cfg.traction), float(layer.factor))
	layer.spent[id] = true
	riders[id] = {"cast":layer.cast, "grip":grip, "until":duel.clock + duration}
	f.mods.accel *= grip
	lab.ready_at[f.slot] = duel.clock + float(lab.cfg.cooldown_s)


func _physics_process(_dt: float) -> void:
	if not lab._active():
		_clear()
		return
	for field in fields.duplicate():
		if duel.clock >= float(field.end) or not lab._live(field.source):
			_remove(field.cast, "expired")
			continue
		var h := _sample(field.point)
		if h.is_empty() or h.rid != field.host:
			_remove(field.cast, "broken")
	_trim()
	if fields.is_empty():
		_clear()
		return
	if duel.clock >= refresh_at:
		_rebuild()
	for field in fields.duplicate():
		if field.has("device"):
			var device: Spring = field.device
			device.tick()
			if device.spent:
				_remove(field.cast, device.last.result)
	for id: int in riders.keys():
		var f := instance_from_id(id) as Fighter
		if not lab._live(f):
			_release(id)
	for w: Wizard in duel.court.wizards:
		if is_instance_valid(w) and lab._live(w.f):
			_step(w)


func _clear() -> void:
	for id: int in riders.keys():
		_release(id)
	for field in fields:
		if field.has("device"):
			field.device.stop("ended")
		if is_instance_valid(field.art):
			field.art.queue_free()
	fields.clear()
	top.clear()
	falls.clear()
	mix_birth.clear()
	set_physics_process(false)


func _exit_tree() -> void:
	_clear()
