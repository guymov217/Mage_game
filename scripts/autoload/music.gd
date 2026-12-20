class_name Music
extends Node
## Compatibility for the old ArenaMap, Match and Endless scripts that
## still compile with the shared physics code. Ordan owns its score in
## its scenes. There is no legacy playlist, player or synthesis fallback.

const MOODS := {}
var state := "off"


func set_state(_mood: String, _again := false) -> void:
	pass
