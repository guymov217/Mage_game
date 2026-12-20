extends "res://tests/vfx_bolts.gd"
## The NEW FORMS lab (main.gd -- --probe vfx_new_forms; bible 4.7 Mark, 4.8 Tether, 4.9 Orbit) on the VFX lab's stage: a
## real caster, a real dummy wizard (hits go through HitQueue into Wrecksmith's flesh and bones), a marble column (a
## Breakable, the courtyard's) and a wooden crate (a rigid body). The tether's pull is real physics: a spring whose rest
## length reels in at the school's rate, its tension pushing impulses into the dummy's body or the crate every physics
## step; it snaps when the tension passes the break force (the dummy's dodge does it). The orbit's foe really walks in.
##   VFX_SCENE=mark_matrix    per school: land, idle (from the caster's own camera, 12 m, 1:1 crop), detonate (his Lance
##                            hits the sigil), clear (the school's counter): mark_<school>_<beat>.png
##   VFX_SCENE=tether_matrix  per school: shoot, latch, pull (dummy to the column), crate (crate to the dummy), strain,
##                            snap: tether_<school>_<beat>.png
##   VFX_SCENE=orbit_matrix   per school: form, circle, intercept (the foe's Lance), strike (the foe walks in):
##                            orbit_<school>_<beat>.png
##   VFX_SCENE=nf_reel        (video) each form for three schools, captioned with the game names; ONLY=mark / tether /
##                            orbit for one form per run (joined by tools/vfx_new_forms_edit.py)
## Every scene writes nf_names.json (the names from the grammar's own builder) into SHOT_DIR and prints per effect a COST
## line (peak cubes and shapes) and the director's BUDGET at the end.

const NL := "nf.lab"

var pillar: Breakable = null
var crate: RigidBody3D = null
var names := {}
var sims: Array = []                # the tethers' physics: {fx, tf, a, a_local, b, b_local, rest, k, pull, brk, reel, done}
var _cap_layer: CanvasLayer = null
var _cap_name: Label = null
var _cap_sub: Label = null
var _still_scale := 1.0
var _mk: Dictionary = {}
var _tl: Dictionary = {}
var _ol: Dictionary = {}
var _acts := {}                     # what this moment has done: {name: frame}
var _last_strike := -1000
var _bolt: SpellFx = null
var _walk := false
var _dodge_left := 0                # physics steps the foe still runs from the anchor
var _dodge_dir := Vector3.ZERO
var _cams: Dictionary = {}
var _pulled_m := 0.0                # how far the tether has dragged its end (the lab's report)

const COUNTER := {"fire": "water", "water": "fire", "earth": "air", "air": "earth", "ice": "fire", "telekinesis": ""}


func _ready() -> void:
	_mk = NfData.dict("nf.mark.lab")
	_tl = NfData.dict("nf.tether.lab")
	_ol = NfData.dict("nf.orbit.lab")
	_cams = NfData.dict("nf.lab.cams")
	super._ready()
	_still_scale = director.feel.base_time_scale
	for nd: Node3D in [stone, wood, ward]:
		if is_instance_valid(nd):
			nd.visible = false
			if nd is CollisionObject3D:
				(nd as CollisionObject3D).collision_layer = 0
	_props()
	match scene:
		"mark_matrix":
			moments = _mark_matrix()
		"tether_matrix":
			moments = _tether_matrix()
		"orbit_matrix":
			moments = _orbit_matrix()
		"nf_reel":
			moments = _nf_reel()
			video = true
			if cap_vp != null:
				cap_vp.queue_free()
				cap_vp = null
			get_viewport().disable_3d = false
			director.camera = cam
			_captions()
	var only := OS.get_environment("ONLY")
	if only != "":
		var keep := []
		for m: Dictionary in moments:
			for o: String in only.split(","):
				if String(m.name).begins_with(o):
					keep.append(m)
					break
		moments = keep
	_write_names()
	print("VFX NEW FORMS scene=%s moments=%d video=%s" % [scene, moments.size(), video])


# ------------------------------------------------------------------------------------------------ names

