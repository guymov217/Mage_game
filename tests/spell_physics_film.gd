extends Node3D
## EVERY SPELL IS PHYSICAL: the film and the sheet (docs/tech/spell_physics.md 10.2). Not in the gate. Real bodies, the real law:
## each shot is a live spell body (SpellPhysics.bolt, or the VFX director's Bolt for the six schools with built visuals) at a
## real wizard in the courtyard, and the overlay draws what the law did at the contact: the struck surface's smooth normal
## (white), the mirror axis the law gives (yellow) and the scatter plan's measured axis (cyan), with J and its share of p.
## The approach plays in real time, the contact x4 slowed (0.6 s shown in 2.4 s).
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 \
##     --fixed-fps 30 --write-movie film.avi -- --probe spell_physics_film
##   SHEET=1 ...  the sheet run: classes (rows) x head-on, graze, a stone wall at 45 deg and the Ward (columns), each cell
##   printed as "SHEET row col frame label" 80 ms after its contact (the frames are cut from the movie afterwards).
##   SEG=a,b,...  only those segments (film).

const LANE_X := 6.0
const SIDE_D := 3.4             # the side cameras' distance off the lane (the courtyard's wall face is at x 10)
const AT := Vector3(LANE_X, 0.0, 4.5)
const FROM_Z := -7.5
const SLOW := 0.25
const SLOW_S := 0.5
const CAST0 := 1000000
const COL_N := Color(1, 1, 1)
const COL_MIRROR := Color(1.0, 0.85, 0.2)
const COL_MEASURED := Color(0.25, 0.9, 1.0)
const FILM_SCHOOLS := ["fire", "water", "earth", "air", "ice", "telekinesis", "lightning", "arcane", "light", "sound"]
const NEAR_Z := -1.5            # side shots start 6 m out (the side camera sees the last 3 m; the 12 m shot is the duel view's)
const DUEL_AT := Vector3(LANE_X, 0.0, 5.2)
const DUEL_FROM_Z := -6.8
const SHEET_SCHOOLS := ["fire", "water", "earth", "air", "ice", "telekinesis", "lightning", "arcane", "light", "sound", "psychic",
	"shadow", "metal", "nature", "time", "beasts"]
const SHEET_COLS := ["head-on", "graze 70", "stone wall 45", "Ward"]
const VFX_SCHOOLS := ["fire", "water", "earth", "air", "ice", "telekinesis"]

var court: Courtyard
var director: VfxDirector
var cam: Camera3D
var title: Label
var info: Label
var foot: Label
var marks: Node3D
var foe: Fighter = null
var caster: Wizard = null
var ward_fx: WardFx = null
var cast := CAST0
var only := OS.get_environment("SEG")
var sheet := OS.get_environment("SHEET") == "1"
var _watch := -1
var _hit := {}
var _slow_until := -1.0
var _clock := 0.0
var extras: Array = []          # the blast segments' other wizards (freed with the stage)


func _ready() -> void:
	seed(20)
	court = Courtyard.new()
	add_child(court)
	court.build(false)
	if Fx.current == null:
		add_child(Fx.new(false))
	director = VfxDirector.attach(court, false)
	# (the machine renders on lavapipe beside other jobs: the 3D view at half scale, the frame and the text at 1600x900)
	get_viewport().scaling_3d_scale = float(OS.get_environment("SCALE3D")) if OS.get_environment("SCALE3D") != "" else 0.5
	director.feel.drive_time_scale = false
	director.floor_y = 0.0
	cam = Camera3D.new()
	add_child(cam)
	cam.current = true
	marks = Node3D.new()
	add_child(marks)
	_labels()
	SolidPieces.current.contacted.connect(_on_contact)
	_run()


func _labels() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	title = _label(layer, Vector2(28, 18), 34, Color(1.0, 0.96, 0.86))
	info = _label(layer, Vector2(28, 66), 26, Color(0.92, 0.92, 0.92))
	foot = _label(layer, Vector2(28, 838), 20, Color(0.85, 0.85, 0.85))
	foot.text = "white: surface normal   yellow: the law's mirror axis   cyan: measured scatter axis"


func _label(layer: CanvasLayer, at: Vector2, px: int, c: Color) -> Label:
	var l := Label.new()
	l.position = at
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 8)
	layer.add_child(l)
	return l


