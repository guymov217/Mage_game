extends "res://tests/vfx_rune.gd"
## Runes film for Guy ("תוודא שכל רונה עושה השפעה אחרת, וגם שיהיה הדף תלוי בסוג הרונה"): the 7 MVP runes IN PLAY, one after
## another on the VFX lab's stage. Not in the gate. Per school: the caster carves a medium rune 5 m in front of him (its RuneFx,
## bible 4.5; the blades have no RuneFx yet: RuneTrap's placeholder ring), the dummy wizard walks onto it from beyond, his
## foot trips it, and the RuneTrap does the rest: its blows on the legs through HitQueue (can_sever false), its statuses,
## its hold, and its own push through Knockback (data/runes.json) on the burst's own frame (RuneTrap.attach_fx). Seen from
## the side, wide enough for the whole flight; captioned with the rune's game name, what it does, and after the push the
## numbers measured on his body (push m/s, rise, tier, hold), measured as tests/test_ordan_runes.gd measures them.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 \
##     --fixed-fps 30 --write-movie runes.avi -- --probe runes_film
## Prints: CUT in/out (the edit), SHEET <school> <i> <frame> (the contact sheet's 8 frames, from the step to 2 s after, on
## the physics clock: the feel's hitstop does not shift them), MEASURE <school> {json}. ONLY=fire,ice: just these.
## GLYPH_RANGE=1 (bible 10.1, Guy: a waiting rune is seen at every range): before the foe walks on, the camera stands at a
## man's eye 4, 8 and 15 m from the waiting glyph (film.range) and prints GLYPH <school> <m> glyph <luma> floor <luma> lift <d>
## ok|LOW, the rendered sRGB luma along the glyph's ring against the bare floor round it (RANGE_DIR: the crops as PNGs).

const FILM := ["fire", "water", "earth", "air", "ice", "telekinesis", "blades"]
const WHAT := {
	"fire": "a pillar of fire wraps him: its updraft lifts his robe and heels, the heat drives him back, hand up before his face, and he burns",
	"water": "a geyser lifts him on its column and drops him soaked",
	"earth": "a crown of stone spikes heaves him up and away",
	"air": "an open gust launches him up and out tumbling backward, higher than any other rune",
	"ice": "frost roots his boots for 1.5 s: he twists and flails against it, then the crown shatters outward",
	"telekinesis": "a hidden hand grips his legs and lifts him off the floor, holds him, then throws him where the caster aimed, limbs trailing",
	"blades": "a ring of blades closes on his shins and twists him on the spot; then he limps: never a cut-off",
}
const SHEET_S := [0.0, 0.15, 0.35, 0.6, 0.9, 1.25, 1.65, 2.0]
const AFTER_S := 2.2          # the clip runs on this long after the step (after the release for ice and telekinesis: 1.2):
const AFTER_REL_S := 1.2      # (fix round 6, the critic's pacing: about a second after he lands, then the cut)
const PHYS_HZ := 120.0

var trap: RuneTrap = null
var film := {}                # data/vfx_rune.json rune.lab film: the side camera, the key and rim lights on the dummy
var lamps: Array[OmniLight3D] = []
var fm := {}                  # this clip: {trip_pf, burst_pf, release_pf, com, vcom, shinv, yaw, sheet_i, legs0, down}
var ranged := OS.get_environment("GLYPH_RANGE") != ""   # (the waiting glyph's rendered range check: film.range)
var showing := OS.get_environment("RANGE_SHOW") != ""   # (the film's own range clip: film.range_show, the waiting rune from far away)
var range_pose := Transform3D()
var range_on := false