static func spell_name(sc: String, form_: String, size: int) -> String:
	var sz: int = [RecognitionResult.Size.SMALL, RecognitionResult.Size.MEDIUM, RecognitionResult.Size.LARGE][clampi(size, 0, 2)]
	return Grammar.spell_name(sc, "", form_, false, "", sz)


func _write_names() -> void:
	for sc: String in VfxData.arr("vfx.mvp_schools"):
		for fm: String in ["mark", "tether", "orbit", "bolt"]:
			names["%s_%s" % [sc, fm]] = spell_name(sc, fm, 1)
		names["%s_bolt_small" % sc] = spell_name(sc, "bolt", 0)
	if shot_dir != "":
		var fa := FileAccess.open(shot_dir.path_join("nf_names.json"), FileAccess.WRITE)
		if fa != null:
			fa.store_string(JSON.stringify(names, "  "))


# ------------------------------------------------------------------------------------------------ the props

func _props() -> void:
	var tz := float(_st.target_z)
	var bx := float(_st.body_x)
	pillar = Breakable.make(self, "ac_column", "marble", Vector3(bx + float(_tl.pillar_dx), 0, tz + float(_tl.pillar_dz)), 0.0, Courtyard._cyl(0.32, 4.5), Vector3(0, 2.25, 0), [], {}, not headless)
	_make_crate()


func _make_crate() -> void:
	if crate != null and is_instance_valid(crate):
		crate.get_parent().remove_child(crate)
		crate.queue_free()
	var tz := float(_st.target_z)
	var bx := float(_st.body_x)
	var s := float(_tl.crate_m)
	crate = RigidBody3D.new()
	crate.name = "Crate"
	crate.mass = float(_tl.crate_kg)
	crate.collision_layer = VoxelPart.LAYER_DEBRIS
	crate.collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | VoxelPart.LAYER_DEBRIS
	var cs := CollisionShape3D.new()
	cs.shape = Courtyard._box(Vector3.ONE * s)
	crate.add_child(cs)
	add_child(crate)
	crate.global_position = Vector3(bx + float(_tl.crate_dx), s * 0.5 + 0.01, tz + float(_tl.crate_dz))
	crate.rotation.y = 0.4
	if not headless:
		# (planks of shaded wood voxels: the lab's crate is drawn in the world's own voxels, never a flat box)
		var vs := VoxelShape.new()
		var cubes := []
		var v := 0.1
		var n := int(round(s / v))
		var cols := [Color(0.36, 0.25, 0.14), Color(0.3, 0.2, 0.11), Color(0.42, 0.3, 0.17)]
		for i in n:
			for j in n:
				for k in n:
					if i in [0, n - 1] or j in [0, n - 1] or k in [0, n - 1]:
						var frame := int(i in [0, n - 1]) + int(j in [0, n - 1]) + int(k in [0, n - 1]) >= 2
						var c: Color = Color(0.2, 0.13, 0.07) if frame else cols[(j + (i * 7 + k * 3) % 2) % 3]
						cubes.append(VoxelShape.cube(Vector3(i, j, k) * v - Vector3.ONE * (s - v) * 0.5, v, c, 0.0, 1.0))
		vs.set_cubes(cubes)
		crate.add_child(vs)


# ------------------------------------------------------------------------------------------------ the scenes

func _mark_matrix() -> Array:
	var out := []
	for sc: String in VfxData.arr("vfx.mvp_schools"):
		out.append({"name": "mark_%s_det" % sc, "setup": "dummy", "settle_s": float(_bd.settle_s), "form": "mark", "school": sc, "det": true,
			"caps": [{"beat": "land", "after": 3, "cam": "body", "tile": "mark_%s_land" % sc},
				{"beat": "land", "after": 50, "cam": "caster_view", "tile": "mark_%s_idle" % sc, "crop": "foe12"},
				{"beat": "detonate", "after": 3, "cam": "body", "tile": "mark_%s_detonate" % sc}], "linger_s": 0.2})
		out.append({"name": "mark_%s_clear" % sc, "setup": "dummy", "settle_s": float(_bd.settle_s), "form": "mark", "school": sc, "det": false,
			"caps": [{"beat": "clear", "after": 12, "cam": "body", "tile": "mark_%s_clear" % sc}], "linger_s": 0.1})
	return out


