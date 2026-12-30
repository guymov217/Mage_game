extends "res://scripts/duel/pairs/clutter_walker.gd"
## A short-lived guard moves on the actual floor. After a genuine
## necromantic capture its new owner and allies are safe immediately.
func _enemy(f: Fighter) -> bool:
	if not is_instance_valid(pilot) or not super(f) or pair.struck.has(f.get_instance_id()) or pair.other_gust(f):
		return false
	if f is Creature:
		var caller_id := int(f.memory.get("summoner",-1))
		return caller_id<0 or (caller_id!=pilot.slot and not SpellHits.teammate(caller_id,pilot))
	return not SpellHits.teammate(pilot.slot,f)


func seize(who: Fighter) -> void:
	if not is_instance_valid(who) or who==pilot or not who.alive or who is Creature or SpellHits.teammate(who.slot,pilot):
		return
	if pair.duel==null or not pair.court.is_ancestor_of(who):
		retire()
		return
	super(who)


func paint(out: Array,t: float) -> void:
	super(out,t)
	if dead:
		return
	var pivot := global_position+UP*0.065
	var lean := sin(stride*0.74)*0.076
	var wood := OAK if material in ["wood","straw","paper"] else STEEL
	for sign_: float in [-1.0,1.0]:
		var post := pivot+side*sign_*0.169-axis*0.102
		var tip := post+UP*0.292-axis*0.067+side*lean
		Ink.line(out,post,tip,0.066,wood,0.32)
		Ink.line(out,tip,tip-side*sign_*0.186,0.099,GOLD if pilot==pair.source else MOSS,0.69)
		Ink.line(out,post+axis*0.24,post+axis*0.29-UP*(0.282+sign_*lean),0.068,COPPER,0.19)
