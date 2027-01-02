extends "res://tests/pair_wave_kit.gd"
## WHAT EACH KIND OF BLOW LEAVES on a healthy wizard, in bright light (Guy, 2 Jan 2027: "improve the damage, the hit and the tearing of
## the clothes from different blows"). Not a suite. Every blow goes the game's own way: a spell is drawn, paid, aimed and let fly;
## a man is thrown by a Telekinesis Bolt into a real wall, table or pane; a column is felled; a vat is broken beside him.
## Only the places, the daylight and the lens are staged. A fresh duel for every row, so no blow shows another's marks.
##   -- --probe film_blows          stills: the hit, 0.3 s and 2 s later; near, at the true size of 10 m on a 1080p screen, the whole man,
##                                  and the weave. OUT=<folder>  ROWS=blade_light,wall_heavy (all by default)  ROBE=storm,oat  LOOKS=<JSON>
##   -- --probe film_blows film     the same as a film, from FILM_EYE=near | far | body; the drawn frames are printed (CUT in / out)
##   -- --probe film_blows dry      nothing drawn: only the numbers (BLOW ...)
## tools/blow_sheet.py lays the stills out.
const Throws := preload("res://tests/bell_throw_kit.gd")
const Furniture := preload("res://scripts/ordan/maps/party_furniture.gd")
const LIGHT := {"size": 0.13, "hold": 0.0}
const HEAVY := {"size": 0.40, "hold": 0.6}
## id: [what does it, its symbols, the part aimed at, how high over its middle, how far to his left, how far he is turned (TURNED)]
## what: bolt, burst, nova (drawn and fired) | throw (kind of thing; [J, size, charge] of the gripping Bolt) | column | acid | frozen
const ROWS := {
	"blade": ["bolt", ["barb"], "torso", 0.06, 0.0, PI],     # (on his back: from before him the broad edge meets the wand arm first)
	"sleeve": ["bolt", ["barb"], "bell", 0.0, 0.0],
	"skirt": ["bolt", ["barb"], "skirt", 0.0, 0.0],
	"hat": ["bolt", ["barb"], "hat", 0.0, 0.0, PI],
	"ice": ["bolt", ["triangle"], "torso", 0.10, 0.07],
	"thorn": ["bolt", ["Y"], "torso", 0.10, 0.07],
	"stone": ["bolt", ["square"], "torso", 0.10, 0.07],
	"arcane": ["bolt", ["infinity"], "torso", 0.10, 0.07],
	"gravel": ["burst", ["square"], "torso", 0.05, 0.0],
	"column": ["column"],
	"wall": ["throw", "wall"],
	"table": ["throw", "tea"],
	"glass": ["throw", "glass"],
	"scrape": ["nova", ["spiral"], "torso", 0.0, 0.0],
	"air": ["bolt", ["spiral"], "torso", 0.10, 0.07],
	"fire": ["bolt", ["M"], "torso", 0.10, 0.07],
	"magma": ["bolt", ["square", "M"], "torso", 0.10, 0.07],
	"lightning": ["bolt", ["Z"], "torso", 0.10, 0.07],
	"lightning_burst": ["burst", ["Z"], "torso", 0.05, 0.0],     # (a Bolt of a school with no look of its own strikes as its stand-in: SpellPresenter.fx_school)
	"frozen": ["frozen", ["triangle"], "torso", 0.10, 0.07],
	"water": ["bolt", ["wave"], "torso", 0.10, 0.07],
	"acid": ["acid"],
	"psychic": ["bolt", ["eye"], "head", 0.0, 0.0],
	"blood": ["bolt", ["drop"], "torso", 0.10, 0.07],
	"metal": ["bolt", ["horseshoe"], "torso", 0.10, 0.07],
	"sound": ["bolt", ["three_arcs"], "torso", 0.10, 0.07],
	"light": ["bolt", ["plus"], "torso", 0.10, 0.07],
	"shadow": ["bolt", ["crescent"], "torso", 0.10, 0.07],
	"necromancy": ["bolt", ["star"], "torso", 0.10, 0.07],
	"stone_arm": ["bolt", ["square"], "forearmR", 0.0, 0.0],
	"fire_sleeve": ["bolt", ["M"], "bell", 0.0, 0.0],
	"stone_face": ["bolt", ["square"], "head", 0.0, 0.0],
}
const MAN := Vector3(5.0, 0, 2.6)       # an open lane of the courtyard, ten metres of it before him
const GAP := 4.2
const TURNED := 0.75                    # he stands a little turned, or every blow at his chest meets the wand arm he holds before it
const SCREEN_H := 1080.0                # the far still has the pixels a metre of this screen at the duel camera's own view
const SHOTS := [["hit", 1], ["soon", 7], ["after", 48]]     # drawn frames after the contact (24 a second)

