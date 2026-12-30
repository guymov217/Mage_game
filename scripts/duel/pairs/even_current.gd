extends "res://scripts/duel/pairs/plate_arc.gd"
## Same budget fraction on every actual conductor. Skipped bodies,
## open ground and broken links cannot relay a concealed second hit.
var levelled := true
var tips := []


func eligible(f: Fighter) -> bool:
	if not super(f):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		return summoner_slot<0 or (summoner_slot!=source.slot and not SpellHits.teammate(summoner_slot,source))
	return true


func others() -> Array:
	var bodies := super()
	if spec.form!="rune":
		return bodies
	# Elect the first hostile foot before recording or settling a step.
	return bodies.filter(func(f):return eligible(f))


func release_look() -> Dictionary:
	return {"chunks":[WHITE,GOLD],"sparks":[VIOLET,WHITE],"light":WHITE,"n":15}


func zap(f: Fighter,p: VoxelPart,a: Vector3,d: Vector3,k: float,linked: bool) -> bool:
	if not eligible(f):
		return false
	var first := not struck.has(f.get_instance_id())
	var unit := minf(1.0,Tuning.f("combo.payload_share")*Tuning.f("spell.arcane_payload_power"))
	var gain := unit if levelled else (minf(k,Tuning.f("combo.chain_link_share")) if linked else minf(k,Tuning.f("combo.payload_share")))
	if not super(f,p,a,d,gain,linked):
		return false
	if first:
		tips.append({"p":p,"born":age,"link":linked,"k":gain})
		note("jump" if linked else "first",gain)
		if linked:
			cue("brand_clang",a)
	return true


func _answer() -> void:
	super()
	# A coat can reach another actual grabber. Ordinary bystanders
	# cannot be charged just for standing close to the initial reply.
	if spec.form!="imbue" or due.is_empty() or not is_instance_valid(source):
		return
	var target := int(due[0].get("only",0))
	for actor: Node in get_tree().get_nodes_in_group(&"pair_grips"):
		if not actor is Grip or actor.done or actor.f!=source or not is_instance_valid(actor.pair):
			continue
		var f: Fighter = actor.pair.source
		if not eligible(f) or f.get_instance_id()==target:
			continue
		var at := source.torso.global_position
		var p := brushes(f,at,float(cfg.reach_m))
		if is_instance_valid(p) and sees(at,p.global_position) and quota>0:
			queue(at,p.global_position,Tuning.f("combo.payload_share"),f.get_instance_id())
			quota -= 1


func _collapse(at: Vector3,r: float) -> bool:
	for q: Dictionary in due:
		if near_line(q.a,q.b,at,r):
			return true
	for point: Vector3 in posts:
		if near_line(point,point+UP*1.58,at,r):
			return true
	if not trap.is_empty() and near_line(trap.at,trap.at+UP*0.33,at,r):
		return true
	if not jet.is_empty() and near_line(jet.from,jet.to,at,r):
		return true
	return coat>0.0 and is_instance_valid(source) and near_line(ev.tip,source.torso.global_position,at,r)


func felt(school: String,at: Vector3,r: float,power: float,from_: Vector3) -> void:
	if school=="space" and not retired and levelled and _collapse(at,r):
		levelled = false
		note("broken_share",at)
		cue("hand_open",at)
	super(school,at,r,power,from_)


func tick_images(_dt: float) -> void:
	tips = tips.filter(func(q):return age-float(q.born)<float(cfg.fork_s) and is_instance_valid(q.p))


func lingering() -> bool:
	return not tips.is_empty()


func end_images() -> void:
	tips.clear()


func paint(out: Array) -> void:
	super(out)
	if levelled:
		for q: Dictionary in arcs:
			var n: Vector3 = q.a.direction_to(q.b).cross(UP).normalized()*0.071
			flash(out,q.a+n,q.b+n,WHITE,1.17,5)
	for q: Dictionary in tips:
		if not is_instance_valid(q.p) or q.p.missing or q.p.severed:
			continue
		var at: Vector3 = q.p.global_position
		var side := flat_aim().cross(UP)
		var reach := 0.21+0.23*float(q.k)
		for i: int in [-1,1]:
			Ink.line(out,at-side*reach+UP*i*0.11,at+side*reach+UP*i*0.11,0.062,WHITE if q.link else GOLD,1.13)
