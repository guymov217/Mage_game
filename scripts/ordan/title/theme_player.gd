class_name ThemePlayer
extends AudioStreamPlayer
## The main theme (docs/style/title_and_maker.md 2.6): one key, title.theme (a path), title.theme_loop_s (0: the whole
## file loops). It fades in from silence over title.theme_fade_s with the first frame and carries on from the title into
## the academy without restarting (the hub's music); it ducks a little under a fade's whoosh.
## Today's track is the current menu theme art/audio/music/menu.ogg: no Ordan theme is recorded as approved by Guy
## (music/first-pass), so his pick of theme_own.ogg (loop start 118.4 s) is a one-value change in data/tuning.json.

var _level_db := -6.0


static func make(parent: Node) -> ThemePlayer:
	var p := ThemePlayer.new()
	p.name = "Theme"
	parent.add_child(p)
	return p


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_level_db = Tuning.f("title.theme_db")
	var path := String(Tuning.value("title.theme"))
	var st: AudioStream = load(path) if ResourceLoader.exists(path) else null
	if st is AudioStreamOggVorbis:
		var o := (st as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
		o.loop = true
		o.loop_offset = Tuning.f("title.theme_loop_s")
		st = o
	stream = st
	volume_db = -60.0
	if stream != null and DisplayServer.get_name() != "headless":
		play()
		var tw := create_tween()
		tw.tween_property(self, "volume_db", _level_db, Tuning.f("title.theme_fade_s")).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Duck by `db` for `s` seconds (a fade's whoosh), then back.
func duck(db := 3.0, s := 0.6) -> void:
	if not playing:
		return
	var tw := create_tween()
	tw.tween_property(self, "volume_db", _level_db - db, s * 0.3)
	tw.tween_interval(s * 0.4)
	tw.tween_property(self, "volume_db", _level_db, s * 0.3)


## To silence over `s` seconds and stopped (into a duel: the courtyard has its own sound), or back from silence.
func fade(on: bool, s := 1.0) -> void:
	if stream == null or DisplayServer.get_name() == "headless":
		return
	if on and not playing:
		volume_db = -60.0
		play()
	var tw := create_tween()
	tw.tween_property(self, "volume_db", _level_db if on else -60.0, s).set_trans(Tween.TRANS_SINE)
	if not on:
		tw.tween_callback(stop)