var m: DuelMatch
var f: Fighter
var lens: Camera3D
var mode := "stills"
var out := OS.get_environment("OUT")
var site := {}                          # {part, on (its frame), out (its frame)}: where the blow met him
var hold_s := 0.0
var drawing_now := false
var since := -1
var told := {}


func _ready() -> void:
	t = self
	process_priority = 1000
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	mode = "film" if args.has("film") else "dry" if args.has("dry") or DisplayServer.get_name() == "headless" else "stills"
	get_viewport().disable_3d = true
	get_viewport().msaa_3d = Viewport.MSAA_2X if mode == "stills" else Viewport.MSAA_DISABLED
	Engine.max_physics_steps_per_frame = 8   # (24 frames a second of 120 steps: real time)
	_run.call_deferred()


func check(ok: bool, what: String) -> bool:
	print("BLOW ", "ok " if ok else "BAD ", what)
	return ok


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## The kit draws a sample a frame; this pen keeps the physics clock.
func draw(court: Courtyard, st: Stroke, h := R) -> void:
	var ci := court.caster
	ci.press(h)
	var end_t := maxf(st.released_at, st.times[st.size() - 1])
	var i := 1
	var fr := 0
	while fr / 120.0 < end_t or i < st.size():
		fr += 1
		while i < st.size() and st.times[i] <= fr / 120.0:
			ci.look(st.points[i] - st.points[i - 1])
			i += 1
		await get_tree().physics_frame
	ci.unpress(h)
	await get_tree().physics_frame


## The kit's drawing with a hold before its ending (the charge).
func pair_stroke(m_: DuelMatch, symbols: Array, ending: String, size := 0.23, first := 0, seat := 0) -> Stroke:
	if hold_s <= 0.0:
		return super(m_, symbols, ending, size, first, seat)
	var pen: StrokeSynth = StrokeSynth.new(12 + first)
	if ending == "bolt":
		pen = Guide.GuidePen.new(12 + first)
		pen.direction = Picker.flick(symbols[-1])
	return practised(m_.casters[seat], symbols, ending, {"symbols": symbols, "ending": ending, "noise": 0.0, "size": size, "speed": 1.2, "comma_s": 0.55,
		"charge_s": hold_s, "hold_as_gap": true, "events": true, "hz": HZ, "screen": get_viewport().get_visible_rect().size}, pen, first)


func _run() -> void:
	var names := OS.get_environment("ROWS").split(",", false)
	if names.is_empty():
		for id: String in ROWS:
			names.append_array([id + "_light", id + "_heavy"])
	var robes := (OS.get_environment("ROBE") if OS.get_environment("ROBE") != "" else "storm").split(",")
	for robe: String in robes:
		for name_: String in names:
			var heavy := name_.ends_with("_heavy")
			await _row(name_.trim_suffix("_heavy").trim_suffix("_light"), heavy, robe, name_ + ("" if robes.size() == 1 else "_" + robe))
	get_tree().quit()


func _looks(robe: String) -> Array:
	var him := LookData.default_look()
	him.merge({"robe": robe, "trim": "parchment", "hat": "cone"}, true)
	if OS.has_environment("LOOKS"):
		him.merge(JSON.parse_string(OS.get_environment("LOOKS")), true)
	return [LookData.default_look(), him]


# ------------------------------------------------------------------------------------------------ one blow

