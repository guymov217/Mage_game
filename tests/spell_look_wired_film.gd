extends "res://tests/vfx_lab.gd"
## THE SPELL LOOKS IN PLAY, filmed (main.gd -- --probe spell_look_wired_film; docs/style/spell_look_audit.md 5.1). Not in
## the gate. On the VFX lab's night-stone stage (lighter than the trial room) the caster casts the seven launch schools'
## Bolt, Burst, Beam, Wall and Nova at the dummy wizard 12 m away, every cast through the game's own duel executor:
## a stroke drawn by StrokeSynth, read by the Recognizer against the MVP symbols, composed by the Grammar, handed as a
## CastEvent to DuelSpells.execute -> SpellPresenter -> the VfxDirector, so the picture is the physical spell (the Bolt
## a live SolidPieces / EnergyBody piece, its impact where it met him). Two views side by side: the caster's magister
## view and the foe's own magister view at 12 m (fixed where he stood, so a knocked-down foe does not swing it).
## Render: --write-movie, --fixed-fps 30. ONLY: comma list of schools. FILM_UNTIL: stop at this many seconds (a check render).

const SEVEN := ["fire", "water", "earth", "air", "ice", "telekinesis", "blades"]
const SYMBOL := {"fire": "M", "water": "wave", "earth": "square", "air": "spiral", "ice": "triangle", "telekinesis": "C", "blades": "barb"}
const FORMS := ["bolt", "burst", "beam", "wall", "nova"]
const AT := {"bolt": 0.0, "burst": 1.0, "beam": 2.0, "wall": 3.4, "nova": 4.5}   # s into a school's slot
const SLOT_S := 5.6
const BEAM_HOLD_S := 1.2
const TAIL_S := 1.8
const WALL_AT := Vector3(-2.6, 0.0, 0.5)          # off the lane, so the next bolts are not stopped by it
const VIEW := Vector2i(800, 600)
const SCALE_3D := 0.8                              # (each view's 3D at 80%: lavapipe on a shared machine)
const TRIES := 60                                  # stroke seeds tried until the recognizer reads the spell meant

var wizards: Array = []                            # (DuelSpells reads the stage's duellists)
var duel: DuelSpells
var plan: Array = []                               # [t, school, form, SpellSpec]
var _next := 0
var _beam: SpellFx = null
var _beam_end := INF
var _wall: SpellFx = null
var _caption: Label
var _views: Array = []                             # Camera3D (caster, foe)
var _end_t := 0.0
var _rec := Recognizer.new()
var _schools: Array = []


func _ready() -> void:
	scene = "wired_film"
	super._ready()
	ward.visible = false
	quiet_wand(caster)
	SpellPhysics.attach(self)                       # (EVERY SPELL IS PHYSICAL: the law's scene side, as the Courtyard's)
	if not headless:
		SprayDraw.attach(self)
	director.feel.drive_time_scale = false          # (as in play: SpellPresenter.director)
	wizards = [caster, dummy]
	duel = DuelSpells.attach(self)
	var only := OS.get_environment("ONLY")
	for sc: String in SEVEN:
		if only == "" or only.split(",").has(sc):
			_schools.append(sc)
	for i in _schools.size():
		for form: String in FORMS:
			var spec := _read(String(_schools[i]), form)
			plan.append([WARMUP_S + float(i) * SLOT_S + float(AT[form]), String(_schools[i]), form, spec])
	_end_t = WARMUP_S + float(_schools.size()) * SLOT_S + (TAIL_S if only == "" else 0.1)   # (ONLY: one segment of a longer cut)
	if OS.get_environment("FILM_UNTIL") != "":
		_end_t = float(OS.get_environment("FILM_UNTIL"))   # (a short check render)
	_split_screen()
	print("SPELL_LOOK_WIRED_FILM casts=%d end=%.1f s" % [plan.size(), _end_t])


## The spell a drawn stroke reads as: StrokeSynth's glyph + ending, the Recognizer (MVP symbols), the Grammar (full mana).
func _read(sc: String, form: String) -> SpellSpec:
	for k in TRIES:
		var st := StrokeSynth.new(hash(sc + form) % 100000 + k).draw({"symbol": SYMBOL[sc], "ending": form, "noise": 0.12, "size": 0.25,
			"events": true, "hz": 120, "screen": Vector2(1600, 900)})
		var r := _rec.recognize(st, {"symbols": Caster.mvp_symbols()})
		var ctx := CastContext.new()
		ctx.mana = Tuning.f("mana.max")
		ctx.focus = Tuning.f("focus.max")
		ctx.aim_dir = Vector3.FORWARD
		var spec := Grammar.compose(r, ctx)
		if spec != null and spec.subject == sc and spec.form == form and not spec.backfire:
			return spec
	push_warning("spell_look_wired_film: no stroke read as %s %s" % [sc, form])
	return null


