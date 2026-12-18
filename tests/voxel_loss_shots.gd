extends Node3D
## Deliverables of "every hit takes voxels at the point of impact" (HitChips; Guy's order), drawn (not headless):
##   MODE=sheet  every school, a light / medium / heavy bolt on a wizard's chest (three wizards a school, the grammar's
##               small-slow, medium and large-fast-charged bolts), a close-up of each impact 0.4 s after: SHOT_DIR/sheet_<school>_<k>.png
##               and SHOT_DIR/sheet.tsv (school, energy, kind, J, damage, voxels, chips, shape). Quits when done.
##   MODE=video  (PART=slow | duel: one half) slow-motion close hits (fire, frost, lightning, air, telekinesis, stone, water, an edge), then the same hits at
##               the duel camera in real time. For --write-movie (quits at the end).
## Hits are HitEvents built by hand through SpellHits.apply (no missile executor yet: P3-2); a small flash marks the contact.

var court: Courtyard
var cam: Camera3D
var mode := OS.get_environment("MODE")
var shot_dir := OS.get_environment("SHOT_DIR")
var label: Label
var key: OmniLight3D

const SCHOOL_KIND := {"burn": "burn", "blunt": "blunt", "push": "push", "stab": "stab", "cut": "cut"}


func _ready() -> void:
	seed(11)
	court = Courtyard.new()
	add_child(court)
	court.build(DisplayServer.get_name() == "headless")
	cam = court.cam
	var cl := CanvasLayer.new()
	add_child(cl)
	label = Label.new()
	label.position = Vector2(24, 18)
	label.add_theme_font_size_override("font_size", 30)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	cl.add_child(label)
	key = OmniLight3D.new()
	key.light_energy = 0.55
	key.omni_range = 3.0
	add_child(key)
	if mode == "video":
		_video()
	else:
		_sheet()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _part(f: Fighter, pname: String) -> VoxelPart:
	for p: VoxelPart in f.parts:
		if String(p.part_name) == pname:
			return p
	return null


## [skin point, way in] of a bolt from in front of `f` at `p` (`along`, `side`: where on the part, in its half extents).
func _aim(f: Fighter, p: VoxelPart, along: float, side := 0.0) -> Array:
	var aim: Vector3 = p.global_transform * Vector3(side * p.half_ext.x, along * p.half_ext.y, 0)
	var fwd := f.torso.global_transform.basis.z
	fwd.y = 0.0
	var dir := -fwd.normalized()
	var inv := p.global_transform.affine_inverse()
	var la: Vector3 = inv * aim
	var ld: Vector3 = (p.global_transform.basis.orthonormalized().inverse() * dir).normalized()
	var vfs := p.vf * p.part_scale
	var lps := p.local_positions()
	var best := INF
	for i in lps.size():
		if p.alive[i] == 0:
			continue
		var d := lps[i] - la
		var tt := d.dot(ld)
		if (d - ld * tt).length() < vfs * 0.75 and tt < best:
			best = tt
	if best == INF:
		return [aim, dir]
	return [p.global_transform * (la + ld * (best - vfs * 0.5)), dir]


func _energy(school: String, which: int) -> Array:
	var kg := Tuning.f("spell.missile_mass_kg") * (Tuning.f("spell.mass_floor") + float(Grammar.element(school).mass))
	var sm: Array = Tuning.arr("spell.size_mass")
	var sp: Array = Tuning.arr("spell.bolt_speed_mps")
	var ch := Tuning.f("casting.charge_power_max") if which == 2 else 1.0
	return [kg * float(sm[which]) * float(sp[which]) * ch, float(sp[which])]


func _hit(f: Fighter, p: VoxelPart, school: String, kind: String, at: Vector3, dir: Vector3, which: int) -> Dictionary:
	var en := _energy(school, which)
	var ev := HitEvent.new()
	ev.kind = kind
	ev.school = school
	ev.point = at
	ev.normal = -dir
	ev.velocity = dir * float(en[1])
	ev.mass_kg = float(en[0]) / float(en[1])
	var el: Dictionary = Grammar.element(school)
	ev.heat = float(el.heat)
	ev.wet = float(el.wet)
	ev.charge_e = float(el.charge)
	_flash(at, Color(String(Grammar.school(school).get("color", "#ffffff"))))
	var res := SpellHits.apply(ev, f, p)
	var n := 0
	var chips := 0
	for r: Dictionary in res.get("removed", []):
		n += (r.voxels as Array).size()
		if r.has("chip"):
			chips += (r.voxels as Array).size()
	# (Kept standing for the camera: the render is about the voxels, not the bout.)
	for q: VoxelPart in f.parts:
		q.hp = maxf(q.hp, 60.0)
	f.blood = 100.0
	f.stagger = 0.0
	return {"J": float(en[0]), "dmg": float(res.get("dmg", 0.0)), "n": n, "chips": chips, "shape": String((res.get("chip", {}) as Dictionary).get("shape", "-"))}