func _tether_matrix() -> Array:
	var out := []
	for sc: String in VfxData.arr("vfx.mvp_schools"):
		out.append({"name": "tether_%s_pillar" % sc, "setup": "dummy", "settle_s": float(_bd.settle_s), "form": "tether", "school": sc, "tie": "pillar",
			"caps": [{"beat": "release", "after": 16, "cam": "lane_side", "tile": "tether_%s_shoot" % sc},
				{"beat": "latch", "after": 5, "cam": "body", "tile": "tether_%s_latch" % sc},
				{"beat": "tied", "after": 40, "cam": "tether_wide", "tile": "tether_%s_pull" % sc},
				{"beat": "strain", "after": 4, "cam": "tether_wide", "tile": "tether_%s_strain" % sc},
				{"beat": "snap", "after": 4, "cam": "tether_wide", "tile": "tether_%s_snap" % sc}], "linger_s": 0.2})
		out.append({"name": "tether_%s_crate" % sc, "setup": "dummy", "settle_s": float(_bd.settle_s), "form": "tether", "school": sc, "tie": "crate",
			"caps": [{"beat": "tied", "after": 24, "cam": "crate_wide", "tile": "tether_%s_crate" % sc}], "linger_s": 0.1})
	return out


func _orbit_matrix() -> Array:
	var out := []
	for sc: String in VfxData.arr("vfx.mvp_schools"):
		out.append({"name": "orbit_%s" % sc, "setup": "orbit", "settle_s": float(_bd.settle_s), "form": "orbit", "school": sc,
			"caps": [{"beat": "release", "after": 12, "cam": "orbit_q", "tile": "orbit_%s_form" % sc},
				{"beat": "circle", "after": 0, "cam": "orbit_q", "tile": "orbit_%s_circle" % sc},
				{"beat": "intercept", "after": 2, "cam": "orbit_q", "tile": "orbit_%s_intercept" % sc},
				{"beat": "strike", "after": 3, "cam": "orbit_q", "tile": "orbit_%s_strike" % sc}], "linger_s": 0.2})
	return out


func _nf_reel() -> Array:
	var out := []
	for sc: String in ["fire", "ice", "telekinesis"]:
		out.append({"name": "mark_%s" % sc, "setup": "dummy", "settle_s": float(_bd.settle_s), "form": "mark", "school": sc, "det": true,
			"cam": "mark_reel", "end_beat": "detonate", "end_after": 55, "title": spell_name(sc, "mark", 1), "sub": "then %s on the sigil" % spell_name(sc, "bolt", 1)})
	out.append({"name": "tether_earth", "setup": "dummy", "settle_s": float(_bd.settle_s), "form": "tether", "school": "earth", "tie": "pillar",
		"cam": "tether_reel", "end_beat": "snap", "end_after": 40, "title": spell_name("earth", "tether", 1), "sub": "drags the foe toward the column; he dashes away and it snaps"})
	out.append({"name": "tether_water", "setup": "dummy", "settle_s": float(_bd.settle_s), "form": "tether", "school": "water", "tie": "crate",
		"cam": "crate_reel", "end_beat": "tied", "end_after": 110, "title": spell_name("water", "tether", 1), "sub": "a crate hauled into the foe"})
	out.append({"name": "tether_telekinesis", "setup": "dummy", "settle_s": float(_bd.settle_s), "form": "tether", "school": "telekinesis", "tie": "pillar",
		"cam": "tether_reel", "end_beat": "snap", "end_after": 40, "title": spell_name("telekinesis", "tether", 1), "sub": "drags the foe toward the column; he dashes away and it snaps"})
	for sc: String in ["fire", "earth", "air"]:
		out.append({"name": "orbit_%s" % sc, "setup": "orbit", "settle_s": float(_bd.settle_s), "form": "orbit", "school": sc,
			"cam": "orbit_reel", "end_beat": "strike", "end_after": 45, "title": spell_name(sc, "orbit", 1),
			"sub": "stops a %s, strikes the foe who walks in" % spell_name(String(_ol.bolt_school), "bolt", int(_ol.bolt_size))})
	return out


