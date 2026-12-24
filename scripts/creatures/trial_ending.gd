extends CanvasLayer
## How a room ends (docs/tech/stage_ending.md). The last blow lands; a beat later the eye eases round to the wizard and what
## is left, and the creature's own bestiary page comes up from the remains, is inked in and sealed with wax in the school
## that won. Offline only (a trial always is). It plays by itself: the keys work the instant they show, and a key held or
## pressed as the last blow lands does nothing. What the page looks like: ending_page.gd.
const Page := preload("res://scripts/creatures/ending_page.gd")
const Ink := preload("res://scripts/creatures/creature_ink.gd")
const CONFIG := "res://data/creatures/trial_ending.json"
const COLS := 8
const ROWS := 18
## What the finishing school did, in one line. Any other school: the last.
const LINES := {
	"fire": "Fire had the last word.",
	"water": "The water carried it away.",
	"earth": "A stone settled it.",
	"air": "The wind took what was left.",
	"ice": "The cold held it still.",
	"telekinesis": "An unseen hand ended it.",
	"": "The last word was yours.",
}
static var _config := {}
var d
var view
var age := 0.0
var page: Page
var lens: Camera3D
var on_screen: PackedStringArray = []
var _times := {}
var _art: SubViewport
var _ui: Control
var _task := -1
var _from := Transform3D()
var _from_fov := 60.0
var _to := Transform3D()
var _about := Vector3.ZERO      # what the eye turns about: the wizard's chest
var _start := Vector2.ZERO      # where on the screen the page rises from
var _school := ""
var _pressed := false
var _held := {}
var _lamp: OmniLight3D


static func cfg(key: String) -> Variant:
	if _config.is_empty():
		_config = JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
	return _config[key].value


func _ready() -> void:
	layer = 7
	process_priority = 5   # (after the wizard's drawn place for this frame)
	_times = (cfg("times") as Dictionary).ordinary
	_begin()


## The wizard's hands are taken off the wand, the page is written from the fight that was, and the plate is drawn on a worker.
func _begin() -> void:
	for key: Key in [KEY_ENTER, KEY_KP_ENTER, KEY_HOME, KEY_SPACE, KEY_T, KEY_P]:
		if Input.is_key_pressed(key):
			_held[key] = true
	var hand: CasterInput = d.yard.caster
	hand.set_process_input(false)
	for key in hand.keys:
		hand.keys[key] = false
	d.wizard.move_world = Vector3.ZERO
	SpellLabel.clear(d.wizard)
	if d.yard.hud != null:
		d.yard.hud.visible = false
	var last: Dictionary = d.tally.last
	var cast: CastEvent = d.last_cast
	var spec: SpellSpec = d.tally.spec if d.tally.spec != null else (cast.spec if cast != null else null)
	_school = spec.subject if spec != null else "arcane"
	page = Page.new()
	# (the creature's own name, whatever shape it fell in)
	page.title = view.word(d.label_for(last.id)) if last.has("id") else view.room_name
	page.line = Loc.t(LINES.get(_school if d.tally.spec != null else "", LINES[""]))
	page.tint = Wizard.school_color(_school)
	page.sigil = GlyphShapes.build(d.glyph(_school)) if d.glyph(_school) != "" else PackedVector2Array()
	page.times = _times
	page.facts = _facts()
	_art = SubViewport.new()
	_art.disable_3d = true
	_art.transparent_bg = true
	_art.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_art.gui_disable_input = true
	add_child(_art)
	_art.add_child(page)
	page.show_age(-1.0)
	_ui = Control.new()
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.draw.connect(_paint)
	add_child(_ui)
	var key := String(last.get("id", ""))
	if key != "":
		_task = WorkerThreadPool.add_task(Ink.plate.bind(key, cfg("plate")))
		set_meta("model", key)
	var seen: Camera3D = d.yard.magister
	_from = seen.global_transform
	_from_fov = seen.fov
	var remains: Vector3 = last.get("at", d.player() + d.aim() * 2.0)
	_start = seen.unproject_position(remains) if not seen.is_position_behind(remains) else _ui.get_viewport_rect().size * 0.5
	_compose(remains)


