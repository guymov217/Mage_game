class_name RuneBodyFx
extends Node3D
## What a rune leaves ON THE BODY it caught, drawn (data/tuning.json rune.body_look; spell_vfx_bible 4.5 and 3.1-3.4: the
## burst is anchored on the trigger foot, the after-effect rides the man, the look matches the mechanic). Drawing only: the
## mechanics are RuneTrap's and the damage path's (the burn is Fire's, the cut is Fighter.apply_hit's), never changed here.
##   fire         the burn reads for as long as it lasts: an ember edge and small flames licking up each shin it caught
##                (BodyOverlay "embers", its life the burning status's), not a few sparks at his feet
##   air          a launch, not a shove: open pale streaks trail his trunk and hands through the flight (air: open shapes, no
##                glow, grey-white; CLAUDE.md, never like telekinesis)
##   telekinesis  the hand lets go with a violet pulse round the gripped ankle, and a closed violet ring holds round his trunk
##                through the throw, dropping small closed rings along his path (closed, saturated, glowing: never a gust)
##   blades       the razor ring: thin bright-edged steel blades rise round the caught foot, close on the shin in 2-3 frames,
##                bite with a spark burst at the contact, then sink (the placeholder where no RuneFx plays)
## Made by RuneTrap at the burst wherever there is a screen; frees itself when all of it is spent.

const MID := 0.5          # (half: a box's centre, a leaf's half of the blade)
const EDGE_K := 1.2       # (the lit edge stands a hair proud of the steel's faces)
const SINK_K := 1.5       # (the ring sinks this many blade heights below its rise: wholly under the floor)
const SCRAMBLE := [0.37, 7]   # (deterministic spread of the sparks by index: an angle jitter and a stride)

var trap: RuneTrap = null
var school := ""
var t := 0.0
var _bodies: Array = []          # {f, until}
var _overlays: Array = []        # BodyOverlay (fire's embers)
var _bits: Array = []            # {node, t, T, kind, v (sparks), p0}
var _rings: Array = []           # telekinesis: {f, t, T, node}
var _frame := 0
var _mats := {}


static func look() -> Dictionary:
	return Tuning.value("rune.body_look")


## The body effects of `tr`'s burst on `bodies` (RuneTrap.record.bodies), at `feet` (the trigger foot's ground point).
static func start(tr: RuneTrap, bodies: Array, feet: Vector3) -> RuneBodyFx:
	var o := RuneBodyFx.new()
	o.name = "RuneBodyFx_" + tr.school
	o.trap = tr
	o.school = tr.school
	o.top_level = true
	var holder: Node = tr.get_parent() if tr.get_parent() != null else tr
	holder.add_child(o)
	o.global_transform = Transform3D.IDENTITY
	var L := look()
	for b: Dictionary in bodies:
		var f: Fighter = b.f
		if not is_instance_valid(f):
			continue
		o._bodies.append({"f": f})
		if o.school == "fire" and (b.get("statuses", []) as Array).has("burning"):
			o._burn(f)
	if o.school == "blades":
		o._razor(feet)
		if is_instance_valid(tr.fx) and tr.fx.get("rune") != null:
			(tr.fx.rune.P as Dictionary)["blade_gripped"] = true
	if o.school == "ice":
		for b: Dictionary in bodies:
			if is_instance_valid(b.f) and (b.get("statuses", []) as Array).has("rooted"):
				o._rime(b.f)
	o._flash(feet)
	if o.school == "telekinesis":
		tr.released.connect(o._on_released)
	if o.school == "air":
		o.set_meta("air_until", float(L.air_follow_s))
	return o


func _mat(key: String, c: Color, energy: float, metal := 0.0, rough := 1.0, unshaded := false, alpha := 1.0) -> StandardMaterial3D:
	var k := "%s|%s|%.2f" % [key, c.to_html(), alpha]
	if _mats.has(k):
		return _mats[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c.r, c.g, c.b, alpha)
	m.metallic = metal
	m.roughness = rough
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = energy
	_mats[k] = m
	return m