# ------------------------------------------------------------------------------------------------ the run

func _begin(m: Dictionary) -> void:
	_acts = {}
	_dodge_left = 0
	_pulled_m = 0.0
	_last_strike = -1000
	_bolt = null
	_walk = false
	sims.clear()
	_clear_rubble()
	super._begin(m)
	if String(m.get("setup", "")) == "orbit":
		_place_dummy(Vector3(float(_st.body_x) * 0.5, 0, float(_st.caster_z) - float(_ol.foe_start_dz)))
	if String(m.get("tie", "")) == "crate":
		_make_crate()
	if _cap_name != null:
		_cap_name.text = String(m.get("title", ""))
		_cap_sub.text = String(m.get("sub", ""))
	if pillar == null or not is_instance_valid(pillar) or pillar.broken:
		_props()


func _place_dummy(at: Vector3) -> void:
	if dummy != null and is_instance_valid(dummy):
		if Combat.current != null:
			Combat.current.fighters.erase(dummy.f)
		dummy.get_parent().remove_child(dummy)
		dummy.queue_free()
	dummy = Wizard.spawn(self, at, caster.global_position, Color.hex(Tuning.i("look.robe_b_hex") << 8 | 0xff), 1, "ice", "Dummy", "scholar")
	quiet_wand(dummy)
	wizards = [caster, dummy]


func _play(m: Dictionary) -> void:
	ms.played = true
	var sc := String(m.school)
	var fx: SpellFx = null
	match String(m.form):
		"mark":
			fx = play(sc, "mark", 1, 1.0, "", "body", {"hold_frames": int(_bd.reel_hold), "on_impact": Callable()})
			if dummy != null and dummy.f != null:
				fx.set_meta("nf_host", dummy.f.torso)
		"tether":
			var tgt := "body" if String(m.tie) == "pillar" else "crate"
			var to := target_point("body") if tgt == "body" else crate.global_position + Vector3(0, 0, float(_tl.crate_m) * 0.5) + (caster.tip() - crate.global_position).normalized() * 0.1
			caster.aim_point = to
			fx = director.play({"school": sc, "form": "tether", "size": 1, "charge": 1.0, "from": caster.tip(), "to": to, "surface": "body" if tgt == "body" else "wood",
				"tip": caster.tip, "view": "caster", "hold_frames": int(_tl.hold_frames), "normal": (caster.tip() - to).normalized()})
			fx.set_meta("nf_host", dummy.f.torso if tgt == "body" else crate)
		"orbit":
			fx = director.play({"school": sc, "form": "orbit", "size": 1, "charge": 1.0, "from": caster.tip(), "to": caster.tip() + Vector3(0, 0, -1),
				"tip": caster.tip, "view": "caster"})
			fx.set_meta("nf_centre", func() -> Vector3:
				var tp := caster.f.torso.global_position if caster.f != null and caster.f.torso != null else caster.global_position
				return Vector3(tp.x, director.floor_y + float(NfData.dict("nf.rule.orbit").height_m), tp.z))
	ms.fx = [fx]
	print("CUT in frame %d (%s)" % [_frames, m.name])


func _process(dt: float) -> void:
	if mi >= 0 and mi < moments.size() and bool(ms.get("played", false)):
		_drive(moments[mi])
	super._process(dt)


func _act(nm: String) -> bool:
	if _acts.has(nm):
		return false
	_acts[nm] = _frames
	return true


