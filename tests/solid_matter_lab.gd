extends "res://tests/vfx_burst.gd"
## The SOLID MATTER reel (main.gd -- --probe solid_matter_lab; DESIGN "החלטות על פיזיקה והרס: חומר של קסם הוא מוצק"):
## each physical school's Burst (stone, frost, water) and the stone and ice Bolts at a dummy wizard on the Burst lab's
## stage. Their pieces are SolidPieces: they meet his body, strike once through the real hit path, then lodge in him,
## bounce and rest at his feet, or splash. Video only (--write-movie), with CUT markers for the edit
## (tools/solid_matter_edit.py) and a "CONTACT frame N (<moment>)" line at each moment's first contact with his body
## (the contact sheet's frames).
##   VFX_SCENE=solid_reel   <row>_rt (real time, close side camera), <row>_slow (x4 slow motion, the same camera),
##                          <row>_foe (real time, seen from 12 m away); rows: earth, ice, water, earth_bolt, ice_bolt
## ONLY=earth_rt,ice_slow: just these moments (names start with one of them).

const SL := "burst.solid_lab"

const ROWS := [["earth", "burst"], ["ice", "burst"], ["water", "burst"], ["earth", "bolt"], ["ice", "bolt"]]

var _sl: Dictionary = {}
var _contact_seen := false
var _aim_dy := 0.0                  # (a Bolt's aim moved down while it is cast: burst.solid_lab.bolt_aim_dy)
var _dm := -1.0                     # this moment's caster-to-dummy distance (a Bolt's duel range, a Burst's cone range)


func _ready() -> void:
	_sl = BurstFx.dict(SL)
	var reel := scene == "solid_reel"
	if reel:
		scene = "burst_reel"           # (the Burst lab's video set-up: the window draws, 3D only inside a clip)
	super._ready()
	if not reel:
		return
	scene = "solid_reel"
	moments = _solid_reel()
	var only := OS.get_environment("ONLY")
	if only != "":
		var keep := []
		for m: Dictionary in moments:
			for o: String in only.split(","):
				if String(m.name).begins_with(o):
					keep.append(m)
					break
		moments = keep
	solid.contacted.connect(_on_contact)
	print("SOLID REEL moments=%d" % moments.size())


static func row_name(r: Array) -> String:
	return String(r[0]) + ("_bolt" if String(r[1]) == "bolt" else "")


static func row_title(r: Array) -> String:
	return Grammar.spell_name(String(r[0]), "", String(r[1]), false, "", RecognitionResult.Size.MEDIUM)


func _solid_reel() -> Array:
	var out := []
	var subs := {"earth": "stones and grit: the small ones lodge in him, the big chunks bounce and drop at his feet",
		"ice": "frost shards stick in him", "water": "water is no solid: it splashes on him and soaks him, never through (the sheet goes on only beside him)",
		"earth_bolt": "the stone missile: its flakes lodge in him", "ice_bolt": "the ice missile snaps and its tip stays in him"}
	for pass_: String in ["rt", "slow", "foe"]:
		for r: Array in ROWS:
			var nm := row_name(r)
			var m := {"name": "%s_%s" % [nm, pass_], "setup": "dummy", "settle_s": float(_sl.settle_s), "form": String(r[1]),
				"play": [String(r[0]), 1, 1.0, "", {"glyph_at": _glyph_at(), "hold_frames": int(_sl.bolt_hold_frames)}],
				"windup": true, "title": row_title(r), "row": nm}
			var close := "sfluid" if nm in (_sl.fluid.rows as Array) else "sclose"
			match pass_:
				"rt":
					m.merge({"cam": close, "linger_s": float(_sl.rt_linger_s), "sub": "real time: " + String(subs[nm])})
				"slow":
					m.merge({"cam": close, "linger_s": float(_sl.slow_linger_s), "slowmo": float(_sl.slow),
						"sub": "slowed x4: " + String(subs[nm])})
				"foe":
					m.merge({"cam": "sfoe", "linger_s": float(_sl.foe_linger_s), "sub": "the duel view, 12 m away"})
			out.append(m)
	return out


# ------------------------------------------------------------------------------------------------ the run

func _begin(m: Dictionary) -> void:
	solid.clear()                   # (the last moment's pieces leave with its dummy)
	_contact_seen = false
	# (a Bolt is fired across a duel's range (burst.solid_lab.bolt_dummy_m); a Burst is a short cone: its dummy stands in it)
	_dm = float(_sl.get("bolt_dummy_m", _bl.dummy_m)) if String(m.get("form", "burst")) == "bolt" else float(_bl.dummy_m)
	_behind_caster(String(m.get("cam", "")) != "sfoe")
	super._begin(m)


func _respawn_dummy() -> void:
	if scene != "solid_reel" or _dm <= 0.0:
		super._respawn_dummy()
		return
	_retire_dummy()
	var cz := float(_st.caster_z)
	var at := Vector3(float(_bl.dummy_x), 0, cz - _dm)
	dummy = Wizard.spawn(self, at, Vector3(float(_bl.dummy_x), 0, cz), Color.hex(Tuning.i("look.robe_b_hex") << 8 | 0xff), 1, "ice", "Dummy", "scholar")
	wizards = [caster, dummy]


## The reel's stage is clear between them (burst.solid_lab.props false): the Burst lab's crate and stones stood at his
## feet, hid the stones that fell there and read as one more pile.
func _reset_props() -> void:
	super._reset_props()
	if scene == "solid_reel" and not bool(_sl.get("props", true)):
		for pr: Node in props:
			if is_instance_valid(pr):
				pr.get_parent().remove_child(pr)
				pr.queue_free()
		props = []


