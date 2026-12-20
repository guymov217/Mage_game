extends Node3D
## Deliverables for EVERY BODY PART CAN BE CUT AND SEVERED (main.gd --probe ordan_sever_show; drawing, not a test). Spell cuts
## (HitEvent kind "cut" with its edge line, through SpellHits.apply) on wizards in the courtyard at night.
##   SHOT_DIR=dir   where the PNGs go (required for MODE=sheet)
##   MODE=sheet     ANG=across|obl30|behind: three wizards in a row lose the seven parts (hand at the wrist, forearm, upper
##                  arm, foot at the ankle, shin, thigh, head at the neck); then three stills of each: both ends (the
##                  stump on him, his skirt put aside for a leg's; the piece on the ground) and the cut edge on, the blade's
##                  plane drawn across the piece's cut face as a pale line: sever_<ang>_<part>_{stump,piece,profile}.png. ANG also takes
##                  oblN / upN / tiltN / front (as test_ordan_sever_any).
##   MODE=video     one wizard, each of the seven parts in turn (VIDEO: angles of their own; the head standing), each cut drawn
##                  as a pale blade sweeping along its line, the camera close and kept out of him and above the floor, a
##                  caption per cut; run with --write-movie.
##   PHASE=k        (MODE=video) only cut k of the video (0 also shows the title card), on a whole wizard: the video is
##                  rendered in pieces and joined, for the memory.
##   GROUPS=0146,23,5 (MODE=sheet) the SHEET rows each wizard loses (several to a wizard, never two of one limb)
##   ONLY=k         (MODE=sheet) only the k-th wizard of GROUPS, for the memory.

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
const SLOW := 0.3        # (the video: the moment a part comes off, played this slow for SLOW_S seconds of the movie)
const SLOW_S := 1.6
const CAM_MIN := 0.7     # (the sheet: no camera nearer a cut face than this, m: closer, it sat inside his shin)
const PROFILE_DIST := 0.7
const NEAR_CLOTH_M := 0.2   # (the sheet: cloth this near a stump is put out of its still's way)
const ROBE_OFF_M := 0.03    # (the sheet: his trunk's cloth further than this off its box, below his waist, is his skirt)   # (the sheet: the edge-on still of a cut, from this far, m)
const PROFILE_LINE_M := 0.36   # (and the line of the plane drawn across it, this long)
const CAM_CLEAR := 0.8   # (the video: the camera keeps this far (m, level) from his trunk's middle, never inside him)
const CAM_FLOOR := 0.45  # (and this high over the floor)
const LIFT := 0.35       # (the sheet: how high his held trunk is lifted for the photos)
const SPEED := 22.0
const J := 60.0
const SHEET := [["hand", "L"], ["fore", "R"], ["upper", "L"], ["foot", "R"], ["shin", "L"], ["thigh", "R"], ["head", ""]]
const VIDEO := [["hand", "L", "obl30", "A hand off at the wrist - an oblique cut"], ["fore", "R", "across", "A forearm off - a level cut"],
	["upper", "L", "obl45", "An arm off above the elbow - a steep cut"], ["foot", "R", "across", "A foot off at the ankle - a level cut"],
	["shin", "L", "obl30", "A leg off below the knee - an oblique cut"], ["thigh", "L", "behind", "A leg off at the thigh - a cut from behind"],
	["head", "", "tilt30", "The head off at the neck - a slanted cut, standing: death, the round ends"]]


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
	key.light_energy = 1.0
	key.omni_range = 5.0
	add_child(key)
	if mode == "video":
		wizards.append(_wizard(AT, 0))
		var cl := CanvasLayer.new()
		add_child(cl)
		caption = _label(cl, 40, Vector2(60, 40))
		sub = _label(cl, 28, Vector2(60, 100))
	else:
		# (Several parts to a wizard, never two of one limb: three wizards hold the seven, for the memory. GROUPS=0146,23,5:
		# the SHEET rows each wizard loses; ONLY=k: only the k-th wizard of them.)
		var groups := OS.get_environment("GROUPS")
		if groups == "":
			groups = "0146,23,5"
		var only := OS.get_environment("ONLY")
		var gs := groups.split(",")
		for g in gs.size():
			if only == "" or (only.split(",") as Array).has(str(g)):
				var rows := []
				for ch in gs[g]:
					rows.append(int(ch))
				_rows.append(rows)
		for k in _rows.size():
			wizards.append(_wizard(AT + RIGHT * ((float(k) - 0.5 * float(_rows.size() - 1)) * 2.6), k))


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
	# (As test_ordan_sever_any._ve: "oblN" the way slants N degrees down, "upN" up; "tiltN" the edge tilted N degrees down to
	# his front; "behind" / "front" from his back / his front.)
	var v: Vector3 = S
	var e: Vector3 = F
	if a.begins_with("obl") or a.begins_with("up"):
		var r := deg_to_rad(float(a.trim_prefix("obl").trim_prefix("up")))
		v = (S * cos(r) + dn * sin(r) * (1.0 if a.begins_with("obl") else -1.0)).normalized()
	elif a.begins_with("tilt"):
		var r := deg_to_rad(float(a.trim_prefix("tilt")))
		e = (F * cos(r) + dn * sin(r)).normalized()
	elif a == "behind":
		v = F
		e = S
	elif a == "front":
		v = -F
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
	SpellHits.set_edge(ev, w[2])
	ev.mass_kg = J / SPEED
	var host: VoxelPart = s.host
	var np_w: Vector3 = (w[2] as Vector3).cross(w[1]).normalized()
	var res := SpellHits.apply(ev, f, p)
	s.blows = int(s.blows) + 1
	if p.severed and int(s.off) < 0:
		s.off = s.blows
		# (The plane the spell cut along, kept in the host's frame for the stump and in the piece's for its face: _shots.)
		if host != null and is_instance_valid(host):
			var hinv := host.global_transform.basis.orthonormalized().inverse()
			s.np_host = hinv * np_w
			s.e_host = hinv * (w[2] as Vector3)
			s.v_host = hinv * (w[1] as Vector3)
			s.at_host = host.global_transform.affine_inverse() * (w[0] as Vector3)
			if p.has_meta("cut_face"):
				var cf: Vector3 = host.global_transform * (p.get_meta("cut_face") as Vector3)
				print("PLANE %s%s face %.3f m off the blade's plane" % [s.slot, s.side, absf((cf - (w[0] as Vector3)).dot(np_w))])
		s.np_part = (s.e as Vector3).cross(s.v as Vector3).normalized()
	return res


