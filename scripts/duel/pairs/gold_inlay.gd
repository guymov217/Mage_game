extends RefCounted
## A patch and a whole fitting cannot own the same metal, cloth or
## surviving cells twice. All local points remain attached to that mesh.
const Plate := preload("res://scripts/duel/pairs/forge_contact.gd")
const LEAF := &"ord_leaf_gold"


static func bind(c: Node,f: Fighter,p: VoxelPart,at: Vector3,cell: Dictionary,whole: bool,r: float) -> Dictionary:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return {}
	var q := {"f":f,"p":p,"lp":p.to_local(at),"whole":whole,"cell":cell,"cloth":null,"live":{},"base":"","kg":0.0}
	if not cell.is_empty():
		if cell.f!=f or cell.p!=p or not Plate.take(c,cell,whole):
			return {}
		var ad: Dictionary = cell.ad
		q.base = ad.mat
		if whole:
			for i: int in ad.on.size():
				if ad.on[i]:
					q.live[i] = ad.pts[i]
			ad.mat = "gold"
			f._armor_dirty = true
			f.armor_changed()
		else:
			for row: Array in f._armor_near(p,q.lp,r):
				if is_same(row[0],ad) and not ad.get("anvil",{}).has(row[1]):
					q.live[int(row[1])] = ad.pts[row[1]]
			ad["leaf_gold_lease"] = q.live
		q.lp = cell.lp
	else:
		var cloth := ClothLayer.surface(p) if not f is Creature else null
		if is_instance_valid(cloth) and cloth.live() and not cloth.has_meta(LEAF):
			var near := cloth.lay.near(q.lp,r)
			var closest := r
			for i: int in near:
				if not cloth.is_cloth(i) or cloth.opened(i) or not cloth.over_live(i):
					continue
				var gap := p.to_local(at).distance_to(cloth.lay.pos[i])
				if gap<=closest:
					closest = gap
					q.lp = cloth.lay.pos[i]
				q.live[i] = cloth.lay.pos[i]
			if whole and not q.live.is_empty():
				for i: int in cloth.lay.n:
					if cloth.is_cloth(i) and not cloth.opened(i) and cloth.over_live(i):
						q.live[i] = cloth.lay.pos[i]
			if not q.live.is_empty():
				q.cloth = cloth
				cloth.set_meta(LEAF,c.get_instance_id())
	if q.live.is_empty():
		release(c,q)
		return {}
	if whole:
		q.kg = minf(p.mass*0.43,float(c.cfg.max_kg))
		p.mass += float(q.kg)
	return q


static func valid(c: Node,q: Dictionary) -> bool:
	if q.is_empty() or not is_instance_valid(q.f) or not is_instance_valid(q.p) or not q.f.alive or q.p.fighter!=q.f or q.p.missing or q.p.severed:
		return false
	if not q.cell.is_empty():
		return Plate.attached(q.cell) and q.cell.ad.get("forge_owner",0)==c.get_instance_id() and (q.cell.ad.mat=="gold" if q.whole else is_same(q.cell.ad.get("leaf_gold_lease",{}),q.live))
	return is_instance_valid(q.cloth) and q.cloth.live() and q.cloth.get_meta(LEAF,0)==c.get_instance_id() and ClothLayer.surface(q.p,false)==q.cloth


static func attached(q: Dictionary,i: int) -> bool:
	if not q.cell.is_empty():
		return bool(q.cell.ad.on[i])
	return not q.cloth.opened(i) and q.cloth.over_live(i)


static func spot(q: Dictionary) -> Vector3:
	for i: int in q.live:
		if attached(q,i):
			return q.p.to_global(q.live[i])
	return Vector3.INF


static func covers(q: Dictionary,p: VoxelPart,at: Vector3,tolerance: float) -> bool:
	if p!=q.p:
		return false
	var lp := p.to_local(at)
	for i: int in q.live:
		if lp.distance_squared_to(q.live[i])<=tolerance*tolerance and attached(q,i):
			return true
	return false


