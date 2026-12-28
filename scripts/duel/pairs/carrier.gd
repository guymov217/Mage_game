extends VoxelShape
## Draws a flying pair body from its piece, in the piece's own frame. Purely a picture: the sweep owns the flight.
var piece: SolidPieces.Piece
var paint: Callable                  # (age, speed) -> cubes, -Z forward
var age := 0.0
var handle := -1
var glow := Color("ff9a2e")


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _process(dt: float) -> void:
	age += dt
	if piece == null or not piece.in_flight() or piece.contacts > 0:
		queue_free()
		return
	global_transform = Transform3D(SolidPieces.basis_fwd(piece.vel), piece.pos)
	if piece.has_meta(&"lens_factor") and not piece.has_meta(&"lens_native"):
		scale = Vector3.ONE * float(piece.get_meta(&"lens_factor"))
	set_cubes(paint.call(age, piece.vel.length()))
	var d := VfxDirector.current
	if is_instance_valid(d) and glow != Color.BLACK:
		if handle < 0:
			handle = d.lights.request("travel", glow, 3.0, 4.5, piece.pos)
		d.lights.move(handle, piece.pos)


func _exit_tree() -> void:
	if is_instance_valid(VfxDirector.current):
		VfxDirector.current.lights.release(handle)