func _row(id: String, heavy: bool, robe: String, label: String) -> void:
	var row: Array = ROWS[id]
	var how: Dictionary = HEAVY if heavy else LIGHT
	hold_s = how.hold
	site = {}
	since = -1
	told = {}
	seed(7)
	if row[0] == "throw":
		m = Kit.start(self, {"mode": "net", "party": true, "dedicated": true, "headless": mode == "dry", "probe": true, "arena": "courtyard", "players": 2,
			"round_s": 60.0, "final_test_at_s": 58.0, "room_looks": _looks(robe)})
		await Kit.wait_phase(self, m, "bow", 600)
		for ci: CasterInput in m.inputs:
			ci.press(ci.wand_hand())
			ci.unpress(ci.wand_hand())
		await Kit.wait_phase(self, m, "fight", 60)
		m.court.get_node("PartyRules").set_physics_process(false)
	else:
		m = await plain({"book": wide(), "arena": "alchemy_lab" if row[0] == "acid" else "courtyard", "headless": mode == "dry", "probe": true,
			"round_s": 90.0, "final_test_at_s": 89.0, "first_matches": false, "room_looks": _looks(robe)})
	f = m.wizard(1).f
	for l: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(l as CanvasLayer).visible = false
	_daylight()
	m.court.hits.landed.connect(_landed)
	lens = Camera3D.new()
	lens.near = 0.03
	lens.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	m.court.add_child(lens)
	lens.current = true
	var before := _state()
	match row[0]:
		"throw": await _throw(row[1], heavy)
		"column": await _column(heavy)
		"acid": await _acid(how)
		"frozen":
			await _stand()
			hold_s = 0.0
			await cast_pair(m, ["triangle"], "bolt", _spot(row), 0.25)
			await Kit.steps(self, 130)
			site = {}
			hold_s = how.hold
			before = _state()
			await _cast(["square"], "bolt", row, how.size)
		_:
			await _stand(1.7 if row[0] in ["burst", "nova"] else GAP, row[5] if row.size() > 5 else TURNED)
			before = _state()
			await _cast(row[1], row[0], row, how.size)
	if site.is_empty():
		check(false, label + ": it met nothing of him")
	else:
		since = 0
		if mode != "stills":
			for k in 330:
				await get_tree().physics_frame
				_watch(k)
		else:
			await _stills(label)
		_say(label, before)
	_roll(false)
	lens.queue_free()
	await Kit.close(self, m)
	m = null


func _stand(gap := GAP, turned := TURNED) -> void:
	m.wizard(1).f.teleport(MAN, true)
	m.wizard(0).f.teleport(MAN - Vector3(gap, 0, 0), true)
	await Kit.steps(self, 50)
	aim_at(m, f.torso.global_position)
	aim_at(m, m.wizard(0).f.torso.global_position, 1)
	m.cams[1].yaw -= turned
	await Kit.steps(self, 90)


## The place on him the row aims at (world).
func _spot(row: Array) -> Vector3:
	var left := (m.wizard(0).f.torso.global_position - f.torso.global_position).slide(UP).normalized().cross(UP)
	match String(row[2]):
		"bell": return _loose("forearmL")
		"skirt": return _loose("shinL")
		"hat": return f.head.global_position + f.head.global_basis.y.normalized() * 0.13     # (the brim: higher, the aim goes past him to the wall and the bolt under it)
	return (f.by_name[row[2]] as VoxelPart).global_position + UP * float(row[3]) + left * float(row[4])


func _loose(part: String) -> Vector3:
	var p: VoxelPart = f.by_name[part]
	return p.global_transform * preload("res://tests/cloth_kit.gd").loose_mid(p)


func _cast(symbols: Array, form: String, row: Array, size: float) -> void:
	var ops := _ops()
	_roll(true)
	print("BLOW cast ", symbols, " ", form)
	await cast_pair(m, symbols, form, _spot(row), size)
	var ev: CastEvent = m.casters[0].last_event
	if ev != null and ev.spec != null:
		print("BLOW went out as ", ev.spec.subject, " ", ev.spec.payload, " ", ev.spec.form, " size ", ev.spec.size_class if "size_class" in ev.spec else "?", " backfire ", ev.spec.backfire)
	for k in 150:
		if not site.is_empty():
			break
		_from_cloth(ops)
		await get_tree().physics_frame


