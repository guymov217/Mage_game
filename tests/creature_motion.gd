extends Node
## How much each creature's drawn body bends while it fights: its cells' places, seen from its own middle, thirty times a second.
## Run: --headless --single-threaded-scene --path . --fixed-fps 120 -- --probe creature_motion   (OUT=file, SET=0/2, ONLY=id, WATCH=s, FORM=another model it turns into)
## tests/creature_motion.py takes out the turn of the whole body and reports what is left, in per cent of its size.
const CELLS := 160


func _ready() -> void:
	var part := OS.get_environment("SET")
	var from := int(part.get_slice("/", 0)) if part != "" else 0
	var step := int(part.get_slice("/", 1)) if part != "" else 1
	var only := OS.get_environment("ONLY")
	var out := FileAccess.open(OS.get_environment("OUT"), FileAccess.WRITE)
	var seen := {}
	var list: Array = []
	for i in CreatureDirector.encounters().size():
		var id: String = CreatureDirector.encounters()[i].creature if CreatureDirector.encounters()[i].has("creature") else CreatureDirector.encounters()[i].id
		if seen.has(id) or (only != "" and id != only):
			continue
		seen[id] = true
		list.append(i)
	for n in range(from, list.size(), step):
		await _watch(list[n], out)
	out.close()
	get_tree().quit()


func _watch(i: int, out: FileAccess) -> void:
	var d := CreatureDirector.open(self, i, true)
	for k in 10:
		await get_tree().physics_frame
	if d.active.is_empty():
		d.yard.queue_free()
		await get_tree().process_frame
		return
	var a: Creature = d.active[0]
	if OS.get_environment("FORM") != "":
		a.change_model(OS.get_environment("FORM"))
		for k in 200:       # (the fold itself is over)
			await get_tree().physics_frame
	var v = a.visual
	var keys: Array = v.cells.keys()
	var pick: Array = []
	for n in CELLS:
		pick.append(keys[(n * 2 + 1) * keys.size() / (CELLS * 2)])
	var names: Array = pick.map(func(k): return v.part_name_at(k))
	var model: String = a.model_id
	var frames: Array = []
	var span := float(OS.get_environment("WATCH")) if OS.get_environment("WATCH") != "" else 12.0
	var gone := 0.0
	while gone < span and not d.finished and is_instance_valid(a) and a.alive and a.model_id == model:
		for k in 4:
			await get_tree().physics_frame
		gone += 4.0 / 120.0
		if not is_instance_valid(a) or not a.alive:
			break
		var row := PackedFloat32Array()
		for k: Vector3i in pick:
			var p: Vector3 = v.posed_point(k) if v.cells.has(k) else Vector3(NAN, NAN, NAN)
			row.append_array([snappedf(p.x, 0.0001), snappedf(p.y, 0.0001), snappedf(p.z, 0.0001)])
		frames.append({"busy": a.telegraph > 0.0 or (a.moves != null and a.moves.busy()), "p": Array(row).map(func(x): return null if is_nan(x) else x)})
	out.store_line(JSON.stringify({"id": CreatureDirector.encounters()[i].id, "model": model, "boss": a.cfg.boss if is_instance_valid(a) else false,
		"size": [v._extent.x, v._extent.y, v._extent.z] if is_instance_valid(v) else [1, 1, 1], "names": names, "frames": frames}))
	out.flush()
	print("MOTION ", model, " ", frames.size())
	d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