func _process(dt: float) -> void:
	_clock += dt
	if ward_fx != null and is_instance_valid(ward_fx):
		ward_fx.step(dt)
	if _slow_until >= 0.0 and _clock >= _slow_until:
		Engine.time_scale = 1.0
		_slow_until = -1.0


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _secs(s: float) -> void:
	await _steps(int(s * Engine.physics_ticks_per_second))


# ------------------------------------------------------------------------------------------------ the stage

func _clear_stage() -> void:
	Engine.time_scale = 1.0
	_slow_until = -1.0
	director.clear()
	SolidPieces.current.clear()
	SpellPhysics.current.clear()
	if SprayDraw.current != null and is_instance_valid(SprayDraw.current):
		SprayDraw.current.clear()   # (the last shot's scatter never drifts into the next one's frame)
	for c in marks.get_children():
		c.queue_free()
	if ward_fx != null and is_instance_valid(ward_fx):
		ward_fx.queue_free()
	ward_fx = null
	Knockback.ward_check = Callable()
	if foe != null and is_instance_valid(foe):
		if Combat.current != null:
			Combat.current.fighters.erase(foe)
		foe.get_parent().queue_free()
	foe = null
	for f: Fighter in extras:
		if is_instance_valid(f):
			if Combat.current != null:
				Combat.current.fighters.erase(f)
			f.get_parent().queue_free()
	extras.clear()
	for b in Breakable.all.duplicate():
		if b is Breakable and is_instance_valid(b) and (b as Breakable).has_meta("film"):
			(b as Breakable).queue_free()
	for h: Node in get_tree().root.find_children("FlyingHat*", "RigidBody3D", true, false):
		h.queue_free()


func _foe(at := AT, settle := 45) -> Fighter:
	var w := Wizard.spawn(court, at, at + Vector3(0, 0, -10), Color(0.32, 0.28, 0.46), 1, "ice", "Foe", "adept")
	foe = w.f
	await _steps(settle)
	return foe


## (the courtyard's inner wall face is at x 10: the side camera stands 3.4 m off the lane, inside it)
func _side_cam(z := AT.z - 1.0, wide := 52.0) -> void:
	cam.fov = wide
	cam.position = Vector3(LANE_X + SIDE_D, 1.55, z)
	cam.look_at(Vector3(LANE_X, 1.15, z))


func _duel_cam() -> void:
	cam.fov = 34.0
	cam.position = Vector3(LANE_X + 0.55, 1.95, DUEL_FROM_Z - 0.8)
	cam.look_at(Vector3(LANE_X, 1.0, DUEL_AT.z))


func _say(t1: String, t2 := "") -> void:
	title.text = t1
	info.text = t2
	print("FILM say %d %s | %s" % [Engine.get_frames_drawn(), t1, t2])


# ------------------------------------------------------------------------------------------------ a shot

## Fires `school` from `from` at `to`: the VFX director's Bolt for the six built schools, else the physics layer's body.
func _fire(school: String, from: Vector3, to: Vector3, size := 1) -> int:
	cast += 1
	_watch = cast
	_hit = {}
	if school in VFX_SCHOOLS and not sheet:
		var fx := director.play({"id": cast, "school": school, "form": "bolt", "size": size, "charge": 1.0, "from": from, "to": to, "surface": "body", "hold_frames": 2})
		_watch = fx.id
		return fx.id
	SpellPhysics.bolt({"school": school, "from": from, "to": to, "size": size, "cast": cast})
	return cast


func _on_contact(p: SolidPieces.Piece, info_: Dictionary) -> void:
	if p.cast != _watch or not _hit.is_empty():
		return
	var recs := SpellPhysics.current.contacts.filter(func(r: Dictionary) -> bool: return int(r.cast) == p.cast)
	if recs.is_empty():
		return
	_hit = recs[recs.size() - 1]
	_hit["frame"] = Engine.get_frames_drawn()
	var col_: Object = info_.get("collider")
	print("FILM collider %s %s at %s n %s" % [col_.get_class() if col_ != null else "none", (col_ as Node).name if col_ is Node else "", info_.at, info_.normal])
	var at: Vector3 = _hit.at
	_arrow(at, _hit.n, 0.45, COL_N)
	_arrow(at, _hit.axis, 0.9, COL_MIRROR)
	if (_hit.plan_axis as Vector3).length() > 0.5:
		_arrow(at, _hit.plan_axis, 0.9, COL_MEASURED)
	if not sheet:
		Engine.time_scale = SLOW
		_slow_until = _clock + SLOW_S   # (the clock runs on game time: 0.6 s of it, 2.4 s of film)