## Both ends of a severed case, world: [the stump (where it hung on the host), the piece].
func _ends(s: Dictionary) -> Array:
	var p: VoxelPart = s.p
	var host: VoxelPart = s.host
	var stump: Vector3 = p.global_position
	if host != null and is_instance_valid(host):
		stump = host.global_transform * (p.get_meta("cut_face") if p.has_meta("cut_face") else host.anchor_point(p))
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
	# (The sheet holds each trunk still once he stands, so both ends face the camera and none lies under him: a photo, not a
	# fight; the video shows him fall.)
	if not done.has("pin") and t >= 1.2:
		done["pin"] = true
		for w: Wizard in wizards:
			w.f.torso.freeze = true
	if cases.is_empty() and t >= 1.4:
		for k in _rows.size():
			var j := 0
			for r: int in _rows[k]:
				var cs := _setup((wizards[k] as Wizard).f, SHEET[r][0], SHEET[r][1], ang)
				cs["spot"] = (float(j) - 0.5 * float((_rows[k] as Array).size() - 1)) * 0.5   # (where its piece is laid: _lay_out)
				cases.append(cs)
				j += 1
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
	if done.has("cut") and not done.has("staged") and t >= float(done.cut) + 1.2:
		done["staged"] = t
		# (He is lifted off the floor, his trunk still held, so a leg's stump hangs clear of it and can be seen from beneath.)
		for w: Wizard in wizards:
			w.f.torso.global_position += Vector3.UP * LIFT
		for s: Dictionary in cases:
			if (s.p as VoxelPart).severed:
				_lay_out(s)
	if done.has("staged") and not done.has("shots") and t >= float(done.staged) + 0.8:
		done["shots"] = true
		_shots()