func _ready() -> void:
	scene = "rune_reel"
	super._ready()
	Knockback.attach(self)
	film = _rl.film
	for k in ["key", "rim"]:
		var L: Dictionary = film[k]
		var o := OmniLight3D.new()
		o.name = "Film" + k.capitalize()
		o.light_color = Color(float(L.rgb[0]), float(L.rgb[1]), float(L.rgb[2]))
		o.light_energy = float(L.energy)
		o.omni_range = float(L.range_m)
		o.set_meta("at", Vector3(float(L.at[0]), float(L.at[1]), float(L.at[2])))
		add_child(o)
		lamps.append(o)
	# (fix round 7: the pan after a thrown man swung the near column on the camera's side of the lane across the landing:
	# the set's columns more than film.cam_side_clear_m toward the side camera from the lane are not drawn in the film)
	var side := signf(float(film.cam.x_m))
	for cl: Array in (_rl.set as Dictionary).columns:
		if (float(cl[0]) - rune_at().x) * side > float(film.cam_side_clear_m):
			for n: Node in get_children():
				if n is Node3D and Vector2((n as Node3D).position.x - float(cl[0]), (n as Node3D).position.z - float(cl[1])).length() < 0.01:
					(n as Node3D).visible = false


## The film's own stage (film.rune_m, film.foe_back_m): the rune 5 m in front of the caster, the foe 2.4 m beyond it, so he
## walks onto it (the lab's stage puts him on his 12 m spawn 1.5 m from the glyph: inside earth's and ice's circles).
func foe_at() -> Vector3:
	return rune_at() - Vector3(0.0, 0.0, float(_rl.film.foe_back_m))


func rune_at() -> Vector3:
	return Vector3(float(_rl.foe_x), 0.0, float(_st.caster_z) - float(_rl.film.rune_m))


func _rreel() -> Array:
	var out := []
	for sc: String in FILM:
		out.append({"name": sc, "setup": "dummy", "settle_s": float(_rl.settle_s), "school": sc, "cam": "side", "cut_in": "play",
			"title": spell_name(sc, "rune", 1), "sub": String(WHAT[sc])})
	return out


func _pose(c: Camera3D, which: String, m: Dictionary) -> void:
	if range_on and c == cam:
		c.transform = range_pose
		c.fov = float(film.cam.fov)
		return
	if which != "side":
		super._pose(c, which, m)
		return
	var o := rune_at()
	var cam: Dictionary = film.cam
	var eye := o + Vector3(float(cam.x_m), float(cam.up_m), float(cam.back_m))
	var look := o + Vector3(0.0, float(cam.look_up_m), float(cam.back_m))
	if not m.has("pose"):
		m["pose"] = [Transform3D(Basis.looking_at(look - eye, Vector3.UP), eye), float(cam.fov)]
	c.transform = m.pose[0]
	var dz := float(fm.get("cam_dz", 0.0))
	if dz != 0.0:
		# (a pan from the same eye, never a slide: a slide along the lane puts the set's columns between the lens and him)
		c.transform = Transform3D(Basis.looking_at(look + Vector3(0.0, 0.0, dz) - eye, Vector3.UP), eye)
	c.fov = float(m.pose[1])
	director.feel._apply_camera()


func _begin(m: Dictionary) -> void:
	super._begin(m)
	trap = null
	fm = {"trip_pf": -1, "burst_pf": -1, "release_pf": -1, "com": [], "vcom": [], "shinv": [], "yaw": [], "sheet_i": 0, "down": false,
		"play_pf": -1, "said": false, "push_i": -1}