## A thin bar from `at` along `dir`, unshaded, drawn over the scene.
func _arrow(at: Vector3, dir: Vector3, length_: float, c: Color) -> void:
	if dir.length() < 1e-4:
		return
	var m := MeshInstance3D.new()
	var bar := BoxMesh.new()
	bar.size = Vector3(0.018, 0.018, length_)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = c
	mat.no_depth_test = true
	mat.render_priority = 10
	bar.material = mat
	m.mesh = bar
	marks.add_child(m)
	var d := dir.normalized()
	m.global_transform = Transform3D(SolidPieces.basis_fwd(d), at + d * length_ * 0.5)


func _caption(school: String, what: String) -> String:
	if _hit.is_empty():
		return "%s - %s: no contact" % [school, what]
	var share := float(_hit.J) / maxf(float(_hit.p_in), 1e-6)
	return "%s (%s) on %s, %.0f deg: J %.1f N s = %.2f of p   -> %s%s" % [school, _hit.cls, _hit.surface, float(_hit.alpha), float(_hit.J), share,
		_hit.kind, "  (live remainder)" if bool(_hit.get("live", false)) else ""]


## Waits for the watched cast's first contact (at most `limit` s), then `after` s more.
func _until_contact(limit: float, after: float) -> void:
	var n := int(limit * Engine.physics_ticks_per_second)
	for i in n:
		await get_tree().physics_frame
		if not _hit.is_empty():
			break
	await _secs(after)


# ------------------------------------------------------------------------------------------------ the film

func _run() -> void:
	await _steps(20)
	if sheet:
		await _sheet()
		get_tree().quit(0)
		return
	var segs := {"a": _seg_classes, "b": _seg_graze, "c": _seg_ward, "d": _seg_clash, "e": _seg_walls, "f": _seg_cover, "h": _seg_nova, "i": _seg_rune, "g": _seg_duel}
	for k: String in segs.keys():
		if only != "" and not (only.split(",") as Array).has(k):
			continue
		await (segs[k] as Callable).call()
	_clear_stage()
	_say("EVERY SPELL IS PHYSICAL", "")
	await _secs(1.0)
	get_tree().quit(0)


func _seg_classes() -> void:
	_say("EVERY SPELL IS PHYSICAL", "every school's Bolt at a wizard: it meets HIM, pushes him by the law, and scatters off the mirror")
	_clear_stage()
	_side_cam()
	await _secs(1.2)
	var pick := OS.get_environment("SCHOOLS")   # (the film renders in parts: one Godot process grows with every wizard it spawns)
	for school: String in FILM_SCHOOLS:
		if pick != "" and not (pick.split(",") as Array).has(school):
			continue
		# (a fresh, standing wizard for every school: each push and scatter reads from the same stance)
		_clear_stage()
		_side_cam()
		await _foe()
		_say("%s Bolt, head-on" % school.to_upper(), "")
		var aim := foe.head.global_position
		_fire(school, Vector3(aim.x, aim.y, NEAR_Z), aim)
		await _until_contact(1.6, 0.05)
		_say("%s Bolt, head-on" % school.to_upper(), _caption(school, "head-on"))
		await _secs(SLOW_S + 0.3)


func _seg_graze() -> void:
	for school: String in ["fire", "arcane"]:
		_clear_stage()
		_side_cam(AT.z - 0.5, 46.0)
		cam.position = Vector3(LANE_X - 0.6, 4.2, AT.z - 1.6)
		cam.look_at(Vector3(LANE_X + 0.3, 1.2, AT.z - 0.4))
		await _foe()
		_say("%s Bolt, grazing his shoulder" % school.to_upper(), "a graze goes on along the mirror and gives him a fraction of the push")
		var aim := foe.torso.global_position + Vector3(0.26, 0.28, 0)
		_fire(school, Vector3(aim.x - 0.6, aim.y, NEAR_Z), aim + Vector3(0.1, 0, 0))
		await _until_contact(1.6, 0.05)
		_say("%s Bolt, grazing his shoulder" % school.to_upper(), _caption(school, "graze"))
		await _secs(SLOW_S + 0.4)


