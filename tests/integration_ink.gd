extends "res://tests/pair_kit.gd"
## --fixed-fps 30 -- --probe integration_ink
## Two fresh, unranked courtyard duels. Scripted hands use CasterInput on the
## physics clock. Only the starting lane and the spectator lens are staged.
## A missing sever is a failed observation, even when the bolt made a cut.

var duel: DuelMatch
var lens: Camera3D
var focus := Vector3.ZERO
var rune := {}
var attempts := []
var through := []
var release: CastEvent
var cuts := 0
var fresh := 0
var blade_view := false
var part_name := "forearmL"
var track_cut := false
var cut_y := 0.0
var followed := ""


func _ready() -> void:
	track_cut = OS.get_environment("INK_TRACK") != "0"
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	_run.call_deferred()


## The inherited draw and tap go through press, look and unpress. Match
## StrokeSynth's clock independently of the number of rendered frames.
func frames(n: int) -> void:
	await Kit.steps(self, n)


func _log(tag: String, row: Dictionary) -> void:
	print("INK ", tag, " frame=", Engine.get_process_frames(), " tick=", Engine.get_physics_frames(), " ", JSON.stringify(row))


func _run() -> void:
	var requested := OS.get_environment("INK_LIMB")
	if requested in ["forearmL", "forearmR", "upperArmL", "upperArmR", "shinL", "shinR"]:
		part_name = requested
	lens = Camera3D.new()
	lens.fov = 42.0
	add_child(lens)
	if await _begin("snare", 7.8):
		await _snare()
	await _close()
	if await _begin("blade", 5.1):
		await _blade()
	await _close()
	var snared: bool = rune.get("paid", false) == true and rune.has("trip") and rune.has("burst") and rune.has("rooted")
	var ok: bool = snared and cuts > 0 and not through.is_empty()
	_log("summary", {"ok": ok, "rune": rune, "draws": attempts.size(), "blade_contacts": cuts, "severed": through})
	print("DONE integration_ink ok=", ok)
	lens.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit(0 if ok else 1)


func _begin(beat: String, gap: float) -> bool:
	duel = await lab_match([], {"probe": true, "school_lab": false, "party": false, "arena": "courtyard",
		"clear_lane": true, "foe": "dummy", "headless": false, "drive_time_scale": false, "seed": 7,
		"round_s": 75.0, "final_test_at_s": 65.0, "book": ["M", "wave", "triangle", "square", "C", "barb", "spiral"]})
	if duel.phase != "fight":
		_log("not_fighting", {"phase": duel.phase})
		return false
	# This is the only repositioning. The opponent has to walk into the snare.
	await lane(duel, gap, 5.0)
	var spells := duel.court.get_node("DuelSpells") as DuelSpells
	spells.released.connect(_on_release)
	duel.court.hits.landed.connect(_landed)
	duel.inputs[0].cam.make_current()
	_log("take", {"beat": beat, "arena": duel.opts.arena, "gap_m": duel.wizard(0).f.torso.global_position.distance_to(duel.wizard(1).f.torso.global_position)})
	await frames(HZ / 2)
	return true


func _close() -> void:
	if is_instance_valid(duel):
		duel.inputs[1].move_axis = Vector2.ZERO
		await Kit.close(self, duel)
		duel = null


func _view(close_up: bool, at: Vector3 = Vector3.ZERO) -> void:
	var cam: MagisterCam = duel.inputs[0].cam
	if is_instance_valid(cam.overlay):
		cam.overlay.visible = not close_up
	duel.court.hud.visible = not close_up
	if close_up:
		focus = at
		lens.global_position = at + (Vector3(-2.6, 2.2, 3.7) if not blade_view else Vector3(-1.6, 0.45, 2.45))
		lens.look_at(at, UP)
		lens.make_current()
	else:
		cam.make_current()


func _process(dt: float) -> void:
	if not is_instance_valid(lens) or not lens.current or not is_instance_valid(duel) or duel.phase != "fight" or not blade_view:
		return
	var f := duel.wizard(1).f
	if is_instance_valid(f.torso):
		var to := f.torso.global_position - UP * (0.4 if part_name.begins_with("shin") else 0.05)
		focus = focus.lerp(to, 1.0 - exp(-dt * 6.0))
		lens.global_position = focus + Vector3(-1.6, 0.45, 2.45)
		lens.look_at(focus, UP)


func _aim(at: Vector3) -> void:
	var ci: CasterInput = duel.inputs[0]
	var cam := ci.cam
	var d := at - cam.global_position
	var yaw := wrapf(cam.yaw - atan2(d.x, d.z), -PI, PI)
	var pitch := cam.pitch - atan2(d.y, Vector2(d.x, d.z).length())
	ci.look(Vector2(yaw, pitch) / deg_to_rad(Tuning.f("camera.sensitivity_deg_per_px")))
	cam.place(0.0)