func _play(m: Dictionary) -> void:
	ms.played = true
	var sc := String(m.school)
	var at := rune_at()
	if film.has("caster_behind") and (film.caster_behind as Dictionary).has(sc) and not bool(fm.get("caster_moved", false)):
		# (the caster carves this one from behind the foe's walk: DESIGN's telekinesis throws him where the caster aimed,
		# so the hand throws him on past the glyph, while the air rune's gust throws him back out of it from its centre)
		_turn_round(caster, at - Vector3(0.0, 0.0, float(film.caster_behind[sc])))
		fm.caster_moved = true
	var aim := at - caster.f.torso.global_position
	aim.y = 0.0
	var fx: SpellFx = null
	if sc in RuneFx.SCHOOLS:
		fx = play(sc, "rune", 1, 1.0, "", "rune", {"hold_frames": int(_rl.hold_frames), "surface": "stone"})
		fx.set_meta("rune_auto", false)
		ms.fx = [fx]
	else:
		ms.fx = []
	trap = RuneTrap.carve(self, sc, at, 1, 1.0, caster.f, aim)
	trap.keep = true
	var d := dummy
	var c := caster
	trap.foes_fn = func() -> Array: return [c.f, d.f]
	if fx != null:
		trap.attach_fx(fx)
	get_viewport().disable_3d = false   # (the lab draws no 3D before a take's CUT in)
	fm.play_pf = Engine.get_physics_frames()
	fm.legs0 = _legs_alive(dummy.f)
	trap.tripped.connect(func(_t, _f): fm.trip_pf = Engine.get_physics_frames())
	trap.burst.connect(func(_t, _i): fm.burst_pf = Engine.get_physics_frames())
	trap.released.connect(func(_t, _f, _i): fm.release_pf = Engine.get_physics_frames())
	trap.pushed.connect(func(_t, pf: Fighter, _r):
		if pf == d.f:
			fm.push_i = (fm.com as Array).size())
	print("CUT in frame %d (%s)" % [_frames, m.name])


## The dummy walks onto the rune once it is carved (the RuneFx's carve; the placeholder's at once) and stops when it trips.
func _walk() -> void:
	if dummy == null or not is_instance_valid(dummy) or trap == null:
		return
	var carved := true
	var r: RuneFx = ms.get("rune")
	if r != null:
		carved = r.carved_f > 0 and _fx_f() >= r.carved_f + int(round(float(film.walk_after_s) * SpellFx.FPS))
	elif _first_fx() != null:
		carved = false
	else:
		carved = Engine.get_physics_frames() - int(fm.play_pf) >= int(PHYS_HZ * 0.6)
	var go := carved and trap.state == "wait"
	var on: Dictionary = (film.walk_on as Dictionary).get(trap.school, {})
	if not on.is_empty() and int(fm.burst_pf) >= 0:
		# (walked on after the burst: the cut leg's limp, DESIGN's blades rune)
		var s_ := float(Engine.get_physics_frames() - int(fm.burst_pf)) / PHYS_HZ
		go = s_ >= float(on.after_s) and s_ < float(on.after_s) + float(on.for_s)
	if go and showing and not bool(fm.get("range_done", false)):
		dummy.move_world = Vector3.ZERO
		_range_show()
		return
	if go and ranged and not bool(fm.get("range_done", false)):
		dummy.move_world = Vector3.ZERO
		_range_step()
		return
	dummy.move_world = (Vector3(0.0, 0.0, 1.0) * float(_rl.walk)) if go else Vector3.ZERO


## The film's range clip (fix round 8, the critic: "faint past 8 m, never hidden" was never shown): the waiting rune seen from a
## man's eye at each of film.range_show.dist_m, held hold_s each, captioned with the distance. Prints RANGE in/out frames.
func _range_show() -> void:
	var rg: Dictionary = film.range_show
	var dist: Array = rg.dist_m
	var i := int(fm.get("range_i", 0))
	var n := int(fm.get("range_n", 0))
	if i == 0 and n == 0:
		print("RANGE in frame %d" % _frames)
	if n == 0:
		fm.range_pf = Engine.get_physics_frames()
	if i >= dist.size():
		fm.range_done = true
		range_on = false
		print("RANGE out frame %d" % _frames)
		return
	var o := trap.global_position
	var way := Vector3(float(rg.side_k), 0.0, 1.0).normalized()
	var eye := o + way * float(dist[i]) + Vector3.UP * float(rg.eye_m)
	range_pose = Transform3D(Basis.looking_at(o + Vector3.UP * float(rg.look_up_m) - eye, Vector3.UP), eye)
	range_on = true
	_cap_name.text = "A waiting rune, %.0f m away" % float(dist[i])
	_cap_sub.text = String(rg.sub)
	fm.range_n = n + 1
	if Engine.get_physics_frames() - int(fm.range_pf) >= int(round(float(rg.hold_s) * PHYS_HZ)):
		fm.range_i = i + 1
		fm.range_n = 0