func _shots() -> void:
	# (The stills: the blood in the air and dripping off him put away first, so the drops do not stand over the cut faces;
	# the stains stay. The video shows the blood fly.)
	for ps in find_children("*", "GPUParticles3D", true, false):
		(ps as GPUParticles3D).visible = false
	for s: Dictionary in cases:
		var nm := "sever_%s_%s%s" % [ang, s.slot, s.side]
		var f: Fighter = s.f
		var faces := _faces(s)
		var dist := 0.85 if s.slot in ["hand", "foot"] else (1.0 if s.slot in ["fore", "head"] else (1.2 if s.slot in ["upper", "shin"] else 1.5))
		# (A leg's stump is under his skirt, an arm's under his sleeve: that cloth is put out of the way for its stills, and back
		# after. Every other piece on the ground is put out of sight while this part's are taken: the severed head stood in
		# front of a forearm's edge-on still, and three wizards' pieces lay in one pile.)
		var hid := _robe_off(f) if s.slot in ["foot", "shin", "thigh"] else (_sleeve_off(f, s.side) if s.slot in ["hand", "fore", "upper"] else [])
		# (And every bit of cloth near the stump, whatever part wears it: the upper arm's stump sat under his robe's shoulder,
		# the foot's under the hem of his robe on the shin, and the stills showed cloth, not the cut.)
		hid.append_array(_near_cloth_off(f, (faces[0] as Array)[0], NEAR_CLOTH_M))
		var others := _others_hidden(s)
		for k in 3:
			if k == 2:
				await _profile(s, nm)
				continue
			var fc: Array = faces[k]
			# (A three-quarter view onto the cut face, the part's shape beside it: the face, and the piece whole.)
			var d := ((fc[1] as Vector3).normalized() + FWD * 0.7 + RIGHT * 0.35).normalized()
			var look: Vector3 = fc[0]
			if k == 1:
				look = look.lerp(_centre(s.p), 0.4)
			var dk := maxf(CAM_MIN, dist * 0.7) if k == 0 else dist   # (the stump on him: closer, it was a speck by his side)
			if k == 0 and (fc[1] as Vector3).normalized().y < -0.3:
				# (A stump facing down - under the sleeve or the skirt - is seen from beneath it, close in.)
				dk = clampf((look.y - 0.12) / 0.95, CAM_MIN, dist)
			var lo_y := (0.12 - look.y) / dk   # (the camera stays above the floor)
			if d.y < lo_y:
				d.y = lo_y
				d = d.normalized()
			d = _clear_view(look, d, dk, s, k == 1)
			_frame_on(look, d, dk, 0.0, 0.0)
			# (The sheet's key light stands back and above, soft: close in, the white bone bloomed.)
			key.position = look + (cam.position - look).normalized() * 1.8 + Vector3(0, 1.0, 0)
			key.light_energy = 0.8
			key.omni_range = 6.0
			for q in 4:
				await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			if img != null and shot_dir != "":
				img.save_png(shot_dir.path_join(nm + ("_stump" if k == 0 else "_piece") + ".png"))
		for hp: Array in hid:
			FineBody.show_cells(hp[0], hp[1], true)
		for o: Node3D in others:
			o.visible = true
		print("SHOT %s off=%d blows=%d state=%s" % [nm, int(s.off), int(s.blows), f.state])
	# (The row as a whole, from the front and above.)
	var mid := AT + Vector3(0, 0.9, 0)
	_frame_on(mid, FWD * 1.0 + Vector3.UP * 0.55, 2.6 * float(cases.size()) * 0.62 + 2.0, 0.0, 0.0)
	for q in 4:
		await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	if im != null and shot_dir != "":
		im.save_png(shot_dir.path_join("sever_%s_row_%s.png" % [ang, OS.get_environment("ONLY").replace(",", "")]))
	Physique.forced = ""
	get_tree().quit(0)


