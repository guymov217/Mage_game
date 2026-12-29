extends "res://scripts/duel/pairs/wind_bird.gd"
## One insect can own only one vein. Settlement runs in the existing
## fighter bleed loop. Requested volume is never credited directly.
const Flow := preload("res://scripts/duel/pairs/edge_flow.gd")
const FINGER := &"blood_finger"
var vein: VoxelPart
var victim: Fighter
var local_point := Vector3.ZERO
var flow: Flow
var base := 0.0
var stored := 0.0
var closed := true
var retired := false
var source: Fighter
var finish := 0.0


func attach(f: Fighter,p: VoxelPart,at: Vector3) -> bool:
	if dead or retired or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing or p.stone or SpellHits.cauterized(p):
		return false
	if p.has_meta(FINGER) or p.has_meta(&"chilblain_hold") or p.bleed+p.artery<=0.0:
		return false
	var old: Flow = p.get_meta(Flow.KEY) if p.has_meta(Flow.KEY) else Flow.new()
	var fresh := maxf(0.0,p.bleed-old.active_flow())
	if fresh+p.artery<=0.0 or old.rows.has("mosquito"):
		return false
	flow = old
	flow.own("mosquito",get_instance_id(),fresh,0.0)
	p.set_meta(Flow.KEY,flow)
	p.set_meta(FINGER,self)
	vein = p
	victim = f
	source = pair.source
	local_point = p.to_local(at)
	base = fresh+p.artery
	closed = false
	mode = "drink"
	finish = float(pair.age)+Tuning.f("combo.mosquito.drink_s")
	until = finish+0.12
	pair.note("feeding",p)
	return true


func feeding() -> bool:
	return not closed and not retired and not dead and is_instance_valid(pair) and not pair.retired and is_instance_valid(victim) and victim.alive \
		and is_instance_valid(vein) and vein.fighter==victim and not vein.severed and not vein.missing and not vein.stone and not SpellHits.cauterized(vein) \
		and is_same(vein.get_meta(FINGER,0),self) and is_same(vein.get_meta(Flow.KEY,0),flow) and flow.owns("mosquito",get_instance_id()) and vein.bleed+vein.artery>0.0


func vein_flow(p: VoxelPart,pb: float,pa: float,dt: float) -> float:
	if not feeding() or p!=vein or pair.age>=finish or stored>=Tuning.f("combo.mosquito.store"):
		return 0.0
	var amount := minf(base,minf(pb,float(flow.rows.mosquito.amount))+pa)
	var extra := maxf(0.0,minf(Tuning.f("blades.wound_bleed_cap")-(pb+pa),amount*(Tuning.f("blades.serrated_bleed_mult")-1.0)))
	pair.ledger.claim(self,victim,victim.blood_lost(amount+extra,dt))
	return extra


func deposit(actual: float) -> float:
	if not feeding() or actual<=0.0:
		return 0.0
	var now := maxf(0.0,minf(Tuning.f("combo.mosquito.store")-stored,actual))
	stored += now
	pair.note("drank",stored)
	return now


func detach(heal := false) -> void:
	closed = true
	if is_instance_valid(vein):
		if is_same(vein.get_meta(FINGER,0),self):
			vein.remove_meta(FINGER)
		if flow!=null:
			flow.separate(vein,"mosquito",get_instance_id(),heal)
	vein = null
	victim = null
	flow = null


func _contact(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if mode=="home" and not dead and hit.get("collider")==self and hit.get("first",false) and p.caster!=pair.source and not p.ward_hit:
		retire("swatted")
		return
	super(p,hit)


func retire(reason := "evicted") -> void:
	if dead:
		return
	retired = true
	detach()
	super(reason)


func _exit_tree() -> void:
	retired = true
	detach()