func _ward_on(f: Fighter, from: Vector3) -> void:
	Knockback.ward_check = func(who: Fighter, _dir: Vector3) -> bool: return is_instance_valid(f) and who == f and SpellPhysics.on() and float(SpellPhysics.current.ward_hp.get(f.get_instance_id(), 100.0)) > 0.0
	ward_fx = WardFx.new()
	add_child(ward_fx)
	var pn := SpellPhysics.pane(f, from)
	var fwd := (from - f.torso.global_position)
	fwd.y = 0.0
	ward_fx.global_transform = Transform3D(SolidPieces.basis_fwd(fwd.normalized()), f.torso.global_position + fwd.normalized() * SpellContact.t("ward_pane_front_m") + Vector3.UP * 0.1)
	SolidPieces.current.contacted.connect(func(p: SolidPieces.Piece, inf: Dictionary) -> void:
		if bool(inf.get("ward", false)) and ward_fx != null and is_instance_valid(ward_fx):
			ward_fx.hit(inf.at, SprayDraw.color_of(p.cls), float(inf.get("J", 10.0))), CONNECT_ONE_SHOT)
	print("FILM ward pane %s" % [pn.at])


func _seg_ward() -> void:
	for school: String in ["earth", "light"]:
		_clear_stage()
		_side_cam()
		await _foe()
		var from := Vector3(LANE_X, 1.3, NEAR_Z)
		_ward_on(foe, from)
		_say("%s Bolt at a held Ward" % school.to_upper(), "it meets the pane, never him: he is pushed by half its normal momentum, no wound")
		var aim := foe.torso.global_position + Vector3(0, 0.2, 0)
		_fire(school, Vector3(aim.x, aim.y, NEAR_Z), aim)
		await _until_contact(1.6, 0.05)
		var lg: Array = SpellPhysics.current.ward_log
		var cost := "" if lg.is_empty() else "   Ward -%.0f (left %.0f), holder push %.1f N s" % [float(lg[-1].cost), float(lg[-1].hp), float(lg[-1].push)]
		_say("%s Bolt at a held Ward" % school.to_upper(), _caption(school, "ward") + cost)
		await _secs(SLOW_S + 0.4)


func _seg_clash() -> void:
	for pair: Array in [["fire", "water"], ["earth", "lightning"]]:
		_clear_stage()
		cam.fov = 62.0
		cam.position = Vector3(LANE_X + SIDE_D, 2.0, 0.0)
		cam.look_at(Vector3(LANE_X, 1.4, 0.0))
		var big := 2 if pair[0] == "earth" else 1
		_say("%s meets %s in the air" % [String(pair[0]).to_upper(), String(pair[1]).to_upper()], "")
		await _secs(0.2)
		cast += 2
		var a := SpellPhysics.bolt({"school": pair[0], "from": Vector3(LANE_X, 1.5, -4.0), "to": Vector3(LANE_X, 1.5, 6.5), "size": big, "cast": cast})
		var b := SpellPhysics.bolt({"school": pair[1], "from": Vector3(LANE_X, 1.5, 4.0), "to": Vector3(LANE_X, 1.5, -6.5), "size": 1 if big == 1 else 0, "cast": cast + 1})
		var n := 0
		while n < 150 and SpellPhysics.current.clashes.is_empty():
			await get_tree().physics_frame
			n += 1
		Engine.time_scale = SLOW
		_slow_until = _clock + SLOW_S
		var r: Dictionary = SpellPhysics.current.clashes[0] if not SpellPhysics.current.clashes.is_empty() else {}
		var txt := "no meeting"
		if not r.is_empty():
			if String(r.kind) == "reaction":
				txt = "a named reaction: %s, one product with their merged momentum" % r.product
			else:
				txt = "a clash by momentum (%.1f vs %.1f N s): %s" % [float(r.pa), float(r.pb), "both break" if bool(r.broke_a) and bool(r.broke_b) else ("the heavier flies on, slowed and bent" if not bool(r.broke_a) or not bool(r.broke_b) else "")]
		_say("%s meets %s in the air" % [String(pair[0]).to_upper(), String(pair[1]).to_upper()], txt)
		await _secs(SLOW_S + 0.5)
		if a == null or b == null:
			continue


