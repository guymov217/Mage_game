extends "res://scripts/duel/pairs/grove_wood.gd"
## Use the normal wood, fire and wall queues. Only the centre stem
## collides. Leaves and thorn tips out to the edge remain passable.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")


func _grow(s: Dictionary) -> void:
	super(s)
	if not is_instance_valid(s.body):
		return
	# Unlike a watered willow, a newly raised thorn starts dry.
	s.wet = 0.0
	if is_instance_valid(Matter.current):
		Matter.current.prop_state(s.body).wet = 0.0
	var seat: Node = cast
	if cast.has_meta(&"rolled_receipt"):
		seat = cast.get_parent()
	seat.set_meta(&"briar_cover",cover)
	if cast.spec.subject=="nature":
		expires = minf(expires,cast.age+Tuning.f("combo.nature_air.post_s"))
	cast.cue("root_snap",s.at)


func plant(foot: Vector3,k: float,from: Vector3) -> bool:
	if not foot.is_finite() or not from.is_finite() or (cover!=null and cover.done):
		return false
	var pt: Vector3 = cast.ground(foot+UP*0.15)
	if not pt.is_finite() or not cast.sees(from,pt+UP*0.17):
		return false
	for s: Dictionary in trees:
		if (s.at as Vector3).distance_to(pt)<float(cfg.spacing_m):
			return false
	var old := planted
	super.seed(pt,k)
	if planted==old:
		return false
	trees.back().wet = 0.0
	cast.note("seeded",pt)
	return true


func paint(out: Array,clock: float,thorny: bool) -> void:
	for s: Dictionary in trees:
		var h := float(s.tall)*maxf(0.05,float(s.rise))
		var lean := 0.073*sin(clock*4.1+float(s.n)*1.31)
		var a: Vector3 = s.at
		var b: Vector3 = a+UP*h+cast.flat_aim()*(lean+(0.0 if thorny else 0.49*(1.0-float(s.rise))))
		var colors := Art.FIRE if s.burn>0.0 else (Art.ICE if s.frost>0.0 else Art.LEAVES)
		Ink.line(out,a,b,float(s.width)*0.84,Art.BARK[1])
		for j: int in (11 if thorny else 7):
			var d := Vector3.RIGHT.rotated(UP,j*2.399+float(s.n)*3.29)
			var base := a.lerp(b,(0.12 if thorny else 0.57)+j*(0.068 if thorny else 0.056))
			var end := base+d*(float(s.width)*1.51+0.051)*float(s.rise)+UP*h*(0.048+0.084*(j%2))
			var hue: Color = colors[(j+int(s.n))%colors.size()]
			Ink.line(out,base,end,0.088,Art.BARK[j%4])
			for edge: float in [-1.0,1.0]:
				var leaf := end+d.cross(UP)*edge*0.117+UP*0.084
				Ink.line(out,end-d*0.062,leaf,0.093,hue,0.47)
				out.append(VoxelShape.cube(leaf,0.099,colors[(j+1)%colors.size()],0.37))
			if thorny:
				Ink.line(out,end,end+d*0.139+UP*0.117,0.041,Color("ecdaa7"),0.74)
