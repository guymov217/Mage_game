extends "res://scripts/duel/pairs/amber_contact.gd"
## The first hit can spoil one plate. A loose iron piece must actually
## spend time inside the slow volume before it too becomes brittle.
const Rust := preload("res://scripts/duel/pairs/rust_lease.gd")
const Plate := preload("res://scripts/duel/pairs/forge_contact.gd")
const KEY := &"loose_rust"
var wear := Rust.new()
var dwell := {}
var aged := {}
var restored := {}
var next_rust := 0.0


func start() -> void:
	wear.bind(self)
	super()


func release_look() -> Dictionary:
	return {"chunks":[Rust.RUST,Rust.OXIDE],"light":HONEY,"sparks":[Rust.AMBER,PEARL],"n":12}


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if not is_instance_valid(f) or not _live(p) or p.fighter!=f or _touched.has(f.get_instance_id()):
		return
	var cell := Plate.pick(f,p,at,float(cfg.plate_m)*f.S,false)
	super(f,p,at,d,k)
	if struck.has(f.get_instance_id()) and not cell.is_empty():
		wear.wear(cell)


func _inside(at: Vector3) -> bool:
	for q: Dictionary in pockets:
		var mid := closest(q,at)
		if mid.distance_to(at)<=float(q.r) and sees(mid,at):
			return true
	return false


func _age_piece(p: SolidPieces.Piece) -> void:
	if aged.size()>=int(cfg.pieces) or restored.has(p.id) or p.has_meta(KEY) or p.state not in [SolidPieces.LOOSE,SolidPieces.REST] or p.mat not in ["metal_needle","metal_shard","metal_ingot","iron","steel"]:
		return
	if not _inside(p.pos):
		return
	if not dwell.has(p.id):
		dwell[p.id] = {"start":age,"seen":age,"p":p}
		return
	dwell[p.id].seen = age
	if age-float(dwell[p.id].start)<float(cfg.oxidise_s):
		return
	p.set_meta(KEY,self)
	aged[p.id] = {"p":p,"end":age+float(cfg.wear_s)}
	dwell.erase(p.id)
	note("loose",p.id)


func _restore(id: int) -> void:
	var p: SolidPieces.Piece = aged[id].p
	if p.has_meta(KEY) and p.get_meta(KEY)==self:
		p.remove_meta(KEY)
	aged.erase(id)


func crumble(p: SolidPieces.Piece,speed: float) -> bool:
	if retired or not aged.has(p.id) or aged[p.id].p!=p or age>=float(aged[p.id].end) or speed<float(cfg.crumble_mps):
		return false
	if p.state not in [SolidPieces.LOOSE,SolidPieces.REST] or not p.has_meta(KEY) or p.get_meta(KEY)!=self:
		return false
	restored[p.id] = true
	_restore(p.id)
	note("shards",p.id)
	return true


func advance(dt: float) -> void:
	super(dt)
	wear.tick()
	if age<next_rust:
		return
	next_rust = age+float(cfg.scan_s)
	for id: int in aged.keys():
		var q: Dictionary = aged[id]
		if q.p.state==SolidPieces.GONE or age>=float(q.end):
			_restore(id)
	if not pockets.is_empty():
		for p: SolidPieces.Piece in court.solid.pieces:
			_age_piece(p)
	for id: int in dwell.keys():
		if float(dwell[id].seen)<age:
			dwell.erase(id)


func unmake(at: Vector3,r: float) -> void:
	wear.reverse(at,r)
	for id: int in aged.keys():
		var p: SolidPieces.Piece = aged[id].p
		if p.pos.distance_to(at)<=r+0.16 and sees(at,p.pos):
			restored[id] = true
			_restore(id)
			note("restored",id)
	for id: int in dwell.keys():
		var point: Vector3 = dwell[id].p.pos
		if point.distance_to(at)<=r+0.16 and sees(at,point):
			restored[id] = true
			dwell.erase(id)


func active() -> bool:
	return super() or not wear.claims.is_empty() or not aged.is_empty()


func clear_objects() -> void:
	wear.clear()
	for id: int in aged.keys():
		_restore(id)
	dwell.clear()
	super()


func picture(out: Array,t: float) -> void:
	if spec.form=="wall" and not retired and not sites.is_empty():
		var across := flat_aim().cross(UP)
		# The iron half-shields shed flakes from their gaps.
		for i: int in sites.size():
			var plate: Vector3 = sites[i].at+UP*(1.57 if i%2 else 0.88)
			for y in 4:
				var a := plate-UP*(y*0.175)
				var extent := 0.235-(0.087 if y==3 else 0.0)
				Ink.line(out,a-across*extent,a+across*extent,0.173,Rust.OXIDE if y%2 else Rust.RUST,0.46)
				if y<3:
					var lit := a+across*(0.077 if y%2 else -0.111)-flat_aim()*0.079
					out.append(VoxelShape.cube(lit,0.103,Rust.AMBER,0.97))
			for sign_: float in [-1.0,1.0]:
				var drop := fposmod(t*0.75+i*0.48+sign_*0.32,1.0)
				out.append(VoxelShape.cube(plate+across*(sign_*0.345)-UP*drop*0.79,0.12,Rust.RUST,0.74))
	wear.paint(out)
	for q: Dictionary in aged.values():
		var p: SolidPieces.Piece = q.p
		var axis := p.basis.z.normalized()
		if axis.is_zero_approx():
			axis = flat_aim()
		Ink.line(out,p.pos-axis*0.083,p.pos+axis*0.083,0.084,Rust.OXIDE)
		out.append(VoxelShape.cube(p.pos+UP*0.071,0.062,Rust.RUST,0.52))
	for q: Dictionary in pockets:
		var center: Vector3 = q.a.lerp(q.b,0.5)
		for i in 21:
			var u := fposmod(i*0.39+t*0.46,1.0)
			var d := flat_aim().rotated(UP,i*2.4+t*0.51)
			var tip := center+d*float(q.r)*(0.34+0.54*u)+UP*(0.71-u*1.41)
			out.append(VoxelShape.cube(tip,0.044+0.043*u,Rust.RUST if i%3 else Rust.AMBER,0.79))