func _seg_walls() -> void:
	for set_: Array in [["air", "fire"], ["water", "fire"]]:
		_clear_stage()
		cam.fov = 64.0
		cam.position = Vector3(LANE_X + SIDE_D, 2.4, -0.6)
		cam.look_at(Vector3(LANE_X, 1.3, 0.2))
		var wall := String(set_[0])
		var bolt := String(set_[1])
		_say("%s Bolt through a%s %s Wall" % [bolt.to_upper(), "n" if wall in ["air", "earth"] else "", wall.to_upper()], "")
		director.play({"school": wall, "form": "wall", "size": 1, "charge": 1.0, "from": Vector3(LANE_X, 1.25, -6.0), "to": Vector3(LANE_X, 0.0, 0.5), "surface": "floor", "hold_frames": 2})
		await _secs(1.2)
		cast += 1
		_watch = cast
		_hit = {}
		var p := SpellPhysics.bolt({"school": bolt, "from": Vector3(LANE_X, 1.2, -3.5), "to": Vector3(LANE_X, 1.2, 6.0), "size": 1, "cast": cast})
		var n := 0
		while n < 120 and SpellPhysics.current.crossings.is_empty() and _hit.is_empty():
			await get_tree().physics_frame
			n += 1
		Engine.time_scale = SLOW
		_slow_until = _clock + SLOW_S
		await _secs(0.35)
		var txt := ""
		for k: String in SpellPhysics.current.crossings.keys():
			var r: Dictionary = SpellPhysics.current.crossings[k]
			if int(r.cast) == cast:
				txt = "%s crossed %.2f m of %s: bent %.0f deg, momentum changed %.1f N s (%s)" % [bolt, float(r.d), String(r.kind).replace("_", " "), float(r.deflect_deg), float(r.dp), r.outcome]
		if txt == "" and not _hit.is_empty():
			txt = _caption(bolt, "wall")
		if p != null and p.outcome == "steam":
			txt = "fire inside water: Steam"
		_say("%s Bolt through a%s %s Wall" % [bolt.to_upper(), "n" if wall in ["air", "earth"] else "", wall.to_upper()], txt)
		await _secs(SLOW_S + 0.4)


func _seg_cover() -> void:
	for school: String in ["earth"]:
		_clear_stage()
		_side_cam(AT.z - 1.4, 48.0)
		await _foe()
		var scr := Breakable.make(court, "sp_wall_stone", "stone", Vector3(LANE_X, 0, AT.z - 2.0), 0.0, Courtyard._box(Vector3(1.6, 2.4, 0.45)), Vector3(0, 1.2, 0), [], {}, true, 3.0)
		_say("%s Bolt at a wizard behind cover" % school.to_upper(), "it stops at the screen: the screen takes the blow, he does not move")
		var aim := foe.torso.global_position + Vector3(0, 0.2, 0)
		_fire(school, Vector3(aim.x, aim.y, NEAR_Z), aim)
		await _until_contact(1.6, 0.05)
		_say("%s Bolt at a wizard behind cover" % school.to_upper(), _caption(school, "cover"))
		await _secs(SLOW_S + 0.5)
		if is_instance_valid(scr):
			scr.queue_free()


func _blast_text(c: int) -> String:
	var parts := []
	for r: Dictionary in SpellPhysics.current.blasts:
		if int(r.cast) != c:
			continue
		match String(r.what):
			"wizard":
				parts.append("%s: J %.1f N s, %d%% of the rays" % [(r.f as Fighter).name if is_instance_valid(r.f) else "?", float(r.J), int(round(float(r.share) * 100.0))])
			"breakable":
				parts.append(("the screen: %.1f N s" if float(r.d) < 1.2 else "a prop %.0f m out: %.1f N s") % ([float(r.J)] if float(r.d) < 1.2 else [float(r.d), float(r.J)]))
	return "   ".join(parts) if not parts.is_empty() else "the front reached nothing"


## Waits until every blast front has gone out to its radius (slowed, the front takes longer in steps), at most 4 s of steps.
func _front_out() -> void:
	var n := 0
	while n < 480 and not SpellPhysics.current.fronts.is_empty():
		await get_tree().physics_frame
		n += 1


