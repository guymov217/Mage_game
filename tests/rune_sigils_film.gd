extends Node3D
## The rune SIGILS film (docs/style/rune_sigils.md; Guy, 20 Dec: "invest more in the visuals of the runes and the spells; the
## runes' floor mark is too simple"): one take per school of the carved sigil IN PLAY, by the game's own path (the
## VfxDirector's Rune effect attached to a RuneTrap; the blades: the trap's own sigil), on the courtyard's floor at night.
## The camera holds close on the carve and ~2 s of its idle, dollies back to a man's eye 12 m and then 25 m away (the read
## at range: 4.1, 2.4.1), cuts to a 3/4 view; a wizard walks onto it, its seal breaks (the crescendo) and its scar stays.
## Captioned in English with the school's sigil and the beat. A lean stage (no lab, no academy set, one wizard): the shared
## machine's memory killed the lab's 2 GB takes. Not in the gate.
##   ONLY=<school> VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . \
##     --resolution 1600x900 --fixed-fps 30 --write-movie D/<school>.avi -- --probe rune_sigils_film
## Prints CUT in/out (the take), SHEET <school> <beat> <frame> <t> (carve, idle, far12, far25, trigger, scar).
## Joined by tools/rune_sigils_edit.py.

const SIGIL_NAME := {
	"fire": "Fire rune: the crown of tongues",
	"water": "Water rune: the drowned wave",
	"earth": "Stone rune: the toothed seal",
	"air": "Air rune: the open gust",
	"ice": "Frost rune: the hexagonal seal",
	"telekinesis": "Mind-hand rune: the lens seal",
	"blades": "Razor rune: the ring of edges",
}
# (the take's clock, seconds since the cast: the carve close, the idle close, the dolly to 12 m and 25 m, then the 3/4 view)
const T_IDLE := 1.0
const T_PULL := 3.0
const T_12 := 3.7
const T_12_HOLD := 4.3
const T_25 := 5.0
const T_WALK := 5.6
const AFTER_SCAR_S := 2.6
const WALK_MPS := 0.9
const WAY := Vector3(0.35, 0.0, -1.0)     # (the dolly's way out from the sigil: the caster's side, over the floor)

var school := "fire"
var cam: Camera3D = null
var director: VfxDirector = null
var trap: RuneTrap = null
var fx: SpellFx = null
var dummy: Wizard = null
var o := Vector3.ZERO
var frames := 0
var t0 := -1
var trip_t := -1.0
var burst_t := -1.0
var since := 0.0
var marks := {}
var cap_name: Label = null
var cap_sub: Label = null
var done := false


func _ready() -> void:
	school = OS.get_environment("ONLY") if OS.get_environment("ONLY") != "" else "fire"
	Breakable.quiet = true
	Wizard.stage(self, false)
	Matter.attach(self)
	HitQueue.attach(self)
	Knockback.attach(self)
	var zmax := _stage()
	o = Vector3(0.0, 0.0, zmax - 4.0)
	cam = Camera3D.new()
	cam.fov = 50.0
	add_child(cam)
	cam.current = true
	director = VfxDirector.attach(self, false)
	director.camera = cam
	director.floor_y = 0.0
	director.feel.attach_camera(cam)
	_captions()
	cap_name.text = String(SIGIL_NAME[school])
	_pose()
	var R := RuneSigil.radius(school, 1)
	var at := o + Vector3(0.0, 0.0, R + 0.8)
	dummy = Wizard.spawn(self, at, o + Vector3(0.0, 0.0, -6.0), Color.hex(Tuning.i("look.robe_b_hex") << 8 | 0xff), 1, "ice", "Dummy", "scholar")
	var key := OmniLight3D.new()
	key.light_color = Color(1.0, 0.86, 0.68)
	key.light_energy = 1.6
	key.omni_range = 7.0
	add_child(key)
	key.position = o + Vector3(2.2, 2.6, -1.4)
	print("SIGIL FILM %s at %s (floor end z %.2f)" % [school, o, zmax])


## The courtyard's floor (its art, and a body for the ledge rule and the feet), the lab's night light; returns the floor's
## +Z end.
func _stage() -> float:
	var lt := VfxData.dict("vfx.lab.light")
	var env_node := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.012, 0.016, 0.03)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.3, 0.36, 0.58)
	e.ambient_light_energy = float(lt.ambient)
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = float(lt.exposure)
	e.glow_enabled = true
	e.glow_intensity = float(lt.glow)
	e.glow_hdr_threshold = float(lt.glow_threshold)
	env_node.environment = e
	add_child(env_node)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.62, 0.7, 1.0)
	moon.light_energy = float(lt.moon)
	moon.shadow_enabled = true
	moon.rotation = Vector3(deg_to_rad(-48.0), deg_to_rad(-35.0), 0.0)
	add_child(moon)
	var zmax := 8.0
	var v := VoxelArt.make("ac_floor")
	if v != null:
		add_child(v)
		var box := AABB()
		var first := true
		for n: Node in v.find_children("*", "VisualInstance3D", true, false):
			var vi := n as VisualInstance3D
			var b := vi.global_transform * vi.get_aabb()
			box = b if first else box.merge(b)
			first = false
		if not first:
			zmax = box.end.z
	var fl := StaticBody3D.new()
	fl.collision_layer = VoxelPart.LAYER_WORLD
	fl.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(120.0, 1.0, 120.0)
	cs.shape = bs
	fl.add_child(cs)
	add_child(fl)
	fl.position = Vector3(0.0, -0.5, 0.0)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.05, 0.06, 0.08)
	pm.material = m
	mi.mesh = pm
	mi.position = Vector3(0, -0.12, 0)
	add_child(mi)
	return zmax