static func _rgb(a: Array) -> Color:
	return Color(float(a[0]), float(a[1]), float(a[2]))


# ------------------------------------------------------------------------------------------------ fire

## The burn on each caught shin: an ember edge and licking flames at the boot top, for the burning status's time.
func _burn(f: Fighter) -> void:
	var s := float(RuneTrap.statuses(f).get("burning", 0.0))
	if s <= 0.0:
		return
	var L := look()
	var i := 0
	for sh: VoxelPart in RuneTrap.shins_of(f):
		var at: Vector3 = sh.global_transform * Vector3(0.0, -sh.half_ext.y * float(L.fire_at_h), sh.half_ext.z)
		var n: Vector3 = (sh.global_transform.basis * Vector3(0.0, 0.0, 1.0)).normalized()
		var o := BodyOverlay.make(sh, at, n, "embers", "fire", float(L.fire_k), 1000 + i)
		o.cfg = o.cfg.duplicate()
		o.cfg["flames_s"] = s
		o.life = s
		add_child(o)
		_overlays.append(o)
		i += 1


# ------------------------------------------------------------------------------------------------ the contact (every rune)

## The contact read at full speed (fix round 8, the critic: a 0.1 s white flash was too short to read): a flash at the trigger
## foot held contact_s (white-hot; air's pale and unlit: air never glows), and a thin ripple running out over the floor from it
## (contact_ripple_m) over the same time.
func _flash(at: Vector3) -> void:
	var L := look()
	var air := school == "air"
	var col := _rgb(L.contact_air_rgb if air else L.contact_rgb)
	var f := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = float(L.contact_r_m)
	sm.height = float(L.contact_r_m) * 2.0 * MID
	f.mesh = sm
	f.material_override = _mat("flash" + school, col, 0.0 if air else float(L.contact_energy), 0.0, 1.0, true, float(L.contact_alpha)).duplicate()
	add_child(f)
	f.global_position = at + Vector3.UP * float(L.contact_r_m) * MID * MID
	_bits.append({"node": f, "t": 0.0, "T": float(L.contact_s), "kind": "flash", "a0": float(L.contact_alpha)})
	var rr: Array = L.contact_ripple_m
	var ring := _torus(float(rr[0]), float(L.contact_ripple_w_m), col, 0.0 if air else float(L.contact_energy) * MID)
	ring.global_position = at + Vector3.UP * float(L.contact_ripple_w_m)
	_bits.append({"node": ring, "t": 0.0, "T": float(L.contact_s) * 2.0, "kind": "grow", "r0": float(rr[0]), "r1": float(rr[1])})


# ------------------------------------------------------------------------------------------------ ice

## Frost creeping up the frozen boots while the root holds (BodyOverlay "rime" on each shin, from the boot up, for the root's time).
func _rime(f: Fighter) -> void:
	var s := float(RuneTrap.statuses(f).get("rooted", 0.0))
	if s <= 0.0:
		return
	var L := look()
	var i := 0
	for sh: VoxelPart in RuneTrap.shins_of(f):
		var at: Vector3 = sh.global_transform * Vector3(0.0, -sh.half_ext.y * float(L.ice_rime_at_h), sh.half_ext.z)
		var n: Vector3 = (sh.global_transform.basis * Vector3(0.0, 0.0, 1.0)).normalized()
		var o := BodyOverlay.make(sh, at, n, "rime", "ice", float(L.ice_rime_k), 2000 + i)
		o.cfg = o.cfg.duplicate()
		o.cfg["grow_s"] = s * float(L.ice_rime_grow_k)
		o.life = s
		add_child(o)
		_overlays.append(o)
		i += 1


# ------------------------------------------------------------------------------------------------ air

