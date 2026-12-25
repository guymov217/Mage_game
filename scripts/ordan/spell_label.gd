class_name SpellLabel
extends Label3D
## A cast's name, briefly, above the caster (docs/DESIGN.md "שפות ותרגום": the name the grammar gives, put together from
## its translated parts in the player's language; glyphs are never translated): a small label over his hat in the school's
## colour (lightened to read on the night) with a dark outline, the same size on the screen at any distance, drifting up
## and fading after name_label.show_s. In the world, so the foe reads it too (in his own language on his own screen).
## POLICY (docs/style/hud_hub.md A5; docs/tech/duel_core.md package C): "world" (the academy, the trials, the practice yard:
## names float over the caster, where names are learned) or "duel" (a live duel: no name in the world over anyone, ever;
## the caster's own HUD names his spell instead, in the same place and size on his screen alone (NameSpot), as his "Spell
## names" setting says: caption_kind). DuelMatch sets it for
## the duel and puts it back.
## A charged spell's name stays while it waits (`hold`), and a name dims while the next stroke is drawn (`dimmed`).

## "world" | "duel" (see above). The Caster's call (spawn) is the same either way: the policy is decided here.
static var policy := "world"
const Spot := preload("res://scripts/ordan/name_spot.gd")

var wizard: Wizard
var age := 0.0
var school_color := Color.WHITE
var hold := false         ## its spell waits charged: the name does not age
var dimmed := false       ## a stroke is being drawn: the name steps back (name_label.drawing_alpha)
static var _seen := {}    ## the player's combinations cast cleanly outside the duel (line_for)
var _dim := 1.0
var _input: CasterInput   ## its caster's own pen and camera: on his screen the name keeps clear of his aim and his glyph
var _side := -1


## What stands over his hat for `ev`: its name, and what went wrong with the drawing ("Unclear ending", "Crumbled"), the
## same words as in a duel. The player's own casts follow his "Spell names" setting; a rival's name is always whole. The
## line is settled once per cast (charging it and firing it are one).
static func line_for(ev: CastEvent, own: bool) -> String:
	if not own:
		return ev.name_local
	if not ev.has_meta("name_line"):
		var shown := caption_kind(ev, _seen, true, OrdanHud.name_mode()) != ""
		var parts: Array[String] = [ev.name_local if shown else "", OrdanHud.outcome_note(ev)]
		ev.set_meta("name_line", "  ·  ".join(parts.filter(func(s: String) -> bool: return s != "")))
	return ev.get_meta("name_line")


## `text` over `w`'s head in colour `c` (the font: OrdanFonts.name_font for the player's language). A new name replaces
## his earlier one (two names stacked over one hat read as two casts).
static func spawn(w: Wizard, text: String, c: Color, code: String = "", input: CasterInput = null) -> SpellLabel:
	clear(w)
	if policy == "duel" or text == "":
		return null   # (a live duel: the HUD's caption, never a name in the world)
	var l := SpellLabel.new()
	l.name = "SpellLabel"
	l.wizard = w
	l._input = input
	l.text = text
	l.school_color = c
	l.font = OrdanFonts.name_font(code)
	l.font_size = 64
	l.outline_size = int(round(Tuning.f("name_label.outline_px") * 64.0 / Tuning.f("name_label.px")))
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.fixed_size = true
	l.no_depth_test = true
	l.shaded = false
	l.double_sided = true
	l.render_priority = 10
	l.outline_render_priority = 9
	# fixed_size: a font pixel is pixel_size at 1 m; name_label.px tall on a 900-high screen at camera.fov_deg
	var tan_h := tan(deg_to_rad(Tuning.f("camera.fov_deg")) * 0.5)
	l.pixel_size = Tuning.f("name_label.px") / 900.0 * 2.0 * tan_h / 64.0
	l.modulate = Color(c.lerp(Color(1.0, 0.97, 0.9), 0.45), 1.0)
	l.outline_modulate = Color(0.03, 0.04, 0.09, 0.9)
	w.get_parent().add_child(l)
	l.top_level = true
	l._place()
	return l


## The name over `w` now (null when none).
static func over(w: Wizard) -> SpellLabel:
	if w == null or not is_instance_valid(w) or w.get_parent() == null:
		return null
	for n: Node in w.get_parent().get_children():
		if n is SpellLabel and (n as SpellLabel).wizard == w and not n.is_queued_for_deletion():
			return n
	return null


## Take `w`'s name off.
static func clear(w: Wizard) -> void:
	var l := over(w)
	while l != null:
		l.queue_free()
		l = over(w)


func _anchor() -> Vector3:
	if wizard != null and is_instance_valid(wizard) and wizard.f != null and wizard.f.head != null:
		return wizard.f.head.global_position
	return global_position


func _place() -> void:
	var life := maxf(0.1, Tuning.f("name_label.show_s"))
	var u := clampf(age / life, 0.0, 1.0)
	var above := Tuning.f("name_label.above_head_m")
	var rise := Tuning.f("name_label.rise_m") * u
	global_position = _anchor() + Vector3(0, above + rise, 0)
	offset = Vector2.ZERO
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null and _input != null and is_instance_valid(_input) and _input.cam == cam and not cam.is_position_behind(global_position):
		var view := get_viewport().get_visible_rect().size
		var here := cam.unproject_position(global_position)
		var hat := cam.unproject_position(_anchor() + Vector3(0, above, 0))
		var k := Tuning.f("name_label.px") * view.y / 900.0 / font_size   # (a font pixel on this screen)
		var size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size) * k
		var got := Spot.place(hat, cam.unproject_position(_anchor()), size, view,
			[Spot.aim_box(view), Spot.glyph_box(cam, _input)] as Array[Rect2], hat.y - here.y, _side)
		_side = got.side
		var move: Vector2 = (got.at + size * 0.5 - here) / k
		offset = Vector2(move.x, -move.y)
	var fade := clampf((life - age) / maxf(0.01, Tuning.f("name_label.fade_s")), 0.0, 1.0)
	modulate.a = fade * _dim
	outline_modulate.a = 0.9 * fade * _dim


func _process(dt: float) -> void:
	if not hold:
		age += dt
	_dim = move_toward(_dim, Tuning.f("name_label.drawing_alpha") if dimmed else 1.0, dt / maxf(0.01, Tuning.f("name_label.fade_s")))
	if age >= Tuning.f("name_label.show_s"):
		queue_free()
		return
	_place()


## In a duel, whether the caster's own caption shows for `ev` and why: "backfire", "mixture", "discovery" (the first cast of
## the combination), "teach" (one of its first hud.name_teach_casts clean casts), "spell" (every other cast, when `mode`
## is "always") or "" (none). `mode`: the "Spell names" setting, "always" | "discoveries" | "off". `seen`: combination ->
## clean casts so far. A preview may check the name before release without recording a cast.
static func caption_kind(ev: CastEvent, seen: Dictionary, record := true, mode := "discoveries") -> String:
	if ev == null or ev.spec == null:
		return ""
	var s := ev.spec
	if mode == "off":
		return ""
	if s.backfire or (ev.result != null and ev.result.quality == RecognitionResult.Quality.BACKFIRE):
		return "backfire"
	if ev.result != null and ev.result.quality == RecognitionResult.Quality.MIXTURE:
		return "mixture"
	var key := "%s|%s|%s" % [s.subject, s.payload, s.form]
	var n := int(seen.get(key, 0))
	if record:
		seen[key] = n + 1
	if n == 0:
		return "discovery"
	if n < Tuning.i("hud.name_teach_casts"):
		return "teach"
	return "spell" if mode == "always" else ""