## The moment's script: what happens after the form's own beats (the trigger bolt, the clear, the second end, the dodge,
## the foe's bolt and his walk).
func _drive(m: Dictionary) -> void:
	var fx := _first_fx()
	if fx == null:
		return
	match String(m.form):
		"mark":
			var mk: MarkFx = fx.nf as MarkFx
			if mk == null or not fx.beats.has("land"):
				return
			var lf := int((fx.beats.land as Dictionary).f)
			if bool(m.det) and fx.f >= lf + int(_mk.bolt_after_land_f) and _act("bolt"):
				var mkr := mk
				play(String(m.school), "bolt", int(_mk.bolt_size), float(_mk.bolt_charge), "", "body", {"hold_frames": 2,
					"on_impact": func(b: SpellFx, at: Vector3, n: Vector3, J: float) -> void:
						var mul := 1.0
						var rad := float(NfData.dict("nf.rule.mark").radius_m) * float(Tuning.arr("spell.size_radius")[b.size])
						if mkr.state == "idle" and at.distance_to(mkr.at) <= rad:
							mkr.detonate(b.school, b.aim, J)
							mul = float(NfData.dict("nf.rule.mark").detonate_mult)
						_struck(b, "body", at, n, J * mul)})
			if not bool(m.det) and fx.f >= lf + int(_mk.clear_after_land_f) and _act("clear"):
				mk.clear(String(COUNTER.get(String(m.school), "")))
		"tether":
			var tf: TetherFx = fx.nf as TetherFx
			if tf == null or not fx.beats.has("latch"):
				return
			var lf := int((fx.beats.latch as Dictionary).f)
			if fx.f >= lf + int(_tl.second_after_latch_f) and _act("second"):
				if String(m.tie) == "pillar":
					var pp := pillar.global_position + Vector3(0, 1.25, 0)
					var toward := (tf.a_world - pp)
					toward.y = 0.0
					tf.anchor_b(pillar, pp + toward.normalized() * 0.33)
				else:
					tf.anchor_b(dummy.f.torso, dummy.f.torso.global_position + (crate.global_position - dummy.f.torso.global_position).normalized() * 0.18)
			if tf.tied() and _act("sim"):
				_start_sim(fx, tf, String(m.tie))
			if String(m.tie) == "pillar" and fx.beats.has("tied") and fx.f >= int((fx.beats.tied as Dictionary).f) + int(_tl.dodge_after_pull_f) and _act("dodge"):
				_dodge(tf)
		"orbit":
			var o: OrbitFx = fx.nf as OrbitFx
			if o == null or not fx.beats.has("form"):
				return
			var ff := int((fx.beats.form as Dictionary).f)
			if fx.f >= ff + int(_ol.bolt_after_form_f) and _act("bolt"):
				var chest := o.centre() + Vector3(0, 0.1, 0)
				dummy.aim_point = chest
				_bolt = director.play({"school": String(_ol.bolt_school), "form": "bolt", "size": int(_ol.bolt_size), "charge": 1.0, "from": dummy.tip(),
					"to": chest, "surface": "none", "hold_frames": 4, "tip": dummy.tip, "id": fx.id * 4 + 7})
			if _bolt != null and is_instance_valid(_bolt) and _bolt.phase == "travel" and not _acts.has("intercept"):
				var bp := _bolt.orb_pos().lerp(_bolt.to, clampf((_bolt.t - float(_bolt.fire_f) / 60.0) * _bolt.speed / maxf((_bolt.to - _bolt.from).length(), 0.01), 0.0, 1.0))
				var reach := o.R + float(NfData.dict("nf.rule.orbit").intercept_reach_m) + _bolt.speed * float(NfData.dict("nf.orbit.intercept").dart_frames) / 60.0
				if bp.distance_to(o.centre()) <= reach and _act("intercept"):
					o.intercept(_bolt)
			if fx.beats.has("intercept") and fx.f >= int((fx.beats.intercept as Dictionary).f) + int(_ol.walk_after_f) - int(_ol.bolt_after_form_f) and _act("walk"):
				_walk = true
			if _walk and dummy != null and dummy.f != null and dummy.f.torso != null:
				var dpos := dummy.f.torso.global_position
				var to_c := o.centre() - dpos
				to_c.y = 0.0
				dummy.move_world = to_c.normalized() * float(_ol.walk_speed) if to_c.length() > o.R * 0.6 else Vector3.ZERO
				var reach := o.R + float(NfData.dict("nf.rule.orbit").strike_reach_m)
				var gap := int(float(NfData.dict("nf.rule.orbit").strike_interval_s) * 60.0)
				if to_c.length() <= reach and fx.f - _last_strike >= gap and o.alive().size() > 0:
					_last_strike = fx.f
					var dm := dummy
					o.strike(func() -> Vector3:
						if dm != null and is_instance_valid(dm) and dm.f != null and dm.f.torso != null:
							return dm.f.torso.global_position + Vector3(0, 0.12, 0)
						return o.centre(),
						func(h: SpellFx, at: Vector3, _n: Vector3, J: float) -> void:
							_hit_body(h, at, J)
							print("STRUCK dummy by the orbit's %s at f%d J=%.1f" % [h.school, h.f, J]))


