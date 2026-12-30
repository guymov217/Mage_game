extends "res://scripts/duel/pairs/clutter_walker.gd"
## The blood keeps the moving material alive. It cannot be stolen to
## keep its original caster's damage budget while fighting for a rival.
var dries := 0.0
var next_soak := 0.0
var soaked_at := -1.0


func _enemy(f: Fighter) -> bool:
	return super(f) and pair.eligible(f)


func wet_again() -> void:
	if dead or pair.retired or pair.age>=dries or is_equal_approx(soaked_at,pair.age):
		return
	dries = minf(finish_at,maxf(dries,pair.age+Tuning.f("combo.blood_animation.wet_s"))+float(pair.cfg.rewet_s))
	soaked_at = pair.age
	pair.note("rewet",origin_id)


func dry(why: String) -> void:
	if dead:
		return
	if is_instance_valid(pair):
		pair.note(why,origin_id)
	retire()


func _hit(p: SolidPieces.Piece,contact: Dictionary) -> void:
	if dead or not is_instance_valid(pair) or pair.retired or contact.get("collider")!=self or p.ward_hit or not contact.get("first",false) or p.cast==pair.cast_id:
		return
	if p.school in ["air","fire","necromancy"]:
		dry("unbound" if p.school=="necromancy" else "dried")
	elif p.school=="water":
		wet_again()
	else:
		super(p,contact)


func step(dt: float) -> void:
	if dead:
		return
	if not is_instance_valid(pair) or pair.retired or not is_instance_valid(pilot) or pilot!=pair.source or not pilot.alive:
		retire()
		return
	if pair.age>=dries or pair.age>=finish_at:
		dry("dried")
		return
	if pair.age>=next_soak:
		next_soak = pair.age+float(pair.cfg.step_s)
		if pair.home.soaked(global_position-UP*0.37):
			wet_again()
	var flow := clampf((dries-float(pair.age))/0.83,0.31,1.0)
	super(dt*flow)


func paint(out: Array,t: float) -> void:
	if dead or not is_instance_valid(pair):
		return
	super(out,t)
	var still: bool = pair.calm
	var flow := clampf((dries-float(pair.age))/Tuning.f("combo.blood_animation.wet_s"),0.0,1.0)
	var tint := Color("541529").lerp(Color("ee2d4f"),flow)
	for i in range(-2,3):
		var a := global_position+side*i*0.092+UP*0.13
		var u := 0.34 if still else fposmod(t*2.44+i*0.37,1.0)
		Ink.line(out,a-axis*0.147,a+axis*0.129,0.106,tint,0.73)
		var tip := a+axis*0.153-UP*0.54*u*u
		Ink.line(out,tip,tip-UP*0.072,0.068*maxf(0.47,flow),tint,0.61)
