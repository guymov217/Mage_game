extends RefCounted
## Follow the exact piece, not a slot or a future replacement. A later
## real impact must strike the leased facing before it can crumble.
const Forge := preload("res://scripts/duel/pairs/forge_contact.gd")
const IRON := ["iron","steel","metal"]
const RUST := Color("bd542d")
const OXIDE := Color("78312b")
const AMBER := Color("ffae55")
const UP := Vector3.UP
var actor: Node
var claims := {}


func bind(c: Node) -> void:
	actor = c
	c.court.hits.landed.connect(_hit)


func wear(q: Dictionary) -> bool:
	if q.is_empty() or not Forge.attached(q) or q.ad.mat not in IRON or not q.ad.on[q.ci]:
		return false
	var id: int = q.f.get_instance_id()
	if claims.has(id) or not Forge.take(actor,q,true):
		return false
	q.ad["rust_owner"] = actor.get_instance_id()
	claims[id] = {"lease":q,"end":float(actor.age)+float(actor.cfg.wear_s),"ready":float(actor.age)+0.038}
	actor.note("rust_plate",q.p)
	return true


func _release(id: int,breaks: bool) -> void:
	if not claims.has(id):
		return
	var q: Dictionary = claims[id].lease
	claims.erase(id)
	if q.ad.get("rust_owner",0)!=actor.get_instance_id():
		return
	q.ad.erase("rust_owner")
	if breaks and Forge.live(actor,q):
		for i: int in q.ad.on.size():
			if q.ad.on[i]:
				q.f._knock_plate(q.p,q.ad,i,UP*-1.0,0.61,false)
		q.f.armor_changed()
		actor.note("crumbled",q.p)
	Forge.release(actor,q)


func _hit(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if actor.retired or res.get("rust_hit",0)!=actor.get_instance_id() or h.get_meta(&"transmute_owner",0)==actor.get_instance_id() or res.get("blocked",false) or res.get("clot",false) or res.get("cocoon",false):
		return
	if h.kind not in ["cut","blunt","stab"] or h.momentum()<float(actor.cfg.crack_J):
		return
	var id := f.get_instance_id()
	if claims.has(id) and claims[id].lease.p==p and actor.age>=float(claims[id].ready):
		_release(id,true)


func tick() -> void:
	for id: int in claims.keys():
		if actor.age>=float(claims[id].end) or not Forge.live(actor,claims[id].lease):
			_release(id,false)


func reverse(at: Vector3,r: float) -> void:
	for id: int in claims.keys():
		var q: Dictionary = claims[id].lease
		if not Forge.live(actor,q):
			_release(id,false)
		elif at.distance_to(q.p.to_global(q.lp))<=r+0.31 and actor.sees(at,q.p.to_global(q.lp)):
			_release(id,false)
			actor.note("restored",id)


func clear() -> void:
	for id: int in claims.keys():
		_release(id,false)


func paint(out: Array) -> void:
	for item: Dictionary in claims.values():
		var q: Dictionary = item.lease
		if not Forge.live(actor,q):
			continue
		var stride := maxi(1,ceili(q.ad.pts.size()/38.0))
		for i in range(0,q.ad.pts.size(),stride):
			if q.ad.on[i]:
				var lp: Vector3 = q.ad.pts[i]
				out.append(VoxelShape.cube(q.p.to_global(lp+lp.normalized()*0.028),0.067,AMBER if i%7==0 else RUST if i%3 else OXIDE,0.12))
