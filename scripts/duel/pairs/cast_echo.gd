extends "res://scripts/duel/pairs/silent_twin.gd"
## Real gear with a new origin. Neither this picture nor its parent
## ever disables shadows on the original fighter.
const Hook := preload("res://scripts/duel/pairs/shadow_twin.gd")
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
var still := false


func _pose() -> void:
	if still and _stamp>0:
		return
	super()


static func offer(c: Node,f: Fighter,point: Vector3,span: float,image: Node3D,freeze := false) -> bool:
	if not point.is_finite() or span<=0.0 or not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or Reveal.marked(f):
		return false
	if f.has_meta(Hook.KEY) and is_instance_valid(f.get_meta(Hook.KEY)):
		return false
	var id := f.get_instance_id()
	c.add_child(image)
	image.still = freeze
	image.place(f,point,span)
	c.echoes[id] = {"id":id,"f":f,"at":point,"born":c.age,"end":float(c.age)+span,"image":image}
	f.set_meta(Hook.KEY,c)
	c.note("double",id)
	return true


static func live(c: Node,q: Dictionary) -> bool:
	return not c.retired and not q.is_empty() and c.age<float(q.end) and is_instance_valid(q.f) and q.f.alive and is_instance_valid(q.f.torso) and not Reveal.marked(q.f) and is_instance_valid(q.image) and q.image.visible and q.f.has_meta(Hook.KEY) and q.f.get_meta(Hook.KEY)==c


static func draw_aim(c: Node,f: Fighter,origin: Vector3) -> Vector3:
	var q: Dictionary = c.echoes.get(f.get_instance_id(),{})
	if live(c,q) and c.sees(origin,q.at):
		return q.at
	return Vector3.INF


static func strip(c: Node,q: Dictionary) -> void:
	c.echoes.erase(q.id)
	if is_instance_valid(q.f) and q.f.has_meta(Hook.KEY) and q.f.get_meta(Hook.KEY)==c:
		q.f.remove_meta(Hook.KEY)
	if is_instance_valid(q.image):
		q.image.hide()
		q.image.queue_free()
	c.note("dispelled",q.id)


static func shine(c: Node,a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	for q: Dictionary in c.echoes.values():
		var pt := Geometry3D.get_closest_point_to_segment(q.at,a,b)
		if skin==q.f or pt.distance_to(q.at)<width+0.72 and c.sees(pt,q.at):
			strip(c,q)