## A blow that met only his cloth tells nobody: the cloth's own account does.
func _from_cloth(from: int) -> void:
	var all: Array = m.court.cloth.ops
	for i in range(from, all.size()):
		var o: Dictionary = all[i]
		if int(o.w) != 1:
			continue
		var part: VoxelPart = f.head if int(o.s) == 15 else f.parts[int(o.s)]
		var on: Variant = o.get("c", o.get("b", o.get("a")))
		if on is Vector3:
			_met(part, part.global_transform * (on as Vector3), (m.wizard(0).f.torso.global_position - f.torso.global_position))
			return


func _ops() -> int:
	return m.court.cloth.ops.size()


func _landed(ev: HitEvent, who: Fighter, part: VoxelPart, res: Dictionary) -> void:
	if who != f:
		return
	told.get_or_add("blows", []).append({"school": ev.school, "kind": ev.kind, "part": String(part.part_name), "J": snappedf(ev.momentum(), 0.1), "dmg": snappedf(float(res.get("dmg", 0.0)), 0.1),
		"took": _took(res), "shape": (res.get("chip", {}) as Dictionary).get("shape", "-"), "cloth": (res.get("cloth", {}) as Dictionary).get("ops", []), "opened": (res.get("cloth", {}) as Dictionary).get("opened", 0),
		"off": (res.get("severed", []) as Array).map(func(p): return String(p.part_name))})
	if site.is_empty() or (since < 6 and _took(res) > int(site.get("took", 0))):
		_met(part, res.get("contact_point", ev.point) if ev.radius_m <= 0.0 else part.global_position, -SpellHits.dir_of(ev) if ev.radius_m <= 0.0 else m.wizard(0).f.torso.global_position - part.global_position)
		site.took = _took(res)


static func _took(res: Dictionary) -> int:
	return (res.get("removed", []) as Array).reduce(func(a, r): return a + (r.get("indices", []) as Array).size(), 0)


func _met(part: VoxelPart, at: Vector3, outward: Vector3) -> void:
	site = {"part": part, "on": part.global_transform.affine_inverse() * at, "out": (part.global_basis.inverse() * outward.normalized()).normalized()}


## Lifted by a real Telekinesis Bolt and thrown where his thrower looks: into the wall, the tea table, or a pane that stands in the way.
func _throw(what: String, heavy: bool) -> void:
	var goal := Vector3(9.9, 1.2, -4.9) if what == "wall" else Vector3(7.75, 1.2, -1.95)
	var him := goal - Vector3(2.2, 1.2, 0) if what != "tea" else Vector3(5.6, 0, -2.0)
	var thrower := him - Vector3(1.75, 0, -0.4)
	if what == "glass":
		for b: Breakable in Breakable.all.duplicate():     # (nothing behind the pane but the floor)
			if b.is_in_group(&"party_furniture") and b.position.distance_to(goal) < 3.0:
				b.away()
		for k in 2:
			var solid := BoxShape3D.new()
			solid.size = Vector3(1.0, 1.0, 0.06)
			var pane := Breakable.make(m.court, "ms_pane_glass_v0", "glass", Vector3(him.x + 1.3, 0.52 + k, him.z), PI * 0.5, solid, Vector3.ZERO, [], {}, mode != "dry", 1.0)
			pane.solid_rubble = true
	f.teleport(him, true)
	m.wizard(0).f.teleport(thrower, true)
	await Kit.steps(self, 40)
	m.cams[1].yaw = Throws.yaw_to(him, thrower)
	Throws.aim(m, 0, him)
	await Kit.steps(self, 40)
	var at := f.torso.global_position
	_roll(true)
	var dose: Array = [110.4, 2, 2.5] if heavy else [46.0, 1, 1.0]
	SpellPhysics.bolt({"school": "telekinesis", "caster": m.wizard(0).f, "from": at + (m.wizard(0).f.torso.global_position - at).slide(UP).normalized() * 1.1, "to": at,
		"size": dose[1], "charge": dose[2], "J": dose[0], "speed": 18.0, "cast": 800007})
	var knock: Knockback = m.court.knock
	for k in 420:
		Throws.aim(m, 0, goal, 1)
		await get_tree().physics_frame
		if not knock.crash.log.is_empty():
			break
	_crash_site()


