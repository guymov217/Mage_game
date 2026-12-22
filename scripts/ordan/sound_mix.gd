extends RefCounted
## Per-game bus trims. Settings here are independent of the system mixer
## and of the old procedural Sfx player. Applying twice never stacks gain.
const CHANNELS := {
	"mix_music": ["Music", "sound.bus_music_db"],
	"mix_fx": ["SFX", "sound.bus_sfx_db"],
	"mix_voices": ["Voices", "sound.bus_voices_db"],
	"mix_room": ["Ambience", "sound.bus_ambience_db"],
}


static func percent(prefs: Variant, id: String) -> int:
	if not prefs is Dictionary:
		return 100
	var value: Variant = prefs.get(id)
	if not (value is float or value is int) or not is_finite(float(value)) or value < 0 or value > 100:
		return 100
	return roundi(float(value) * 0.1) * 10


static func step(prefs: Dictionary, id: String, back: bool) -> void:
	if not CHANNELS.has(id):
		return
	prefs[id] = posmod(percent(prefs, id) + (-10 if back else 10), 110)
	_set_level(id, prefs[id])


static func _set_level(id: String, level: int) -> void:
	var row: Array = CHANNELS[id]
	var index := AudioServer.get_bus_index(row[0])
	if index < 0:
		return
	var base := Tuning.f(row[1])
	AudioServer.set_bus_volume_db(index, base + linear_to_db(maxf(0.01, level / 100.0)))
	AudioServer.set_bus_mute(index, level == 0)


static func restore() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var profile := tree.root.get_node_or_null("Save")
	if profile == null:
		return
	var prefs: Variant = profile.call("get_value", "settings", {})
	if prefs is Dictionary:
		for id: String in CHANNELS:
			if prefs.has(id):
				_set_level(id, percent(prefs, id))
