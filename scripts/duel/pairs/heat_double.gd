extends "res://scripts/duel/pairs/mirage_coals.gd"
## A real moving false target. Aiming systems use the same reflection
## hook as the shadow double, but the victim keeps their own shadow.


func imbue() -> void:
	super()
	_cast_shadow(source,{})


func _cast_shadow(f: Fighter,e: Dictionary) -> void:
	if exposed or not is_instance_valid(f.torso) or Reveal.marked(f):
		return
	var a := f.torso.global_position
	var side := -flat_aim() if spec.form=="beam" else flat_aim().cross(UP)
	var offset := Tuning.f("combo.fire_illusion.offset_m")
	var span := minf(coat if e.is_empty() else float(e.end)-age,float(cfg.copy_s)*Tuning.f("combo.payload_share"))
	for i: int in [0,3,1,4,2,5]:
		var d := side.rotated(UP,i*TAU/6.0)*offset
		var at := a+d
		if not sees(a,at) or not ground(at).is_finite():
			continue
		var image := Echo.new()
		if not Echo.offer(self,f,at,span,image):
			image.free()
			return
		var q: Dictionary = echoes[f.get_instance_id()]
		q.offset = d
		if not e.is_empty():
			q.ember = e
		return


func _images(_dt: float) -> void:
	for q: Dictionary in echoes.values():
		if not Echo.live(self,q) or (q.has("ember") and not embers.has(q.ember)) or q.f==source and coat<=0.0:
			Echo.strip(self,q)
			continue
		var a: Vector3 = q.f.torso.global_position
		var at: Vector3 = a+q.offset
		if not sees(a,at) or not sees(q.at,at):
			Echo.strip(self,q)
			continue
		q.at = at
		q.image.global_position = at
		q.image.track(float(q.end)-age)


func _scene(out: Array) -> void:
	var t := 0.0 if quiet else age
	for q: Dictionary in echoes.values():
		if not Echo.live(self,q):
			continue
		var ember_at: Vector3 = q.at-flat_aim().cross(UP)*0.31
		if q.has("ember") and is_instance_valid(q.ember.p):
			ember_at = q.ember.p.to_global(q.ember.lp)+q.offset
		_plume(out,ember_at,0.47,false,1,t)
		for i in 8:
			var spark: Vector3 = q.at+UP*(i*0.197-0.67)+flat_aim().cross(UP)*(0.37+0.066*sin(t*8.0+i*2.7))
			out.append(VoxelShape.cube(spark,0.047,Iris,0.68))
		# The firelight under the real boots gives away the trick even
		# when the renderer disables dynamic lamp shadows.
		var foot := ground(q.f.torso.global_position)
		if foot.is_finite():
			for j in 7:
				var pt := foot+flat_aim()*j*0.081+UP*0.024
				out.append(VoxelShape.cube(pt,0.112,Auburn.darkened(0.76),0.0))