## At most three, each one read from this fight.
func _facts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if d.tally.first:
		out.append({"icon": "first", "text": Loc.t("New page in the bestiary")})
	if d.tally.spec != null:
		out.append({"icon": "spell", "text": SpellNames.of(d.tally.spec), "path": page.sigil})
	if int(d.tally.hits) == 0:
		out.append({"icon": "whole", "text": Loc.t("Not a scratch on you")})
	out.append({"icon": "time", "text": "%d:%02d" % [int(d.clock) / 60, int(d.clock) % 60]})
	return out.slice(0, 3)


## The composed view: from the side, low, the wizard and the remains together in the free part of the screen, the page in the
## rest. The turns are tried in the data's order, each to both sides; the first one with a clear sight of both is taken.
func _compose(remains: Vector3) -> void:
	var c: Dictionary = cfg("camera")
	_about = d.wizard.f.torso.global_position
	var out := remains - _about
	out.y = 0.0
	if out.length() > float(c.remains_m):
		out = out.normalized() * float(c.remains_m)
	var group := _about + out * 0.5
	var back := _from.origin - _about
	var now := atan2(back.x, back.z)
	var size := _ui.get_viewport_rect().size
	var half := tan(deg_to_rad(float(c.fov)) * 0.5) * size.x / maxf(1.0, size.y)
	var prefs: Variant = Save.get_value("settings", {})
	var still: bool = prefs is Dictionary and prefs.get("camera_motion", "") in ["off", "reduced"]
	# Far enough that both stand in the free share of the screen's width.
	var far := maxf(float(c.reach_m), (out.length() * 0.5 + 0.7) / maxf(0.1, half * 0.46))
	var best := -INF
	for i in (1 if still else (c.turns_deg as Array).size()):
		for side: float in [1.0, -1.0]:
			var turn := 0.0 if still else deg_to_rad(float(c.turns_deg[i])) * side
			var way := Vector3(sin(now + turn), 0, cos(now + turn))
			var eye := group + way * far + Vector3.UP * float(c.rise_m)
			var score := -float(i) - (0.0 if side > 0.0 else 0.5)
			for spot: Vector3 in [_about, _about + Vector3.UP * 0.6, _about + out + Vector3.UP * 0.2, group]:
				if _blocked(spot, eye):
					score -= 100.0
			# The two should stand side by side, not one behind the other.
			score -= 6.0 * absf(out.normalized().dot(way)) if out.length() > 0.5 else 0.0
			if score > best:
				best = score
				var aim := Basis.looking_at(group + Vector3.UP * float(c.aim_y_m) - eye, Vector3.UP)
				_to = Transform3D(aim.rotated(Vector3.UP, atan(float(c.group_x) * half)), eye)
	lens = Camera3D.new()
	lens.name = "EndingCamera"
	lens.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	lens.cull_mask = d.yard.magister.cull_mask
	lens.near = d.yard.magister.near
	lens.far = d.yard.magister.far
	d.add_child(lens)
	lens.top_level = true
	lens.fov = _from_fov
	lens.global_transform = _from
	lens.make_current()


func _blocked(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, VoxelPart.LAYER_WORLD)
	q.hit_from_inside = false
	var hit: Dictionary = d.get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty()


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _process(dt: float) -> void:
	age += dt
	var plate_at := float(_times.ink)
	if _task >= 0 and (WorkerThreadPool.is_task_completed(_task) or age >= plate_at):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		page.plate = Ink.plate(get_meta("model"), cfg("plate"))
	_look()
	if not _pressed and age >= float(_times.press):
		_pressed = true
		_thud()
	if _lamp != null:
		_lamp.light_energy = 3.6 * exp(-(age - float(_times.press)) * 3.0)
	page.show_age(age)
	var h := _ui.get_viewport_rect().size.y * float(cfg("page_share")) * float(cfg("page_sharp"))
	var fine := Vector2i((Page.SIZE * (h / Page.SIZE.y)).round())
	if _art.size != fine:
		_art.size = fine
		page.scale = Vector2(fine) / Page.SIZE
	_ui.queue_redraw()