## The hardest of his wounds from the crash so far.
func _crash_site() -> void:
	var best := {}
	for w: Dictionary in m.court.knock.crash.log:
		if w.f == f and (best.is_empty() or w.took > best.took):
			best = w
	if not best.is_empty():
		site = {"part": f.by_name[best.part], "on": best.on, "out": -((f.by_name[best.part] as VoxelPart).global_basis.inverse() * (best.n as Vector3)).normalized(), "took": best.took}


## One of the courtyard's marble columns, felled over him by a blow on its far side.
func _column(heavy: bool) -> void:
	var col: Breakable = m.court.columns[0]
	for c: Breakable in m.court.columns:
		if c.global_position.x > col.global_position.x:
			col = c
	var away := -col.global_position.slide(UP).normalized()
	await _stand()
	f.teleport(col.global_position.slide(UP) + away * (2.1 if heavy else 3.4), true)
	m.wizard(0).f.teleport(f.torso.global_position.slide(UP) + away * 3.0, true)
	await Kit.steps(self, 60)
	_roll(true)
	for k in 3:
		if not is_instance_valid(col):
			break
		col.struck(col.global_position + UP * 1.5 - away * 0.3, sqrt(col.hp_max / Breakable.DAMAGE_K) * 1.02, away)
		await Kit.steps(self, 4)
	for k in 420:
		await get_tree().physics_frame
		if not site.is_empty():
			break


## A vat of acid of the alchemy hall, broken beside him by a stone.
func _acid(how: Dictionary) -> void:
	var vat: Dictionary = {}
	for p: Dictionary in m.court.relics.props:
		if p.kind == "acid":
			vat = p
	if vat.is_empty():
		return
	var foot: Vector3 = vat.foot
	var inward := -foot.slide(UP).normalized()
	f.teleport(foot + inward * 1.25, true)
	m.wizard(0).f.teleport(foot + inward * 4.5 + inward.cross(UP) * 1.6, true)
	await Kit.steps(self, 60)
	aim_at(m, m.wizard(0).f.torso.global_position, 1)
	_roll(true)
	var ops := _ops()
	await cast_pair(m, ["square"], "bolt", foot + UP * 0.5, how.size)
	for k in 400:
		await get_tree().physics_frame
		for p: VoxelPart in f.parts:
			for s: Dictionary in p.spots:
				if s.get("kind", "") == "acid" and site.is_empty():
					_met(p, p.global_position, m.wizard(0).f.torso.global_position - p.global_position)
		if site.is_empty() and k > 20:
			_from_cloth(ops)
		if not site.is_empty():
			return


# ------------------------------------------------------------------------------------------------ light and lens

## The same court by day: whatever hangs on him, every thread and every cell is to be seen.
func _daylight() -> void:
	for n: WorldEnvironment in m.court.find_children("*", "WorldEnvironment", true, false):
		var e := n.environment
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color(0.62, 0.68, 0.74)
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.93, 0.96, 1.0)
		e.ambient_light_energy = 0.75
		e.fog_enabled = false
		e.volumetric_fog_enabled = false
	for d: DirectionalLight3D in m.court.find_children("*", "DirectionalLight3D", true, false):
		d.visible = false
	for way: Array in [[Vector3(-0.75, 1.1, 0.75), 1.25, true], [Vector3(0.9, 0.5, -0.7), 0.5, false]]:
		var sun := DirectionalLight3D.new()
		sun.light_color = Color(1.0, 0.97, 0.92)
		sun.light_energy = way[1]
		sun.shadow_enabled = way[2]
		sun.directional_shadow_max_distance = 18.0
		m.court.add_child(sun)
		sun.look_at_from_position(way[0], Vector3.ZERO)


func _roll(on: bool) -> void:
	if on and not told.has("heard0"):
		told["heard0"] = m.court.sound.events_log.size() if m.court.sound != null else 0
	if mode == "dry" or on == drawing_now:
		return
	drawing_now = on
	get_viewport().disable_3d = not on
	get_viewport().scaling_3d_scale = (0.25 if on else 1.0) if mode == "stills" else (float(OS.get_environment("SCALE3D")) if OS.has_environment("SCALE3D") else 0.7)
	if mode == "film":
		print("CUT ", "in " if on else "out ", Engine.get_frames_drawn())
	elif on:
		_body_eye()


