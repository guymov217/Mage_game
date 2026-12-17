extends Node3D
## Deliverables for EVERY BODY PART CAN BE CUT AND SEVERED (main.gd --probe ordan_sever_show; drawing, not a test). Spell cuts
## (HitEvent kind "cut" with its edge line, through SpellHits.apply) on wizards in the courtyard at night.
##   SHOT_DIR=dir   where the PNGs go (required for MODE=sheet)
##   MODE=sheet     ANG=across|obl30|behind: seven wizards in a row, each loses one part (hand at the wrist, forearm, upper
##                  arm, foot at the ankle, shin, thigh, head at the neck); then a still of each, framed on both ends (the
##                  stump on him and the piece on the ground): sever_<ang>_<part>.png
##   MODE=video     one wizard: a hand at the wrist (oblique), the other forearm (level), a leg at the thigh (from behind),
##                  the head at the neck (oblique), each cut drawn as a pale blade sweeping along its line, the camera close,
##                  a caption per cut; run with --write-movie.
##   PHASE=k        (MODE=video) only cut k of the video (0 also shows the title card), on a whole wizard: the video is
##                  rendered in pieces and joined, for the memory.
##   ONLY=i,j       (MODE=sheet) only those parts of the row, for the memory.

var court: Courtyard
var cam: Camera3D
var key: OmniLight3D
var t := 0.0
var shot_dir := OS.get_environment("SHOT_DIR")
var mode := OS.get_environment("MODE")
var ang := OS.get_environment("ANG")
var wizards: Array = []
var cases: Array = []
var done := {}
var caption: Label
var _rows: Array = []
var sub: Label
const AT := Vector3(-7.0, 0.0, 0.0)
const FWD := Vector3(1.0, 0.0, 0.0)
const RIGHT := Vector3(0.0, 0.0, -1.0)
const SPEED := 22.0
const J := 60.0
const SHEET := [["hand", "L"], ["fore", "R"], ["upper", "L"], ["foot", "R"], ["shin", "L"], ["thigh", "R"], ["head", ""]]
const VIDEO := [["hand", "L", "obl30", "A hand off at the wrist - an oblique cut"], ["fore", "R", "across", "A forearm off - a level cut"],
	["thigh", "L", "behind", "A leg off at the thigh - a cut from behind"], ["head", "", "obl30", "The head off at the neck - an oblique cut: death, the round ends"]]


func _ready() -> void:
	seed(11)
	if ang == "":
		ang = "across"
	court = Courtyard.new()
	add_child(court)
	court.build(DisplayServer.get_name() == "headless")
	cam = court.cam
	cam.fov = 40.0
	key = OmniLight3D.new()
	key.light_color = Color(1.0, 0.96, 0.9)
	key.light_energy = 1.6
	key.omni_range = 5.0
	add_child(key)
	if mode == "video":
		wizards.append(_wizard(AT, 0))
		var cl := CanvasLayer.new()
		add_child(cl)
		caption = _label(cl, 40, Vector2(60, 40))
		sub = _label(cl, 28, Vector2(60, 100))
	else:
		var only := OS.get_environment("ONLY")   # (e.g. "0,1,2": some of SHEET, for the memory)
		for i in SHEET.size():
			if only == "" or (only.split(",") as Array).has(str(i)):
				_rows.append(i)
		for k in _rows.size():
			wizards.append(_wizard(AT + RIGHT * ((float(k) - 0.5 * float(_rows.size() - 1)) * 2.6), _rows[k]))


func _label(cl: CanvasLayer, size: int, at: Vector2) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1, 1, 1))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 8)
	l.position = at
	cl.add_child(l)
	return l


func _wizard(at: Vector3, i: int) -> Wizard:
	var ids := ["adept", "scholar", "master"]
	var id: String = ids[i % 3]
	var robe_hex := String(WizardLook.identity(id).get("robe_hex", "#4a4f63"))
	var w := Wizard.spawn(court, at, at + FWD * 5.0, Color.html(robe_hex), i % 2, "ice", "Wizard %d" % i, id)
	return w


# ------------------------------------------------------------------------------------------------ the cut (as the gate suite)

func _part(f: Fighter, slot: String, side: String) -> VoxelPart:
	match slot:
		"head":
			return f.head
		"upper":
			return f.by_name["upperArm" + side]
		"fore", "hand":
			return f.by_name["forearm" + side]
		"thigh":
			return f.by_name["thigh" + side]
		_:
			return f.by_name["shin" + side]


