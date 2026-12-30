extends "res://scripts/duel/pairs/scar_dart.gd"
## A crystal lease follows the survivor of the actual contact. A new
## piece at that location never inherits a beam or a material change.
const Facet := preload("res://scripts/duel/pairs/ruby_socket.gd")
var gem := Facet.new()
var known_gear := {}
var inspect_after := -1.0


func release_look() -> Dictionary:
	return {"chunks":[Facet.DARK,Facet.RED,Facet.WHITE],"sparks":[Facet.RED,Facet.WHITE],"light":Facet.RED,"n":11}


func _arrow(t: float,v: float) -> Array:
	var out := super(t,v)
	for i in 5:
		var edge := Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/5.0)*0.176
		Ink.line(out,Vector3.FORWARD*0.23,edge,0.069,Facet.RED,1.14)
		Ink.line(out,edge,Vector3.BACK*0.19,0.061,Facet.DARK,0.96)
		out.append(VoxelShape.cube(edge,0.054,Facet.WHITE,1.02))
	return out


func wall() -> void:
	super()
	if not line.is_empty():
		gem.surface(self,line[line.size()/2].at+UP*0.91,flat_aim(),float(cfg.wall_half_m),0.85)


func nova() -> void:
	super()
	inspect_after = age+0.23


func receive(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3) -> void:
	if not gem.claimed and eligible(f) and is_instance_valid(p) and p.fighter==f:
		var cell := Facet.Forge.pick(f,p,at,float(cfg.plate_m)*f.S,false)
		if not cell.is_empty():
			known_gear[p.get_instance_id()] = cell.ad
	super(f,p,at,d)


func _confirmed(h: HitEvent,f: Fighter,p: VoxelPart,result: Dictionary) -> void:
	super(h,f,p,result)
	if retired or gem.claimed or h.get_meta(&"red_eye",0)!=get_instance_id() or result.is_empty() or result.get("blocked",false) or result.get("cocoon",false) or result.get("clot",false):
		return
	if is_instance_valid(p) and known_gear.has(p.get_instance_id()):
		_shut(f,p,h.point)


func _shut(f: Fighter,p: VoxelPart,at: Vector3) -> void:
	if gem.claimed or not gem.valid_part(self,f,p):
		return
	if known_gear.has(p.get_instance_id()):
		var cell := Facet.Forge.pick(f,p,at,float(cfg.plate_m)*f.S,false)
		if cell.is_empty() or not is_same(cell.ad,known_gear[p.get_instance_id()]):
			return
	gem.fit(self,f,p,at,false)


func ruby_site(ray: Node,a: Vector3,b: Vector3) -> Vector3:
	return gem.reach(self,ray,a,b)


func unmake(at: Vector3,r: float) -> void:
	gem.undo(self,at,r)


func shade(at: Vector3,r: float) -> void:
	gem.dim(self,at,r)


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	if inspect_after>=0.0 and age>=inspect_after:
		inspect_after = -1.0
		if not gem.claimed:
			var best := float(cfg.nova_m)
			var picked: Node3D
			for b: Variant in Breakable.pieces:
				if not is_instance_valid(b) or not b is Breakable.Piece or not court.is_ancestor_of(b) or b.has_meta(&"ord_gem_owner") or b.has_meta(&"ord_scavenged"):
					continue
				var dist := source.torso.global_position.distance_to(b.global_position)
				if dist<best and sees(source.torso.global_position,b.global_position+UP*0.08):
					best = dist
					picked = b
			if is_instance_valid(picked):
				gem.loose(self,picked)
	if not gem.mount.is_empty() and gem.mount.kind=="wall" and line.is_empty():
		gem.remove(self)
	gem.update(self)


func busy() -> bool:
	return super() or inspect_after>=0.0 or not gem.mount.is_empty() or not gem.beams.is_empty()


func retire() -> void:
	inspect_after = -1.0
	gem.remove(self)
	gem.beams.clear()
	super()


func _exit_tree() -> void:
	gem.remove(self)
	super()


func paint(out: Array) -> void:
	super(out)
	if held>=0.0 and not jet.is_empty():
		var ray_head: Vector3 = jet.from
		var ray_tail: Vector3 = jet.to
		var steps := clampi(ceili(ray_head.distance_to(ray_tail)/0.116),1,264)
		var phase := 0.0 if calm else age*6.45
		for bead: int in steps:
			var along := (bead+0.5)/steps
			var lit := fposmod(along*4.0-phase,1.0)<0.21
			var point := ray_head.lerp(ray_tail,along)
			out.append(VoxelShape.cube(point,0.142+(0.019 if lit else 0.0),Facet.WHITE if lit else Facet.RED,1.27 if lit else 0.89))
	gem.draw(self,out)