## The loose sleeve (cloth further than its build's shell_max off the box) of his arm on `side`, not drawn, for a still of
## an arm's stump: [[part, the cells put away]], as _robe_off.
func _sleeve_off(f: Fighter, side: String) -> Array:
	var out := []
	for pn in ["upperArm" + side, "forearm" + side]:
		var a: VoxelPart = f.by_name.get(pn)
		if a == null or not is_instance_valid(a) or a.severed or a.fine.is_empty():
			continue
		var gone: Dictionary = a.fine.get("gone", {})
		var cells := []
		for c in FineBody.loose_cloth(a):
			if not gone.has(c):
				cells.append(c)
		FineBody.show_cells(a, cells, false)
		out.append([a, cells])
	return out


## Every other case's piece (and what hangs on it) and every loose lump on the ground put out of sight for case `s`'s
## stills: the Node3Ds hidden, to show again.
func _others_hidden(s: Dictionary) -> Array:
	var mine := {}
	var q := [s.p]
	while not q.is_empty():
		var b: VoxelPart = q.pop_back()
		mine[b] = true
		for ch in b.child_parts:
			if is_instance_valid(ch) and not mine.has(ch):
				q.append(ch)
	var out := []
	for o: Dictionary in cases:
		var p: VoxelPart = o.p
		if o == s or not p.severed:
			continue
		var stack := [p]
		while not stack.is_empty():
			var b: VoxelPart = stack.pop_back()
			if mine.has(b) or not b.visible:
				continue
			b.visible = false
			out.append(b)
			for ch in b.child_parts:
				if is_instance_valid(ch):
					stack.append(ch)
	for ch in find_children("*", "Node3D", true, false):
		if ch is Chunk and (ch as Node3D).visible:
			(ch as Node3D).visible = false
			out.append(ch)
	return out


## A way `d` (from `look`) for the camera at `dist` with nothing but the case's own part, its host or his trunk between it
## and the cut face (a physics ray, from the camera to the face): else turned round him in steps (and up) until there is
## (the sheet: the level foot's stump was filmed from inside his other leg). `piece`: the piece's face (only the piece may
## be hit).
func _clear_view(look: Vector3, d: Vector3, dist: float, s: Dictionary, piece: bool) -> Vector3:
	var ok := {}
	ok[(s.p as VoxelPart).get_rid()] = true
	if not piece:
		var host: VoxelPart = s.host
		if host != null and is_instance_valid(host):
			ok[host.get_rid()] = true
	var space := get_world_3d().direct_space_state
	var ex: Array[RID] = []
	for b in find_children("*", "CollisionObject3D", true, false):
		if not (b as Node3D).is_visible_in_tree():
			ex.append((b as CollisionObject3D).get_rid())
	for turn in [0.0, 30.0, -30.0, 60.0, -60.0, 90.0, -90.0, 130.0, -130.0, 180.0]:
		for up in [0.0, 0.35]:
			var w := d.rotated(Vector3.UP, deg_to_rad(turn))
			w.y += up
			w = w.normalized()
			var from := look + w * dist
			if from.y < 0.1:
				continue
			var rq := PhysicsRayQueryParameters3D.create(from, look - w * 0.02)
			rq.exclude = ex
			var hit := space.intersect_ray(rq)
			if hit.is_empty() or ok.has((hit.collider as CollisionObject3D).get_rid()) or (hit.position as Vector3).distance_to(look) < 0.06:
				return w
	return d