## The waiting glyph's range check, one render frame at a time: pose at the next distance, let it settle, read the frame.
func _range_step() -> void:
	var rg: Dictionary = film.range
	var dist: Array = rg.dist_m
	var i := int(fm.get("range_i", 0))
	if i >= dist.size():
		fm.range_done = true
		range_on = false
		for o in lamps:
			o.visible = true
		return
	var o := trap.global_position
	var way := Vector3(float(rg.side_k), 0.0, 1.0).normalized()   # (the caster's side of the glyph, a little off his line)
	var eye := o + way * float(dist[i]) + Vector3.UP * float(rg.eye_m)
	range_pose = Transform3D(Basis.looking_at(o - eye, Vector3.UP), eye)
	range_on = true
	for l in lamps:
		l.visible = false
	var n := int(fm.get("range_n", 0)) + 1
	fm.range_n = n
	if n < int(rg.settle_frames):
		return
	var img := get_viewport().get_texture().get_image()
	var c := get_viewport().get_camera_3d()
	var L := RuneTrap.look()
	var R := trap.R - float(L.line_m) * 0.5
	var y := o.y + float(L.lift_m)
	var k := int(rg.samples)
	var ring := 0.0
	var flo := 0.0
	var fk: Array = rg.floor_k
	for j in k:
		var a := TAU * (float(j) + 0.5) / float(k)
		var d := Vector3(cos(a), 0.0, sin(a))
		ring += _luma_at(img, c.unproject_position(Vector3(o.x, y, o.z) + d * R))
		var rr := R * lerpf(float(fk[0]), float(fk[1]), float(j % 4) / 3.0)
		flo += _luma_at(img, c.unproject_position(Vector3(o.x, o.y, o.z) + d * rr))
	ring /= float(k)
	flo /= float(k)
	var lift := ring - flo
	print("GLYPH %s %.0f m glyph %.3f floor %.3f lift %.3f %s" % [trap.school, float(dist[i]), ring, flo, lift, "ok" if lift >= float(rg.min_lift) else "LOW"])
	var dir := OS.get_environment("RANGE_DIR")
	if dir != "":
		var cpx := c.unproject_position(o)
		var half := int(clampf(2.4 * (c.unproject_position(o + Vector3.RIGHT * R) - cpx).length(), 40.0, 400.0))
		var r2 := Rect2i(int(cpx.x) - half, int(cpx.y) - half, 2 * half, 2 * half).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		img.get_region(r2).save_png(dir.path_join("glyph_%s_%02dm.png" % [trap.school, int(dist[i])]))
	fm.range_i = i + 1
	fm.range_n = 0


## The brightest sRGB luma in the 3x3 pixels round a point (a line a few pixels wide at 15 m: a pixel's projection error).
func _luma_at(img: Image, q: Vector2) -> float:
	var best := 0.0
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var x := int(q.x) + dx
			var yy := int(q.y) + dy
			if x < 0 or yy < 0 or x >= img.get_width() or yy >= img.get_height():
				continue
			var p := img.get_pixel(x, yy)
			best = maxf(best, 0.2126 * p.r + 0.7152 * p.g + 0.0722 * p.b)
	return best


## No stand-in lift: the trap pushes. Per physics tick after the step: the measures (as the gate suite takes them).
func _physics_process(_dt: float) -> void:
	if trap == null or dummy == null or not is_instance_valid(dummy) or int(fm.trip_pf) < 0:
		return
	var f := dummy.f
	(fm.com as Array).append(_com(f))
	(fm.vcom as Array).append(_vcom(f.parts))
	(fm.shinv as Array).append(_vcom(RuneTrap.shins_of(f)))
	(fm.yaw as Array).append(atan2(f.torso.global_transform.basis.z.x, f.torso.global_transform.basis.z.z))
	if int(fm.burst_pf) >= 0 and f.state == "down":
		fm.down = true


