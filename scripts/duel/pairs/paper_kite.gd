extends "res://scripts/duel/pairs/mirage_wind.gd"
## The gust owns the wound and drive. One piece of real cloth or paper
## can catch that same wind, fold around the brow and flap like a beak.
const Rag := preload("res://scripts/duel/pairs/cloth_stock.gd")
const Quota := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Wake := preload("res://scripts/duel/pairs/shadow_bound.gd")
const Brow := preload("res://scripts/duel/pairs/psychic_sight.gd")
const Mask := preload("res://scripts/duel/pairs/veil.gd")
const COPPER := Color("d58343")
const CREAM := Color("ffe7b3")
const FOLD := Color("bd5849")
var kite := {}
var spent := false


func release_look() -> Dictionary:
	return {"chunks":[MINT,CREAM,COPPER],"sparks":[WHITE,CREAM],"light":MINT,"n":12}


func trace_look() -> Dictionary:
	var look := super()
	look.colors = [WHITE,MINT,COPPER]
	return look


func _near_lane(q: Dictionary,at: Vector3,hit: Vector3) -> bool:
	if spec.form=="imbue":
		return true
	if q.is_empty():
		return at.distance_to(hit)<=float(cfg.fold_m)
	if q.ring:
		return (at-q.from).slide(UP).length()<=float(q.far) and absf(at.y-q.from.y)<1.78
	var delta: Vector3 = at-q.from
	var along := delta.dot(q.dir)
	if along<=0.0 or along>float(q.far):
		return false
	var width := along*tan(float(q.half)) if float(q.half)>0.0 else float(q.r)
	return delta.slide(q.dir).length()<=width+0.156


func _gather(q: Dictionary,hit: Vector3) -> Array:
	var mouth_: Vector3 = q.get("from",hit)
	var choices := Rag.stock(self,hit)
	if spec.form!="imbue":
		var book := Rag.Loose.nearest(court,mouth_,false,true,float(Tuning.value("combo.animation").prop_reach))
		if not book.is_empty():
			for item: Dictionary in [book]+book.pages:
				if item.kind=="paper" or item.model.contains("book"):
					var edge: Vector3 = item.at
					if item.body is Breakable:
						var size := Growth.box_of(item.body).size
						edge += edge.direction_to(hit)*(size.length()*0.5+0.05)
					choices.append({"at":edge,"kind":"page","prop":item})
	var out := []
	for item: Dictionary in choices:
		if _near_lane(q,item.at,hit) and (item.kind=="page" or sees(mouth_,item.at)) and sees(hit,item.at):
			item.dist = hit.distance_squared_to(item.at)
			out.append(item)
	out.sort_custom(func(a,b):return a.dist<b.dist)
	return out


func begin(f: Fighter,d: Vector3,q: Dictionary) -> void:
	super(f,d,q)
	if spent or not valid_foe(f) or (f is Creature and f.boss) or home.blinded(f) or not is_instance_valid(Brow.brow(f)):
		return
	if not Quota.enough(self):
		note("full")
		return
	var hit := Brow.point(f)
	for stock: Dictionary in _gather(q,hit):
		var slot := Wake.Token.new()
		slot.owner_cast = self
		slot.set_meta(&"raised_by",source.get_instance_id())
		court.add_child(slot)
		var ok := Rag.Loose.take(stock.prop) if stock.kind=="page" else Rag.take(self,stock)
		if not ok:
			slot.owner_cast = null
			slot.retire()
			continue
		spent = true
		var way := d.slide(UP).normalized()
		var origin: Vector3 = stock.at
		var flight := clampf(origin.distance_to(hit)/float(cfg.kite_mps),0.19,0.81)
		kite = {"slot":slot,"stock":stock,"f":f,"at":origin,"born":age,"end":age+flight,"flight":flight,
			"axis":flat_aim() if way.is_zero_approx() else way,"phase":"flying","held":0.0,"veil":null,
			"hp":float(cfg.cloth_hp)*Tuning.f("combo.payload_share"),"token":-1.0}
		if duel==null:
			home.room.d.projectiles.register_summon(slot)
		note("lifted",stock.kind)
		cue("snow_wind",origin)
		return
	note("bare",hit)


func _wrap(f: Fighter) -> void:
	var duration := minf(Tuning.f("rune.control_max_s"),Tuning.f("combo.kite.wrap_s")*float(home.room.dazes(f))*clampf(spec.power,0.76,1.0))
	if home.blinded(f) or Knockback.guarded(f) or duration<0.06 or Tuning.i("combo.zone_control_hits")<1 or warded(f,kite.axis,kite.at,"animation") or not RuneTrap.claim_control(f,duration):
		_release("resisted")
		return
	home.blind(f,duration)
	kite.token = f.get_meta(&"pair_blind")
	kite.phase = "wrapped"
	kite.end = age+duration
	if not f is Creature and home.room.mine(f) and DisplayServer.get_name()!="headless":
		var v := Mask.over(home,home.room,f,Tuning.value("light.glare"),duration,quiet)
		v.layers = MagisterCam.caster_layer(f.slot)
		(v.material_override as ShaderMaterial).set_shader_parameter("rime",COPPER)
		kite.veil = v
	note("wrapped",f.get_instance_id())
	cue("hand_close",kite.at)