static func release(c: Node,q: Dictionary) -> void:
	if not q.cell.is_empty() and q.cell.ad.get("forge_owner",0)==c.get_instance_id():
		var ad: Dictionary = q.cell.ad
		if q.whole and ad.mat=="gold":
			ad.mat = q.base
			if is_instance_valid(q.f):
				q.f._armor_dirty = true
				q.f.armor_changed()
		if not q.whole and is_same(ad.get("leaf_gold_lease",{}),q.live):
			ad.erase("leaf_gold_lease")
			ad.erase("leaf_gold")
		Plate.release(c,q.cell)
	if is_instance_valid(q.cloth) and q.cloth.get_meta(LEAF,0)==c.get_instance_id():
		q.cloth.remove_meta(LEAF)
	if float(q.kg)>0.0 and is_instance_valid(q.p):
		q.p.mass = maxf(0.01,q.p.mass-float(q.kg))
		q.kg = 0.0


## Hold the stream on its traced segments. A hand, turn, impact or missed
## endpoint always comes from the spell's own physics sample.
static func _thread(out: Array,a: Vector3,b: Vector3,ink: Color,edge: Color,phase: float,kind: int) -> void:
	if not a.is_finite() or not b.is_finite() or a.distance_squared_to(b)<0.0001:
		return
	var axis := a.direction_to(b)
	var side := axis.cross(Vector3.UP if absf(axis.y)<0.94 else Vector3.RIGHT).normalized()
	var n := clampi(ceili(a.distance_to(b)/0.086),1,244)
	for i: int in n:
		var u := (float(i)+0.5)/n
		var bright := fposmod(u*float(5+kind%4)-phase,1.0)<0.19
		var at := a.lerp(b,u)
		out.append(VoxelShape.cube(at,0.108 if bright else 0.093,edge if bright else ink,1.22 if bright else 0.88))
		if i%7==3 and u<0.94 and u>0.06:
			var sign_ := -1.0 if (i/7)%2 else 1.0
			var cut := side*sign_*0.073
			if kind%3==1:
				cut = side.rotated(axis,u*TAU*2.0+phase)*0.085
			elif kind%3==2:
				out.append(VoxelShape.cube(at-cut,0.041,edge,0.73))
			out.append(VoxelShape.cube(at+cut,0.052,edge,0.92))


static func filigree(c: Node,out: Array,marks: Array,channel: Dictionary,ink: Color,edge: Color,kind: int) -> void:
	if c.retired or c.has_meta(&"rolled_receipt"):
		return
	var quiet: bool = is_instance_valid(c.court.hud) and c.court.hud.reduce_motion
	var phase := 0.0 if quiet else float(c.age)*(1.32+0.08*kind)
	if c.spec.form=="wall" and kind in [2,4,10]:
		_wall_marks(c,out,kind,quiet)
	if not channel.is_empty() and channel.get("from") is Vector3 and channel.get("to") is Vector3:
		var origin: Vector3 = channel.from
		var tip: Vector3 = channel.to
		var last: Vector3 = channel.get("turn",origin)
		if last.is_finite():
			_thread(out,origin,last,ink,edge,phase,kind)
			_thread(out,last,tip,ink,edge,phase,kind)
			if channel.get("hit",{}).get("ward",false) and tip.distance_to(last)>0.24:
				var axis := last.direction_to(tip)
				var flank := axis.cross(Vector3.UP if absf(axis.y)<0.94 else Vector3.RIGHT).normalized()
				for sign_: int in [-1,1]:
					for step in 4:
						var arm := tip-axis*(0.043+step*0.041)+flank*sign_*(0.065+step*0.039)
						out.append(VoxelShape.cube(arm,0.073,Color("93e8ff"),1.1))
	for k in range(marks.size()-1,-1,-1):
		var q: Dictionary = marks[k]
		var u := (float(c.age)-float(q.time))/0.29
		if u>=1.0 or not is_instance_valid(q.p) or q.p.fighter!=q.target or q.p.severed or q.p.missing:
			marks.remove_at(k)
			continue
		var point: Vector3 = q.p.to_global(q.lp)
		var normal: Vector3 = (q.p.global_basis*q.nn).normalized()
		var side := normal.cross(Vector3.UP if absf(normal.y)<0.94 else Vector3.RIGHT).normalized()
		var count := 3 if quiet else 4+kind%4
		var lift := 0.04 if quiet else 0.065+0.22*sin(u*PI)
		for j: int in count:
			var radial := side.rotated(normal,TAU*j/count+float(kind)*0.82+(0.0 if quiet else u*1.36))
			var tip := point+normal*lift+radial*(0.08 if quiet else 0.065+0.22*u)
			match kind:
				0,8: tip = point+normal*lift+radial*(0.19-0.14*u)
				1,9: tip.y -= 0.025 if quiet else 0.31*u
				2,3: tip = point+normal*lift+side*(j-count*0.5)*0.075
				4,5: tip += Vector3.UP*(0.0 if quiet else 0.18*u)
				6,7: tip += normal*(0.07 if j%2 else -0.01)
				10,11: tip = point+normal*lift+side*(-1 if j%2 else 1)*(0.18-0.12*u)+Vector3.UP*0.056*(j-count*0.5)
			out.append(VoxelShape.cube(tip,0.099-0.056*u,edge if j%2 else ink,1.13-0.54*u))
			if not quiet:
				out.append(VoxelShape.cube(tip.lerp(point,0.45),0.053-0.025*u,ink,0.72))


