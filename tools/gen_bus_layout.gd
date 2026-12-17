extends SceneTree
## Writes default_bus_layout.tres: Master (limiter), Voices, SFX, Ambience, Music, with the courtyard's stone on Voices and
## SFX, every level and effect from data/tuning.json (SoundBank.build_buses; the game sets them again at start, so
## tuning stays the one place for the numbers).
##   godot --headless --path . --script res://tools/gen_bus_layout.gd


func _init() -> void:
	SoundBank.build_buses()
	var err := ResourceSaver.save(AudioServer.generate_bus_layout(), "res://default_bus_layout.tres")
	print("default_bus_layout.tres: ", error_string(err), " buses=", AudioServer.bus_count)
	quit(0 if err == OK else 1)