## Every cloth fine voxel of `f` (any part's: the robe, sleeves, hem, boots' cuffs) within `r` m of `at` (world) not drawn,
## for a stump's still: [[part, the cells put away]], as _robe_off. Drawing only: under the cloth the body is whole.
func _near_cloth_off(f: Fighter, at: Vector3, r: float) -> Array:
	var out := []
	for a: VoxelPart in f.parts:
		if a == null or not is_instance_valid(a) or a.severed or a.fine.is_empty() or not a.fine.has("xf"):
			continue
		var gone: Dictionary = a.fine.get("gone", {})
		var x0: Array = a.fine.get("xf0", a.fine.xf)
		var cells := []
		for c in (a.fine.get("over", PackedInt32Array()) as PackedInt32Array):
			if not gone.has(c) and a.to_global((x0[c] as Transform3D).origin).distance_to(at) < r:
				cells.append(c)
		if not cells.is_empty():
			FineBody.show_cells(a, cells, false)
			out.append([a, cells])
	return out


## His loose robe below the waist (the skirt's shares on his trunk and his legs) not drawn, for a still of a leg's stump:
## [[part, the cells put away]] to draw again (only those that were drawn).
func _robe_off(f: Fighter) -> Array:
	var out := []
	for pn in ["torso", "thighL", "thighR", "shinL", "shinR"]:
		var a: VoxelPart = f.torso if pn == "torso" else f.by_name.get(pn)
		if a == null or not is_instance_valid(a) or a.severed:
			continue
		var gone: Dictionary = a.fine.get("gone", {})
		var cells := []
		var x0: Array = a.fine.get("xf0", a.fine.get("xf", []))
		for c in FineBody.loose_cloth(a, ROBE_OFF_M if pn == "torso" else -1.0):
			# (The trunk's: only its skirt, below his waist, not the robe over his chest and back.)
			if not gone.has(c) and (pn != "torso" or a.to_global((x0[c] as Transform3D).origin).y < f.torso.global_position.y):
				cells.append(c)
		FineBody.show_cells(a, cells, false)
		out.append([a, cells])
		print("ROBE OFF %s: %d fine voxels" % [pn, cells.size()])
	return out


## The cut seen edge on (the sheet's third still of a part): the piece that came off, laid on the floor, seen along the
## blade's edge line (square to the limb and to the blade's way), the plane the spell cut along drawn across it as a thin
## pale line through its cut face (seen edge on, a plane is a line): the cut face lies on it, at whatever angle the blow
## came. (On him the stump is under his sleeve or his skirt; the piece lies clear.)
func _profile(s: Dictionary, nm: String) -> void:
	var p: VoxelPart = s.p
	var pb := p.global_transform.basis.orthonormalized()
	var e: Vector3 = (pb * (s.e as Vector3)).normalized()
	var v: Vector3 = (pb * (s.v as Vector3)).normalized()
	var n: Vector3 = e.cross(v).normalized()
	var at: Vector3 = (_faces(s)[1] as Array)[0]
	# (From the side of the edge line nearer the row's camera, a touch above the floor.)
	var from := e if e.dot(FWD) >= 0.0 else -e
	from.y = maxf(from.y, 0.15)
	from = from.normalized()
	if (at + from * PROFILE_DIST).y < 0.12:
		from.y += (0.12 - (at + from * PROFILE_DIST).y) / PROFILE_DIST
		from = from.normalized()
	var line := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(PROFILE_LINE_M, 0.004, 0.01)
	line.mesh = bm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.55, 0.95, 1.0)
	line.material_override = m
	add_child(line)
	line.global_transform = Transform3D(Basis(v, n, e), at)
	_frame_on(at, from, PROFILE_DIST, 0.0, 0.0)
	key.position = at + (cam.position - at).normalized() * 1.8 + Vector3(0, 1.0, 0)
	for q in 4:
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null and shot_dir != "":
		img.save_png(shot_dir.path_join(nm + "_profile.png"))
	line.queue_free()


## The middle of a part's live voxels (world).
func _centre(p: VoxelPart) -> Vector3:
	var lps := p.local_positions()
	var c := Vector3.ZERO
	var n := 0
	for i in lps.size():
		if p.alive[i]:
			c += lps[i]
			n += 1
	return p.global_transform * (c / float(maxi(1, n)))


