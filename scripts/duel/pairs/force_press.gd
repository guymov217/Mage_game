extends "res://scripts/duel/pairs/force_order.gd"
## A prior wound supplies the entire payload. A fresh blunt impact
## cannot give itself a second blood bill.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Sutures := preload("res://scripts/duel/pairs/life_suture.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const RED := Color("d81943")
var response := {}
var next_tap := {}
var waiting_press := {}
var spent := {}
var jets := []


func _allowed(f: Fighter) -> bool:
	return super(f) and Garden.opponent(self,f)


func release_look() -> Dictionary:
	return {"chunks":[Art.WHITE,RED],"light":Art.WHITE,"sparks":[RED],"shape":"block","n":11}


func _contact(p: SolidPieces.Piece,hit: Dictionary,k: float) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit,k)


func _nearest(f: Fighter,at: Vector3) -> VoxelPart:
	for cut: VoxelPart in Sutures.wounds(f,at):
		if cut.fighter!=f or spent.has(cut.get_instance_id()) or cut.bleed+cut.artery<=0.0 or SpellHits.cauterized(cut) or cut.has_meta(&"rime_stump") or cut.has_meta(&"cocoon_dry"):
			continue
		return cut
	return null


func _press(f: Fighter,cut: VoxelPart,d: Vector3,k: float,prior := INF) -> void:
	if not _live(cut) or cut.fighter!=f or not _allowed(f) or spent.has(cut.get_instance_id()):
		return
	if SpellHits.cauterized(cut) or cut.has_meta(&"rime_stump") or cut.has_meta(&"cocoon_dry") or cut.stone:
		return
	var flow := minf(Tuning.f("blades.wound_bleed_cap"),minf(prior,cut.bleed+cut.artery)*Tuning.f("blades.serrated_bleed_mult"))
	var loss := minf(f.blood,flow*clampf(k,0.0,1.0)*Tuning.f("combo.payload_share"))
	if loss<=0.0 or not Sutures.close(cut):
		return
	spent[cut.get_instance_id()] = true
	var before := f.blood
	f.blood = maxf(0.0,before-loss)
	if f.has_meta(&"paired_ledger"):
		var ledger := f.get_meta(&"paired_ledger") as Node
		if is_instance_valid(ledger):
			ledger.lost(f,before-f.blood)
	var dir := d.normalized() if not d.is_zero_approx() else flat_aim()
	jets.append({"cut":cut,"at":cut.global_position,"d":dir,"t":age})
	cue("splinter_burst",cut.global_position)
	note("pressed",cut)
	note("pulses",spent.size())
	note("loss",before-f.blood)


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> bool:
	if not _allowed(f) or not _live(p) or p.fighter!=f:
		return false
	var id := f.get_instance_id()
	if _touched.has(id) or waiting_press.has(id):
		return false
	# Snapshot only a prior cut. Queue drain may reject the blow, close the
	# wound or add fresh flow. The latter does not fund this pulse.
	var cut := _nearest(f,at)
	var prior := cut.bleed+cut.artery if _live(cut) else 0.0
	waiting_press[id] = {"part":p,"cut":cut,"prior":prior,"d":d,"k":k}
	if not super(f,p,at,d,k):
		waiting_press.erase(id)
		return false
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	return true


func deliver(f: Fighter,p: VoxelPart) -> void:
	if not _allowed(f) or not _live(p) or p.fighter!=f:
		return
	var id := f.get_instance_id()
	var q: Dictionary = waiting_press.get(id,{})
	if q.is_empty() or q.part!=p:
		return
	waiting_press.erase(id)
	next_tap[id] = age+float(cfg.beam_gap)
	if is_instance_valid(q.cut):
		_press(f,q.cut,q.d,q.k,q.prior)


func answer(h: HitEvent,p: VoxelPart) -> void:
	response = coat_hit(h,p.global_position)
	coat = 0.0


func _reply() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by):
		var grabbing_body: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		response = coat_grab(grabbing_body,source.torso.global_position)
		coat = 0.0
		note("shed")
	if response.is_empty():
		return
	for f: Fighter in others():
		if not _allowed(f) or not coat_from(f,response):
			continue
		var p := brushes(f,response.at,float(cfg.coat_m))
		if _live(p) and sees(response.at,p.global_position):
			_touch(f,p,p.global_position,p.global_position-response.at,0.88)
		break
	response.clear()


func sustain(f: Fighter,_dt: float) -> void:
	if not _allowed(f) or age<float(next_tap.get(f.get_instance_id(),INF)) or ray.is_empty():
		return
	var p: VoxelPart = ray.hit.get("part")
	if _live(p) and p.fighter==f and sees(ray.from,ray.to):
		next_tap[f.get_instance_id()] = age+float(cfg.beam_gap)
		_press(f,_nearest(f,ray.to),ray.dir,1.0)


func advance(_dt: float) -> void:
	if not home.live():
		retire()
		return
	_reply()
	jets = jets.filter(func(q):return age-float(q.t)<float(cfg.flash_s))


func cancel_at(at: Vector3,r: float,_school: String) -> void:
	if coat>0.0 and source.torso.global_position.distance_to(at)<=r+0.47:
		coat = 0.0
		response.clear()


func clear_objects() -> void:
	waiting_press.clear()
	next_tap.clear()
	jets.clear()
	response.clear()


func active() -> bool:
	return not jets.is_empty() or not response.is_empty()


func picture(out: Array,t: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			Ink.line(out,p.pos,p.pos-p.vel.normalized()*0.41,0.12,RED,1.0)
	for site: Dictionary in sites:
		var a: Vector3 = site.at+UP*(0.99+0.08*cos(t*3.47))
		for s: int in [-1,1]:
			var d := flat_aim().cross(UP)*float(s)
			var b := a+d*(0.14+0.11*sin(t*3.76))
			Ink.line(out,b-UP*0.63,b+UP*0.63,0.092,RED,0.98)
			Ink.line(out,b,b+d*0.26,0.064,Art.WHITE,1.0)
	for q: Dictionary in jets:
		var u := clampf((age-float(q.t))/float(cfg.flash_s),0.0,1.0)
		var d: Vector3 = q.d
		var a: Vector3 = q.cut.global_position if _live(q.cut) else q.at
		var side := d.cross(UP).normalized()
		if side.is_zero_approx():
			side = flat_aim()
		for s: int in [-1,1]:
			var b := a+side*float(s)*maxf(0.035,0.46-u)
			Ink.line(out,b-UP*0.21,b+UP*0.21,0.066,Art.WHITE,1.12-u*0.63)
		for j in 7:
			var k := maxf(0.0,u-0.045*j)
			var tip: Vector3 = q.at+(d*1.36+side*(j-3)*0.113+UP*(j%3)*0.19)*k-UP*k*k*0.8
			Ink.line(out,tip-d*(0.19-k*0.12),tip,0.056,RED,1.17-u)