## Round the wizard, never through him: angle, distance and height each ease from the player's own eye to the composed view.
func _look() -> void:
	var k := clampf((age - float(_times.camera)) / float(_times.turn), 0.0, 1.0)
	k = k * k * k * (k * (k * 6.0 - 15.0) + 10.0)
	var a := _from.origin - _about
	var b := _to.origin - _about
	var from := atan2(a.x, a.z)
	var angle := from + wrapf(atan2(b.x, b.z) - from, -PI, PI) * k
	var reach := lerpf(Vector2(a.x, a.z).length(), Vector2(b.x, b.z).length(), k)
	# (a slow drift keeps the held view alive)
	angle += 0.012 * maxf(0.0, age - 1.4) / (1.0 + 0.15 * maxf(0.0, age - 1.4))
	var eye := _about + Vector3(sin(angle) * reach, lerpf(a.y, b.y, k), cos(angle) * reach)
	var turn := Basis(Quaternion(_from.basis.orthonormalized()).slerp(Quaternion(_to.basis.orthonormalized()), k))
	lens.global_transform = Transform3D(turn, eye)
	lens.fov = lerpf(_from_fov, float((cfg("camera") as Dictionary).fov), k)


func _thud() -> void:
	var at := lens.global_position - lens.global_basis.z * 1.5
	var bank := SoundDirector.current
	if bank != null:
		bank.play("world.wood_hit", at, "ending", -3.0)
		var own := "spell.%s.impact" % _school
		bank.play("spell.placeholder.impact" if SoundBank.event(own).is_empty() else own, at, "ending", -15.0)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Wizard.school_color(_school)
	_lamp.omni_range = 5.0
	_lamp.shadow_enabled = false
	d.add_child(_lamp)
	_lamp.top_level = true
	_lamp.global_position = _about + (lens.global_position - _about).normalized() * 1.5 + lens.global_basis.x * 0.9 + Vector3.UP * 0.4


# ------------------------------------------------------------------------------------------------ the sheet

## Where the flying page is now: its middle on the screen, its height, how far it is still rolled up (1: a scroll) and turned.
func pose() -> Dictionary:
	var size := _ui.size
	var k := clampf((age - float(_times.page)) / float(_times.fly), 0.0, 1.0)
	var ease_k := 1.0 - pow(1.0 - k, 3.0)
	var at: Array = cfg("page_at")
	var home := size * Vector2(float(at[0]), float(at[1]))
	var mid := _start.lerp(home, ease_k) + Vector2(0, -size.y * 0.16 * sin(k * PI) * (1.0 - k))
	var hit := age - float(_times.press)
	var knock := exp(-hit * 11.0) * sin(hit * 34.0) if hit >= 0.0 else 0.0
	var idle := sin(age * 1.3) * 0.004
	return {"at": mid + Vector2(0, knock * 9.0), "h": size.y * float(cfg("page_share")) * lerpf(0.1, 1.0, ease_k),
		"roll": 1.0 - smoothstep(0.25, 1.0, k), "lean": deg_to_rad(float(cfg("page_tilt_deg"))) * (1.0 + 3.0 * (1.0 - ease_k)) + knock * 0.012 + idle,
		"turn": -0.16 + 1.1 * (1.0 - ease_k) + idle * 2.0, "k": k}


