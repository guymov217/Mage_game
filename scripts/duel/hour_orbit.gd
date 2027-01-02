extends Node
## Physics-only deadlines for shots already delayed by amber ticks.
## The last tick can be spent before the slowed missile reaches its mark.
## Its timer belongs to that piece, never to a new or replacement ring.
const Impact := preload("res://scripts/duel/school_impact.gd")
const SPEED := 0.30
const PACE := 0.70
const SECOND := 1.0
const AMBER := Color("ed9c23")
const LIGHT := Color("fff5b4")
const DARK := Color("693619")
var flights: Array[Dictionary] = []


func _ready() -> void:
	process_physics_priority = get_parent().process_physics_priority
	set_physics_process(false)


func delay(court: Courtyard, p: SolidPieces.Piece, point: Vector3, share: float) -> void:
	var incoming := p.mass_kg * p.vel.length()
	var fraction := clampf(share / incoming, 0.0, 1.0) if incoming > 0.0 else 1.0
	if incoming > share:
		# A strong shot loses one share even when it later regains speed.
		# A small one is merely delayed, never destroyed or reflected.
		var keep := 1.0 - fraction
		p.mass_kg *= keep
		p.wet *= keep
		p.heat *= keep
		p.charge *= keep
	var duration := SECOND * fraction
	var full := p.vel
	p.pos = point
	p.vel = full * SPEED
	var clock: Node3D = Impact.play(court,point,"time","",duration,0.41)
	flights.append({"piece":p, "cast":p.cast, "caster":p.caster, "age":p.age, "until":p.age + duration,
		"full":full, "expected":p.vel, "clock":clock, "through":p.has_meta(&"space_crossed")})
	set_physics_process(true)


# Reconstruct the same free acceleration and drag as SolidPieces._fly.
# A hit, reflection or portal DURING this delay ends our ownership.
# A portal before the tick is part of the incoming trajectory.
# In particular, never multiply a new velocity by the inverse slow factor.
func _advance(track: Dictionary) -> bool:
	var p: SolidPieces.Piece = track.piece
	if p.state != SolidPieces.FLY or p.cast != track.cast or p.caster != track.caster or p.ward_hit \
			or p.contacts > 0 or p.ground or p.has_meta(&"space_crossed") != track.through:
		return false
	var dt := p.age - float(track.age)
	if dt > 0.0:
		if p.age < p.g_after:
			if p.drag > 0.0:
				var damping := exp(-p.drag * dt)
				track.full *= damping
				track.expected *= damping
		else:
			track.full -= Vector3.UP * p.g * dt
			track.expected -= Vector3.UP * p.g * dt
		track.age = p.age
	return p.vel.is_equal_approx(track.expected)


func _physics_process(_dt: float) -> void:
	var live: bool = get_parent()._live()
	for i in range(flights.size() - 1, -1, -1):
		var slot := flights[i]
		var p: SolidPieces.Piece = slot.piece
		if _advance(slot):
			if live and p.age + 0.000001 < float(slot.until):
				if is_instance_valid(slot.clock):
					slot.clock.global_position = p.pos
				continue
			p.vel = slot.full
			get_parent().sped(p)
		_retire(i)
	if flights.is_empty():
		set_physics_process(false)


func _retire(i: int) -> void:
	if is_instance_valid(flights[i].clock):
		flights[i].clock.queue_free()
	flights.remove_at(i)


func _exit_tree() -> void:
	for i in range(flights.size() - 1, -1, -1):
		var track := flights[i]
		if _advance(track):
			(track.piece as SolidPieces.Piece).vel = track.full
		_retire(i)


static func clock_face(size_m: float) -> Array:
	var out := []
	var unit := size_m * 0.14
	# A dark raised brass bezel with four luminous quarters. Both faces
	# carry the two offset hands so it also reads on the far arc.
	for i in 32:
		var angle := TAU * float(i) / 32.0
		var edge := Vector3(sin(angle),cos(angle),0.0)
		var r := edge * unit * 4.35
		out.append(VoxelShape.cube(r,unit,AMBER,0.70,0.8))
		if i % 2 == 0:
			out.append(VoxelShape.cube(edge * unit * 3.55,unit,DARK,0.22,1.0))
		if i % 8 == 0:
			out.append(VoxelShape.cube(edge * unit * 5.25,unit*1.25,LIGHT,1.45,0.3))
	out.append(VoxelShape.cube(Vector3.ZERO,unit * 1.40,LIGHT,1.35,0.2))
	for i in range(1,4):
		out.append(VoxelShape.cube(Vector3.UP * (i * unit),unit,LIGHT,0.9,0.2))
		if i < 3:
			out.append(VoxelShape.cube(Vector3(i,-i,0.0)*unit,unit,AMBER,1.2,0.2))
	return out


static func dress(ring: OrbitFx) -> void:
	# Reuse the live ring's exact slots, tangent and frame timing.
	# The material is local: changing this spell cannot recolor Air.
	ring._crest = clock_face(ring.body_m)
	var trail := FxRibbon.material_for("air").duplicate() as ShaderMaterial
	trail.set_shader_parameter("c_core",LIGHT)
	trail.set_shader_parameter("c_body",AMBER)
	trail.set_shader_parameter("c_edge",DARK)
	trail.set_shader_parameter("c_accent",LIGHT)
	for slot: Dictionary in ring.bodies:
		(slot.shape as VoxelShape).set_cubes(ring._crest)
		var ribbon := slot.rb as FxRibbon
		ribbon.material_override = trail
		ribbon.width = ring.body_m * 0.37
		ribbon.keep_s = 0.17