## Observe the exact event while HitQueue is draining. A rejected or
## reflected hit, or a different spell hitting the same body, cannot flash.
static func inlay_contact(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary,c: Node,marks: Array) -> void:
	if not is_instance_valid(c) or c.retired or not is_instance_valid(c.source) or not is_instance_valid(f) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return
	if h.caster_id!=c.source.slot or h.get_meta(&"pair","")!=c.spec.subject+"+"+c.spec.payload or res.is_empty():
		return
	for flag: String in ["blocked","cocoon","clot","stone","stopped","deflected","armor"]:
		if res.get(flag,false):
			return
	var point: Vector3 = res.get("contact_point",h.point)
	if h.normal.is_zero_approx() or not point.is_finite() or not h.normal.is_finite():
		return
	for row: Dictionary in c.court.hits._q:
		if row.ev==h and row.get("cast",-1)==c.cast_id and row.f==f and row.part==p and row.J>0.0:
			if marks.size()>=4:
				marks.pop_front()
			marks.append({"target":f,"p":p,"lp":p.to_local(point),"nn":p.global_basis.inverse()*h.normal,"time":c.age})
			return


# The visible roots are the live charged posts, or the magnet's own
# warning and active field. A missing post leaves a gap in the pattern.
const WallEtch := preload("res://scripts/duel/pairs/wing_etch.gd")


static func _wall_marks(c: Node,out: Array,kind: int,quiet: bool) -> void:
	var axis: Vector3 = c.flat_aim()
	var side := axis.cross(Vector3.UP).normalized()
	if side.is_zero_approx():
		return
	var t := 0.0 if quiet else float(c.age)
	var up := Vector3.UP
	if kind==10:
		# A row of opposing iron jaws. Their amber catches close as the
		# magnets arm. Releasing a field takes both jaws with it.
		for q: Dictionary in c.marks+c.fields:
			if q.get("lifted",false) or not q.at.is_finite():
				continue
			var root: Vector3 = q.at
			var latched := float(c.age)>=float(q.due)
			var k := 1.0 if latched else (0.0 if quiet else smoothstep(0.0,1.0,(float(c.age)-float(q.born))/maxf(0.01,float(q.due)-float(q.born))))
			for sign_: float in [-1.0,1.0]:
				var arm := side*sign_
				var base := root+arm*0.16+up*0.1
				var knuckle := root+arm*0.37+up*0.35
				var jaw := root+arm*0.37+up*0.86
				var end := root+arm*(0.34-0.17*k)+up*(1.0+0.095*k)
				WallEtch.line(out,base,knuckle,0.112,Color("645077"),0.37)
				WallEtch.line(out,knuckle,jaw,0.106,Color("609f93"),0.54)
				WallEtch.line(out,jaw,end,0.111,Color("edb551"),0.91)
				out.append(VoxelShape.cube(end,0.132,Color("fff5ab"),1.12))
				out.append(VoxelShape.cube(knuckle,0.151,Color("bebcdf"),0.44))
				if latched:
					out.append(VoxelShape.cube(end-arm*0.085-up*0.11,0.092,Color("fff5ab"),0.84))
		return
	var index := 0
	for root: Vector3 in c.posts:
		var beat := 0.0 if quiet else sin(t*4.4+index*1.6)
		if kind==2:
			# Overlapping leaf veins mark the return route in gold.
			for j in 3:
				var hand := side*(1.0 if (j+index)%2==0 else -1.0)
				var a := root+up*(0.19+0.42*j)
				var wing := a+hand*0.42+up*(0.37+beat*0.037)
				var mid := a.lerp(wing,0.5)
				var stem := hand*0.106-up*0.136
				WallEtch.line(out,a,mid+stem,0.078,Color("e1a136"),0.89)
				WallEtch.line(out,mid+stem,wing,0.078,Color("ffd16f"),0.84)
				WallEtch.line(out,a,mid-stem,0.078,Color("e1a136"),0.89)
				WallEtch.line(out,mid-stem,wing,0.078,Color("ffd16f"),0.84)
				WallEtch.line(out,a,wing,0.048,Color("fffbd4"),1.08)
				out.append(VoxelShape.cube(wing,0.094,Color("cdffed"),1.17))
		elif kind==4:
			# Opposite poles gather a charge above each tuning fork.
			var stem := root+up*(0.84+0.082*beat)
			var poles := []
			for sign_: float in [-1.0,1.0]:
				var arm := side*sign_
				var bend := stem+arm*0.31+up*0.28
				var end := bend+up*(0.63+0.13*(index%2))
				WallEtch.line(out,stem,bend,0.12,Color("527ea8"),0.54)
				WallEtch.line(out,bend,end,0.107,Color("72bddd"),0.71)
				out.append(VoxelShape.cube(end,0.157,Color("fff5ae"),1.12))
				poles.append(end)
			var left: Vector3 = poles[0]
			var right: Vector3 = poles[1]
			var arc := left.lerp(right,0.45+0.12*beat)+up*0.19
			WallEtch.line(out,left,arc,0.068,Color("abf8ff"),1.09)
			WallEtch.line(out,arc,right,0.068,Color("fff6a4"),1.09)
		index += 1