## The piece laid on the floor in front of him, its cut face up and turned to the camera (the sheet: under his robe, or under
## him, it could not be seen); held there. A thigh's shin goes with it, as it hangs on it.
func _lay_out(s: Dictionary) -> void:
	var p: VoxelPart = s.p
	var f: Fighter = s.f
	var faces := _faces(s)
	var n_now: Vector3 = (faces[1][1] as Vector3).normalized()
	var want := (Vector3.UP + FWD * 0.55).normalized()
	var q := Quaternion(n_now, want)
	var pieces := [p]
	var k := 0
	while k < pieces.size():
		for ch in (pieces[k] as VoxelPart).child_parts:
			if is_instance_valid(ch) and not pieces.has(ch):
				pieces.append(ch)
		k += 1
	var face_w: Vector3 = faces[1][0]
	var spot: Vector3 = f.torso.global_position * Vector3(1, 0, 1) + FWD * 0.75 + RIGHT * float(s.get("spot", 0.0))
	var T := Transform3D(Basis(q), Vector3.ZERO)
	T = Transform3D(Basis.IDENTITY, spot) * T * Transform3D(Basis.IDENTITY, -face_w)
	var lo := INF
	for b: VoxelPart in pieces:
		var nt: Transform3D = T * b.global_transform
		var lps := b.local_positions()
		for i in lps.size():
			if b.alive[i]:
				lo = minf(lo, (nt * (lps[i] as Vector3)).y)
	T = Transform3D(Basis.IDENTITY, Vector3(0, 0.02 - lo, 0)) * T
	for b: VoxelPart in pieces:
		b.freeze = true
		b.linear_velocity = Vector3.ZERO
		b.angular_velocity = Vector3.ZERO
		b.global_transform = T * b.global_transform


## Both cut faces of a severed case, world: [[the stump's face (on him), its outward normal], [the piece's face, its outward
## normal]]. The stump's is where it bleeds from (the part's "cut_face", in the host's frame); the piece's is the middle of
## its voxels nearest the plane the spell cut along.
func _faces(s: Dictionary) -> Array:
	var p: VoxelPart = s.p
	var host: VoxelPart = s.host
	var hb := host.global_transform.basis.orthonormalized()
	var at_h: Vector3 = p.get_meta("cut_face") if p.has_meta("cut_face") else host.anchor_point(p)
	var stump: Vector3 = host.global_transform * at_h
	var n_h: Vector3 = hb * (s.get("np_host", Vector3.UP) as Vector3)
	if n_h.dot(stump - host.global_transform * host.ca) < 0.0:
		n_h = -n_h
	var vfs := p.vf * p.part_scale
	var lps := p.local_positions()
	var np: Vector3 = s.get("np_part", Vector3.UP)
	var c: Vector3 = (s.lp as Vector3) + (s.v as Vector3) * 0.5 * vfs
	var cen := Vector3.ZERO
	var n := 0
	for i in lps.size():
		if p.alive[i]:
			cen += lps[i]
			n += 1
	cen /= float(maxi(1, n))
	if np.dot(cen - c) > 0.0:
		np = -np   # (outward: away from the piece's middle)
	var face := Vector3.ZERO
	var m := 0
	var lo := INF
	for i in lps.size():
		if p.alive[i]:
			lo = minf(lo, -((lps[i] as Vector3) - c).dot(np))
	for i in lps.size():
		if p.alive[i] and -((lps[i] as Vector3) - c).dot(np) < lo + 2.0 * vfs:
			face += lps[i]
			m += 1
	face = p.global_transform * (face / float(maxi(1, m)))
	return [[stump, n_h], [face, p.global_transform.basis.orthonormalized() * np]]


# ------------------------------------------------------------------------------------------------ the video

var _phase := -1
var _ph_t := 0.0
var _blade: MeshInstance3D
var _sweep := {}
var _hold := -1.0
var _end_at := -1.0


