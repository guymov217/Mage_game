extends Node
## scenes/library.tscn: the Great Library with its two duellists and the player on the first (the courtyard stays the
## game's default scene; main.gd opens the library too with ORDAN_MAP=library).

func _ready() -> void:
	GreatLibrary.open(self, DisplayServer.get_name() == "headless")