func _setup(f: Fighter, slot: String, side: String, a: String) -> Dictionary:
	var p := _part(f, slot, side)
	var ra: Array = p._root_axis()
	var A := Vector3.ZERO
	A[int(ra[0])] = -1.0 if bool(ra[1]) else 1.0
	var binv := p.global_transform.basis.orthonormalized().inverse()
	var F: Vector3 = binv * (f.torso.global_transform.basis.orthonormalized() * Vector3(0, 0, 1))
	F = (F - A * F.dot(A)).normalized()
	var S: Vector3
	if p == f.head:
		S = A.cross(F).normalized()
	else:
		var to_c: Vector3 = binv * (f.torso.global_position - p.global_position)
		to_c = to_c - A * to_c.dot(A) - F * to_c.dot(F)
		S = to_c.normalized() if to_c.length() > 1e-4 else A.cross(F).normalized()
	var down: Vector3 = binv * Vector3.DOWN
	var dn := A if down.dot(A) >= 0.0 else -A
	var vfs := p.vf * p.part_scale
	var lps := p.local_positions()
	var lo := INF
	var hi := -INF
	for i in lps.size():
		lo = minf(lo, (lps[i] as Vector3).dot(A))
		hi = maxf(hi, (lps[i] as Vector3).dot(A))
	var st := lo + vfs if slot == "head" else lo + (0.7 if slot in ["hand", "foot"] else 0.5) * (hi - lo)
	var c := Vector3.ZERO
	var n := 0
	for i in lps.size():
		if absf((lps[i] as Vector3).dot(A) - st) < vfs:
			c += lps[i]
			n += 1
	c /= float(maxi(1, n))
	var v: Vector3 = S
	var e: Vector3 = F
	if a == "obl30":
		v = (S * cos(deg_to_rad(30.0)) + dn * sin(deg_to_rad(30.0))).normalized()
	elif a == "behind":
		v = F
		e = S
	var np := e.cross(v).normalized()
	var best := INF
	var at := c
	for i in lps.size():
		var d: Vector3 = (lps[i] as Vector3) - c
		if absf(d.dot(np)) < vfs and absf(d.dot(e)) < 0.6 * vfs and d.dot(v) < best:
			best = d.dot(v)
			at = lps[i]
	return {"f": f, "p": p, "slot": slot, "side": side, "v": v, "e": e, "lp": at - v * 0.5 * vfs, "blows": 0, "off": -1, "host": p.parent_part}


func _world(s: Dictionary) -> Array:
	var p: VoxelPart = s.p
	var b := p.global_transform.basis.orthonormalized()
	return [p.global_transform * (s.lp as Vector3), (b * (s.v as Vector3)).normalized(), (b * (s.e as Vector3)).normalized()]


func _strike(s: Dictionary) -> Dictionary:
	var f: Fighter = s.f
	var p: VoxelPart = s.p
	p.hp = 1000.0
	f.torso.hp = 1000.0
	if p != f.head:
		f.head.hp = 1000.0
	f.blood = 100.0
	var w := _world(s)
	var ev := HitEvent.new()
	ev.kind = "cut"
	ev.school = "ice"
	ev.point = w[0]
	ev.velocity = (w[1] as Vector3) * SPEED
	ev.edge = w[2]
	ev.mass_kg = J / SPEED
	var res := SpellHits.apply(ev, f, p)
	s.blows = int(s.blows) + 1
	if p.severed and int(s.off) < 0:
		s.off = s.blows
	return res


## Both ends of a severed case, world: [the stump (where it hung on the host), the piece].
func _ends(s: Dictionary) -> Array:
	var p: VoxelPart = s.p
	var host: VoxelPart = s.host
	var stump: Vector3 = host.global_transform * host.anchor_point(p) if host != null and is_instance_valid(host) else p.global_position
	var piece := Vector3.ZERO
	var n := 0
	var lps := p.local_positions()
	for i in lps.size():
		if p.alive[i]:
			piece += lps[i]
			n += 1
	piece = p.global_transform * (piece / float(maxi(1, n)))
	return [stump, piece]


func _frame_on(look: Vector3, from_dir: Vector3, dist: float, rate: float, dt: float) -> void:
	var want := look + from_dir.normalized() * dist
	var k := 1.0 if rate <= 0.0 else 1.0 - exp(-rate * dt)
	cam.position = cam.position.lerp(want, k)
	if cam.position.distance_to(look) > 0.05:
		cam.look_at(look)
	key.position = cam.position + Vector3(0, 0.6, 0) + (look - cam.position) * 0.3


# ------------------------------------------------------------------------------------------------ the sheet

var _next_blow := 1.5
func _physics_process(dt: float) -> void:
	t += dt
	if mode == "video":
		_video(dt)
		return
	if cases.is_empty() and t >= 1.4:
		for k in _rows.size():
			cases.append(_setup((wizards[k] as Wizard).f, SHEET[_rows[k]][0], SHEET[_rows[k]][1], ang))
		print("CUT start t=%.2f" % t)
	if not cases.is_empty() and t >= _next_blow and not done.has("cut"):
		_next_blow = t + 0.12
		var any := false
		for s: Dictionary in cases:
			if not (s.p as VoxelPart).severed and int(s.blows) < 10:
				_strike(s)
				any = true
		if not any:
			done["cut"] = t
			print("CUT done t=%.2f" % t)
	if done.has("cut") and not done.has("shots") and t >= float(done.cut) + 2.5:
		done["shots"] = true
		_shots()