## The head off (the video): the round's end is held on both cut ends. The fall followed first (as every part's); then the
## stump on his shoulders, seen down along its cut (flesh round the top of the spine); then the head where it lies, its cut
## face toward the camera (from low and to the side, if it lies face down), blood pooling at its neck. False: not yet.
func _head_hold(s: Dictionary, w: Wizard, dt: float) -> bool:
	if not _sweep.has("sev_rt"):
		_sweep["sev_rt"] = _rt
	var since := _rt - float(_sweep.sev_rt)
	if since < 2.0:
		return false
	var fc := _faces(s)
	if not _sweep.has("pool") and Fx.current != null:
		_sweep["pool"] = true
		var hf: Vector3 = (fc[1] as Array)[0]
		Fx.current.pool(Vector3(hf.x, 0.01, hf.z), 0.22)
		Fx.current.blood_at(Vector3(hf.x, 0.01, hf.z), 0.3)
	var look: Vector3
	var from: Vector3
	var dist := 0.75
	if since < 3.5:
		look = (fc[0] as Array)[0]
		var n: Vector3 = (fc[0] as Array)[1]
		# (Down onto it from above, along the neck's line as he lies: from his front, as he lay face down, the camera went
		# under the floor and grazed it.)
		from = n.normalized()
		from.y = maxf(from.y, 0.0)
		from = (from + Vector3.UP * 0.9).normalized()
		caption.text = "Both ends: the stump on his shoulders"
	else:
		look = (fc[1] as Array)[0]
		var n: Vector3 = (fc[1] as Array)[1]
		from = n.normalized()
		if from.y < 0.2:
			# (Lying cut face down or on its side: from low and to the side, onto the rim of the cut.)
			from.y = 0.0
			from = (from.normalized() if from.length() > 0.1 else Vector3(1, 0, 0)) + Vector3.UP * 0.35
			from = from.normalized()
		dist = 0.6
		caption.text = "Both ends: the head, cut face up - flesh and the top of the spine"
	if (look + from * dist).y < 0.12:
		from.y += (0.12 - (look + from * dist).y) / dist
		from = from.normalized()
	# (Each end's view chosen once, as the hold turns to it, where nothing but that end stands between the camera and its cut
	# and the camera is in no body - the stump's view sat inside his arm, and the camera swept through him on its way - then
	# cut to, not swept to.)
	var key_ := "hold_stump" if since < 3.5 else "hold_head"
	if not _sweep.has(key_):
		_sweep[key_] = _open_view(look, from, dist, (w.f.torso if since < 3.5 else s.p) as VoxelPart)
	_frame_on(look, _sweep[key_], dist, 0.0, dt)
	return true


## A way from `look` for a camera `dist` off: `d` turned round (and up) in steps until the camera is in no body and the line
## from it to `look` meets nothing on the way but `mine` (or ends within a few cm of `look`). Else `d`.
func _open_view(look: Vector3, d: Vector3, dist: float, mine: VoxelPart) -> Vector3:
	var space := get_world_3d().direct_space_state
	var ex: Array[RID] = []
	for b in find_children("*", "CollisionObject3D", true, false):
		if not (b as Node3D).is_visible_in_tree():
			ex.append((b as CollisionObject3D).get_rid())
	for up in [0.0, 0.3, 0.6]:
		for turn in [0.0, 25.0, -25.0, 50.0, -50.0, 80.0, -80.0, 115.0, -115.0, 150.0, -150.0, 180.0]:
			var w := d.rotated(Vector3.UP, deg_to_rad(turn))
			w.y += up
			w = w.normalized()
			var from := look + w * dist
			if from.y < 0.12:
				continue
			var pq := PhysicsPointQueryParameters3D.new()
			pq.position = from
			pq.exclude = ex
			if not space.intersect_point(pq, 1).is_empty():
				continue   # (the camera inside a body)
			var rq := PhysicsRayQueryParameters3D.create(from, look - w * 0.01)
			rq.exclude = ex
			var hit := space.intersect_ray(rq)
			if hit.is_empty() or (hit.collider == mine) or (hit.position as Vector3).distance_to(look) < 0.07:
				return w
	return d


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


var _rt := 0.0           # (real, the movie's, time: t runs slow in the slow motion)
var _slow_until := -1.0


