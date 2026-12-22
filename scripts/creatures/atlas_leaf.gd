extends Area3D
## A page torn free when the story Atlas first cracks. It folds upwards
## across the old line of fire, leaving two open lanes and a hot crease.
## Both faces intercept real shots, including the Atlas's own. It never
## blocks the camera or the wizard, so a close-range hit cannot trap them.
const STORY := 15
const WIDTH := 5.40
const HEIGHT := 3.64
const DEPTH := 6.8
const HALF := 1.2
const STEP := 1.72
const GAP := 2.4
const WARNING := 2.6
const FADE := 0.48
var actor: Creature
var distance := 0.0
var born := 0.0
var opened := -1.0
var icy := false
var still := false
var pulse_at := 0.0


func raise_page(a: Creature) -> void:
	actor = a
	name = "AtlasFold"
	var d = a.director
	var origin: Vector3 = d.player().slide(Vector3.UP)
	var way := a.pos().slide(Vector3.UP)-origin
	distance = clampf(way.length()*0.42,1.25,3.85)
	way = Vector3.RIGHT if way.length()<0.1 else way.normalized()
	collision_layer = SpellLayers.LAYER_SPELL
	collision_mask = 0
	monitoring = false
	d.add_child(self)
	global_transform = Transform3D(Basis.looking_at(way),origin+way*distance)
	_box(Vector3(0,HEIGHT*0.5,0),Vector3(WIDTH,HEIGHT,0.12))
	_box(Vector3(0,0.056,DEPTH*0.5),Vector3(HALF*2,0.085,DEPTH))
	born = a.age
	pulse_at = born+WARNING
	var prefs: Variant = Save.get_value("settings",{})
	set_motion_preference(str(prefs.get("camera_motion","normal")) if prefs is Dictionary else "normal")
	add_to_group(&"ordan_motion_preferences")


func _box(p: Vector3, dimensions: Vector3) -> void:
	var part := CollisionShape3D.new()
	var block := BoxShape3D.new()
	block.size = dimensions
	part.shape = block
	add_child(part)
	part.position = p


func set_motion_preference(value: String) -> void:
	still = value in ["reduced","off"]


func seam() -> Vector3:
	return to_global(Vector3(0,1.45,0.07))


func side(sign_x: float) -> Vector3:
	return to_global(Vector3(sign_x*GAP,0.04,distance))


func safest_side() -> Vector3:
	# Stay inside the open reading lane even if the page turned next to
	# the peripheral furniture. Either lateral direction still counts.
	var left := side(-1.0)
	var right := side(1.0)
	return left if left.length_squared()<right.length_squared() else right


func away() -> void:
	collision_layer = 0
	queue_free()


func _open(frozen: bool) -> void:
	icy = frozen
	opened = actor.age
	collision_layer = 0
	actor.memory.stamp = 0.0
	actor.director.cue(actor,"weakness")


# Called by the moving player's Bolt on an actual world sweep, before
# disposing that shot. Aim alone, enemy shots and scenery never call it.
func chill_fold(spec: SpellSpec) -> void:
	if opened>=0.0 or spec==null or spec.form!="bolt" or spec.backfire or spec.quality==RecognitionResult.Quality.CRUMBLE:
		return
	if spec.subject=="ice" or spec.payload=="ice":
		_open(true)


func tick() -> void:
	if opened>=0.0:
		if actor.age>=opened+FADE:
			actor.memory.erase("fold")
			away()
		return
	var d = actor.director
	var p: Vector3 = d.player()
	var local := to_local(p)
	# Crossing a margin from anywhere along it works. The reliefs are
	# landmarks, not buttons. Walking around the front also works.
	if absf(local.x)>=STEP or local.z < -0.15:
		_open(false)
		return
	if actor.age<pulse_at:
		return
	pulse_at = actor.age+0.85
	if absf(local.x)<=HALF and local.z>=0.0 and local.z<=DEPTH and local.y<=2.05:
		d.strike_at(p.slide(Vector3.UP)+Vector3.UP*0.10,"fire",0.17)