## Brief surface accents follow a confirmed strike as the limb turns.
## Each strand is visual only. The parent cast owns all collision and audio.
static func facets(c: Node,out: Array,marks: Array,kind: int,tint: Color,hot: Color) -> void:
	if marks.is_empty() or c.retired:
		return
	var quiet: bool = is_instance_valid(c.court.hud) and c.court.hud.reduce_motion
	# Keep the two newest contacts. Old points must not accumulate along a beam.
	while marks.size()>2:
		marks.pop_front()
	for k: int in range(marks.size()-1,-1,-1):
		var q: Dictionary = marks[k]
		var t := clampf((float(c.age)-float(q.time))/0.32,0.0,1.0)
		if t>=1.0 or not is_instance_valid(q.p) or not is_instance_valid(q.target) or q.p.fighter!=q.target or q.p.missing or q.p.severed:
			marks.remove_at(k)
			continue
		var at: Vector3 = q.p.to_global(q.lp)
		var normal: Vector3 = (q.p.global_basis*q.nn).normalized()
		var side := normal.cross(Vector3.UP if absf(normal.y)<0.94 else Vector3.RIGHT).normalized()
		var up := side.cross(normal).normalized()
		var reach := 1.0-pow(1.0-t,3.0)
		var glow := 1.15-0.73*t
		if quiet:
			out.append(VoxelShape.cube(at+normal*0.044,0.095-0.052*t,hot,glow*0.66))
			continue
		# First a small hot core, then the coloured edge. No full-screen flash.
		if t<0.45:
			out.append(VoxelShape.cube(at+normal*0.047,0.117-0.19*t,hot,glow))
		for i: int in 8:
			var sign_ := 1.0 if i%2 else -1.0
			var layer := float(i/2)/3.0
			var spoke := side.rotated(normal,TAU*i/8.0)
			var ink := tint if sign_>0 else hot
			var offset := normal*0.053
			match kind:
				0: # Rebel Plate: bent teeth spring back from the point.
					offset += spoke*(0.067+0.10*reach)+normal*(0.18*reach*(0.7+0.3*sign_))-up*0.135*t*t
				1: # Iron Guard: the knuckles of a closing fist.
					offset += side*sign_*(0.056+0.18*(1.0-reach))+up*(layer-0.5)*0.25+normal*0.068*sin(layer*PI)
				2: # Scrap Lots: four spinning offcuts with warm tips.
					offset += side.rotated(normal,TAU*layer*0.75+sign_*0.23+t*2.1)*(0.05+0.18*reach)+normal*(0.027+layer*0.09)
				3: # Pilgrim Iron: a single hooked streak bending home.
					offset += side*(0.5-layer)*0.37+up*(0.09*sign_+0.14*sin(layer*PI+t*2.7))+normal*0.08*reach
				4: # Tidal Joint: adjacent halves shear in opposite directions.
					offset += side*sign_*(0.044+0.036*reach)+up*((layer-0.5)*0.17+sign_*reach*0.144)
				5: # Falling Star: high crown breaking down into sparks.
					offset += spoke*(0.05+reach*0.16)-Vector3.UP*0.28*t*t+normal*(0.14*reach)
				6: # Glance: a sharp V of reflected light.
					offset += (side*sign_+up*0.73)*(0.038+layer*0.136)*reach+normal*layer*0.102
				7: # Silvering: a mirrored cut closes its seam.
					offset += up*(layer-0.5)*0.30+side*sign_*(0.144-0.113*reach)+normal*(1.0-layer)*0.08
				8: # Light Puppet: beads climb a pair of slack strings.
					offset += side*sign_*(0.071+0.051*sin(layer*PI+4.0*t))+up*(layer*0.20+0.11*reach)
				9: # Lamp Guard: light spills through opening shutters.
					offset += (up*(layer-0.5)*0.25+side*sign_*0.081).rotated(normal,sign_*0.83*reach)+normal*0.04*layer
				10: # Spectrum Lot: separated bands from a narrow prism.
					offset += (up*sign_*0.30+side).rotated(normal,(layer-0.5)*1.7)*(0.06+reach*0.151)
					ink = Color.from_hsv(layer*0.7,0.63,1.0)
				11: # White Blink: a short four-point flare folding away.
					offset += spoke*(0.049+(0.133 if i%2 else 0.025)*(1.0-t))
					ink = hot.lerp(tint,reach)
			var tip := at+offset
			out.append(VoxelShape.cube(tip,0.071-0.044*t,ink,glow))
			if i%2==1:
				out.append(VoxelShape.cube(at.lerp(tip,0.59),0.048-0.029*t,hot,0.8*glow))


