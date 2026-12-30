extends RefCounted
## A private replica of actual input. The record stays in screen
## coordinates. Project right into camera right, never world right.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")


static func pen(c: Node,f: Fighter) -> CasterInput:
	if not is_instance_valid(f) or f is Creature or not f.alive or not is_instance_valid(c.source) or c.friend(f):
		return null
	var hand: Caster = c.home.room.hand(f.slot)
	if not is_instance_valid(hand) or not is_instance_valid(hand.input) or not is_instance_valid(hand.wizard) or hand.wizard.f!=f:
		return null
	return hand.input


static func blank(c: Node,f: Fighter,ink: Color) -> Dictionary:
	var sheet := VoxelShape.new()
	var mask := MagisterCam.caster_layer(c.source.slot)
	sheet.layers = mask
	sheet.light.layers = mask
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.add_child(sheet)
	return {"f":f,"mesh":sheet,"layer":mask,"ink":ink,"born":c.age,"line":0,"count":0,
		"points":PackedVector2Array(),"times":PackedFloat32Array(),"span":1.0,"offset":Vector2.ZERO,"scale":1.0}


static func copy(q: Dictionary,s: Stroke) -> void:
	q.line = s.get_instance_id()
	q.count = s.size()
	q.points = s.points.duplicate()
	q.times = s.times.duplicate()
	q.span = maxf(0.001,float(s.times[-1]))
	var lo := s.points[0]
	var hi := lo
	for p: Vector2 in s.points:
		lo = lo.min(p)
		hi = hi.max(p)
	q.offset = (lo+hi)*0.5
	q.scale = 1.01/maxf(91.0,maxf(hi.x-lo.x,hi.y-lo.y))


static func paint(c: Node,q: Dictionary,live: bool) -> void:
	if not is_instance_valid(q.mesh) or not is_instance_valid(q.f) or not is_instance_valid(q.f.torso) or int(q.count)<2:
		return
	var hand: Caster = c.home.room.hand(c.source.slot)
	if not is_instance_valid(hand) or not is_instance_valid(hand.wizard) or hand.wizard.f!=c.source or not is_instance_valid(hand.input) or not is_instance_valid(hand.input.cam):
		q.mesh.hide()
		return
	var cam: Camera3D = hand.input.cam
	var x := cam.global_basis.x
	var y := cam.global_basis.y
	var direction: Vector3 = cam.global_position.direction_to(q.f.torso.global_position)
	var size := clampf(cam.global_position.distance_to(q.f.torso.global_position)*0.44,2.28,4.65)
	var a := cam.global_position+direction*size+x*size*0.144+y*size*0.116
	var calm := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var u := 1.0 if live or calm else clampf((float(c.age)-float(q.born))/maxf(0.15,float(q.end)-float(q.born))*1.71,0.0,1.0)
	var body := []
	var last := Vector3.ZERO
	var side := size*0.153
	var sample := maxi(1,ceili(float(q.count)/151.0))
	var n := 0
	while n<int(q.count):
		if n>0 and float(q.times[n])>u*float(q.span):
			break
		var px: Vector2 = (q.points[n]-q.offset)*float(q.scale)
		var pt := a+(x*px.x-y*px.y)*side
		if n>0:
			Ink.line(body,last,pt,side*0.038,q.ink,1.09)
		last = pt
		if n==int(q.count)-1:
			break
		n = mini(n+sample,int(q.count)-1)
	body.append(VoxelShape.cube(last,side*0.075,Color("fffcd2"),1.23))
	q.mesh.set_cubes(body)
	q.mesh.show()


static func erase(q: Dictionary) -> void:
	if is_instance_valid(q.get("mesh")):
		q.mesh.hide()
		q.mesh.queue_free()
