extends "res://scripts/duel/pairs/through_the_hat.gd"
## The child's actual exit is selected before the charge sound. The
## original ordered actor still decides what a successful contact does.
func start() -> void:
	super()
	if retired or not is_instance_valid(actor):
		return
	note("side",face)
	_align()


func _align() -> void:
	for child: Node in _live_plays():
		if not "marks" in child or not child.marks is Array:
			continue
		for q: Variant in child.marks:
			if not q is Dictionary or not q.has("gate") or q.gate.is_empty():
				continue
			# Several native Rune and Raise endings flatten a side mouth
			# for a ground strike. Its rolled side still owns this attack.
			q.exit = q.gate.exit
			q.dir = q.gate.dir
			for key: String in ["rise","low","heel"]:
				if q.has(key):
					q[key] = false


func step(dt: float) -> void:
	super(dt)
	if not retired:
		_align()


func _marks(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if is_instance_valid(actor) and "jet" in actor and "held" in actor and actor.held>=0.0 and not actor.retired and not actor.jet.is_empty():
		var ray_from: Vector3 = actor.jet.from
		var ray_to: Vector3 = actor.jet.to
		for segment in 10:
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.074,Color("92fcff"),1.02)
	if retired or ticket.is_empty():
		return
	var card: Dictionary = ticket.tickets[0]
	var tint := Die.color(card.id)
	var t := 0.0 if quiet else age
	for child: Node in _live_plays():
		for field: String in ["marks","gates"]:
			if not field in child or not child.get(field) is Array:
				continue
			for q: Variant in child.get(field):
				if not q is Dictionary or not q.get("exit") is Vector3 or float(q.get("due",-1))<float(child.age):
					continue
				var born := float(q.get("born",0.0))
				var u := clampf((float(child.age)-born)/maxf(0.01,float(q.due)-born),0.0,1.0)
				var d: Vector3 = q.get("dir",flat_aim())
				var side := Vector3.RIGHT if absf(d.y)>0.85 else d.cross(UP).normalized()
				var color := PINK.lerp(tint,minf(1.0,u*2.7))
				for i in 18:
					var v := side.rotated(d,TAU*i/18.0+t*1.1)
					var p: Vector3 = q.exit+v*(0.52+0.09*sin(PI*u))
					out.append(VoxelShape.cube(p,0.107 if i%3 else 0.148,color,1.17))
					if i%3==0:
						out.append(VoxelShape.cube(p-v*0.11+d*0.09,0.073,Color("6effdc"),1.23))