## Nova: the caster's ring goes out over the floor and throws each wizard in it once, away from him, by its share; the one
## behind a stone screen takes the few rays that pass it; the caster stands.
func _seg_nova() -> void:
	var pick := OS.get_environment("SCHOOLS")
	for school: String in ["fire", "air"]:
		if pick != "" and not (pick.split(",") as Array).has(school):
			continue
		_clear_stage()
		cam.fov = 58.0
		cam.position = Vector3(LANE_X + SIDE_D, 3.1, AT.z - 0.2)
		cam.look_at(Vector3(LANE_X, 0.8, AT.z))
		var cw := Wizard.spawn(court, AT, AT + Vector3(-10, 0, 0), Color(0.55, 0.2, 0.15), 0, school, "Caster", "adept")
		extras.append(cw.f)
		var a := Wizard.spawn(court, AT + Vector3(0, 0, 1.6), AT + Vector3(0, 0, -10), Color(0.32, 0.28, 0.46), 1, "ice", "Open", "adept")
		extras.append(a.f)
		var b := Wizard.spawn(court, AT + Vector3(0, 0, -1.7), AT + Vector3(0, 0, 10), Color(0.3, 0.42, 0.3), 1, "ice", "Covered", "adept")
		extras.append(b.f)
		var scr := Breakable.make(court, "sp_wall_stone", "stone", AT + Vector3(0.25, 0, -0.85), 0.0, Courtyard._box(Vector3(0.6, 2.0, 0.3)), Vector3(0, 1.0, 0), [], {}, true, 3.0)
		scr.set_meta("film", true)
		_say("%s Nova: a ring from the caster" % school.to_upper(), "it throws each wizard once, away from him, by the share of it that reaches him")
		await _steps(60)
		cast += 1
		var fx := director.play({"id": cast, "school": school, "form": "nova", "size": 1, "charge": 1.0, "from": cw.f.torso.global_position + Vector3(0.25, 0.35, 0), "to": a.f.torso.global_position,
			"surface": "body", "hold_frames": 2})
		fx.set_meta("caster_fighter", cw.f)
		var n := 0
		while n < 240 and fx.blast_front.is_empty():
			await get_tree().physics_frame
			n += 1
		Engine.time_scale = SLOW
		_slow_until = _clock + SLOW_S * 2.0
		await _front_out()
		_say("%s Nova: a ring from the caster" % school.to_upper(), _blast_text(fx.id))
		await _secs(SLOW_S + 0.9)


## A rune's boom: the front from its glyph, rising: it throws the wizard on it up and back, and a trap never severs.
func _seg_rune() -> void:
	_clear_stage()
	_side_cam(AT.z - 0.6, 56.0)
	await _foe()
	_say("EARTH Rune under him", "the boom is a front from the glyph: it lifts him by its share, and a trap never severs")
	cast += 1
	var feet := Vector3(foe.torso.global_position.x, 0.0, foe.torso.global_position.z - 0.35)
	var fx := director.play({"id": cast, "school": "earth", "form": "rune", "size": 2, "charge": 1.4, "from": Vector3(LANE_X, 1.3, AT.z - 4.0), "to": feet,
		"surface": "floor", "hold_frames": 2})
	var n := 0
	while n < 600 and fx.blast_front.is_empty():
		await get_tree().physics_frame
		n += 1
	Engine.time_scale = SLOW
	_slow_until = _clock + SLOW_S * 2.0
	await _front_out()
	_say("EARTH Rune under him", _blast_text(fx.id))
	await _secs(SLOW_S + 0.9)


func _seg_duel() -> void:
	_clear_stage()
	_duel_cam()
	caster = Wizard.spawn(court, Vector3(LANE_X, 0, DUEL_FROM_Z), Vector3(LANE_X, 0, 10), Color(0.55, 0.2, 0.15), 0, "fire", "Caster", "adept")
	await _foe(DUEL_AT, 60)
	var shots := [["fire", "head-on", Vector3.ZERO], ["earth", "head-on", Vector3.ZERO]]
	for s: Array in shots:
		_say("The duel view, 12 m: %s, %s" % [String(s[0]).to_upper(), s[1]], "")
		var aim := foe.torso.global_position + Vector3(0, 0.2, 0) + (s[2] as Vector3)
		var from := Vector3(LANE_X + 0.35, 1.45, DUEL_FROM_Z + 0.4)
		_fire(String(s[0]), from, aim)
		await _until_contact(1.6, 0.05)
		_say("The duel view, 12 m: %s, %s" % [String(s[0]).to_upper(), s[1]], _caption(String(s[0]), String(s[1])))
		await _secs(SLOW_S + 0.6)
		if foe != null and is_instance_valid(foe) and not foe.alive:
			break
	if caster != null and is_instance_valid(caster):
		caster.queue_free()


