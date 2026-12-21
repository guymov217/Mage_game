extends CanvasLayer
## A silent, draw-only sample of the pipelines used by the pen, charged orb,
## bolt and impact. No spell, collision, input, journal entry or combat clock.
## Use the actual viewport so MSAA and lighting match play on this machine.

static var ready_once := false
var court: Courtyard
var previous_mode: ProcessMode


static func prepare(c: Courtyard) -> void:
	if c.headless:
		return
	if ready_once:
		_sounds(c)
		return
	var screen := new()
	screen.court = c
	screen.layer = 110
	screen.process_mode = Node.PROCESS_MODE_ALWAYS
	c.add_child(screen)


static func _sounds(c: Courtyard) -> void:
	var d := SpellPresenter.director(c)
	d.cues.warm_cast()
	if c.sound != null:
		SoundBank.warm_cast(c.wizards[0].identity)


func _ready() -> void:
	previous_mode = court.process_mode
	court.process_mode = Node.PROCESS_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color("101422")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var title := Label.new()
	title.add_theme_font_override("font", OrdanFonts.name_font())
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color("f9dda5"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.text = "O R D A N\n" + Loc.t("The Practice Yard")
	bg.add_child(title)
	title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_prepare.call_deferred()


func _prepare() -> void:
	await RenderingServer.frame_post_draw
	# An isolated director is removed before the live director is attached.
	# Manually advance the effects so compilation time cannot skip a stage.
	var fx := VfxDirector.attach(self)
	fx.manual = true
	fx.feel.drive_time_scale = false
	fx.feel.hitstop_enabled = false
	fx.cues.muted = true
	var w: Wizard = court.wizards[0]
	var at := w.tip()
	var to: Vector3 = court.screens[0].global_position + Vector3.UP
	var stroke := Stroke.new()
	stroke.add(stroke.crosshair, 0.0)
	stroke.add(stroke.crosshair + Vector2(80, -120), 0.1)
	var trace := WandTrace.new()
	add_child(trace)
	trace.begin(w, to, stroke)
	ChargeView.ghost_material().get_rid()
	var flash := CastFlash.spawn(self, at, Color.ORANGE, 1, at.direction_to(to))
	flash.process_mode = Node.PROCESS_MODE_DISABLED
	var opts := SpellPresenter.opts_bare("fire", at, to, {"form": "bolt", "draw_only": true})
	fx.play(opts)
	var missile := fx.play(opts)
	missile.at_release()
	fx.step(1.0 / SpellFx.FPS)
	await RenderingServer.frame_post_draw
	missile.strike(to, (at - to).normalized(), "wood")
	fx.step(1.0 / SpellFx.FPS)
	await RenderingServer.frame_post_draw
	fx.step(1.0 / SpellFx.FPS)
	await RenderingServer.frame_post_draw
	fx.free()
	trace.free()
	flash.free()
	_sounds(court)
	ready_once = true
	court.process_mode = previous_mode
	queue_free()