## The 12 m duel view stands where the stage's wall behind the caster is (its long wall 2.6 m behind him and the hall
## beyond it): their walls and buildings are not drawn for that view (they are behind the camera; their torches still
## light the stage), as the Burst lab hides the target row for its foe camera.
func _behind_caster(show: bool) -> void:
	var z0 := float(_st.caster_z) + float(_sl.foe.get("hide_beyond_m", 2.0))
	for n: Node in get_children():
		if n is Node3D and (n as Node3D).global_position.z > z0 and not n is Camera3D:
			for g: Node in n.find_children("*", "GeometryInstance3D", true, false):
				(g as GeometryInstance3D).visible = show


## Bursts through the Burst lab's own play; bolts the same way at the dummy's chest (the lab's play, form "bolt").
func _play(m: Dictionary) -> void:
	if String(m.get("form", "burst")) == "burst":
		super._play(m)
		return
	ms.played = true
	var p: Array = m.play
	_aim_dy = float(_sl.get("bolt_aim_dy", 0.0))
	ms.fx = [play(String(p[0]), "bolt", int(p[1]), float(p[2]), String(p[3]), "body", p[4])]
	_aim_dy = 0.0


## The Bolts aim at his belly, under the wand arm he holds out toward the caster (at his chest they met the forearm
## edge-on and glanced, as they should, but the reel shows a piece that lodges).
func target_point(target: String) -> Vector3:
	return super.target_point(target) + (Vector3(0.0, _aim_dy, 0.0) if target == "body" else Vector3.ZERO)


func _on_contact(p: SolidPieces.Piece, info: Dictionary) -> void:
	if _contact_seen or mi < 0 or mi >= moments.size() or not bool(info.get("body", false)):
		return
	_contact_seen = true
	var part: VoxelPart = info.get("part")
	var ang := rad_to_deg(acos(clampf((info.dir as Vector3).dot(-(info.normal as Vector3)), -1.0, 1.0)))
	print("CONTACT frame %d (%s) %s %s on %s at %.0f deg, %.1f m/s" % [_frames, moments[mi].name, p.mat, p.outcome,
		part.name if part != null else "?", ang, float(info.get("speed", 0.0))])


func _end_moment() -> void:
	if mi >= 0 and mi < moments.size() and dummy != null and is_instance_valid(dummy) and dummy.f != null:
		var ps := solid.lodged_on(dummy.f)
		var n := 0
		var hit := 0
		for q: SolidPieces.Piece in solid.pieces + solid.spent:
			n += 1
			hit += int(q.hits > 0)
		print("SOLID %s: pieces %d, struck %d, lodged on him %d, through %d" % [moments[mi].name, n, hit, ps.size(), int(solid.stats.get("through", 0))])
		for q: SolidPieces.Piece in ps:
			# (each piece left in him: its part, its length, how deep and which way its tail stands out in the part's frame)
			var tail := (q.part.global_basis.inverse() * (q.basis * Vector3.BACK)).normalized() if is_instance_valid(q.part) else Vector3.ZERO
			print("  LODGED %s %d in %s: %.3f m long, %.3f m deep, tail %s" % [q.mat, q.id, q.part.part_name if is_instance_valid(q.part) else "?", q.size_m, q.depth, tail.snapped(Vector3.ONE * 0.01)])
	super._end_moment()


func _pose(c: Camera3D, which: String, m: Dictionary) -> void:
	if not which in ["sclose", "sfoe", "sfluid"]:
		super._pose(c, which, m)
		return
	var cz := float(_st.caster_z)
	var dm := _dm if _dm > 0.0 else float(_bl.dummy_m)
	var dz := cz - dm
	var dx := float(_bl.dummy_x)
	var eye := Vector3.ZERO
	var look := Vector3.ZERO
	var fov := 50.0
	if which == "sclose":
		var cc: Dictionary = _sl.close
		var mid := Vector3(0, 0, cz).lerp(Vector3(dx, 0, dz), float(cc.look_k))
		eye = Vector3(dx + float(cc.side_m), float(cc.up_m), dz + float(cc.back_m))
		look = mid + Vector3(0, float(cc.look_up_m), 0)
		fov = float(cc.fov)
	elif which == "sfluid":
		# (over the caster's shoulder: the sheet breaks on him and goes on only beside him)
		var cc: Dictionary = _sl.fluid
		eye = Vector3(float(cc.side_m), float(cc.up_m), cz + float(cc.behind_m))
		look = Vector3(dx, float(cc.look_up_m), dz)
		fov = float(cc.fov)
	else:
		var cc: Dictionary = _sl.foe
		var yaw := deg_to_rad(float(cc.yaw_deg))
		# (12 m from the dummy, off the casting line on the caster's side, looking between the two so both stand in the
		# frame and fill it: fov narrow enough that a wizard is foe.min_frame of its height)
		eye = Vector3(dx + sin(yaw) * float(cc.dist_m), float(cc.up_m), dz + cos(yaw) * float(cc.dist_m))
		look = Vector3(dx * 0.5, float(cc.look_up_m), dz + dm * float(cc.get("look_k", 0.5)))
		fov = float(cc.fov)
	if not m.has("pose"):
		m["pose"] = [Transform3D(Basis.looking_at(look - eye, Vector3.UP), eye), fov]
	c.transform = m.pose[0]
	c.fov = float(m.pose[1])
	director.feel._apply_camera()