func _captions() -> void:
	var cp: Dictionary = RuneFx.dict("rune.lab").caption
	var layer := CanvasLayer.new()
	add_child(layer)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	box.offset_top = -float(cp.bottom_px) - float(cp.size) - float(cp.sub_size) - 12.0
	box.offset_bottom = -float(cp.bottom_px) + float(cp.sub_size)
	layer.add_child(box)
	cap_name = Label.new()
	cap_sub = Label.new()
	for l: Label in [cap_name, cap_sub]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		box.add_child(l)
	cap_name.add_theme_font_override("font", load(String(cp.font)) as FontFile)
	cap_name.add_theme_font_size_override("font_size", int(cp.size))
	cap_name.add_theme_constant_override("outline_size", 8)
	cap_name.add_theme_color_override("font_color", Color("#e8e2d0"))
	cap_sub.add_theme_font_override("font", load(String(cp.sub_font)) as FontFile)
	cap_sub.add_theme_font_size_override("font_size", int(cp.sub_size))
	cap_sub.add_theme_constant_override("outline_size", 6)
	cap_sub.add_theme_color_override("font_color", Color("#c9c2b0"))


## The cast: the Rune effect dives from where the caster would stand (the dolly's side), the trap is carved under it.
func _cast() -> void:
	if school in RuneFx.SCHOOLS:
		fx = director.play({"school": school, "form": "rune", "size": 1, "charge": 1.0, "from": o + Vector3(0.0, 1.4, -5.0), "to": o,
			"surface": "stone", "hold_frames": 12, "id": 77})
		fx.set_meta("rune_auto", false)
	trap = RuneTrap.carve(self, school, o, 1, 1.0, null, Vector3(0.0, 0.0, 1.0))
	trap.keep = true
	var d := dummy
	trap.foes_fn = func() -> Array: return [d.f]
	if fx != null:
		trap.attach_fx(fx)
	trap.tripped.connect(func(_t, _f): trip_t = since)
	trap.burst.connect(func(_t, _i): burst_t = since)


func _sig() -> RuneSigil:
	if fx != null and is_instance_valid(fx) and fx.rune != null and fx.rune.sigil != null and is_instance_valid(fx.rune.sigil):
		return fx.rune.sigil
	if trap != null and is_instance_valid(trap) and trap._sigil != null and is_instance_valid(trap._sigil):
		return trap._sigil
	return null


static func _ease(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)


func _pose() -> void:
	var way := WAY.normalized()
	var t := since
	var eye := Vector3.ZERO
	var look := o
	if t < T_WALK:
		var dist := 3.2
		var up := 2.1
		if t >= T_PULL:
			var u1 := _ease((t - T_PULL) / (T_12 - T_PULL))
			var u2 := _ease((t - T_12_HOLD) / (T_25 - T_12_HOLD))
			dist = lerpf(lerpf(3.2, 12.0, u1), 25.0, u2)
			up = lerpf(2.1, 1.7, u1)
		eye = o + way * dist + Vector3.UP * up
		look = o + Vector3.UP * lerpf(0.0, 0.25, clampf((dist - 3.2) / 8.8, 0.0, 1.0))
	else:
		eye = o + Vector3(2.9, 2.2, -3.1)
		look = o + Vector3(0.0, 0.55, 0.4)
	cam.global_transform = Transform3D(Basis.looking_at(look - eye, Vector3.UP), eye)
	cam.fov = 50.0


func _process(_dt: float) -> void:
	frames += 1
	if done:
		return
	if frames == 20:
		# (the wizard has settled on his feet: the take begins with the cast)
		t0 = Engine.get_physics_frames()
		_cast()
		print("CUT in frame %d (%s)" % [frames, school])
	if t0 < 0:
		_pose()
		return
	since = float(Engine.get_physics_frames() - t0) / float(Engine.physics_ticks_per_second)
	_pose()
	if dummy != null and is_instance_valid(dummy):
		var go := since >= T_WALK and trap != null and is_instance_valid(trap) and trap.state == "wait"
		dummy.move_world = Vector3(0.0, 0.0, -WALK_MPS) if go else Vector3.ZERO
	var bt := since - burst_t if burst_t >= 0.0 else -1.0
	var beat := "carved into the floor"
	if bt >= 0.0:
		beat = "the seal breaks" if bt < 0.6 else "its scar: what the rune left in the stone"
	elif trip_t >= 0.0:
		beat = "a foot inside: it gathers toward the step"
	elif since >= T_WALK:
		beat = "a wizard walks onto it"
	elif since >= T_12:
		beat = "seen from %.0f m away" % (12.0 if since < T_12_HOLD + 0.3 else 25.0)
	elif since >= T_IDLE:
		beat = "waiting: the carved sigil breathes"
	cap_sub.text = beat
	var sg := _sig()
	if not marks.has("carve") and sg != null and sg.phase == "carve" and sg.carve_f >= 9.0:
		_mark("carve")
	if not marks.has("idle") and since >= T_IDLE + 1.6:
		_mark("idle")
	if not marks.has("far12") and since >= T_12 + 0.3:
		_mark("far12")
	if not marks.has("far25") and since >= T_25 + 0.3:
		_mark("far25")
	if not marks.has("trigger") and bt >= 0.07:
		_mark("trigger")
	if not marks.has("scar") and bt >= AFTER_SCAR_S - 0.2:
		_mark("scar")
	if bt >= AFTER_SCAR_S or since > 16.0:
		done = true
		print("CUT out frame %d (%s)" % [frames, school])
		get_tree().quit()


func _mark(beat: String) -> void:
	marks[beat] = true
	print("SHEET %s %s %d %.3f" % [school, beat, frames, since])