func _process(dt: float) -> void:
	super._process(dt)
	if dummy != null and is_instance_valid(dummy) and dummy.f != null and is_instance_valid(dummy.f.torso):
		for o in lamps:
			o.global_position = dummy.f.torso.global_position + (o.get_meta("at") as Vector3)
	if trap == null or int(fm.trip_pf) < 0:
		return
	if dummy != null and is_instance_valid(dummy):
		# (the side camera pans along the lane after him: the air and telekinesis landings stay in the frame)
		var cz := _com(dummy.f).z
		if not fm.has("com_z0"):
			fm.com_z0 = cz
		var to := clampf(cz - float(fm.com_z0), -float(film.follow_max_m), float(film.follow_max_m))
		fm.cam_dz = lerpf(float(fm.get("cam_dz", 0.0)), to, 1.0 - exp(-float(film.follow_hz) * dt))
	var since := float(Engine.get_physics_frames() - int(fm.trip_pf)) / PHYS_HZ
	var i := int(fm.sheet_i)
	if i < SHEET_S.size() and since >= float(SHEET_S[i]) - 0.0001:
		print("SHEET %s %d %d %.3f" % [trap.school, i, _frames, since])
		fm.sheet_i = i + 1
	var push_pf := int(fm.release_pf) if String(trap.spec.get("when", "")) == "release" else int(fm.burst_pf)
	if not bool(fm.said) and push_pf >= 0 and Engine.get_physics_frames() - push_pf >= int(PHYS_HZ * 0.6):
		fm.said = true
		var mz := _measure()
		_cap_sub.text = "%s\nmeasured: push %.2f m/s, rise %.2f m, %s%s" % [String(WHAT[trap.school]), float(mz.push_mps), float(mz.rise),
			String(mz.tier_name), (", held %.2f s" % float(mz.hold)) if float(mz.hold) > 0.0 else ""]


func _over() -> bool:
	if not bool(ms.played) or trap == null:
		return false
	if ranged or showing:
		return bool(fm.get("range_done", false))
	if int(fm.trip_pf) < 0:
		return Engine.get_physics_frames() - int(fm.play_pf) > int(PHYS_HZ * 12.0)
	var now := Engine.get_physics_frames()
	if String(trap.spec.get("when", "")) == "release":
		return int(fm.release_pf) >= 0 and now - int(fm.release_pf) >= int(PHYS_HZ * AFTER_REL_S) and now - int(fm.trip_pf) >= int(PHYS_HZ * AFTER_S)
	var on: Dictionary = (film.walk_on as Dictionary).get(trap.school, {})
	var after := maxf(AFTER_S, float(on.get("after_s", 0.0)) + float(on.get("for_s", 0.0)) + float(on.get("after_s", 0.0)))
	return now - int(fm.trip_pf) >= int(PHYS_HZ * after)


## Stands `w` at `to` (x, z) turned half round: every part, the wand too, carried rigidly about his trunk (the joints keep).
func _turn_round(w: Wizard, to: Vector3) -> void:
	var piv := w.f.torso.global_position
	var rot := Basis(Vector3.UP, PI)
	var bodies: Array = w.f.parts.duplicate()
	for side in w.f.weapons:
		if w.f.weapons[side] != null:
			bodies.append(w.f.weapons[side])
	for b in bodies:
		if not is_instance_valid(b):
			continue
		var rb := b as RigidBody3D
		var rel: Vector3 = rb.global_position - piv
		rb.global_transform = Transform3D(rot * rb.global_transform.basis, Vector3(to.x, piv.y, to.z) + rot * rel)
		rb.linear_velocity = Vector3.ZERO
		rb.angular_velocity = Vector3.ZERO
		if rb.has_method("snap_drawing"):
			rb.snap_drawing()
	w.face_yaw = wrapf(w.face_yaw + PI, -PI, PI)


func _end_moment() -> void:
	if bool(fm.get("caster_moved", false)):
		_turn_round(caster, Vector3(0.0, 0.0, float(_st.caster_z)))
		fm.caster_moved = false
	if trap != null:
		print("MEASURE %s %s" % [trap.school, JSON.stringify(_measure())])
	super._end_moment()
	if trap != null and is_instance_valid(trap):
		trap.queue_free()
	trap = null