## Open streaks behind his trunk and hands while he flies (every air_trail_every physics frames, for air_follow_s).
func _air_step(dt: float) -> void:
	var L := look()
	if t > float(get_meta("air_until", 0.0)):
		return
	if _frame % int(L.air_trail_every) != 0:
		return
	for b: Dictionary in _bodies:
		var f: Fighter = b.f
		if not is_instance_valid(f) or f.torso == null:
			continue
		var v := Knockback.com_velocity(f)
		if v.length() < float(L.air_trail_min_mps):
			continue
		var pts := [f.torso.global_position, f.hand_world("R"), f.hand_world("L")]
		var k := 0
		for p: Vector3 in pts:
			var seg := MeshInstance3D.new()
			var bm := BoxMesh.new()
			var len_ := float(L.air_trail_len_m) * (1.0 if k == 0 else float(L.air_trail_hand_k))
			bm.size = Vector3(float(L.air_trail_w_m), float(L.air_trail_w_m), len_)
			seg.mesh = bm
			seg.material_override = _mat("air", _rgb(L.air_trail_rgb), 0.0, 0.0, 1.0, true, float(L.air_trail_alpha))
			add_child(seg)
			# (an open dash along his way, behind him, a little off the line each frame: broken, never a closed shape)
			var way := -v.normalized()
			var side := way.cross(Vector3.UP).normalized() * float(L.air_trail_jitter_m) * (float((_frame / int(L.air_trail_every) + k) % 3) - 1.0)
			seg.global_transform = Transform3D(Basis.looking_at(-way, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT), p + way * len_ * MID + side)
			_bits.append({"node": seg, "t": 0.0, "T": float(L.air_trail_life_s), "kind": "fade"})
			k += 1


# ------------------------------------------------------------------------------------------------ telekinesis

func _on_released(_tr: RuneTrap, f: Fighter, info: Dictionary) -> void:
	if String(info.get("why", "")) != "time" or not is_instance_valid(f):
		return
	var L := look()
	var col := Wizard.school_color("telekinesis")
	var sh: Array = RuneTrap.shins_of(f)
	var ankle: Vector3 = f.torso.global_position
	if not sh.is_empty():
		var s0: VoxelPart = sh[0]
		ankle = s0.global_transform * Vector3(0.0, -s0.half_ext.y, 0.0)
	# The grip lets go: a closed violet ring round the gripped ankle opens out and fades.
	var pulse := _torus(float(L.tk_pulse_r_m[0]), float(L.tk_ring_w_m), col, float(L.tk_energy))
	pulse.global_position = ankle
	_bits.append({"node": pulse, "t": 0.0, "T": float(L.tk_pulse_s), "kind": "grow", "r0": float(L.tk_pulse_r_m[0]), "r1": float(L.tk_pulse_r_m[1])})
	# The hand's hold rides him through the throw: a closed ring round his trunk, its rings dropped along his path.
	var ring := _torus(float(L.tk_ring_r_m), float(L.tk_ring_w_m), col, float(L.tk_energy))
	_rings.append({"f": f, "t": 0.0, "T": float(L.tk_follow_s), "node": ring})


