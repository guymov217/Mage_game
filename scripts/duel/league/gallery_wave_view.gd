extends Node3D
## Local miniatures only. No Creature, hit bodies, direction, interpolation
## between anonymous rows or residual motion behind cover.
const Wave := preload("res://scripts/duel/league/gallery_wave.gd")
const TONES := ["a4e96d","ffbd55","c68bff","7deafa","ffb35a","ff82dd"]
const TITLES := ["Alchemy Toad","Living Bell","Glyph Moth","Mirror Double","The Forgotten Lecturer","Mother of Moths"]
const HEIGHTS := [0.97,2.49,0.23,2.32,2.96,5.0]
const SCALES := [1.0,1.0,3.5,1.0,1.0,0.8]
var visible_rows := []
var _models := {}


func _piece(kind: int) -> Dictionary:
	# Use just the static mesh imports from the local bestiary. Hold at
	# most one resource per species while this viewport remains open.
	if not _models.has(kind):
		var path := "res://art/creatures/models/%s.glb" % Wave.KINDS[kind]
		_models[kind] = load(path) if ResourceLoader.exists(path) else null
	var root := Node3D.new()
	add_child(root)
	var tint := StandardMaterial3D.new()
	tint.albedo_color = Color(TONES[kind])
	tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var model: Node3D
	if _models[kind] is PackedScene:
		model = _models[kind].instantiate()
		model.scale = Vector3.ONE * float(SCALES[kind])
		model.rotation.y = PI / 8
	else:
		var token := MeshInstance3D.new()
		token.mesh = PrismMesh.new()
		token.material_override = tint
		model = token
	root.add_child(model)
	var ring := MeshInstance3D.new()
	ring.mesh = TorusMesh.new()
	ring.material_override = tint
	ring.hide()
	root.add_child(ring)
	return {"root":root, "kind":kind, "model":model, "ring":ring, "radius":0.0}


func _discard(piece: Dictionary) -> void:
	piece.root.hide()
	piece.root.queue_free()


func present(wave: Dictionary) -> void:
	var incoming: Array = wave.get("enemies",[])
	while visible_rows.size() > incoming.size():
		_discard(visible_rows.pop_back())
	for i in incoming.size():
		var row: Dictionary = incoming[i]
		if i == visible_rows.size():
			visible_rows.append(_piece(row.kind))
		elif visible_rows[i].kind != row.kind:
			_discard(visible_rows[i])
			visible_rows[i] = _piece(row.kind)
		var piece: Dictionary = visible_rows[i]
		var half := float(HEIGHTS[row.kind]) * float(SCALES[row.kind]) * 0.5
		piece.model.position = Vector3(row.pos.x, maxf(0.0, row.pos.y - half), row.pos.z)
		piece.ring.visible = row.radius > 0.0
		if not piece.ring.visible:
			continue
		piece.ring.position = Vector3(row.at.x, 0.12, row.at.y)
		if piece.radius != row.radius:
			piece.radius = row.radius
			var mesh := piece.ring.mesh as TorusMesh
			mesh.outer_radius = row.radius + 0.08
			mesh.inner_radius = row.radius - 0.08
			mesh.rings = 64
			mesh.ring_segments = 6
