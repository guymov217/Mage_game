extends "res://scripts/duel/pairs/wound_draw.gd"
## A paid level picks a body from its own cost interval. Only that
## physical actor can earn the wound surge, through an accepted contact.
const CLAIM := &"ord_red_bid"
var scored := {}
var settled_hits := {}
var live_till := 0.0
var answered := {}


func _paid_hand() -> bool:
	if spec.form!="imbue":
		return super()
	if ticket.get("payer",-1)!=source.get_instance_id() or ticket.get("form","")!="imbue" or ticket.get("origin","")!="chaos+blood" or ticket.get("tickets",[]).size()!=1:
		return false
	var card: Dictionary = ticket.tickets[0]
	fore = casting_arm()
	var ex := Grammar.extras(spec)
	return is_instance_valid(fore) and fore.fighter==source and source.alive and ev.caster.f==source and ev.slot==source.slot and card.order==Cards.order(card.id,true) and card.id in Cards.pool(home.table(),spec.form,true,bool(ticket.stock),bool(ticket.slots)) and float(ex.get("bid_due",0.0))>0.0 and (ev.mana_after<ev.mana_before or ev.blood_debt>0.0)


func pay_cuff(child: Node,f: Fighter) -> bool:
	if retired or child!=actor or child.source!=source or child.cast_id!=cast_id or not _opposed(f) or not is_instance_valid(fore) or fore!=casting_arm() or fore.fighter!=source or fore.stone or fore.freeze:
		return false
	var pen: Caster = home.room.hand(source.slot)
	if not is_instance_valid(pen) or not is_instance_valid(pen.wizard) or pen.wizard!=ev.caster or pen.wizard.f!=source or fore.severed or fore.missing:
		return false
	var id := f.get_instance_id()
	# Even a native body that sweeps across several bodies gets
	# only the first answering hand and one deferred charge.
	if not answered.is_empty():
		return answered.has(id)
	var due := float(Grammar.extras(spec).get("bid_due",0.0))
	if due<=0.0:
		return false
	var debit := pen.pool.drain_blood(due)
	var gain := pen._debt_wound(ev,debit)
	if gain<=0.0:
		return false
	ev.wound_bleed += gain
	ev.blood_debt += debit
	child.ev.wound_bleed = ev.wound_bleed
	child.ev.blood_debt = ev.blood_debt
	child.ev.open_cut = ev.open_cut
	answered[id] = true
	note("paid_answer",id)
	return true


func start() -> void:
	court.hits.landed.connect(_price_hit)
	super()
	if not retired:
		note("level",ticket.tickets[0].level)


func _price_hit(h: HitEvent,f: Fighter,p: VoxelPart,result: Dictionary) -> void:
	if retired or not is_instance_valid(source) or not source.alive or h.get_meta(&"pair","")!="chaos+blood" or h.get_meta(&"ord_bid_cast",-1)!=cast_id:
		return
	if not is_instance_valid(p) or not _opposed(f) or h.caster_id!=source.slot or p.fighter!=f or p.severed or p.missing or result.is_empty():
		return
	if result.get("blocked",false) or result.get("clot",false) or result.get("cocoon",false) or not is_instance_valid(actor) or actor.source!=source:
		return
	if not preload("res://scripts/duel/pairs/edge_flow.gd").tissue(result,p):
		return
	var id := f.get_instance_id()
	if settled_hits.has(id) or not struck.has(id) or blocked.has(id):
		return
	settled_hits[id] = true
	live_till = maxf(live_till,age+float(cfg.surge_s))
	for limb: VoxelPart in Cards.Cuts.wounds(f):
		if limb.has_meta(CLAIM) or limb.fighter!=f:
			continue
		limb.set_meta(CLAIM,self)
		scored[limb.get_instance_id()] = {"p":limb,"f":f,"end":age+float(cfg.surge_s),"base":limb.bleed+limb.artery}
	if not scored.is_empty():
		note("bid_flush",id)


func _valid_cut(q: Dictionary) -> bool:
	return not retired and age<float(q.end) and is_instance_valid(q.p) and _opposed(q.f) and q.p.fighter==q.f and not q.p.freeze and not q.p.missing and not q.p.stone and not q.p.severed and q.p.bleed+q.p.artery>0.0 and q.p.has_meta(CLAIM) and q.p.get_meta(CLAIM)==self


func bid_delta(p: VoxelPart,flow: float) -> float:
	var q: Dictionary = scored.get(p.get_instance_id(),{})
	if flow<=0.0 or q.is_empty() or not _valid_cut(q):
		return 0.0
	for effect: StringName in [&"ord_pooling",&"ord_head_rush"]:
		if q.f.has_meta(effect):
			return 0.0
	for effect: StringName in [&"ord_bloodstone",&"ord_blood_bubble",&"clot_cuff",&"blood_finger",&"chilblain_hold",&"ord_wound_briar",&"ord_red_hedge",&"ord_blood_thread",&"scented_cut",&"ord_blood_paint"]:
		if p.has_meta(effect):
			return 0.0
	var add := minf(flow,float(q.base))*float(cfg.surge_k)
	return minf(add,maxf(0.0,Tuning.f("blades.wound_bleed_cap")-flow))


func _forget_cut(id: int) -> void:
	var p: VoxelPart = scored[id].p
	if is_instance_valid(p) and p.has_meta(CLAIM) and p.get_meta(CLAIM)==self:
		p.remove_meta(CLAIM)
	scored.erase(id)


func step(dt: float) -> void:
	super(dt)
	for id: int in scored.keys():
		if not _valid_cut(scored[id]):
			_forget_cut(id)


func retire() -> void:
	for id: int in scored.keys():
		_forget_cut(id)
	super()


func _exit_tree() -> void:
	for id: int in scored.keys():
		_forget_cut(id)


func over() -> bool:
	return super() and (retired or scored.is_empty() or age>=live_till)


func _marks(out: Array) -> void:
	if retired or ticket.is_empty() or not is_instance_valid(source):
		return
	var level := int(ticket.tickets[0].level)
	var tint := Die.color(hint)
	if age<float(cfg.mark_s) and is_instance_valid(fore) and fore.fighter==source and not fore.missing and not fore.severed:
		var a := fore.global_position+fore.global_basis.x*fore.half_ext.x
		var u := 0.55 if quiet else clampf(age/float(cfg.mark_s),0.0,1.0)
		for i: int in level:
			var start := a+fore.global_basis.z*(i-1)*0.067
			var end := start.lerp(ev.tip,u)
			Etch.line(out,start,end,0.047,RED,1.0)
			out.append(VoxelShape.cube(end,0.076+0.009*level,PINK.lerp(tint,u),1.16))
	for q: Dictionary in scored.values():
		if _valid_cut(q):
			_drops(out,q.p.global_position,ROSE,0.77)
