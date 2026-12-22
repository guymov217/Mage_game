class_name ThemePlayer
extends AudioStreamPlayer
## One uninterrupted Ordan theme for the language screen, title, maker and academy.
## On return from a duel, rejoin the looping section (docs/style/title_and_maker.md 2.6).

var entry_s := 0.0
var _returning := false
var _fade: Tween
var _duck: Tween
var _gain_db := -60.0:
	set(value):
		_gain_db = value
		volume_db = _gain_db - _duck_db
var _duck_db := 0.0:
	set(value):
		_duck_db = value
		volume_db = _gain_db - _duck_db


static func make(parent: Node, returning := false) -> ThemePlayer:
	var p := ThemePlayer.new()
	p.name = "Theme"
	p._returning = returning
	parent.add_child(p)
	return p


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	OrdanScore.prepare_bus()
	preload("res://scripts/ordan/sound_mix.gd").restore()
	bus = OrdanScore.BUS
	var theme := OrdanScore.track(String(Tuning.value("title.theme")))
	if theme == null:
		return
	stream = theme
	entry_s = theme.loop_offset if _returning else 0.0
	_gain_db = -60.0
	if DisplayServer.get_name() == "headless":
		return
	if OS.get_environment("ORDAN_MUSIC_TRACE") == "1":
		print("ORDAN_SCORE ", theme.get_meta("ordan_piece"), " at ", snappedf(entry_s, 0.001))
	play(entry_s)
	var duration := Tuning.f("title.theme_return_s" if _returning else "title.theme_fade_s")
	_fade = create_tween()
	_fade.tween_property(self, "_gain_db", Tuning.f("title.theme_db"), duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Let Continue duck even during the opening fade without interrupting that fade.
func duck(db := 3.0, s := 0.6) -> void:
	if not playing:
		return
	if _duck != null:
		_duck.kill()
	_duck = create_tween()
	_duck.tween_property(self, "_duck_db", db, s * 0.3)
	_duck.tween_interval(s * 0.4)
	_duck.tween_property(self, "_duck_db", 0.0, s * 0.3)


## The session releases the player at blackout, before the first battle cue.
func fade_out(s: float) -> void:
	if not playing:
		return
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(self, "_gain_db", -60.0, s).set_trans(Tween.TRANS_SINE)
