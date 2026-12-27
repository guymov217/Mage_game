extends "res://scripts/duel/pairs/red_gust.gd"
## Blood then Air. A dart makes one wet cut. Its fan can keep travelling
## through a line of real bodies but paints dry pigment, never a wet debuff.
const Art := preload("res://scripts/duel/pairs/red_mist_art.gd")
const STAIN := &"red_mist_painter"
var stains := {}
var splashes: Array = []


func release_look() -> Dictionary:
	return {"chunks": Art.WINE, "sparks": Art.PEACH, "light": Art.WINE[2], "n": 16}


func flash_look() -> Dictionary:
	return {"kind": "plaster", "colors": Art.PEACH, "fill": 0.1, "size": 0.038,
		"climb_s": 0.11, "burn_s": 0.12, "linger_s": 0.24, "top": 0.61}


func bolt() -> void:
	var p := throw_body("blood", budget, _burst_at, Art.dart, ev.tip, ev.aim_dir, float(cfg.dart_mps))
	if p != null:
		# The physical dart owns interception. Its single budgeted contact
		# below replaces the stock body hit.
		p.hits = p.bounces + 1
		p.kind = "cut"
		p.mass_kg = float(cfg.weight_kg)
		p.can_sever = false
		p.g = 0.0
	cue("rain_blown", ev.tip)


func _burst_at(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	var at: Vector3 = hit.at
	var way: Vector3 = hit.dir
	var f: Fighter = hit.get("fighter")
	if is_instance_valid(f):
		if contact(f, hit.part, at, way, p.prev, true):
			_fan(at, way)
	else:
		# Stone shields the far side. An oblique shot peels over the
		# exposed face and a square shot falls back as a splash.
		_glance(at, way, hit.get("normal", -way))


func _glance(at: Vector3, way: Vector3, normal: Vector3) -> void:
	var along := way.slide(normal)
	note("cover")
	splash(at, normal + UP, 9, 1.68, 0.056, Art.WINE, 0.09, 0.9)
	if along.length() >= float(cfg.mist_k):
		_fan(at + normal * 0.08, along.normalized())


func _fan(at: Vector3, dir: Vector3) -> void:
	wave(at, dir, float(cfg.fan_deg), float(cfg.spray_m))
	splashes.append({"at": at, "dir": dir, "born": age})
	note("fanned", at)
	cue("mud_splat", at)


func burst() -> void:
	wave(ev.tip, ev.aim_dir, float(cfg.burst_deg), float(cfg.burst_m))
	cue("rain_blown", ev.tip)


func beam() -> void:
	super()
	cue("rain_fall", ev.tip)


func breathe() -> void:
	var hit: Dictionary = jet.hit
	var f: Fighter = hit.get("fighter")
	if hit.get("ward", false):
		if is_instance_valid(f):
			warded(f, jet.dir, jet.to, "blood")
		return
	if is_instance_valid(f):
		if not struck.has(f.get_instance_id()) and not contact(f, hit.part, jet.to, jet.dir, jet.from, true):
			return
		_fan(jet.to, jet.dir)
	elif hit.is_empty():
		_fan(jet.to, jet.dir)
	else:
		_glance(jet.to, jet.dir, hit.get("n", -(jet.dir as Vector3)))


func wall() -> void:
	upright(true)
	cue("rain_fall", ev.tip)


func raise() -> void:
	upright(false)
	if not posts.is_empty():
		cue("mud_out", posts[0])


func across(foot: Vector3, f: Fighter, p: VoxelPart, at: Vector3) -> void:
	var from := foot + UP * 0.91
	var out := (at - from).slide(UP).normalized()
	if spec.form == "wall":
		out = flat_aim() if out.dot(flat_aim()) >= 0.0 else -flat_aim()
	else:
		# A spurting fountain catches the body from below, sending the
		# rest of the spray out through the far side of the splash.
		out = (out + UP * 0.35).normalized()
	if contact(f, p, at, out, from) and spec.form == "raise":
		wave(at, out, float(cfg.fan_deg), float(cfg.raise_m))


func rune() -> void:
	plate()


func spring(foot: Vector3, f: Fighter) -> void:
	var from := foot + UP * 0.82
	var at := skin_at(f, from)
	var p := brushes(f, at, 0.56) if f is Creature else f.torso
	if contact(f, p, at, flat_aim(), from):
		_fan(at, flat_aim())


func nova() -> void:
	wave(source.torso.global_position, flat_aim(), 180.0, float(cfg.nova_m))
	cue("mud_out", ev.tip)


func imbue() -> void:
	# Grammar already charged the casting arm for the blood body.
	wear()
	cue("rain_blown", ev.tip)


func on_skin(f: Fighter, _part: VoxelPart, at: Vector3, dir: Vector3, _origin: Vector3) -> void:
	# Render on this cast, never on a VoxelPart. An illusion may copy
	# the same garments and geometry, but it does not inherit the stain.
	f.set_meta(STAIN, get_instance_id())
	stains[f.get_instance_id()] = {"body": f, "born": age, "end": age + Tuning.f("combo.red_mist.stain_s")}
	note("stained", f)
	splash(at, -dir + UP * 0.46, 9, 1.85, 0.045, Art.WINE, 0.15, 0.91)


func marked(f: Fighter) -> bool:
	return is_instance_valid(f) and int(f.get_meta(STAIN, 0)) == get_instance_id() and stains.has(f.get_instance_id())


func _clear(id: int) -> void:
	var r: Dictionary = stains[id]
	if is_instance_valid(r.body) and marked(r.body):
		r.body.remove_meta(STAIN)
	stains.erase(id)


func water(at: Vector3, radius: float) -> void:
	for id: int in stains.keys():
		var r: Dictionary = stains[id]
		if not is_instance_valid(r.body) or not marked(r.body):
			continue
		var p := brushes(r.body, at, radius)
		if p != null and sees(at, p.global_position):
			splash(p.global_position, UP, 12, 2.25, 0.06, [Color("6cb2cc"), Color("d2f3ff"), Art.WINE[1]], 0.15, 0.82)
			cue("rain_blown", p.global_position)
			note("washed", r.body)
			_clear(id)


# Only a wash takes pigment off. PairCast's default cold delegates to water.
func cold(_at: Vector3, _r: float) -> void: pass


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "life":
		close_price(at, r, "sealed")


func extra() -> void:
	for p: SolidPieces.Piece in thrown:
		if p.ward_hit and not told.has("ward"):
			note("ward")
	splashes = splashes.filter(func(q): return age - float(q.born) < 0.37)
	for id: int in stains.keys():
		var q: Dictionary = stains[id]
		if not is_instance_valid(q.body) or not q.body.alive or not marked(q.body) or age >= float(q.end):
			_clear(id)


func lingers() -> bool: return not stains.is_empty() or not splashes.is_empty()


func retire() -> void:
	super()
	for id: int in stains.keys():
		_clear(id)
	splashes.clear()


func _exit_tree() -> void:
	for id: int in stains.keys():
		_clear(id)
	super()


func paint(out: Array) -> void:
	Art.paint(out, self)


func glows() -> Array:
	if splashes.is_empty():
		return []
	return [{"at": splashes[-1].at, "c": Art.WINE[2], "r": 2.65, "e": 0.83}]