func _video(dt: float) -> void:
	if _blade == null:
		_blade = _blade_mesh()
	_rt += dt / maxf(0.01, Engine.time_scale)
	Engine.time_scale = SLOW if _rt < _slow_until else 1.0
	if _rt >= _slow_until and sub != null and sub.text.ends_with("  (slow motion)"):
		sub.text = sub.text.trim_suffix("  (slow motion)")
	var w: Wizard = wizards[0]
	# (The last cut done: quit once its hold is over. Checked first: below, the next frame went on filming the last cut,
	# and a movie never ended until its timeout killed it.)
	if _end_at >= 0.0:
		if t >= _end_at:
			Physique.forced = ""
			get_tree().quit(0)
		return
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
	# (From his front and the limb's outer side, against the blade's way and a little above: square on, a cut from
	# behind was watched from straight above, the robe and his arms in the way.)
	var out: Vector3 = p.global_position - w.f.torso.global_position
	out.y = 0.0
	out = out.normalized() if out.length() > 0.05 else w.f.torso.global_transform.basis.orthonormalized() * Vector3(1, 0, 0)
	var way: Vector3 = wv[1]
	way.y = 0.0
	var from := front * 0.7 + out * 0.6 - way * 0.35 + Vector3.UP * (0.15 if s.slot in ["thigh", "shin", "foot"] else 0.35)
	var dist := 1.7 if s.slot == "thigh" else (1.5 if s.slot in ["foot", "shin"] else 1.15)
	if p.severed and s.slot == "head" and _head_hold(s, w, dt):
		pass
	elif p.severed:
		# (Off: the camera stays on the side it watched the cut from, steps back as the piece leaves the stump so both stay
		# in frame, and keeps above the floor and out of him: it followed the middle of the two ends into his trunk and,
		# with the head rolling away, under the floor.)
		if not _sweep.has("cam0"):
			_sweep["cam0"] = cam.position
		var e0: Vector3 = ends[0]
		var e1: Vector3 = ends[1]
		var mid := e0.lerp(e1, 0.5)
		var side: Vector3 = (_sweep.cam0 as Vector3) - e0
		side.y = maxf(side.y, 0.25 * side.length())
		# (Both ends kept inside the frame: the camera backs off while either is near its edge - a forearm landed half out of the
		# bottom of it.)
		var vp := get_viewport().get_visible_rect().size
		var edge := false
		for e: Vector3 in [e0, e1]:
			var sp := cam.unproject_position(e)
			if cam.is_position_behind(e) or sp.x < vp.x * 0.1 or sp.x > vp.x * 0.9 or sp.y < vp.y * 0.12 or sp.y > vp.y * 0.85:
				edge = true
		_sweep["extra"] = minf(2.0, float(_sweep.get("extra", 0.0)) + (1.2 * dt / maxf(0.05, Engine.time_scale) if edge else 0.0))
		var want := e0 + side.normalized() * (clampf(e0.distance_to(e1) * 1.4 + 0.8, dist, 3.4) + float(_sweep.extra))
		var trunk: Vector3 = w.f.torso.global_position
		var off := want - trunk
		off.y = 0.0
		if off.length() < CAM_CLEAR:
			want += off.normalized() * (CAM_CLEAR - off.length()) if off.length() > 0.001 else front * CAM_CLEAR
		want.y = maxf(want.y, CAM_FLOOR)
		cam.position = cam.position.lerp(want, 1.0 - exp(-2.0 * dt / maxf(0.05, Engine.time_scale)))
		if cam.position.distance_to(mid) > 0.05:
			cam.look_at(mid)
		key.position = cam.position + Vector3(0, 0.6, 0) + (mid - cam.position) * 0.3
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
					sub.text += " - flesh and bone at both ends" + (" - he is dead, the round is over" if s.slot == "head" else "") + "  (slow motion)"
					_slow_until = _rt + SLOW_S
					Engine.time_scale = SLOW
					_hold = t + (4.4 if s.slot == "head" else 2.4)
	if int(s.blows) >= 10 and _hold < 0.0:
		_hold = t + 1.0