## A small accent on the actual wound. The limb carries its own local point
## and normal. Existing physical projectiles, controls and hit budgets are untouched.
static func bloom_contact(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary,c: Node,marks: Array) -> void:
	if not is_instance_valid(p) or not p.is_inside_tree() or not res.has("contact_point"):
		return
	var injured := int(res.get("injured_part",0))
	if injured!=0 and injured!=p.get_instance_id():
		return
	if not res.has("dmg") and not res.get("cloth_only",false):
		return
	# Consume the same queued, landed and unblocked event as the other inlays.
	var prev := marks.size()
	inlay_contact(h,f,p,res,c,marks)
	if marks.size()==prev:
		return
	var q: Dictionary = marks.back()
	q["mode"] = h.kind
	q["school"] = h.school
	if marks.size()>1:
		var last: Dictionary = marks.front()
		if last.p==p or marks.size()>2:
			marks.pop_front()


static func bloom(c: Node,out: Array,marks: Array,kind: int,ink: Color,rim: Color) -> void:
	if c.retired or marks.is_empty():
		return
	var reduced: bool = is_instance_valid(c.court.hud) and c.court.hud.reduce_motion
	for k: int in range(marks.size()-1,-1,-1):
		var q: Dictionary = marks[k]
		var t := clampf((float(c.age)-float(q.time))/0.31,0.0,1.0)
		if t>=1.0 or not is_instance_valid(q.p) or not is_instance_valid(q.target) or q.p.fighter!=q.target or q.p.missing or q.p.severed:
			marks.remove_at(k)
			continue
		var at: Vector3 = q.p.to_global(q.lp)
		var n: Vector3 = (q.p.global_basis*q.nn).normalized()
		if n.dot(at-q.p.global_position)<0.0:
			n = -n
		var x := n.cross(Vector3.UP if absf(n.y)<0.92 else Vector3.RIGHT).normalized()
		var y := x.cross(n).normalized()
		var base := at+n*0.034
		if reduced:
			out.append(VoxelShape.cube(base,0.078-0.031*t,ink.lerp(rim,0.51),0.49))
			continue
		var pulse := sin(t*PI)
		var opening := 1.0-pow(1.0-t,3.0)
		var fade := 1.0-t
		# Keep the heavier existing log, hedge and brow animations legible.
		var small := kind in [1,5,8,9]
		var glow := (0.61 if small else 0.94)*fade+0.19
		var size_ := (0.046 if small else 0.063)*(0.42+0.58*fade)
		if t<0.36:
			out.append(VoxelShape.cube(base,size_*(1.82-2.4*t),rim,glow))
		for i: int in (6 if small else 8):
			var sign_ := 1.0 if i%2 else -1.0
			var u := float(i/2)/(2.0 if small else 3.0)
			var d := x.rotated(n,TAU*i/8.0)
			var offset := Vector3.ZERO
			var color := ink.lerp(rim,0.2 if sign_>0 else 0.8)
			var taper := 0.9
			match kind:
				0: # Opposing root tips fold under a bending knee.
					offset = x*sign_*(0.17-0.095*opening)*sin(u*2.5+0.42)+y*(0.061-0.16*u-0.074*opening)+n*u*0.087
				1: # A short split down the grain of the falling timber.
					offset = x*sign_*(0.026+u*0.068*opening)+y*(0.10-0.19*u-0.089*t*t)+n*0.054*pulse
				2: # Alternating amber seams grow into a herringbone.
					offset = x*sign_*(0.037+0.047*(i%4))*opening+y*(0.20*u-0.12+0.035*sign_)+n*0.032*pulse
				3: # Three-sided mineral bud opening into leaf tips.
					offset = x*sign_*(0.028+0.089*sin(u*PI))*opening+y*(0.19*u-0.055)*opening+n*(0.053+0.106*u)*pulse
					color = ink.lerp(rim,u)
				4: # The floor thorn sprouts. Only the hinged wood earns a fan of chips.
					if q.school=="animation":
						offset = (x*sign_*u+y*(1.1-u))*0.205*opening+n*(0.093+0.069*u)*pulse-Vector3.UP*t*t*0.20
					else:
						offset = x*sign_*u*0.072+y*u*0.104*opening+n*0.025
				5: # A tight berry glint. The subsequent real cut opens hooked leaves.
					var hook := 1.0 if q.mode=="cut" else 0.42
					offset = (x*sign_*sin(2.4*u+0.28)*0.12+y*(0.20*u-0.085))*hook*opening+n*0.064*pulse
				6: # Split seed husks reveal a warm centre.
					offset = (x*sign_*(0.035+0.093*sin(u*PI))+y*(0.22*u-0.11)).rotated(n,sign_*opening*0.36)*opening+n*0.103*pulse
				7: # Barbed leaflets trace the running bramble.
					offset = x*(0.24*u-0.12)+y*sign_*(0.044+0.064*u)*opening+n*(0.055+0.079*u)*pulse
					if q.mode=="cut":
						offset += y*(0.091-0.092*u)*opening
				8: # Two falling psychic stars next to the brow load.
					offset = x*sign_*(0.065+opening*0.073)+y*(0.089-0.225*t*t)+x.rotated(n,TAU*u*0.67+t*1.93)*0.047
					taper = 1.16 if i<2 else 0.74
				9: # Inverted paired chevrons at the ripple's contact.
					offset = (x*sign_*(0.032+0.096*u)+y*(0.09-0.15*u)).rotated(n,PI*opening)+n*0.059*pulse
				10: # A tiny crown of faceted marble with bright edges.
					offset = d*(0.067+0.11*pulse if sign_>0 else 0.081)*opening+n*(0.059 if sign_>0 else 0.17)*pulse
					taper = 0.82 if sign_>0 else 1.21
				11: # Round silver highlights draw back into the cuff.
					offset = d*(0.044+0.144*pulse)+n*(0.049+0.14*u)*pulse-Vector3.UP*(0.069*t*t)
					taper = 0.77+0.69*u
			var tip := base+offset
			out.append(VoxelShape.cube(tip,size_*taper,color,glow))
			if not small and sign_>0:
				out.append(VoxelShape.cube(base.lerp(tip,0.54),size_*0.72,rim,glow*0.74))