func _tearing(f: Fighter) -> bool:
	if f is Creature:
		return false
	var hand: Caster = home.room.hand(f.slot)
	if not is_instance_valid(hand) or not is_instance_valid(hand.input) or not hand.input.ward_held() or hand.input.drawing:
		return false
	var free_side := "L" if hand.wizard.wand_side()=="R" else "R"
	return CastBody.hand_there(hand.wizard,free_side) and not hand.wizard.hauled.has(free_side)


func plume(dt: float) -> void:
	if kite.is_empty():
		return
	if not is_instance_valid(kite.slot) or not is_instance_valid(kite.f) or not valid_foe(kite.f) or not is_instance_valid(Brow.brow(kite.f)):
		_release("miss")
		return
	var f: Fighter = kite.f
	var goal := Brow.point(f)
	if not goal.is_finite():
		_release("lost")
		return
	if kite.phase=="flying":
		var u := clampf((age-float(kite.born))/float(kite.flight),0.0,1.0)
		var origin: Vector3 = kite.stock.at
		var point := origin.lerp(goal,u)+(UP*0.93+side*0.42)*sin(u*PI)
		if not sees(kite.at,point) or point.distance_to(kite.at)>float(cfg.kite_mps)*dt*2.41+0.22:
			_release("cover")
			return
		kite.at = point
		if u>=1.0:
			_wrap(f)
		return
	kite.at = goal
	if age>=float(kite.end) or f.get_meta(&"pair_blind",-1.0)!=kite.token:
		_release("loose")
		return
	kite.held = float(kite.held)+dt if _tearing(f) else 0.0
	if float(kite.held)>=Tuning.f("combo.kite.tear_s"):
		_release("hand")


func _release(why: String) -> void:
	if kite.is_empty():
		return
	var q := kite
	kite = {}
	if q.phase=="wrapped" and is_instance_valid(q.f) and q.f.get_meta(&"pair_blind",-1.0)==q.token:
		q.f.remove_meta(&"pair_blind")
	if is_instance_valid(q.veil):
		q.veil.hide()
		q.veil.queue_free()
	if q.stock.kind!="page":
		Rag.release(self,q.stock)
	if is_instance_valid(q.slot) and not q.slot.is_queued_for_deletion():
		q.slot.owner_cast = null
		q.slot.retire()
	if why!="retired" and not retired and is_inside_tree():
		splash(q.at,UP,12,1.34,0.064,[COPPER,CREAM,MINT],0.21)
		cue("hand_open",q.at)
		note("freed",why)


func evicted(slot: Node) -> void:
	if not kite.is_empty() and kite.slot==slot:
		_release("evicted")


func _touching(at: Vector3,r: float) -> bool:
	return not kite.is_empty() and at.distance_to(kite.at)<=r+0.29 and sees(at,kite.at)


func flame(at: Vector3,r: float) -> void:
	if _touching(at,r):
		_release("fire")


func blade(a: Vector3,b: Vector3,r: float) -> void:
	if not kite.is_empty() and lit(a,b,kite.at,r+0.29):
		_release("cut")


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	super(school,at,r,energy,from_)
	if not _touching(at,r):
		return
	if school=="necromancy":
		_release("unmade")
	elif school not in ["fire","blades"] and energy>0.0:
		kite.hp -= energy
		if float(kite.hp)<=0.0:
			_release("torn")


func linger() -> bool:
	return not kite.is_empty()


# WindLane unlaces an empty coat every tick. The page flies independently
# after release. Only retirement or tree exit should tear down its siblings.
func retire() -> void:
	super()
	_release("retired")


func _exit_tree() -> void:
	_release("retired")
	super()


func paint(out: Array) -> void:
	super(out)
	if kite.is_empty():
		return
	var t := 0.0 if quiet else age
	var z: Vector3 = kite.axis
	var x := z.cross(UP)
	var a: Vector3 = kite.at
	var tied: bool = kite.phase=="wrapped"
	for j in 13:
		var u := (j-6.0)/6.0
		var mid := a+x*u*0.462+UP*(0.119*sin(4.0*u+t*11.0)-0.09*absf(u))
		if tied:
			mid = a+(x*sin(u*2.33)-z*cos(u*2.33))*0.252
		for i in 5:
			var off := i-2.0
			var p := mid+UP*off*(0.067 if tied else 0.088)+z*0.025*sin(i*1.51+t*6.0+u)
			out.append(VoxelShape.cube(p,0.093,COPPER if i==0 or i==4 else FOLD if j%4==0 else CREAM,0.44))
		if absf(u)>0.98:
			var prior := mid
			for n in 8:
				var b := mid-z*n*0.068+x*u*n*0.032+UP*(0.128*sin(t*14.0+n*1.12)-n*0.019)
				Ink.line(out,prior,b,0.059,COPPER if n%3 else WHITE,0.61)
				prior = b
	var beak := a-z*0.31
	for s: float in [-1.0,1.0]:
		Ink.line(out,beak,beak-z*0.129+UP*s*(0.056+0.032*sin(t*13.0)),0.063,COPPER,0.81)
		out.append(VoxelShape.cube(beak+x*s*0.092+UP*0.084,0.06,FOLD,0.4))
