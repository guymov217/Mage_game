extends Node3D
## A silent organ and a self-writing score. Only hits on the physical
## instruments count, including the final ordered, two-glyph release.
const Instruments := preload("res://scripts/creatures/lecture_instruments.gd")
const ORGAN := Vector3(0.74,2.52,0)
const BALL := Vector3(-0.24,1.24,0)
const QUILL := Vector3(-0.41,1.97,-2.03)
const SCORE := Vector3(0.51,1.99,0.48)
const PAYOFF := 2.68

var d: CreatureDirector
var library := false
var pipes := false
var phase := 0
var selected := 0
var progress: Array[int] = [0,0]
var targets: Array[Vector3] = []
var stamps: Array[float] = [-1.0,-1.0]
var opened := -1.0
var completed := -1.0
var _hint_due := 0.0
var _art: Instruments


func start(owner_trial: CreatureDirector) -> void:
	d = owner_trial
	pipes = d.activity == "pipes"
	targets.assign([ORGAN,BALL] if pipes else [QUILL,SCORE])
	if pipes:
		_target(0,Vector3(0.62,1.27,1.49))
		_target(1,Vector3(0.98,1.08,1.18))
		_plinth(Vector3(0.90,0.395,0),Vector3(0.88,0.79,5.62))
	else:
		_target(0,Vector3(0.94,1.95,1.26))
		_target(1,Vector3(0.64,2.22,3.16))
		_plinth(Vector3(QUILL.x,0.51,QUILL.z),Vector3(0.86,1.02,0.86))
		_plinth(Vector3(SCORE.x,0.42,SCORE.z),Vector3(0.94,0.84,2.94))
	if not d.yard.headless:
		_art = Instruments.new()
		add_child(_art)
		_art.build(pipes, targets)


func _target(i: int, size_m: Vector3) -> void:
	var area := Area3D.new()
	area.set_meta("lesson_target",i)
	area.collision_layer = SpellLayers.LAYER_SPELL
	area.collision_mask = 0
	_shape(area,size_m,targets[i])


func _plinth(p: Vector3, size_m: Vector3) -> void:
	var base := StaticBody3D.new()
	base.collision_layer = VoxelPart.LAYER_WORLD
	base.collision_mask = 0
	_shape(base,size_m,p)


func _shape(body: CollisionObject3D, size_m: Vector3, point: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size_m
	var collider := CollisionShape3D.new()
	collider.shape = box
	body.add_child(collider)
	body.position = point
	add_child(body)


func focus() -> Vector3:
	return targets[selected]


func lesson() -> Dictionary:
	if completed >= 0.0:
		return {}
	if pipes:
		match phase:
			0: return {"school":"sound","bolt":true,"goal":Loc.t("Wake the organ with a Sound Bolt.")}
			1: return {"school":"ice","bolt":true,"goal":Loc.t("Freeze the gold ball with an Ice Bolt.")}
			_: return {"school":"earth","bolt":true,"goal":Loc.t("Shatter the frozen ball with an Earth Bolt.")}
	if phase == 0:
		return {"school":"animation","bolt":true,"goal":Loc.t("Wake the quill with an Animation Bolt.")}
	return {"school":"water","payload":"earth","combo":true,"bolt":true,
			"goal":Loc.t("Hit the book with one Water then Earth Bolt.")}


func wall(_field: Dictionary) -> void:
	pass


func hit(slot: int, spec: SpellSpec) -> void:
	if completed >= 0.0 or spec == null or spec.backfire or spec.quality == RecognitionResult.Quality.CRUMBLE:
		return
	var guide := lesson()
	var matches: bool = spec.subject == guide.school and spec.form == "bolt" and selected == slot
	if guide.has("payload"):
		# A failed single glyph can discover an accidental mixture. The
		# seminar requires the actual comma and two deliberately drawn glyphs.
		matches = matches and spec.payload == guide.payload and spec.quality != RecognitionResult.Quality.MIXTURE
	if not matches:
		if d.clock >= _hint_due:
			_hint_due = d.clock+0.61
			d.flash(focus(),Color("ffd388"),0.19)
		return
	progress[slot] += 1
	stamps[slot] = d.clock
	d.flash(targets[slot],Color("95f9ef") if phase==1 else Color("ffbd7a"),0.28)
	phase += 1
	if phase == 1:
		opened = d.clock
		selected = 1
	elif not pipes or phase == 3:
		completed = d.clock


func tick(_dt: float) -> bool:
	if _art:
		_art.pose(d.clock, phase, stamps, completed)
	return completed >= 0.0 and d.clock >= completed + PAYOFF
