extends RefCounted
## A second viewer receives neither these voxels nor their bright layer.
const Etch := preload("res://scripts/duel/pairs/wing_etch.gd")


static func witness(c: Node,card: Dictionary) -> Dictionary:
	var f := instance_from_id(int(card.viewer)) as Fighter if int(card.viewer)>0 else null
	if not is_instance_valid(f) or f is Creature or not f.alive or f.slot<0 or f==c.source or c.friend(f):
		return {}
	var hand: Caster = c.home.room.hand(f.slot)
	if not is_instance_valid(hand) or not is_instance_valid(hand.wizard) or hand.wizard.f!=f or not is_instance_valid(hand.input) or not is_instance_valid(hand.input.cam):
		return {}
	var symbol := String(Grammar.school(card.id).get("symbol",""))
	if symbol.is_empty() or not GlyphBank.has(symbol):
		return {}
	var path := GlyphBank.canonical_path(symbol)
	if path.size()<2:
		return {}
	var lo := path[0]
	var hi := path[0]
	for p: Vector2 in path:
		lo = lo.min(p)
		hi = hi.max(p)
	var sheet := VoxelShape.new()
	var layer := MagisterCam.caster_layer(f.slot)
	sheet.layers = layer
	sheet.light.layers = layer
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.hide()
	c.add_child(sheet)
	return {"viewer":f,"slot":f.slot,"cam":hand.input.cam,"sheet":sheet,"id":card.id,"ink":Caster.school_color(card.id),
		"line":path,"offset":(lo+hi)*0.5,"factor":1.0/maxf(0.01,maxf(hi.y-lo.y,hi.x-lo.x))}


static func active(c: Node,q: Dictionary) -> bool:
	if c.retired or c.age>float(c.cfg.tell_s) or not is_instance_valid(c.source) or not c.source.alive or not is_instance_valid(q.viewer) or not q.viewer.alive or q.viewer.slot!=q.slot or c.friend(q.viewer):
		return false
	var hand: Caster = c.home.room.hand(q.slot)
	return is_instance_valid(hand) and is_instance_valid(hand.wizard) and hand.wizard.f==q.viewer and is_instance_valid(hand.input) and is_instance_valid(q.cam) and hand.input.cam==q.cam and q.cam.wizard==hand.wizard


static func show(c: Node,q: Dictionary) -> void:
	var sheet: VoxelShape = q.sheet
	var cam: MagisterCam = q.cam
	if not is_instance_valid(sheet):
		return
	if DisplayServer.get_name()=="headless" or not active(c,q) or not cam.is_current() or cam.get_viewport().get_camera_3d()!=cam:
		sheet.hide()
		return
	var sz := cam.get_viewport().get_visible_rect().size
	var scale_ := minf(sz.x,sz.y)
	var depth := maxf(cam.near+0.072,0.43)
	var span := cam.project_position(Vector2.ZERO,depth).distance_to(cam.project_position(Vector2.RIGHT*scale_,depth))
	var out := []
	var hue: Color = q.ink
	var e := 0.8 if c.quiet else 0.86+0.14*cos(c.age*15.0)
	for side: float in [0.015,0.985]:
		for sign_: float in [1.0,-1.0]:
			var a := Vector2(sz.x*side,sz.y*(0.5+sign_*0.05))
			var b := a+Vector2(0,sign_*0.19*sz.y)
			Etch.line(out,cam.project_position(a,depth),cam.project_position(b,depth),span*0.009,hue,e)
	var centre := sz*Vector2(0.826,0.38)
	var last := Vector3.ZERO
	for i: int in q.line.size():
		var offset: Vector2 = (q.line[i]-q.offset)*float(q.factor)*scale_*0.087
		var p := cam.project_position(centre+offset,depth)
		if i>0:
			Etch.line(out,last,p,span*0.008,hue,e)
		else:
			out.append(VoxelShape.cube(p,span*0.013,Color("fff6dc"),0.91))
		last = p
	sheet.set_cubes(out)
	sheet.show()


static func erase(q: Dictionary) -> void:
	if is_instance_valid(q.sheet):
		q.sheet.hide()
		q.sheet.queue_free()