func _shots() -> void:
	for s: Dictionary in cases:
		var nm := "sever_%s_%s%s" % [ang, s.slot, s.side]
		var ends := _ends(s)
		var mid: Vector3 = ((ends[0] as Vector3) + (ends[1] as Vector3)) * 0.5
		var sep: float = (ends[0] as Vector3).distance_to(ends[1])
		var f: Fighter = s.f
		var front: Vector3 = f.torso.global_transform.basis.orthonormalized() * Vector3(0, 0, 1)
		front.y = 0.0
		front = front.normalized() if front.length() > 0.1 else FWD
		_frame_on(mid, front * 0.9 + Vector3.UP * 0.75 + (FWD.cross(Vector3.UP)) * 0.25, maxf(1.35, sep * 1.7 + 0.6), 0.0, 0.0)
		for k in 3:
			await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img != null and shot_dir != "":
			img.save_png(shot_dir.path_join(nm + ".png"))
		print("SHOT %s off=%d blows=%d sep=%.2f state=%s" % [nm, int(s.off), int(s.blows), sep, f.state])
	Physique.forced = ""
	get_tree().quit(0)


# ------------------------------------------------------------------------------------------------ the video

var _phase := -1
var _ph_t := 0.0
var _blade: MeshInstance3D
var _sweep := {}
var _hold := -1.0
var _end_at := -1.0


func _blade_mesh() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.42, 0.008, 0.07)
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.75, 0.93, 1.0, 0.85)
	m.emission_enabled = true
	m.emission = Color(0.45, 0.85, 1.0)
	m.emission_energy_multiplier = 1.6
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	mi.visible = false
	add_child(mi)
	return mi


func _video(dt: float) -> void:
	if _blade == null:
		_blade = _blade_mesh()
	var w: Wizard = wizards[0]
	var only := OS.get_environment("PHASE")   # (one cut of VIDEO only, on a whole wizard: the video made in pieces, for the memory)
	if only != "" and _phase < 0:
		_phase = int(only) - 1
		_ph_t = t
	if t < 1.2 and (only == "" or only == "0"):
		_frame_on(AT + Vector3(0, 1.1, 0), FWD + Vector3.UP * 0.3, 3.0, 0.0, dt)
		caption.text = "Every part can be severed, the head included, from any angle"
		sub.text = "Spell cuts along their own edge line - two stages: broken or deep-cut first, then off"
		return
	if _phase < 0 or (_hold >= 0.0 and t >= _hold) or (only != "" and _phase == int(only) - 1):
		_phase += 1
		_hold = -1.0
		if _phase >= VIDEO.size() or (only != "" and _phase > int(only)):
			if _end_at < 0.0:
				_end_at = t + 0.1
			if t >= _end_at:
				Physique.forced = ""
				get_tree().quit(0)
			return
		var ph: Array = VIDEO[_phase]
		cases = [_setup(w.f, ph[0], ph[1], ph[2])]
		caption.text = ph[3]
		sub.text = ""
		_ph_t = t
		_sweep = {}
	var s: Dictionary = cases[0]
	var p: VoxelPart = s.p
	var ends := _ends(s)
	var wv := _world(s)
	var front: Vector3 = w.f.torso.global_transform.basis.orthonormalized() * Vector3(0, 0, 1)
	var from := (front * 0.8 - (wv[1] as Vector3) * 0.7 + Vector3.UP * 0.45)
	var dist := 1.7 if s.slot == "thigh" else 1.15
	if p.severed:
		var mid: Vector3 = ((ends[0] as Vector3) + (ends[1] as Vector3)) * 0.5
		_frame_on(mid, from, maxf(dist, (ends[0] as Vector3).distance_to(ends[1]) * 1.5 + 0.4), 2.5, dt)
	else:
		_frame_on(wv[0], from, dist, 4.0, dt)
	# A blow every 0.9 s: the blade sweeps in along its line for 0.3 s and lands.
	if not p.severed and _hold < 0.0:
		var since := t - _ph_t - 0.6
		if since >= 0.0:
			var k := fmod(since, 0.9)
			var n := int(since / 0.9)
			if k < 0.3 and int(s.blows) == n:
				var u := k / 0.3
				var a := (wv[0] as Vector3) - (wv[1] as Vector3) * 0.9
				var b := (wv[0] as Vector3)
				_blade.visible = true
				_blade.global_position = a.lerp(b, u)
				var x := wv[2] as Vector3
				var y := (wv[1] as Vector3).cross(x).normalized()
				_blade.global_basis = Basis(x, y, (wv[1] as Vector3))
			elif int(s.blows) == n:
				_blade.visible = false
				var res := _strike(s)
				var what := "off" if p.severed else ("held on - stage one (deep cut / broken bone)" if res.get("stage_one", false) else ("hanging" if p.hanging else ("bone broken" if p.fracture >= 2 else "cut deeper")))
				sub.text = "cut %d: %s" % [int(s.blows), what]
				print("VIDEO t=%.2f %s%s cut %d: %s" % [t, s.slot, s.side, int(s.blows), what])
				if p.severed:
					sub.text += " - flesh and bone at both ends" + (" - he is dead" if s.slot == "head" else "")
					_hold = t + (3.6 if s.slot == "head" else 2.4)
	if int(s.blows) >= 10 and _hold < 0.0:
		_hold = t + 1.0
