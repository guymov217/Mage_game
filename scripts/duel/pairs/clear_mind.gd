extends "res://scripts/duel/pairs/psychic_gaze.gd"
## Same paid lens. An ally receives a clear crown while an enemy takes
## the real Arcane-amplified brow hit. Grammar already applies that gain.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const Mind := preload("res://scripts/duel/pairs/mind_motion.gd")
const TAG := &"ord_clear_mind"
const GLASS := Color("92ffe3")
var crowns := {}


func core() -> Color:
	return GLASS


func _ally(f: Fighter) -> bool:
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		return summoner_slot>=0 and (summoner_slot==source.slot or SpellHits.teammate(summoner_slot,source))
	return friend(f)


func _present(f: Fighter) -> bool:
	return not retired and not _broken and is_instance_valid(source) and source.alive and is_instance_valid(f) and home.can_hit(f) and is_instance_valid(f.torso) and not DuelDodge.passing(f)


func _protect(f: Fighter) -> bool:
	if not _present(f) or not _ally(f):
		return false
	var id := f.get_instance_id()
	if struck.has(id):
		if spec.form=="beam" and crowns.has(id):
			crowns[id].end = age+Tuning.f("combo.clear_mind.s")
		return false
	if f.has_meta(TAG) or not Sight.point(f).is_finite():
		return false
	struck[id] = true
	var turn := Mind.current(f)
	if turn!=null:
		turn.release()
	f.set_meta(TAG,self)
	crowns[id] = {"f":f,"id":id,"end":age+Tuning.f("combo.clear_mind.s")}
	note("crown",id)
	cue("snow_glint",Sight.point(f))
	return true


func _meet(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster!=source or p.has_meta(&"catcher_hold") or retired or hit.get("curtain",false):
		return
	var f: Fighter = hit.get("fighter")
	if p.ward_hit or hit.get("ward",false):
		p.state = SolidPieces.GONE
		note("ward")
		return
	if _present(f) and f!=source and _ally(f) and not p.has_meta(&"unfocused"):
		p.state = SolidPieces.GONE
		if facing(f):
			_protect(f)
		else:
			_through(p,f,hit.at,hit.dir)
		return
	super(p,hit)


func _strike_eye(f: Fighter) -> bool:
	if not _present(f) or f==source:
		return false
	if _ally(f):
		return facing(f) and _protect(f)
	return super(f)


func gazed(f: Fighter,_brow: VoxelPart,_at: Vector3,first: bool) -> void:
	if first:
		note("pressure",f.get_instance_id())
		if spec.form=="imbue":
			note("returned",f.get_instance_id())


func imbue() -> void:
	super()
	_protect(source)


func _remove(q: Dictionary) -> void:
	if is_instance_valid(q.f) and q.f.has_meta(TAG) and q.f.get_meta(TAG)==self:
		q.f.remove_meta(TAG)
	crowns.erase(q.id)


func work(dt: float) -> void:
	if retired:
		return
	if is_instance_valid(source) and source.alive:
		for p: SolidPieces.Piece in thrown:
			if not p.in_flight() or p.caster!=source or p.ward_hit or p.has_meta(&"catcher_hold") or p.has_meta(&"unfocused"):
				continue
			var hit := meet_friend(p)
			if not hit.is_empty() and sees(p.pos,hit.at):
				_meet(p,hit)
	super(dt)
	for q: Dictionary in crowns.values():
		if age>=float(q.end) or not _present(q.f) or not _ally(q.f) or not q.f.has_meta(TAG) or q.f.get_meta(TAG)!=self:
			_remove(q)


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	super(school,at,r,energy,origin)
	if retired or school!="space":
		return
	for q: Dictionary in crowns.values():
		var eye := Sight.point(q.f)
		if eye.is_finite() and eye.distance_to(at)<r+0.19 and sees(at,eye):
			_remove(q)
			note("unbound",q.id)


func busy() -> bool:
	return not crowns.is_empty() or super()


func retire() -> void:
	for q: Dictionary in crowns.values():
		_remove(q)
	super()


func _exit_tree() -> void:
	for q: Dictionary in crowns.values():
		_remove(q)
	super()


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in crowns.values():
		var eye := Sight.point(q.f)
		if not eye.is_finite():
			continue
		var a := eye+UP*0.41
		var taper := clampf((float(q.end)-age)*2.3,0.0,1.0)
		for i in 5:
			var n := Vector3.RIGHT.rotated(UP,age*0.66+TAU*i/5.0)
			var b := a+n*0.27*taper
			var peak := b+UP*0.17*taper
			var edge := n.cross(UP)*0.094*taper
			for s: int in [-1,1]:
				Ink.line(out,b,b+UP*0.046+edge*s,0.036,GLASS,1.12)
				Ink.line(out,b+UP*0.046+edge*s,peak,0.031,Lens.PEARL,1.04)
			Ink.line(out,b,b+UP*0.11*taper,0.037,Lens.ROSE,1.12)
