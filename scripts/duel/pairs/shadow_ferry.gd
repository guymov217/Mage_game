extends RefCounted
## One coherent draw per gate. Re-query each live collection on every
## intake beat so an expired parcel is never revived by a stale reference.
const Mist := preload("res://scripts/duel/pairs/steam.gd")
const Door := preload("res://scripts/duel/pairs/portal_mouth.gd")
const Smoke := preload("res://scripts/duel/pairs/flank_smoke.gd")
const Mix := preload("res://scripts/spells/spell_mix.gd")
const UP := Vector3.UP


static func _append(out: Array, row: Dictionary, key: String, kind: String, rise := 0.0) -> void:
	if row.has(key) and not row.has("host"):
		out.append([row,key,kind,rise])


static func _live(c: Node) -> Array:
	var out := []
	if is_instance_valid(c.court.matter):
		for row: Dictionary in c.court.matter.clouds:
			if row.get("kind","") in ["smoke","steam","fog"] and float(row.get("density",0.0))>0.0:
				_append(out,row,"centre","cloud")
	for other: Node in c.home._alive():
		if other==c or other.retired:
			continue
		var key: String=other.spec.subject+"+"+other.spec.payload
		if key in ["fire+shadow","air+shadow"] and "banks" in other and other.has_method("height"):
			for bank: Dictionary in other.banks:
				if other.age>=float(bank.get("release",0.0)) and other.age<float(bank.get("ends",bank.get("end",INF))):
					_append(out,bank,"at","bank",other.height(bank))
		if key in ["sound+shadow","space+shadow"] and "clouds" in other:
			for row: Dictionary in other.clouds:
				if other.age>=float(row.armed) and other.age<float(row.end):
					_append(out,row,"at","mirror")
		# Move whole, free clouds, not coats, armour, a portal, a
		# live time field or a charged Wall with fixed warning posts.
		if key=="illusion+shadow" and other.spec.form!="imbue" and "fog" in other and not other.fog.is_empty() and other.age<float(other.fog.end):
			_append(out,other.fog,"at","troupe")
		if key=="size+shadow" and "plumes" in other:
			for q: Dictionary in other.plumes:
				if not q.walking and other.age<float(q.end) and float(q.h)>0.06:
					_append(out,q,"at","chimney",float(q.peak))
		if key=="gravity+shadow" and "banks" in other:
			for q: Dictionary in other.banks:
				if other.age>=float(q.pale) and other.age<float(q.end) and float(q.depth)>=0.066:
					_append(out,q,"at","low",other._height(q))
		if key=="time+shadow" and "remnants" in other:
			for q: Dictionary in other.remnants:
				if q.loose and other.age>=float(q.pale) and other.age<float(q.end):
					_append(out,q,"a","mirror")
		if key in ["shadow+lightning","shadow+levitation"] and "mounts" in other:
			for q: Dictionary in other.mounts:
				if not q.alive or q.kind in ["coat","wall","raise"] or other.age<float(q.armed) or other.age>=float(q.end):
					continue
				if key=="shadow+lightning" and q.conducting:
					_append(out,q,"at","charge")
				elif key=="shadow+levitation" and q.dropped<0.0:
					_append(out,q,"foot","lid",Tuning.f("combo.smoke_lid.height_m")+float(other.cfg.plane_m))
		for child: Node in other.get_children():
			if child is Mist:
				for parcel: Dictionary in child.parcels:
					_append(out,parcel,"at","parcel")
	var spells: Node=c.court.get_node_or_null("DuelSpells")
	if is_instance_valid(spells):
		for actor: Node in spells.get_children():
			if not actor is Mix or actor.is_queued_for_deletion() or actor.kind not in ["steam_cloud","steam_lane","grit"]:
				continue
			for row: Dictionary in actor.active:
				if actor.age>=float(row.born) and actor.age<float(row["until"]) and row.shape in ["cloud","corridor","vortex"]:
					_append(out,row,"at","vapour")
	for plume: Dictionary in c.home.scar.plumes:
		if c.home.scar.age<float(plume.t0)+float(plume.life):
			_append(out,plume,"at","plume")
	return out


static func _send(c: Node, g: Dictionary, row: Dictionary, key: String, kind: String, rise: float, reach: float) -> bool:
	var best := {"range_m":reach}
	Smoke._nearest(c,g,best,row,key,kind,rise)
	if not best.has("row"):
		return false
	var old: Vector3=row[key]
	var to: Vector3=best.to
	var end_key := "b" if kind=="mirror" else ("to" if kind=="vapour" and row.shape=="corridor" else "")
	if end_key!="" and row.has(end_key) and not c.sees(to,to+(row[end_key]-old)):
		return false
	# The first pass is the exit puff. The second grants one timed
	# intake window for the full cloud stream, never a third opening.
	if not g.has("siphon"):
		if not Door.pass_once(c,g):
			return false
		g["siphon"]=true
	if end_key!="" and row.has(end_key):
		row[end_key]+=to-old
	if kind=="lid":
		row.seed+=to-old
		row.at+=to-old
		row.plane+=to-old
	elif kind=="charge":
		row.foot=g.at
	elif kind=="low":
		row.dir=g.dir
		# The intake is a displacement, not new forward travel.
		row.run=0
	row[key]=to
	row["flank_trips"]=int(row.get("flank_trips",0))+1
	row["pipe_cast"]=c.cast_id
	if row.has("origin"):
		row.origin+=to-old
	if kind=="parcel":
		var v: Vector3=row.vel
		row.vel=g.dir*minf(2.14,v.slide(UP).length())+UP*maxf(0.0,v.y)
	if kind=="bank" and row.has("track"):
		row.dir=g.dir
		row.lofted=false
	if c.air_marks.size()<12:
		c.air_marks.append({"a":old,"b":to,"d":g.dir,"born":c.age,"last":float(c.age)+0.41,"smoke":true,"out":g.exit})
	c.note("cloud",{"from":old,"to":to,"kind":kind})
	c.note("moved",int(c.told.get("moved",0))+1)
	c.cue("bubble_out",g.exit)
	return true


static func draw_in(c: Node, live: Array) -> void:
	if live.is_empty():
		return
	var cap := Tuning.f("combo.cloud_pipe.radius_m")
	var reach := cap*clampf((float(c.age)-float(live[0].due)+0.11)/0.88,0.14,1.0)
	var cursor := int(c.told.get("moved",0))
	for q: Array in _live(c):
		if q[0].get("pipe_cast",-1)==c.cast_id or (q[0][q[1]] as Vector3).distance_to(c.ev.tip)>reach+1.0:
			continue
		for i: int in live.size():
			var g: Dictionary=live[(cursor+i)%live.size()]
			if _send(c,g,q[0],q[1],q[2],q[3],reach):
				cursor+=1
				break