func _cast(form: String, floor_at := Vector3.ZERO) -> bool:
	var ci: CasterInput = duel.inputs[0]
	var h := ci.wand_hand()
	if not await until(2 * HZ, func(): return duel.phase != "fight" or ci.can_begin(h)) or duel.phase != "fight":
		return false
	var bolt := form == "bolt"
	var symbol := "barb" if bolt else "triangle"
	var school := "blades" if bolt else "ice"
	var seed_id := 12 + attempts.size()
	var pen: StrokeSynth = StrokeSynth.new(seed_id)
	if bolt:
		pen = Guide.GuidePen.new(seed_id)
		pen.direction = Picker.flick(symbol)
	var drawn := pen.draw({"symbol": symbol, "ending": form, "noise": 0.0, "speed": 1.4,
		"charge_s": 0.84 if bolt else 0.0, "size": 0.43 if bolt else 0.24, "events": true, "hz": HZ,
		"screen": get_viewport().get_visible_rect().size})
	var f := duel.wizard(1).f
	# A crossing arm can take the first blow. Optionally follow the nick
	# on the struck limb when the fighter turns or lowers that arm.
	var target: VoxelPart = f.by_name[part_name if followed == "" else followed]
	release = null
	_log("draw", {"seed": seed_id, "symbol": symbol, "ending": form})
	await draw(duel.court, drawn, h)
	if ci.charged() and duel.phase == "fight":
		for i in 16:
			if duel.phase != "fight" or not is_instance_valid(target):
				return false
			_aim(target.to_global(UP * cut_y) if bolt else floor_at)
			await frames(1)
		if bolt:
			var sight := ci.cam.aim_hit()
			var front := sight.get("collider") as VoxelPart
			_log("aim", {"requested": part_name, "tracking": track_cut, "target": target.part_name,
				"local_y": cut_y, "centre": str(target.global_position), "front": front.part_name if front != null else ""})
		await tap(duel.court, h)
	var ev := release
	var ok: bool = ev != null and ev.spec.subject == school and ev.spec.payload == "" and ev.spec.form == form \
		and ev.stroke != null and ev.result != null and ev.result.ending == form and not ev.auto_fired \
		and not ev.spec.backfire and ev.mana_before > ev.mana_after
	attempts.append(ok)
	_log("delivery", {"matches": ok, "expected": school + "/" + form})
	return ok


func _on_release(ev: CastEvent, effects: Array) -> void:
	if ev.slot != 0:
		return
	release = ev
	_log("executor", {"school": ev.spec.subject, "form": ev.spec.form, "size": ev.spec.size_class, "charge": ev.spec.charge,
		"mana": [ev.mana_before, ev.mana_after], "auto": ev.auto_fired, "effects": effects.size(), "aim": str(ev.lock_point)})


func _snare() -> void:
	rune.paid = await _cast("rune", Vector3(0, 0, 5))
	if not rune.paid:
		return
	var foe := duel.wizard(1).f
	for trap in duel.court.get_children():
		if not trap is RuneTrap or trap.school != "ice" or trap.caster != duel.wizard(0).f:
			continue
		var at: Vector3 = trap.global_position
		rune.at = str(at)
		trap.tripped.connect(func(r: RuneTrap, body: Fighter) -> void:
			if body == foe:
				rune.trip = r.age
				_log("trip", {"age": r.age, "foot": str(r.record.get("trip_foot"))}))
		trap.burst.connect(func(r: RuneTrap, info: Dictionary) -> void:
			for rec: Dictionary in info.bodies:
				if rec.f == foe:
					rune.burst = r.age
					_log("burst", {"age": r.age, "blows": rec.blows, "statuses": rec.statuses}))
		await frames(HZ / 2)
		_view(true, at + Vector3(0.52, 0.46, 0))
		duel.inputs[1].move_axis = Vector2(0, 0.85)
		for i in 3 * HZ:
			await frames(1)
			if RuneTrap.has_status(foe, "rooted"):
				rune.rooted = Engine.get_physics_frames()
				break
		duel.inputs[1].move_axis = Vector2.ZERO
		await frames(2 * HZ)
		return


func _blade() -> void:
	blade_view = true
	var f := duel.wizard(1).f
	for shot in 4:
		if duel.phase != "fight" or not f.alive or not through.is_empty():
			break
		_view(false)
		if not await _cast("bolt"):
			await frames(HZ)
			continue
		fresh = attempts.size()
		_view(true, f.torso.global_position)
		await frames(HZ + HZ / 2)
		fresh = 0
	await frames(HZ / 2)


func _landed(ev: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	if f != duel.wizard(1).f or ev.caster_id != 0:
		return
	var lost := []
	var cells := 0
	for group: Dictionary in result.get("removed", []):
		cells += group.get("indices", []).size()
	var local_hit := p.to_local(ev.point)
	if fresh > 0 and ev.school == "blades" and ev.kind == "cut" and ev.spell_name == "bolt":
		cuts += 1
		if track_cut and followed == "" and cells > 0 and p.part_name.left(-1) == part_name.left(-1):
			followed = p.part_name
			cut_y = clampf(local_hit.y, -0.72 * p.half_ext.y, 0.72 * p.half_ext.y)
		for off: VoxelPart in result.get("severed", []):
			if is_instance_valid(off) and off.severed:
				lost.append(off.part_name)
				through.append(off.part_name)
	_log("impact", {"draw": fresh, "school": ev.school, "kind": ev.kind, "part": p.part_name,
		"impulse_Ns": ev.momentum(), "removed_groups": result.get("removed", []).size(), "removed_cells": cells,
		"local_hit": str(local_hit), "allows_sever": ev.can_sever, "fracture": p.fracture,
		"fractured": p.fractured, "hanging": p.hanging, "off": lost})
