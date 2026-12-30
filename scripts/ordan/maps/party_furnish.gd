extends RefCounted
## Where the social rooms' furniture stands. Called once by DuelMatch when a party court is built, on the host, a server
## that draws nothing and every guest, in this order: the pieces take the same place in the world's list of props
## (DuelWorld) and in the room's fingerprint (DuelArenas.layout). Ranked, cup, exam and campaign courts never come here.
const Furniture := preload("res://scripts/ordan/maps/party_furniture.gd")
## arena -> [kind, foot, yaw in degrees], and each again a half turn about the middle (neither side has more to fly into).
const PLACES := {
	# Beside each approach, faces to the duel. The wall behind each start and the lanes along the side walls stay open.
	"courtyard": [["tea", Vector3(7.75, 0, -1.95), -90.0], ["study", Vector3(7.75, 0, 1.95), -90.0]],
}


static func populate(court: Courtyard, arena: String) -> Array:
	var out := []
	for spec: Array in PLACES.get(arena, []):
		for turn in 2:
			var foot: Vector3 = spec[1]
			if turn == 1:
				foot = Vector3(-foot.x, foot.y, -foot.z)
			var b := Furniture.build(court, spec[0], foot, deg_to_rad(float(spec[2])) + PI * turn, not court.headless)
			# Its floor can go from under it like any other prop's.
			var tile := court.block_at(foot, ["floor"])
			if tile != null:
				tile.broke.connect(_undermined.bind(b), CONNECT_ONE_SHOT)
			var layers := 1 << (Tuning.i("env.scene_layer") - 1)
			b.set(&"light_layers", layers)
			if b.visual != null:
				# The court's own light, without the key that picks out the wizards (CourtyardDressing).
				for g: GeometryInstance3D in b.visual.find_children("*", "GeometryInstance3D", true, false):
					g.layers = layers
			out.append(b)
	return out


## The flagstone under its middle is gone: it loses its stand and falls apart where it is.
static func _undermined(_tile: Breakable, b: Breakable) -> void:
	if is_instance_valid(b) and not b.broken and b.is_inside_tree():
		var m := DuelMatch.current
		if is_instance_valid(m) and m.opts.get("replica", false):
			return   # (the host says when)
		b.struck(b.global_position + Vector3.UP * 0.4, b.hp_max, Vector3.DOWN)