## A brief flash of the school's colour at the contact (there is no missile to see yet).
func _flash(at: Vector3, c: Color) -> void:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.035
	s.height = 0.07
	m.mesh = s
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = c
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color.a = 0.7
	m.material_override = mat
	add_child(m)
	m.global_position = at
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = 2.0
	l.omni_range = 0.6
	m.add_child(l)
	get_tree().create_timer(0.06, true, true).timeout.connect(m.queue_free)


func _close(at: Vector3, dir: Vector3, dist := 0.42, fov := 34.0) -> void:
	var side := dir.cross(Vector3.UP).normalized()
	cam.global_position = at - dir * dist + side * dist * 0.55 + Vector3(0, dist * 0.35, 0)
	cam.look_at(at)
	cam.fov = fov
	key.global_position = cam.global_position + Vector3(0, 0.3, 0)


# ------------------------------------------------------------------------------------------------ sheet

func _sheet() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/schools.json"))
	var out := ["school\tenergy\tkind\tJ\tdmg\tvoxels\tchips\tshape"]
	var only := OS.get_environment("SCHOOLS")
	for s: Dictionary in d.schools:
		var school: String = s.id
		if only != "" and not only.split(",").has(school):
			continue
		if FileAccess.file_exists(shot_dir.path_join("sheet_%s_2.png" % school)):
			continue   # (resumable: a school already drawn is kept)
		var kind := String(SCHOOL_KIND.get(String(s.get("damage", "blunt")), "blunt"))
		var ws := []
		for k in 3:
			ws.append(Wizard.spawn(court, Vector3(-1.6 + 1.6 * k, 0, 0), Vector3(-1.6 + 1.6 * k, 0, 6), Color.hex(Tuning.i("look.robe_a_hex") << 8 | 0xff), k + 2, school, "W", "adept"))
		await _frames(14)
		var spots := []
		for k in 3:
			var f: Fighter = (ws[k] as Wizard).f
			var p := f.torso
			var ad := _aim(f, p, 0.35, 0.3)
			var r := _hit(f, p, school, kind, ad[0], ad[1], k)
			# (The impact in the part's own frame: the wizard sways and staggers before the close-up.)
			spots.append([p, p.global_transform.affine_inverse() * (ad[0] as Vector3), p.global_transform.basis.orthonormalized().inverse() * (ad[1] as Vector3)])
			out.append("%s\t%s\t%s\t%.1f\t%.1f\t%d\t%d\t%s" % [school, ["light", "medium", "heavy"][k], kind, r.J, r.dmg, r.n, r.chips, r.shape])
		await _frames(12)
		for k in 3:
			var sp: VoxelPart = spots[k][0]
			_close(sp.global_transform * (spots[k][1] as Vector3), (sp.global_transform.basis.orthonormalized() * (spots[k][2] as Vector3)).normalized())
			await _frames(2)
			get_viewport().get_texture().get_image().save_png(shot_dir.path_join("sheet_%s_%d.png" % [school, k]))
		for w in ws:
			w.queue_free()
		# (Pieces of this school's hits go with it: the next school's tiles show only its own.)
		for c in Chunk.all.duplicate():
			if is_instance_valid(c):
				c.queue_free()
		await _frames(2)
		print("sheet: ", school)
		# (Each school's rows are written as soon as it is drawn: the sheet can be drawn in several runs.)
		var path := shot_dir.path_join("sheet.tsv")
		var fresh := not FileAccess.file_exists(path)
		var fa := FileAccess.open(path, FileAccess.READ_WRITE if not fresh else FileAccess.WRITE)
		fa.seek_end()
		fa.store_string("\n".join(out.slice(1 if not fresh else 0)) + "\n")
		fa.close()
		out = [out[0]]
	get_tree().quit(0)