func _world_site() -> Array:
	var p: VoxelPart = site.part
	if not is_instance_valid(p):
		return [f.torso.global_position, Vector3.LEFT]
	return [p.global_transform * (site.on as Vector3), (p.global_basis * (site.out as Vector3)).normalized()]


## A place `far` from the wound that sees it, as nearly straight out from it as nothing stands before it.
func _near_eye(far: float, fov: float) -> void:
	var s := _world_site()
	var at: Vector3 = s[0]
	var way: Vector3 = (s[1] as Vector3).slide(UP)
	way = way.normalized() if way.length() > 0.25 else (s[1] as Vector3)
	var best := at + way * far + UP * 0.25 * far
	var found := false
	for high: float in ([0.28, 0.7, 0.05] if absf(way.y) < 0.5 else [0.6, 0.2]):
		for turn: float in [25.0, -25.0, 50.0, -50.0, 80.0, -80.0, 110.0, -110.0, 150.0, 180.0]:
			var to := at + (way.rotated(UP, deg_to_rad(turn)) + UP * high).normalized() * far
			to.y = maxf(to.y, 0.3)
			if _clear(at + (to - at).normalized() * 0.07, to, VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_BODY):
				best = to
				found = true
				break
		if found:
			break
	_look(best, at, fov)


## Nothing stands between the two, seen from either end (an eye inside a solid sees out of it).
func _clear(a: Vector3, b: Vector3, mask: int, wide := 0.0) -> bool:
	var space := f.get_world_3d().direct_space_state
	var side := (b - a).cross(UP).normalized() * wide
	for d: Vector3 in ([Vector3.ZERO] if wide <= 0.0 else [Vector3.ZERO, side, -side]):
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(a + d, b + d, mask)).is_empty() or not space.intersect_ray(PhysicsRayQueryParameters3D.create(b + d, a + d, mask)).is_empty():
			return false
	return true


## From ten metres before him, the far still: as many pixels a metre as a 1080p screen gives him.
func _far_eye() -> void:
	var at := f.torso.global_position
	var s := _world_site()
	var way: Vector3 = (s[1] as Vector3).slide(UP).normalized() if (s[1] as Vector3).slide(UP).length() > 0.25 else Vector3.LEFT
	for turn: float in [5.0, 12.0, -12.0, 20.0, -20.0, 30.0, -30.0, 42.0, -42.0, 55.0, -55.0, 90.0, -90.0, 130.0, -130.0, 180.0]:
		var to := at.slide(UP) + way.rotated(UP, deg_to_rad(turn)) * 10.0 + UP * 2.0
		if _clear(at, to, VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE, 0.55):
			way = way.rotated(UP, deg_to_rad(turn))
			break
	var high := float(get_window().size.y)
	_look(at.slide(UP) + way * 10.0 + UP * 2.0, Vector3(at.x, clampf(at.y, 0.5, 1.0), at.z), rad_to_deg(2.0 * atan(tan(deg_to_rad(Tuning.f("camera.fov_deg")) * 0.5) * high / SCREEN_H)))


func _body_eye() -> void:
	var at := f.torso.global_position
	var way := (m.wizard(0).f.torso.global_position - at).slide(UP).normalized().rotated(UP, deg_to_rad(32.0))
	if not site.is_empty():
		var s := _world_site()
		if (s[1] as Vector3).slide(UP).length() > 0.25:
			way = (s[1] as Vector3).slide(UP).normalized().rotated(UP, deg_to_rad(28.0))
		if not _clear(at, at + way * 3.0 + UP * 0.5, VoxelPart.LAYER_WORLD):
			way = (m.wizard(0).f.torso.global_position - at).slide(UP).normalized().rotated(UP, deg_to_rad(40.0))
	_look(at.slide(UP) + way * 3.1 + UP * 1.5, Vector3(at.x, clampf(at.y, 0.5, 1.02), at.z), 42.0)


func _look(from: Vector3, to: Vector3, fov: float) -> void:
	lens.fov = fov
	lens.look_at_from_position(from, to, UP if absf((to - from).normalized().y) < 0.98 else Vector3.RIGHT)
	lens.current = true


