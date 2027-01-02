extends Node
## Illusion in a friends' room: images of a wizard step out of him to both sides and do whatever he does. Every screen draws
## them by itself from the same few places round him (Mirage: his own clothes, wand and pose, no body and no shot).
##   Read it: only the real one leaves ink in the air when he draws. Answer it: whatever flies through an image pops it, and
##   a Light bolt near any of them takes them all. They hold nobody. He and his partner see them faint.
const Mirage := preload("res://scripts/duel/mirage_art.gd")
const Impact := preload("res://scripts/duel/school_impact.gd")
const UP := Vector3.UP

signal popped(slot: int, at: Vector3)

var duel: DuelMatch
var rows := {}                 # slot -> {end, born, spots: [Vector3 round him], art: [Mirage or null], f}
var cfg: Dictionary = Tuning.value("party.magic").mirage


func set_row(slot: int, spots: Array, left: float) -> void:
	var f := duel.wizard(slot).f
	var row: Dictionary = rows.get(slot, {})
	if left <= 0.0 or spots.is_empty() or not is_instance_valid(f):
		if not row.is_empty():
			for art: Variant in row.art:
				_burst(slot, art)
		rows.erase(slot)
		return
	if row.is_empty() or row.f != f:
		row = {"born": duel.clock, "spots": [], "art": [], "f": f}
		rows[slot] = row
	row.end = duel.clock + left
	for i in range(row.spots.size() - 1, -1, -1):
		if row.spots[i] not in spots:
			_burst(slot, row.art[i])
			row.spots.remove_at(i)
			row.art.remove_at(i)
	for spot: Vector3 in spots:
		if spot in row.spots:
			continue
		var art: Mirage = null
		if not duel.headless() and DisplayServer.get_name() != "headless":
			art = Mirage.new()
			add_child(art)
			art.faint = _mine(slot)
			art.place(f, f.torso.global_position, left)
			Impact.play(duel.court, f.torso.global_position + spot * 0.5, "illusion", "", 0.4, 0.5)
		row.spots.append(spot)
		row.art.append(art)


## Whether this screen's own player is the one they are of, or his partner.
func _mine(slot: int) -> bool:
	if duel.opts.get("dedicated", false):
		return false
	var me := int(duel.opts.get("local_slot", 1)) if duel.opts.get("replica", false) else 0
	return me == slot or SpellHits.teammate(me, duel.wizard(slot).f)


func _burst(_slot: int, art: Variant) -> void:
	if is_instance_valid(art):
		Impact.play(duel.court, art.global_position, "illusion", "", 0.5, 0.7)
		art.hide()
		art.queue_free()


## Where the image stands now: they fan out of him in a moment and then keep their places round him.
func at(slot: int, i: int) -> Vector3:
	var row: Dictionary = rows[slot]
	return (row.f as Fighter).torso.global_position + (row.spots[i] as Vector3) * smoothstep(0.0, float(cfg.open_s), duel.clock - float(row.born))


func _physics_process(_dt: float) -> void:
	for slot: int in rows.keys():
		var row: Dictionary = rows[slot]
		if not is_instance_valid(row.f) or not row.f.alive or not is_instance_valid(row.f.torso) or duel.clock >= float(row.end) + 0.3:
			set_row(slot, [], 0.0)
			continue
		for i in row.art.size():
			if is_instance_valid(row.art[i]):
				row.art[i].global_position = at(slot, i)


# ------------------------------------------------------------------------------------------------ the authority's side

## `f` gets `n` images, each with floor under it and nothing between them and him.
func cast(f: Fighter, n: int, lab: Node) -> bool:
	var from := f.torso.global_position
	var ahead: Vector3 = duel.cams[f.slot].flat_forward()
	var spots: Array = []
	for angle: float in [90.0, -90.0, 48.0, -48.0, 132.0, -132.0]:
		var spot: Vector3 = ahead.rotated(UP, deg_to_rad(angle)) * float(cfg.out_m)
		if spots.size() < n and lab._clear(from, from + spot * 1.25) and not lab._clear(from + spot, from + spot - UP * 1.6) \
				and spots.all(func(p): return p.distance_to(spot) > 0.9):
			spots.append(spot)
	if spots.is_empty():
		return false
	set_row(f.slot, spots, float(cfg.life_s))
	return true


func left(slot: int) -> float:
	return maxf(0.0, float(rows[slot].end) - duel.clock) if rows.has(slot) else 0.0


## Whatever flies through an image ends it and flies on.
func sweep(solid: SolidPieces, dt: float) -> void:
	for slot: int in rows.keys():
		var row: Dictionary = rows[slot]
		if duel.clock >= float(row.end):
			set_row(slot, [], 0.0)
			continue
		for i in range(row.spots.size() - 1, -1, -1):
			var c := at(slot, i)
			for p: SolidPieces.Piece in solid.pieces:
				if p.in_flight() and p.caster != row.f and Geometry3D.get_closest_point_to_segment(c, p.pos - p.vel * dt, p.pos).distance_to(c) < float(cfg.pop_m):
					popped.emit(slot, c)
					set_row(slot, (row.spots as Array).filter(func(s): return s != row.spots[i]), float(row.end) - duel.clock)
					break
			if not rows.has(slot):
				break


## Light within `reach` of him or of any image of him: all of them go.
func light(point: Vector3, reach: float) -> bool:
	var some := false
	for slot: int in rows.keys():
		var near := (rows[slot].f as Fighter).torso.global_position.distance_to(point) < reach
		for i in rows[slot].spots.size():
			near = near or at(slot, i).distance_to(point) < reach
		if near:
			set_row(slot, [], 0.0)
			some = true
	return some


## A bot looks at him: which of them it takes for the man. The same one until that one is gone. Never the pen or a shot.
func seen_as(viewer: int, human: Dictionary) -> Dictionary:
	var slot: int = human.get("slot", -1)
	if not rows.has(slot) or human.get("drawing", false) or viewer == slot or SpellHits.teammate(viewer, duel.wizard(slot).f):
		return human
	var n: int = rows[slot].spots.size()
	var pick := posmod(hash([viewer, slot, int(float(rows[slot].born) * 100.0)]), n + 1)
	if pick == n:
		return human
	var fake := human.duplicate()
	var shift: Vector3 = at(slot, pick) - (duel.wizard(slot).f.torso.global_position)
	for key: String in ["pos", "head", "arm"]:
		if fake.has(key):
			fake[key] += shift
	fake.orb = {}
	return fake