# ------------------------------------------------------------------------------------------------ video

const SHOW := [   # school, kind, part, along, side, energy, caption
	["fire", "burn", "torso", 0.35, 0.35, 1, "FIRE: chars and crumbles"],
	["ice", "blunt", "thighL", 0.1, 0.0, 0, "FROST: shatters to ice chips"],
	["lightning", "blunt", "upperArmL", 0.0, 0.0, 1, "LIGHTNING: pits the entry and the exit"],
	["air", "blunt", "thighR", 0.1, 0.0, 1, "AIR: sand-blasts fine grit"],
	["telekinesis", "push", "torso", -0.3, -0.25, 1, "TELEKINESIS: squeezes them out"],
	["earth", "blunt", "torso", 0.05, 0.3, 0, "STONE: a crater"],
	["water", "blunt", "shinR", 0.2, 0.0, 0, "WATER: erodes a dark scoop"],
	["metal", "cut", "upperArmR", 0.0, 0.0, 1, "AN EDGE: slices"],
]


func _video() -> void:
	# PART=slow / duel draws one half (lavapipe is slow: the halves are written as two movies and joined); else both.
	var part := OS.get_environment("PART")
	if part != "duel":
		await _video_slow()
	if part != "slow":
		await _video_duel()
	get_tree().quit(0)


## The close-ups: a fresh wizard a hit, so one element's wound and flames never hide the next. (At most two wizards live:
## the next one is set down a few metres off while this one is hit, and this one goes, with his pieces, once his shot is over.)
func _video_slow() -> void:
	var w: Wizard = _fresh(0)
	await _frames(20)
	Engine.time_scale = 0.25
	for i in SHOW.size():
		var sh: Array = SHOW[i]
		var nxt: Wizard = _fresh(i + 1) if i + 1 < SHOW.size() else null
		var f: Fighter = w.f
		var p := _part(f, sh[2])
		var ad := _aim(f, p, float(sh[3]), float(sh[4]))
		_close(ad[0], ad[1], 0.55, 36.0)
		label.text = "%s   (slow motion x4)" % sh[6]
		await _frames(10)
		var r := _hit(f, p, sh[0], sh[1], ad[0], ad[1], int(sh[5]))
		print("video: %s %s J %.1f dmg %.1f voxels %d chips %d %s" % [sh[0], sh[2], r.J, r.dmg, r.n, r.chips, r.shape])
		# (The camera keeps the impact in frame as the blow moves him: the impact in the part's own frame.)
		var lp: Vector3 = p.global_transform.affine_inverse() * (ad[0] as Vector3)
		var at0: Vector3 = ad[0]
		for k in 50:
			var at: Vector3 = p.global_transform * lp if is_instance_valid(p) else at0
			_close(at, ad[1], 0.55, 36.0)
			await _frames(1)
		w.queue_free()
		for c in Chunk.all.duplicate():
			if is_instance_valid(c):
				c.queue_free()
		w = nxt
	Engine.time_scale = 1.0
	await _frames(2)


## The i-th close-up's wizard, in a row along the courtyard's side (out of the fountain and the columns).
func _fresh(i: int) -> Wizard:
	var x := -6.0 + 3.0 * (i % 5)
	return Wizard.spawn(court, Vector3(x, 0, 5.5), Vector3(x, 0, 0), Color.hex(Tuning.i("look.robe_b_hex") << 8 | 0xff), 2 + i % 2, "fire", "W", "adept")


## The duel camera (behind and above wizard A, as the player sees it), the same hits on B in real time.
func _video_duel() -> void:
	court.spawn_duelists()
	var a: Wizard = court.wizards[0]
	var b: Wizard = court.wizards[1]
	MagisterCam.attach(a, true)
	key.light_energy = 0.0
	label.text = "Duel camera, real time"
	await _frames(25)
	for sh: Array in SHOW:
		var f := b.f
		var p := _part(f, sh[2])
		var ad := _aim(f, p, float(sh[3]) * 0.5, -float(sh[4]))
		var r := _hit(f, p, sh[0], sh[1], ad[0], ad[1], int(sh[5]))
		print("duel: %s %s dmg %.1f voxels %d" % [sh[0], sh[2], r.dmg, r.n])
		await _frames(18)
	await _frames(30)