# ------------------------------------------------------------------------------------------------ the tether's physics

func _start_sim(fx: SpellFx, tf: TetherFx, tie: String) -> void:
	var rule: Dictionary = NfData.dict("nf.rule.tether")
	var sm: Dictionary = NfData.school("nf.rule.school_tether", fx.school)
	var a: Node3D = dummy.f.torso if tie == "pillar" else crate
	var b: Node3D = pillar if tie == "pillar" else dummy.f.torso
	var pa := tf.a_world
	var pb := tf.b_world
	var s := {"fx": fx, "tf": tf, "a": a, "a_local": a.global_transform.affine_inverse() * pa, "b": b, "b_local": b.global_transform.affine_inverse() * pb,
		"rest": pa.distance_to(pb) * 1.08, "k": float(_tl.k_N_per_m), "pull": float((rule.pull_N as Array)[fx.size]) * float(sm.pull) * fx.charge,
		"brk": float((rule.break_N as Array)[fx.size]) * float(sm.get("break", 1.0)) * fx.charge, "reel": float(rule.reel_mps) * float(sm.reel), "done": false,
		"min": float(rule.min_length_m), "peak_T": 0.0, "hit": false, "gap0": pa.distance_to(pb)}
	sims.append(s)
	print("TETHER %s tied %s: pull %.0f N, break %.0f N, gap %.2f m" % [fx.school, tie, float(s.pull), float(s.brk), pa.distance_to(pb)])


func _physics_process(dt: float) -> void:
	if _dodge_left > 0:
		_dodge_left -= 1
		_run_away()
	for s: Dictionary in sims:
		if bool(s.done):
			continue
		var tf: TetherFx = s.tf
		var fx: SpellFx = s.fx
		if not is_instance_valid(fx) or fx.done or not tf.tied():
			s.done = true
			continue
		var a: Node3D = s.a
		var b: Node3D = s.b
		if not is_instance_valid(a) or not is_instance_valid(b):
			tf.snap(0.5)
			s.done = true
			continue
		var pa: Vector3 = a.global_transform * (s.a_local as Vector3)
		var pb: Vector3 = b.global_transform * (s.b_local as Vector3)
		var d := pb - pa
		var dist := d.length()
		var dir := d / maxf(dist, 0.001)
		_pulled_m = maxf(_pulled_m, float(s.gap0) - dist)
		# (the reel: the rest length shortens at the school's rate down to the shortest; the motor stalls at its pull force)
		var rest := maxf(float(s.min), float(s.rest) - float(s.reel) * dt)
		rest = maxf(rest, dist - float(s.pull) / float(s.k))
		s.rest = minf(float(s.rest), rest)
		var T := float(s.k) * maxf(0.0, dist - float(s.rest))
		s.peak_T = maxf(float(s.peak_T), T)
		tf.set_pull(T / float(s.brk), maxf(0.0, float(s.rest) - dist))
		if T > float(s.brk):
			print("TETHER %s SNAP at %.0f N (break %.0f)" % [fx.school, T, float(s.brk)])
			tf.snap(0.5)
			s.done = true
			continue
		var J := dir * T * dt
		_pull(a, J, pa, T * dt)
		_pull(b, -J, pb, T * dt)
		# The crate that reaches the foe hits him by its mass and speed (the lab's blow through the damage path).
		if a == crate and not bool(s.hit) and dist < 0.75:
			s.hit = true
			var v := crate.linear_velocity.length()
			var ev_fx := fx
			print("CRATE hits the dummy at %.1f m/s (%.0f J of momentum)" % [v, v * crate.mass])
			_hit_body(ev_fx, pb, v * crate.mass * 0.5)