## The page is a real sheet: rolled up it is a scroll, open it keeps a slight bow, and the light falls on it as it bends.
func _sheet(now: Dictionary) -> Dictionary:
	var h: float = now.h
	var w := h * Page.SIZE.x / Page.SIZE.y
	var curl := 0.32 + 6.2 * float(now.roll)
	var spin := Basis(Vector3.FORWARD, -float(now.lean)) * Basis(Vector3.UP, float(now.turn))
	var points: PackedVector2Array = []
	var uvs: PackedVector2Array = []
	var tones: PackedColorArray = []
	var deep: Array[Vector2] = []
	var lamp := Vector3(-0.42, -0.5, 0.76).normalized()
	for j in ROWS + 1:
		var v := float(j) / ROWS
		var bend := (v - 0.5) * curl
		var row_z := 0.0
		for i in COLS + 1:
			var u := float(i) / COLS
			var p := spin * Vector3((u - 0.5) * w, sin(bend) / curl * h, (cos(bend) - 1.0) / curl * h * -1.0)
			var n := spin * Vector3(0, -sin(bend), cos(bend))
			var k := 2.6 * h / (2.6 * h - p.z)
			points.append((now.at as Vector2) + Vector2(p.x, p.y) * k)
			uvs.append(Vector2(u, v))
			var lit := clampf(0.42 + 0.66 * n.dot(lamp), 0.0, 1.06)
			tones.append(Color(lit, lit * 0.985, lit * 0.95))
			row_z += p.z
		deep.append(Vector2(row_z, j))
	return {"points": points, "uvs": uvs, "tones": tones, "deep": deep}


## The open page's box on the screen (tests: it never lies over the wizard).
func page_box() -> Rect2:
	var points: PackedVector2Array = _sheet(pose()).points
	var box := Rect2(points[0], Vector2.ZERO)
	for p in points:
		box = box.expand(p)
	return box


func _paint() -> void:
	on_screen.clear()
	var now := pose()
	if float(now.k) > 0.0:
		var sheet := _sheet(now)
		var deep: Array[Vector2] = sheet.deep
		var order := range(ROWS)
		order.sort_custom(func(a: int, b: int) -> bool: return deep[a].x + deep[a+1].x < deep[b].x + deep[b+1].x)
		var indices: PackedInt32Array = []
		for j: int in order:
			for i in COLS:
				var a := j * (COLS + 1) + i
				indices.append_array([a, a + 1, a + COLS + 2, a, a + COLS + 2, a + COLS + 1])
		var points: PackedVector2Array = sheet.points
		var item := _ui.get_canvas_item()
		var fade := smoothstep(0.0, 0.2, float(now.k))
		for step in 4:
			var shade: PackedVector2Array = []
			var mid: Vector2 = now.at
			for p in points:
				shade.append(mid + (p - mid) * (0.985 + 0.012 * step) + Vector2(9, 15))
			RenderingServer.canvas_item_add_triangle_array(item, indices, shade, PackedColorArray([Color(0.01, 0.01, 0.03, 0.13 * fade)]))
		var tones: PackedColorArray = sheet.tones
		for i in tones.size():
			tones[i].a = fade
		RenderingServer.canvas_item_add_triangle_array(item, indices, points, tones, sheet.uvs, PackedInt32Array(), PackedFloat32Array(),
				_art.get_texture().get_rid())
		on_screen.append_array(page.on_screen)
	if age >= float(_times.keys):
		_keys()


func _keys() -> void:
	var size := _ui.size
	var k := size.y / 900.0
	var at: Array = cfg("page_at")
	var mid := size.x * float(at[0])
	var a := clampf((age - float(_times.keys)) / 0.12, 0.0, 1.0)
	var width := 560.0 * k
	_line(view.result_action(true, d.get_meta("course_step", 1), d.get_meta("course_total", 1)), Vector2(mid - width * 0.5, size.y * 0.918), 24 * k, Color("f2d79a", a), width)
	_line("Home   ·   " + view.word("Retry") + "          Esc   ·   " + view.word("Return"), Vector2(mid - width * 0.5, size.y * 0.957), 18 * k, Color("e9ddc4", a * 0.86), width)


func _line(text: String, at: Vector2, px: float, tint: Color, width: float) -> void:
	on_screen.append(text)
	var face := HubFonts.face(false)
	var size := HubFonts.size_for(px)
	var wide := face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if wide > width:
		size = floori(size * width / wide)
	_ui.draw_string_outline(face, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, 6, Color(0.02, 0.03, 0.07, 0.62 * tint.a))
	_ui.draw_string(face, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, tint)