func _torus(r: float, w: float, col: Color, energy: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = maxf(0.001, r - w * MID)
	tm.outer_radius = r + w * MID
	tm.rings = int(look().tk_torus_rings)
	tm.ring_segments = int(look().tk_torus_ring_segments)
	mi.mesh = tm
	mi.material_override = _mat("tk", col, energy, 0.0, 1.0, true, 1.0).duplicate()
	(mi.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	add_child(mi)
	return mi


func _tk_step(dt: float) -> void:
	var L := look()
	var keep := []
	for r: Dictionary in _rings:
		var f: Fighter = r.f
		r.t = float(r.t) + dt
		var mi: MeshInstance3D = r.node
		if not is_instance_valid(f) or f.torso == null or float(r.t) >= float(r.T):
			mi.queue_free()
			continue
		mi.global_transform = Transform3D(Basis.IDENTITY, f.torso.global_position)
		var a := 1.0 - float(r.t) / float(r.T)
		var m := mi.material_override as StandardMaterial3D
		m.albedo_color.a = a
		m.emission_energy_multiplier = float(L.tk_energy) * a
		if _frame % int(L.tk_trail_every) == 0:
			var dot := _torus(float(L.tk_trail_r_m), float(L.tk_ring_w_m) * float(L.tk_trail_w_k), Wizard.school_color("telekinesis"), float(L.tk_energy) * a)
			dot.global_position = f.torso.global_position
			_bits.append({"node": dot, "t": 0.0, "T": float(L.tk_trail_life_s), "kind": "fade"})
		keep.append(r)
	_rings = keep


# ------------------------------------------------------------------------------------------------ blades

## The razor ring round the caught foot: steel blades, thin with a bright edge, a slight curve (two leaves each), rising and
## closing on the shin in blade_close_s, a spark burst where they bite, then sinking.
func _razor(at: Vector3) -> void:
	var L := look()
	var root := Node3D.new()
	root.name = "RazorRing"
	add_child(root)
	root.global_position = at
	var n := int(L.blade_n)
	var steel := _mat("steel", _rgb(L.blade_rgb), 0.0, float(L.blade_metallic), float(L.blade_roughness))
	var edge := _mat("edge", _rgb(L.blade_edge_rgb), float(L.blade_edge_energy), 0.0, 1.0, true)
	var curve := deg_to_rad(float(L.blade_curve_deg))
	for i in n:
		var a := TAU * float(i) / float(n)
		var pivot := Node3D.new()
		pivot.rotation.y = a
		root.add_child(pivot)
		var blade := Node3D.new()
		blade.name = "Blade"
		pivot.add_child(blade)
		blade.position = Vector3(float(L.blade_r0_m), 0.0, 0.0)
		blade.rotation = Vector3(0.0, float(L.blade_turn), float(L.blade_tilt))
		for leaf in 2:
			# (two leaves, the outer one turned by the blade's curve: a crescent of steel, not a plank)
			var lv := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(float(L.blade_t_m), float(L.blade_h_m), float(L.blade_len_m) * MID)
			lv.mesh = bm
			lv.material_override = steel
			lv.position = Vector3(0.0, 0.0, (float(leaf) - MID) * float(L.blade_len_m) * MID)
			lv.rotation.y = curve * (float(leaf) - MID)
			blade.add_child(lv)
			var ed := MeshInstance3D.new()
			var em := BoxMesh.new()
			em.size = Vector3(float(L.blade_t_m) * EDGE_K, float(L.blade_edge_m), float(L.blade_len_m) * MID)
			ed.mesh = em
			ed.material_override = edge
			ed.position = lv.position + Vector3(0.0, float(L.blade_h_m) * MID, 0.0)
			ed.rotation.y = lv.rotation.y
			blade.add_child(ed)
	root.position.y = -float(L.blade_h_m)
	_bits.append({"node": root, "t": 0.0, "T": float(L.blade_close_s) + float(L.blade_hold_s) + float(L.blade_sink_s), "kind": "razor", "at": at, "sparked": false, "glints": 0})


func _razor_step(b: Dictionary) -> void:
	var L := look()
	var root: Node3D = b.node
	var tt := float(b.t)
	var close := float(L.blade_close_s)
	var u := clampf(tt / close, 0.0, 1.0)
	var r := lerpf(float(L.blade_r0_m), float(L.blade_r1_m), u)
	for pv in root.get_children():
		var bl: Node3D = (pv as Node3D).get_node("Blade")
		bl.position.x = r
	# (fix round 8, the critic: a small star on the floor gone in 0.3 s: it spins the whole time, rises to the shin, closes
	# on it over blade_close_s and bites there through blade_hold_s, glinting and sparking at every blade_glint_s)
	root.rotation.y = TAU * float(L.blade_spin_rps) * tt
	var y := lerpf(-float(L.blade_h_m), float(L.blade_rise_m), clampf(tt / float(L.blade_rise_s), 0.0, 1.0))
	var sink := clampf((tt - close - float(L.blade_hold_s)) / float(L.blade_sink_s), 0.0, 1.0)
	y -= sink * (float(L.blade_rise_m) + float(L.blade_h_m) * SINK_K)
	root.global_position = (b.at as Vector3) + Vector3.UP * y
	if u >= 1.0 and not bool(b.sparked):
		b.sparked = true
		_sparks((b.at as Vector3) + Vector3.UP * float(L.blade_rise_m))
	var g := int(floorf((tt - close) / float(L.blade_glint_s)))
	if u >= 1.0 and sink <= 0.0 and g > int(b.glints):
		b.glints = g
		var a := root.rotation.y + float(g) * float(SCRAMBLE[0]) * TAU
		_sparks((b.at as Vector3) + Vector3(cos(a), 0.0, sin(a)) * r * MID + Vector3.UP * float(L.blade_rise_m), int(L.glint_n))


## Sparks where the steel bites the shin: small hot cubes thrown out and up, falling (directions by index: deterministic).
func _sparks(at: Vector3, count := -1) -> void:
	var L := look()
	var n := int(L.spark_n) if count < 0 else count
	var hot := _mat("spark", _rgb(L.spark_rgb), float(L.spark_energy), 0.0, 1.0, true)
	for i in n:
		var a := TAU * (float(i) + float(SCRAMBLE[0]) * float(i % 3)) / float(n)
		var up := lerpf(float(L.spark_up[0]), float(L.spark_up[1]), float((i * int(SCRAMBLE[1])) % n) / float(n))
		var v := (Vector3(cos(a), 0.0, sin(a)) * (1.0 - up) + Vector3.UP * up).normalized() * float(L.spark_v_mps)
		var c := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE * float(L.spark_size_m)
		c.mesh = bm
		c.material_override = hot
		add_child(c)
		c.global_position = at
		_bits.append({"node": c, "t": 0.0, "T": float(L.spark_s), "kind": "spark", "v": v, "p0": at})


# ------------------------------------------------------------------------------------------------ the frame

func _process(dt: float) -> void:
	t += dt
	_frame += 1
	if school == "air":
		_air_step(dt)
	if school == "telekinesis":
		_tk_step(dt)
	var keep := []
	for o in _overlays:
		if is_instance_valid(o) and (o as BodyOverlay).step(dt):
			keep.append(o)
		elif is_instance_valid(o):
			(o as Node).queue_free()
	_overlays = keep
	var kb := []
	var g := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	for b: Dictionary in _bits:
		var node: Node3D = b.node
		if not is_instance_valid(node):
			continue
		b.t = float(b.t) + dt
		var u := clampf(float(b.t) / float(b.T), 0.0, 1.0)
		match String(b.kind):
			"fade":
				node.scale = Vector3.ONE * maxf(0.05, 1.0 - u)
			"grow":
				var s := lerpf(float(b.r0), float(b.r1), u) / maxf(float(b.r0), 0.001)
				node.scale = Vector3(s, 1.0, s)
				var m2 := (node as MeshInstance3D).material_override as StandardMaterial3D
				m2.albedo_color.a = 1.0 - u
			"razor":
				_razor_step(b)
			"flash":
				# (held bright, then out over its last third: 0.15 s reads at full speed where 0.1 s did not)
				var mf := (node as MeshInstance3D).material_override as StandardMaterial3D
				mf.albedo_color.a = float(b.a0) * clampf((1.0 - u) * 3.0, 0.0, 1.0)
				node.scale = Vector3.ONE * (1.0 + u)
			"spark":
				var tt := float(b.t)
				node.global_position = (b.p0 as Vector3) + (b.v as Vector3) * tt + Vector3.DOWN * MID * g * tt * tt
				node.scale = Vector3.ONE * maxf(0.05, 1.0 - u)
		if u >= 1.0:
			node.queue_free()
		else:
			kb.append(b)
	_bits = kb
	var busy := not _bits.is_empty() or not _overlays.is_empty() or not _rings.is_empty()
	if school == "air" and t <= float(get_meta("air_until", 0.0)):
		busy = true
	if school == "telekinesis" and is_instance_valid(trap) and trap.state != "expired" and (trap.record.get("releases", []) as Array).is_empty() and t < float(look().tk_wait_max_s):
		busy = true   # (waiting for the hang's end)
	if not busy:
		queue_free()
