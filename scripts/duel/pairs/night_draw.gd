extends "res://scripts/duel/pairs/rolled_size.gd"
## Use the same one-child, one-ledger route as the Size lottery. No
## second charge, independent room registration, or extra projectile.
const Plot := preload("res://scripts/duel/pairs/dark_plot.gd")
const Eye := preload("res://scripts/duel/pairs/crystal.gd")
const Night := preload("res://scripts/duel/pairs/night_filament.gd")
var ticket := {}
var quiet := false


func _setup() -> void:
	lasting = true
	caster_first = spec.subject=="chaos"
	tier = spec.size_class
	_seed()
	boost = Tuning.f("chaos.power_ranked" if duel!=null and duel.opts.get("ranked",false) else "chaos.power")
	end_at = age+float(cfg.fade_s)
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	if DisplayServer.get_name()!="headless":
		halo = VoxelShape.new()
		halo.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(halo)
	if not hint.is_empty():
		note("tell",hint)


func _landed(f: Fighter) -> void:
	if retired or not is_instance_valid(f) or not struck.has(f.get_instance_id()):
		return
	# Some older actors call their pressure 'brow' or 'grit'. Credit
	# the shared contact only upon their actual recoil and body signal.
	var id := f.get_instance_id()
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	super(f)


func _matches(at: Vector3, r: float) -> bool:
	if super(at,r):
		return true
	if not is_instance_valid(actor):
		return false
	# Different rolled orders store a live field at a point, as an
	# interval, or on a moving victim. Match the real volume only.
	for key: String in ["mounts","sites","clouds","pockets","banks","knots","sleeves","echoes","tugs"]:
		if not key in actor:
			continue
		var value: Variant = actor.get(key)
		var entries: Array = value if value is Array else (value.values() if value is Dictionary else [])
		for item: Variant in entries:
			if not item is Dictionary:
				continue
			var q: Dictionary = item
			if not q.get("alive",true) or (q.has("end") and actor.age>=float(q.end)):
				continue
			if q.get("f") is Fighter and is_instance_valid(q.f) and brushes(q.f,at,r)!=null:
				return true
			var pos: Variant = q.get("at",q.get("a"))
			if pos is Vector3 and pos.is_finite():
				var near_: Vector3 = pos
				if q.get("b") is Vector3 and not pos.is_equal_approx(q.b):
					near_ = Geometry3D.get_closest_point_to_segment(at,pos,q.b)
				if near_.distance_to(at)<=r+float(q.get("r",0.32)):
					return true
	if "wave" in actor and actor.wave is Dictionary and actor.wave.get("b") is Vector3:
		return actor.wave.b.distance_to(at)<=r+float(actor.cfg.get("front_m",0.24))
	return false


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if retired:
		return
	if school=="time" and _matches(at,r):
		cue("bubble_pop",at)
	super(school,at,r,energy,from)


func paint(out: Array) -> void:
	# The wall silhouette sweep asks the root for the whole image.
	# In the client, the child's own VoxelShape draws its matter.
	if is_instance_valid(actor) and not actor.retired and actor.has_method(&"paint"):
		actor.paint(out)
	_marks(out)


func _marks(_out: Array) -> void: pass


func _process(_dt: float) -> void:
	if not is_instance_valid(halo):
		return
	var out := []
	if not retired:
		_marks(out)
	elif marker.is_finite() and age<end_at:
		var shrink := clampf((end_at-age)/float(cfg.fade_s),0.0,1.0)
		for j in 22:
			var a := TAU*j/22.0
			var radial := flat_aim().cross(UP)*cos(a)+UP*sin(a)
			out.append(VoxelShape.cube(marker+radial*0.76*shrink,0.075*shrink,PINK,0.3))
	halo.set_cubes(Eye.clear_eye(out,get_viewport().get_camera_3d()))