# ------------------------------------------------------------------------------------------------ the measures

func _com(f: Fighter) -> Vector3:
	var s := Vector3.ZERO
	var m := 0.0
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed:
			s += q.global_position * q.mass
			m += q.mass
	return s / maxf(m, 0.001)


func _vcom(parts: Array) -> Vector3:
	var s := Vector3.ZERO
	var m := 0.0
	for q in parts:
		if is_instance_valid(q) and not (q as VoxelPart).severed:
			s += (q as VoxelPart).linear_velocity * (q as VoxelPart).mass
			m += (q as VoxelPart).mass
	return s / maxf(m, 0.001)


func _legs_alive(f: Fighter) -> int:
	var n := 0
	for nm in ["shinL", "shinR", "thighL", "thighR"]:
		var p: VoxelPart = f.by_name.get(nm)
		if p != null:
			n += p.alive_count
	return n


## The push the body took (its centre of mass's change of velocity over the push, the blades' too), its rise from
## where he stood at the burst, travel, turn, tier, hold, statuses, leg voxels off, severed.
func _measure() -> Dictionary:
	var com: Array = fm.com
	var out := {"school": trap.school, "tripped": int(fm.trip_pf) >= 0}
	if int(fm.burst_pf) < 0 or com.size() < 4:
		return out
	var b := int(fm.burst_pf) - int(fm.trip_pf)
	# (the tick before the push, as the gate suite takes it: the trap's pushed signal, after its blows have landed)
	var pt := int(fm.push_i) if int(fm.push_i) >= 1 else b
	var p0 := (int(fm.release_pf) - int(fm.trip_pf) if int(fm.release_pf) >= 0 else pt) - 1
	p0 = clampi(p0, 0, com.size() - 1)
	var vs: Array = fm.vcom
	var spread := float((trap.row.knock as Dictionary).get("push_s", 0.0)) if int(fm.release_pf) < 0 else 0.0
	var tr_t: GDScript = load("res://tests/test_ordan_runes.gd")
	var dv: Vector3 = tr_t._push_dv(vs, p0, spread, tr_t._vertical(trap.spec))
	var bb := clampi(b - 1, 0, com.size() - 1)
	var c0: Vector3 = com[bb]
	var peak := 0.0
	var turn := 0.0
	var y0 := float((fm.yaw as Array)[bb])
	for i in range(bb, com.size()):
		peak = maxf(peak, (com[i] as Vector3).y - c0.y)
		turn = maxf(turn, absf(rad_to_deg(wrapf(float((fm.yaw as Array)[i]) - y0, -PI, PI))))
	var c1: Vector3 = com[com.size() - 1]
	var body: Dictionary = (trap.record.get("bodies", [{}]) as Array)[0]
	var tier := int(body.get("tier", -1))
	var hold := 0.0
	var rels: Array = trap.record.get("releases", [])
	if not rels.is_empty():
		hold = float(rels[0].t)
		if (rels[0].plan as Dictionary).has("tier"):
			tier = int(rels[0].plan.tier)
	out.merge({"push_mps": snappedf(dv.length(), 0.01), "push": [snappedf(dv.x, 0.01), snappedf(dv.y, 0.01), snappedf(dv.z, 0.01)],
		"rise": snappedf(peak, 0.01), "travel": snappedf(Vector2(c1.x - c0.x, c1.z - c0.z).length(), 0.01), "turn": snappedf(turn, 1.0),
		"tier": tier, "tier_name": KnockbackModel.TIER_NAMES[maxi(0, tier)], "hold": snappedf(hold, 0.01), "down": bool(fm.down),
		"statuses": body.get("statuses", []), "P": float(body.get("P", 0.0)), "lost": int(fm.get("legs0", 0)) - _legs_alive(dummy.f),
		"severed": dummy.f.parts.any(func(q): return is_instance_valid(q) and (q as VoxelPart).severed)}, true)
	return out