func _pull(n: Node3D, J: Vector3, at: Vector3, mag: float) -> void:
	if n is VoxelPart:
		# (a wizard: his feet stay down, DESIGN "a leash, not a lock": the lift is capped)
		var j := J
		j.y = clampf(j.y, -mag, mag * float(_tl.lift_cap_k))
		(n as VoxelPart).apply_central_impulse(j)
	elif n is RigidBody3D:
		(n as RigidBody3D).apply_impulse(J, at - n.global_position)


## The foe dodges away from the anchor: a dash he keeps running for a moment, his legs' force ramping up to the dodge's
## (shared over his parts by their mass, each held at most at the dodge's speed away), so the cord stretches, strains for a
## beat and holds him or snaps.
func _dodge(tf: TetherFx) -> void:
	if dummy == null or dummy.f == null:
		return
	var away := tf.a_world - tf.b_world
	away.y = 0.0
	_dodge_dir = away.normalized()
	_dodge_left = int(_tl.dodge_hold_steps)
	print("DODGE at frame %d, %.2f m from the anchor (pulled %.2f m)" % [_frames, tf.a_world.distance_to(tf.b_world), _pulled_m])


func _run_away() -> void:
	if dummy == null or dummy.f == null:
		_dodge_left = 0
		return
	var steps := int(_tl.dodge_hold_steps) - _dodge_left
	var F := float(_tl.dodge_force_N) * minf(1.0, float(steps) / float(_tl.dodge_ramp_steps))
	var dt := 1.0 / float(Engine.physics_ticks_per_second)
	var total := 0.0
	for p: Variant in dummy.f.parts:
		if p is VoxelPart and is_instance_valid(p):
			total += (p as VoxelPart).mass
	for p: Variant in dummy.f.parts:
		if p is VoxelPart and is_instance_valid(p):
			var vp := p as VoxelPart
			var short := float(_tl.dodge_mps) - vp.linear_velocity.dot(_dodge_dir)
			if short > 0.0:
				vp.apply_central_impulse(_dodge_dir * minf(short * vp.mass, F * dt * vp.mass / maxf(total, 0.001)))


# ------------------------------------------------------------------------------------------------ ends and costs

func _over() -> bool:
	if not video:
		return super._over()
	var m: Dictionary = moments[mi]
	if not bool(ms.played):
		return false
	var fx := _first_fx()
	if fx == null or fx.done:
		return true
	var eb := String(m.get("end_beat", ""))
	return fx.beats.has(eb) and fx.f >= int((fx.beats[eb] as Dictionary).f) + int(m.get("end_after", 30))


func _end_moment() -> void:
	var fx := _first_fx()
	if fx != null and fx.nf != null:
		var pk: Dictionary = fx.nf.get("peak")
		print("COST %s %s cubes=%d shapes=%d%s" % [fx.school, fx.form, int(pk.cubes), int(pk.shapes), (" ribbons=%d" % int(pk.ribbons)) if pk.has("ribbons") else ""])
	for s: Dictionary in sims:
		print("TETHER %s peak tension %.0f N, pulled %.2f m" % [(s.fx as SpellFx).school if is_instance_valid(s.fx) else "?", float(s.peak_T), _pulled_m])
	if dummy != null and is_instance_valid(dummy):
		dummy.move_world = Vector3.ZERO
	super._end_moment()
	for v: Variant in director.effects.duplicate():
		if is_instance_valid(v):
			(v as SpellFx).finish_now()


func _clear_rubble() -> void:
	for p: Variant in Breakable.pieces.duplicate():
		if p != null and is_instance_valid(p):
			(p as Node).queue_free()
	Breakable.pieces.clear()


# ------------------------------------------------------------------------------------------------ cameras, stills, captions

static func _v3(a: Variant) -> Vector3:
	var v: Array = a
	return Vector3(float(v[0]), float(v[1]), float(v[2]))