# ------------------------------------------------------------------------------------------------ the sheet

## The sheet run (SHEET=1, run with --fixed-fps 120 and no movie): the 3D view is off while the shots play (cheap), and on
## for the one frame 80 ms after each contact, which is saved as $SHEET_DIR/cell_<row>_<col>.png with its caption printed.
func _sheet() -> void:
	title.visible = false
	foot.visible = false
	info.visible = false
	var dir := OS.get_environment("SHEET_DIR")
	get_viewport().disable_3d = true
	# (one stone wall at 45 deg for the whole sheet, on the lane 9 m before the wizard: the wizard shots start past it, so its
	# chips never lie in their way)
	var wat := Vector3(LANE_X, 0.0, -4.5)
	_static_wall(wat, deg_to_rad(45.0), Vector3(1.4, 2.4, 0.45))
	var only_col := int(OS.get_environment("SHEET_ONLY_COL")) if OS.get_environment("SHEET_ONLY_COL") != "" else -1
	var row := 0
	var first := int(OS.get_environment("SHEET_FROM")) if OS.get_environment("SHEET_FROM") != "" else 0
	var last := int(OS.get_environment("SHEET_TO")) if OS.get_environment("SHEET_TO") != "" else SHEET_SCHOOLS.size() - 1
	for school: String in SHEET_SCHOOLS:
		if row < first or row > last:
			row += 1
			continue   # (the sheet runs in parts: one Godot process grows with every wizard it spawns)
		for col in SHEET_COLS.size():
			if only_col >= 0 and col != only_col:
				continue
			_clear_stage()
			var aim := Vector3.ZERO
			var from := Vector3.ZERO
			cam.fov = 30.0
			cam.position = Vector3(LANE_X + 3.0, 1.55, AT.z - 2.3)
			cam.look_at(Vector3(LANE_X, 1.3, AT.z - 0.8))
			if col == 2:
				# (from above the struck face's side, so the 45 deg face, the way in (+z) and the mirror (-x) read in plan)
				cam.fov = 42.0
				cam.position = Vector3(wat.x - 1.9, 4.3, wat.z - 3.0)
				cam.look_at(Vector3(wat.x - 0.5, 1.1, wat.z - 0.7))
				await _steps(10)
				aim = wat + Vector3(0, 1.3, 0)
				from = Vector3(aim.x, aim.y, FROM_Z)
			else:
				await _foe(AT, 45)
				aim = foe.head.global_position
				from = Vector3(aim.x, aim.y, NEAR_Z)
				if col == 1:
					aim = foe.torso.global_position + Vector3(0.26, 0.28, 0)
					from = Vector3(aim.x - 0.6, aim.y, NEAR_Z)
					aim += Vector3(0.1, 0, 0)
				if col == 3:
					aim = foe.torso.global_position + Vector3(0, 0.2, 0)
					from = Vector3(aim.x, aim.y, NEAR_Z)
					_ward_on(foe, from)
			info.text = "%s / %s" % [school, SHEET_COLS[col]]
			_fire(school, from, aim)
			await _until_contact(1.2, 0.08)
			var cap := _caption(school, SHEET_COLS[col])
			info.text = cap
			Engine.time_scale = 0.0
			get_viewport().disable_3d = false
			for k in 3:
				await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.save_png("%s/cell_%02d_%d.png" % [dir, row, col])
			print("SHEET %d %d %s" % [row, col, cap])
			get_viewport().disable_3d = true
			Engine.time_scale = 1.0
		row += 1


## A plain stone wall (static, unbreakable: the sheet's reference surface; the law reads it as stone), drawn as a grey box.
func _static_wall(at: Vector3, yaw: float, size_: Vector3) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = VoxelPart.LAYER_WORLD
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = Courtyard._box(size_)
	cs.position = Vector3(0, size_.y * 0.5, 0)
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size_
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.46, 0.44, 0.42)
	mat.roughness = 0.9
	bm.material = mat
	mi.mesh = bm
	mi.position = cs.position
	b.add_child(mi)
	court.add_child(b)
	b.global_position = at
	b.rotation.y = yaw
