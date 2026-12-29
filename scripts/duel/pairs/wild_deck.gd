extends "res://scripts/duel/pairs/menagerie_draw.gd"
## With no summon space, a tooth rides inside a direct body. It must
## spend its own reserved share on the exact limb the native impact hit.
var bitten := {}
var teeth := []
var closing := {}


func _play(card: Dictionary,index: int,total: int) -> void:
	var total_J := budget
	if ticket.stock==0:
		budget *= 1.0-float(cfg.fang_k)
	super(card,index,total)
	budget = total_J


func _landed(f: Fighter) -> void:
	super(f)
	if retired or not is_instance_valid(source) or not is_instance_valid(f) or not f.alive or f==source or ticket.stock!=0:
		return
	var id := f.get_instance_id()
	if bitten.has(id) or not struck.has(id) or blocked.has(id) or not home.can_hit(f) or DuelDodge.passing(f):
		return
	if f is Creature:
		if int(f.memory.get("summoner",-1))==source.slot:
			return
	elif friend(f):
		return
	for c: Node in _live_plays():
		var q: Dictionary = c.get_meta(&"direct_fang",{})
		if q.get("f")!=f or not is_instance_valid(q.get("p")) or q.p.fighter!=f or q.p.severed or q.p.missing:
			continue
		var dir: Vector3 = q.d
		if dir.is_zero_approx():
			dir = flat_aim()
		bitten[id] = true
		# HitQueue combines simultaneous blows on the same part. Close the
		# tooth only after the original paid blow has actually landed.
		if not q.has("impact") or not is_instance_valid(HitQueue.current):
			return
		closing[id] = {"impact":q.impact,"p":q.p,"f":f,"local":q.p.to_local(q.a),
			"d":dir.normalized(),"until":age+0.25,"landed":false}
		if not HitQueue.current.landed.is_connected(_on_body_blow):
			HitQueue.current.landed.connect(_on_body_blow)
		return


func _on_body_blow(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	var q: Dictionary = closing.get(f.get_instance_id(),{})
	if not q.is_empty() and q.impact==h and q.p==p and not result.is_empty():
		q.landed = true


func step(dt: float) -> void:
	super(dt)
	if retired or closing.is_empty():
		return
	for id: int in closing.keys():
		var q: Dictionary = closing[id]
		if not q.landed and age<q.until:
			continue
		closing.erase(id)
		if not q.landed or not is_instance_valid(q.f) or not is_instance_valid(q.p):
			continue
		var f: Fighter = q.f
		var p: VoxelPart = q.p
		if not f.alive or p.fighter!=f or p.severed or p.missing or blocked.has(id) or not home.can_hit(f) or DuelDodge.passing(f):
			continue
		var at := p.to_global(q.local)
		var dir: Vector3 = q.d
		var h := strike(f,p,at,dir,budget*float(cfg.fang_k),"beasts","cut")
		if h==null:
			continue
		h.set_meta(&"bone_safe",true)
		h.set_meta(&"school_trial",true)
		h.set_meta(&"crush",float(cfg.fang_m))
		SpellHits.set_edge(h,dir.cross(UP)*0.09)
		teeth.append({"at":at,"d":dir,"start":age})
		note("fang",p)
		cue("impact_air_body",at)
	if closing.is_empty() and is_instance_valid(HitQueue.current) and HitQueue.current.landed.is_connected(_on_body_blow):
		HitQueue.current.landed.disconnect(_on_body_blow)


func _marks(out: Array) -> void:
	super(out)
	if ticket.is_empty():
		return
	if age<float(cfg.mark_s):
		var d := flat_aim()
		var side := d.cross(UP)
		for i: int in int(ticket.stock):
			var u := smoothstep(0.0,float(cfg.mark_s),age)
			var at := ev.tip+d*(0.33+u*1.56)+side*(float(i)-0.5*float(ticket.stock-1))*0.45
			_crease(out,at,d,u,Die.color(ticket.tickets[i%ticket.tickets.size()].id))
	for q: Dictionary in teeth:
		var u := (age-float(q.start))/0.27
		if u>=1.0:
			continue
		var a: Vector3 = q.at-q.d*(0.18-u*0.13)
		for s: float in [-1.0,1.0]:
			var jaw := a+UP*s*(0.18-0.12*sin(u*PI))
			Etch.line(out,a-q.d*0.12,jaw,0.073,PINK)
			Etch.line(out,jaw,jaw+q.d*0.11-UP*s*0.126,0.063,VELLUM)