func _pose(c: Camera3D, which: String, m: Dictionary) -> void:
	var eye := Vector3.ZERO
	var look := Vector3.ZERO
	var fov := 50.0
	var cz := float(_st.caster_z)
	var tz := float(_st.target_z)
	var dpos := dummy.f.torso.global_position if dummy != null and is_instance_valid(dummy) and dummy.f != null and dummy.f.torso != null else Vector3(float(_st.body_x), 1.2, tz)
	var cpos := caster.f.torso.global_position if caster.f != null and caster.f.torso != null else caster.global_position + Vector3.UP
	match which:
		"caster_view":
			# the caster's own magister camera at his foe, 12 m away (bible 6.9: how the mark reads in play)
			var mp := magister_pose(caster, dpos)
			eye = mp[0]
			look = mp[1]
			fov = Tuning.f("camera.fov_deg")
		_:
			if not _cams.has(which):
				super._pose(c, which, m)
				return
			# (the lab's own framings, data nf.lab.cams: eye and look as offsets from the thing each one frames)
			var cc: Dictionary = _cams[which]
			var at := Vector3.ZERO
			match String(cc.anchor):
				"lane":
					at = Vector3(0.0, 0.0, (cz + tz) * 0.5)
				"tie":
					at = (dpos + Vector3(pillar.global_position.x, dpos.y, pillar.global_position.z)) * 0.5
				"crate":
					at = (dpos + Vector3(float(_st.body_x) + float(_tl.crate_dx), 0.0, tz + float(_tl.crate_dz))) * 0.5
				"caster":
					at = Vector3(cpos.x, 0.0, cpos.z)
				"body":
					at = target_point("body")
			eye = at + _v3(cc.eye)
			look = at + _v3(cc.look)
			fov = float(cc.fov)
	if c == cam and video:
		if not m.has("pose"):
			m["pose"] = [Transform3D(Basis.looking_at(look - eye, Vector3.UP), eye), fov]
		c.transform = m.pose[0]
		c.fov = float(m.pose[1])
		director.feel._apply_camera()
		return
	c.position = eye
	c.look_at(look)
	c.fov = fov


func _shoot(tile: String, crop: String) -> void:
	if crop != "foe12":
		await super._shoot(tile, crop)
		return
	_capturing = true
	cap_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var img := cap_vp.get_texture().get_image()
	_capturing = false
	if img == null:
		return
	img.convert(Image.FORMAT_RGB8)
	if shot_dir != "":
		# (1:1 pixels round the foe's chest: the true size of the sigil and its beacon at 12 m)
		var cp: Array = _mk.foe_crop_px
		var at := cap_cam.unproject_position(dummy.f.torso.global_position + Vector3(0, 0.35, 0))
		var w := int(cp[0])
		var h := int(cp[1])
		var x := clampi(int(at.x) - w / 2, 0, img.get_width() - w)
		var y := clampi(int(at.y) - h / 2, 0, img.get_height() - h)
		img.get_region(Rect2i(x, y, w, h)).save_png(shot_dir.path_join(tile + ".png"))
		img.save_png(shot_dir.path_join(tile + "_full.png"))
	print("SAVED %s frame %d" % [tile, _frames])


func _captions() -> void:
	_cap_layer = CanvasLayer.new()
	add_child(_cap_layer)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	box.offset_top = -130.0
	box.offset_bottom = -24.0
	_cap_layer.add_child(box)
	_cap_name = Label.new()
	_cap_sub = Label.new()
	for l: Label in [_cap_name, _cap_sub]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		box.add_child(l)
	_cap_name.add_theme_font_override("font", load("res://art/fonts/Cinzel.ttf") as FontFile)
	_cap_name.add_theme_font_size_override("font_size", 46)
	_cap_name.add_theme_constant_override("outline_size", 8)
	_cap_name.add_theme_color_override("font_color", Color("#f3ead2"))
	_cap_sub.add_theme_font_override("font", load("res://art/fonts/AlegreyaSans-Medium.ttf") as FontFile)
	_cap_sub.add_theme_font_size_override("font_size", 26)
	_cap_sub.add_theme_constant_override("outline_size", 6)
	_cap_sub.add_theme_color_override("font_color", Color("#c9c2b0"))