func _process(_dt: float) -> void:
	if mode == "film" and drawing_now and is_instance_valid(lens) and is_instance_valid(f):
		if site.is_empty() or OS.get_environment("FILM_EYE") == "body":
			_body_eye()
		elif OS.get_environment("FILM_EYE") == "far":
			_far_eye()
		else:
			_near_eye(1.25, 42.0)


func _stills(label: String) -> void:
	var at := 0
	m.wizard(0).visible = false
	for shot: Array in SHOTS:
		while at < int(shot[1]):
			for k in 5:
				await get_tree().physics_frame
				_watch(since)
				since += 1
			await get_tree().process_frame
			at += 1
		if shot[0] == "soon":
			_crash_site()
		get_viewport().scaling_3d_scale = 1.0
		get_tree().paused = true
		_near_eye(1.15, 42.0)
		await _save("%s_near_%s" % [label, shot[0]])
		_far_eye()
		await _save("%s_far_%s" % [label, shot[0]])
		if shot[0] != "soon":
			_body_eye()
			await _save("%s_body_%s" % [label, shot[0]])
		if shot[0] == "after":
			_near_eye(0.5, 42.0)
			await _save("%s_weave_%s" % [label, shot[0]])
		get_tree().paused = false
		get_viewport().scaling_3d_scale = 0.25


func _save(name_: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out.path_join(name_ + ".jpg"), 0.93)


# ------------------------------------------------------------------------------------------------ the numbers

func _state() -> Dictionary:
	return {"vox": _voxels(f), "blood": f.blood, "at": f.torso.global_position, "cloth": _gone()}


func _gone() -> int:
	return ClothLayer.surfaces_of(f).reduce(func(a, s): return a + s.gone_count(), 0)


## What the man himself does in the two seconds after it: how far he leans, how near a hand comes to the place, when he falls.
func _watch(k: int) -> void:
	if k == 0 or not told.has("lean"):
		told.merge({"lean": 0.0, "hand": INF, "down": -1, "hand0": INF}, true)
	told.lean = maxf(told.lean, rad_to_deg(f.torso.global_basis.y.normalized().angle_to(UP)))
	var s := _world_site()
	for side in ["L", "R"]:
		var fo: VoxelPart = f.by_name["forearm" + side]
		if is_instance_valid(fo) and not fo.severed and fo != site.part:
			var d := f.hand_world(side).distance_to(s[0])
			if k <= 1:
				told.hand0 = minf(told.hand0, d)
			elif k > 12:
				told.hand = minf(told.hand, d)
	if told.down < 0 and f.state != "stand":
		told.down = k


func _say(label: String, before: Dictionary) -> void:
	var heard := []
	if m.court.sound != null:
		for e in m.court.sound.events_log.slice(int(told.get("heard0", 0))):
			heard.append(str(e).left(60))
	print("BLOW ", label, " part ", (site.part as VoxelPart).part_name if is_instance_valid(site.part) else "gone", " blows ", told.get("blows", []).slice(0, 5), " n ", told.get("blows", []).size())
	if m.court.knock.crash.log.size() > 0:
		print("BLOW ", label, " crash ", m.court.knock.crash.log.map(func(w): return [w.part, w.kind, snappedf(w.speed, 0.1), snappedf(w.J, 0.1), w.took, w.most, w.opened]))
	print("BLOW ", label, " voxels ", before.vox - _voxels(f), " cloth cells ", _gone() - before.cloth, " blood ", snappedf(f.blood - before.blood, 0.1), " moved ", snappedf(f.torso.global_position.distance_to(before.at), 0.01),
		" lean ", snappedf(told.get("lean", 0.0), 0.1), " hand ", snappedf(told.get("hand0", 0.0), 0.01), " -> ", snappedf(told.get("hand", 0.0), 0.01), " down at ", told.get("down", -1), " state ", f.state, " alive ", f.alive,
		" cloth pieces ", m.court.cloth.pieces.size(), " ops ", m.court.cloth.ops.filter(func(o): return int(o.w) == 1).map(func(o): return o.op).slice(0, 14))
	print("BLOW ", label, " heard ", heard.slice(0, 14))