func _split_screen() -> void:
	if headless:
		return
	var world := get_viewport().world_3d
	if OS.get_environment("FILM_LEAN") == "1":
		get_viewport().disable_3d = true            # (only the two views render: less memory on a crowded machine)
	var layer := CanvasLayer.new()
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.03)
	bg.size = Vector2(1600, 900)
	layer.add_child(bg)
	var y0 := (900 - VIEW.y) / 2
	for i in 2:
		var box := SubViewportContainer.new()
		box.position = Vector2(i * VIEW.x, y0)
		box.size = Vector2(VIEW)
		box.stretch = true
		layer.add_child(box)
		var vp := SubViewport.new()
		vp.size = VIEW
		vp.world_3d = world                          # (the stage's world, seen by both views)
		vp.scaling_3d_scale = SCALE_3D
		box.add_child(vp)
		var c := Camera3D.new()
		vp.add_child(c)
		c.current = true
		_views.append(c)
		var tag := Label.new()
		tag.text = ["the caster's view", "the foe's view, 12 m away"][i]
		tag.position = Vector2(i * VIEW.x + 18, y0 + VIEW.y + 10)
		tag.add_theme_font_size_override("font_size", 22)
		tag.add_theme_color_override("font_color", Color(0.75, 0.75, 0.8))
		layer.add_child(tag)
	_caption = Label.new()
	_caption.position = Vector2(18, y0 - 58)
	_caption.add_theme_font_size_override("font_size", 34)
	_caption.add_theme_color_override("font_color", Color(0.93, 0.89, 0.8))
	layer.add_child(_caption)
	var sub := Label.new()
	sub.text = "in play: stroke -> recognizer -> grammar -> DuelSpells -> SpellPresenter -> VfxDirector"
	sub.position = Vector2(820, y0 - 44)
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color(0.6, 0.6, 0.66))
	layer.add_child(sub)
	_place_views()
	director.camera = _views[0]                     # (the effects' eye: the caster's view)


func _place_views() -> void:
	var cams: Dictionary = VfxData.dict("vfx.lab.cams")
	var c: Dictionary = cams.caster
	var cz := float(_st.caster_z)
	var tz := float(_st.target_z)
	var a: Camera3D = _views[0]
	a.position = Vector3(float(c.side_m), float(c.up_m), cz + float(c.back_m))
	a.look_at(Vector3(float(_st.body_x) * 0.6, 1.2, tz))
	a.fov = float(c.fov)
	var mp := magister_pose(dummy, caster.global_position)
	var b: Camera3D = _views[1]
	b.position = mp[0]
	b.look_at(mp[1])
	b.fov = Tuning.f("camera.fov_deg")


func _process(dt: float) -> void:
	t += dt
	_frames += 1
	_report()
	if t < WARMUP_S:
		return
	while _next < plan.size() and t >= float(plan[_next][0]):
		_cast(plan[_next])
		_next += 1
	if _beam != null and t >= _beam_end:
		SpellPresenter.release_beam(_beam)
		_beam = null
	if t >= _end_t:
		print("SPELL_LOOK_WIRED_FILM done casts=%d" % duel.casts)
		_finish()
		get_tree().quit()


func _cast(p: Array) -> void:
	var sc := String(p[1])
	var form := String(p[2])
	var spec: SpellSpec = p[3]
	if form == "bolt" and _wall != null and is_instance_valid(_wall) and _wall.wall != null and _wall.wall.break_f < 0:
		_wall.wall.start_break(false, Vector3.ZERO)   # (the last school's wall comes down its own way)
	if _caption != null:
		_caption.text = "%s   %s" % [sc, form.capitalize()]
	if spec == null:
		print("SKIP %s %s (no stroke read)" % [sc, form])
		return
	var aim := target_point("body")
	var lock := aim
	if form == "wall":
		lock = WALL_AT
	elif form == "nova":
		lock = Vector3(caster.global_position.x, 0.0, caster.global_position.z - 2.0)
	caster.aim_point = lock
	var ev := CastEvent.new()
	ev.caster = caster
	ev.slot = 0
	ev.spec = spec
	ev.tip = caster.tip()
	ev.lock_point = lock
	ev.aim_dir = (lock - ev.tip).normalized()
	ev.time = t
	var fx := duel.execute(ev)
	print("CAST %s %s at %.2f s -> %s" % [sc, form, t, (fx.get_script() as Script).get_global_name() if fx != null else "none"])
	if form == "beam":
		_beam = fx
		_beam_end = t + BEAM_HOLD_S
	elif form == "wall":
		_wall = fx
