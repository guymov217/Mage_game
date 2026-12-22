class_name SpellLabel
extends Label3D
## A cast's name, briefly, above the caster (docs/DESIGN.md "שפות ותרגום": the name the grammar gives, put together from
## its translated parts in the player's language; glyphs are never translated): a small label over his hat in the school's
## colour (lightened to read on the night) with a dark outline, the same size on the screen at any distance, drifting up
## and fading after name_label.show_s. In the world, so the foe reads it too (in his own language on his own screen).
## POLICY (docs/style/hud_hub.md A5; docs/tech/duel_core.md package C): "world" (the academy, the trials, the practice yard:
## names float over the caster, where names are learned) or "duel" (a live duel: no name in the world over anyone, ever;
## the caster's own HUD shows a small caption instead, only for a discovery, a mixture, a backfire or the first
## hud.name_teach_casts clean casts of a combination: caption_kind). DuelMatch sets it for the duel and puts it back.

## "world" | "duel" (see above). The Caster's call (spawn) is the same either way: the policy is decided here.
static var policy := "world"

var wizard: Wizard
var age := 0.0
var school_color := Color.WHITE


## `text` over `w`'s head in colour `c` (the font: OrdanFonts.name_font for the player's language). A new name replaces
## his earlier one (two names stacked over one hat read as two casts).
static func spawn(w: Wizard, text: String, c: Color, code: String = "") -> SpellLabel:
	clear(w)
	if policy == "duel":
		return null   # (a live duel: the HUD's caption, never a name in the world)
	var l := SpellLabel.new()
	l.name = "SpellLabel"
	l.wizard = w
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


## Take `w`'s name off (a new stroke begins: the last spell's name does not hang over the next one).
static func clear(w: Wizard) -> void:
	if w == null or not is_instance_valid(w) or w.get_parent() == null:
		return
	for n: Node in w.get_parent().get_children():
		if n is SpellLabel and (n as SpellLabel).wizard == w and not n.is_queued_for_deletion():
			n.queue_free()


func _anchor() -> Vector3:
	if wizard != null and is_instance_valid(wizard) and wizard.f != null and wizard.f.head != null:
		return wizard.f.head.global_position
	return global_position


func _place() -> void:
	var life := maxf(0.1, Tuning.f("name_label.show_s"))
	var u := clampf(age / life, 0.0, 1.0)
	global_position = _anchor() + Vector3(0, Tuning.f("name_label.above_head_m") + Tuning.f("name_label.rise_m") * u, 0)
	var fade := clampf((life - age) / maxf(0.01, Tuning.f("name_label.fade_s")), 0.0, 1.0)
	modulate.a = fade
	outline_modulate.a = 0.9 * fade


func _process(dt: float) -> void:
	age += dt
	if age >= Tuning.f("name_label.show_s"):
		queue_free()
		return
	_place()


## In a duel, whether the caster's own caption shows for `ev` and why: "backfire", "mixture", "discovery" (the first cast of
## the combination), "teach" (one of its first hud.name_teach_casts clean casts) or "" (none). `seen`: combination -> clean
## casts so far. A preview may check the name before release without recording a cast.
static func caption_kind(ev: CastEvent, seen: Dictionary, record := true) -> String:
	if ev == null or ev.spec == null:
		return ""
	var s := ev.spec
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
	return "teach" if n < Tuning.i("hud.name_teach_casts") else ""
