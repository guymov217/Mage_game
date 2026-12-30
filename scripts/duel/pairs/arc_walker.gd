extends "res://scripts/duel/pairs/clutter_walker.gd"
## The old pilot cannot reclaim damage or credit after a real seizure.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
var stored := 0.0
var quiet_until := 0.0


func _enemy(f: Fighter) -> bool:
	return is_instance_valid(pilot) and super(f) and Garden.still_opposed(pilot,f) and not pair.other_gust(f) and not pair.blocked.has(f.get_instance_id())


func seize(who: Fighter) -> void:
	if dead or not is_instance_valid(who) or who is Creature or not Garden.still_opposed(pilot,who) or not pair.court.is_ancestor_of(who):
		return
	if pair.duel==null:
		retire()
		return
	super(who)


func _hit(p: SolidPieces.Piece,contact: Dictionary) -> void:
	if dead or pair.retired or contact.get("collider")!=self or p.ward_hit or not contact.get("first",false) or p.cast==pair.cast_id:
		return
	if p.school=="earth":
		pair.note("grounded",global_position)
		retire()
	elif p.school=="lightning":
		feed()
	else:
		super(p,contact)


func feed() -> void:
	if dead or pair.retired or pair.age<quiet_until or not is_instance_valid(pilot) or not pilot.alive:
		return
	quiet_until = pair.age+float(pair.cfg.refill_s)
	stored = minf(Tuning.f("combo.lt_anim.store_max"),stored+float(pair.cfg.feed_k))
	pair.note("bank",stored)
	pair.cue("fuse_spit",global_position)


func paint(out: Array,t: float) -> void:
	super(out,t)
	if dead:
		return
	var a := global_position+UP*0.22
	var k := stored/Tuning.f("combo.lt_anim.store_max")
	var tip := a+UP*(0.21+0.24*k)
	for i: float in [-1.0,1.0]:
		var b := a+side*i*0.16
		var end := tip+side*i*0.086
		Ink.line(out,b,end,0.083,STEEL,0.49)
		out.append(VoxelShape.cube(end,0.126,GOLD,0.9+k*1.7))
		if k>0.0:
			pair.flash(out,end,tip+UP*0.17,GOLD,1.07+i*0.21,14)
