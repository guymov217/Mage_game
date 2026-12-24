extends Node
## Measures where feet can go in the built academy and writes data/hub_walk.json (scripts/ordan/hub/hub_walk.gd).
## Run it after moving a wall, a door or a prop in the hub:  godot --headless --path . -- --probe hub_walk_bake
const Walk := preload("res://scripts/ordan/hub/hub_walk.gd")


func _ready() -> void:
	var hub := AcademyHub.open(self, true)
	for i in 6:
		await get_tree().physics_frame
	var data := Walk.measure(hub)
	var f := FileAccess.open(ProjectSettings.globalize_path(Walk.FILE), FileAccess.WRITE)
	f.store_string(JSON.stringify(data, " ") + "\n")
	f.close()
	var open := 0
	for row: String in data.rows:
		open += row.length() - row.count(Walk.WALL)
	print("hub_walk: %d x %d, %d cells of floor" % [data.rows[0].length(), data.rows.size(), open])
	get_tree().quit()
