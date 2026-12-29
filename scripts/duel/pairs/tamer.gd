extends "res://scripts/duel/pairs/psychic_gaze.gd"
## Only the owner who actually sees the lens can lose a summon. An
## animal passing through a live pane can be claimed on a later frame.
const Pack := preload("res://scripts/duel/pairs/turned_pack.gd")
var pack := []
var pets := []
var birds := []
var watchers := []
var next_check := 0.0
var quiet := false
var claimed := {}


func start() -> void:
	lasting = true
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	super()
	gaze = gaze.duplicate()
	gaze.coat_m = float(cfg.coat_m)


func core() -> Color:
	return Pack.HONEY


func can_bite(f: Fighter,single := 0) -> bool:
	if retired or not is_instance_valid(f) or not f.alive or not home.can_hit(f) or f==source or DuelDodge.passing(f):
		return false
	if blocked.has(f.get_instance_id()) or (single!=0 and f.get_instance_id()!=single) or left_for(f)<=0.085:
		return false
	return int(f.memory.get("summoner",-1))!=source.slot if f is Creature else not friend(f)


func _strike_eye(f: Fighter) -> bool:
	return can_bite(f) and super(f)


func gazed(f: Fighter,_brow: VoxelPart,at: Vector3,first: bool) -> void:
	if not first:
		return
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	var group := spec.form in ["burst","nova"]
	var middle := feet_point()+UP*0.57 if spec.form=="nova" else at
	var r := float(cfg.nova_m if spec.form=="nova" else cfg.tame_m)
	Pack.claim(self,f,middle,r,group,true)
	if spec.form=="wall":
		watchers.append(f)


func relinquish(body: Node3D) -> void:
	pets.erase(body)
	birds.erase(body)
	for q: Dictionary in pack.duplicate():
		if q.actor==body:
			pack.erase(q)
	if body.get_meta(Pack.NAME,-1)==get_instance_id():
		body.remove_meta(Pack.NAME)


# Original collision callbacks remain on the same physical bodies.
func unload(body: Node3D) -> void:
	relinquish(body)


func unpin(body: Node3D) -> void:
	relinquish(body)


func repel(body: Node3D) -> void:
	for q: Dictionary in pack.duplicate():
		if q.actor==body:
			Pack.end(self,q,"scared")


func crystal(body: Node3D) -> void:
	repel(body)


func diminish(body: Node3D) -> void:
	body.hp = minf(float(body.hp),float(cfg.hp)*0.42)


func unbind(body: Node3D) -> void:
	repel(body)


func take_contact(body: Node3D,_school: String,_kind: String,damage: float) -> void:
	body.hp -= damage
	if body.hp<=0.0:
		body.retire("slain")


func bite(q: Dictionary,p: VoxelPart,at: Vector3) -> void:
	var f: Fighter = q.foe
	if not can_bite(f) or not is_instance_valid(p) or p.severed or p.missing or p.fighter!=f:
		return
	if warded(f,q.dir,at,"beasts"):
		Pack.end(self,q,"repelled")
		return
	var id := f.get_instance_id()
	var amount := budget*float(cfg.bite_k)*Tuning.f("combo.payload_share")
	var h := blow(f,p,at,q.dir,amount,"beasts","cut")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*sqrt(clampf(spec.power,0.4,1.48)))
	if spec.form!="imbue" and not claimed.has(id):
		var look := Pack.Etch.pay(false)
		look.colors = [Pack.MAGENTA,Pack.CREAM,Pack.INK]
		pay_off(f,q.dir,float(cfg.kick_mps)/maxf(0.1,Tuning.f("knockback.gain_hit")),look,"beasts")
	claimed[id] = true
	q.spent = true
	if spec.form!="beam":
		q.end = minf(q.end,age+0.26)
	note("bite",p)
	note("attacker",q.actor.get_instance_id())
	splash(at,UP,9,2.53,0.077,[Pack.MAGENTA,Pack.CREAM],0.72)
	cue("impact_air_body",at)


func _crossings() -> void:
	if pane.is_empty() or age<next_check:
		return
	next_check = age+float(cfg.read_s)
	var border: Vector3 = pane.side*float(pane.r)
	for f: Fighter in watchers.duplicate():
		if not can_bite(f):
			watchers.erase(f)
			continue
		if not facing(f):
			continue
		for q: Dictionary in Pack.candidates(self,f,pane.at,float(pane.r)+1.7):
			var a: Vector3 = q.body.global_position
			var closest := Geometry3D.get_closest_point_to_segment(a,pane.at-border,pane.at+border)
			if (a-closest).slide(UP).length()<0.59 and absf(a.y-closest.y)<1.56:
				Pack.bind(self,f,q.body,q.old)


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	_crossings()
	for q: Dictionary in pack.duplicate():
		Pack.step(self,q,dt)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired or school!="psychic":
		return
	for q: Dictionary in pack.duplicate():
		if not Pack.live(self,q) or age-float(q.born)<0.025:
			continue
		var a: Vector3 = q.actor.global_position+(Vector3.ZERO if q.air else UP*0.26)
		if a.distance_to(at)<=r and Pack.clean(self,q.actor,a,at):
			Pack.end(self,q,"scared")


func busy() -> bool:
	return super() or not pack.is_empty()


func retire() -> void:
	if retired:
		return
	super()
	for q: Dictionary in pack.duplicate():
		Pack.end(self,q,"released")
	watchers.clear()


func _exit_tree() -> void:
	retire()
	super()


func paint(out: Array) -> void:
	super(out)
	var t := 0.0 if quiet else age
	for q: Dictionary in pack:
		if not Pack.live(self,q):
			continue
		var a: Vector3 = q.actor.global_position+(Vector3.ZERO if q.air else UP*0.26)
		Pack.draw(out,a,q.dir,t,0.0 if quiet else q.path,q.air,false,0.71 if q.spent else 1.0)
		if age<q.ready:
			Lens.lens(out,a+UP*0.59,q.dir.cross(UP),UP,0.271,t,Pack.HONEY)
