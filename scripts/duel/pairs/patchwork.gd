extends "res://scripts/duel/pairs/grave_deck.gd"
## The rolled body flies and pays normally. Only a settled, unshielded
## arrival or a paid self-coat can quilt an actual piece of clothing.
const Cards := preload("res://scripts/duel/pairs/brass_lots.gd")
const Palette := preload("res://scripts/duel/pairs/quilt_blocks.gd")
const Plate := preload("res://scripts/duel/pairs/forge_contact.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const LABEL := &"ord_quilt"
var quilts := {}
var tiles := []
var scraps := []
var assigned := {}


func _seed() -> void:
	if not ticket.is_empty():
		return
	ticket = spec.get_meta(Cards.TICKET,{})
	if ticket.is_empty() and ev.stroke!=null:
		ticket = ev.stroke.get_meta(Cards.TICKET,{})
	if not ticket.is_empty() and not ticket.get("tickets",[]).is_empty():
		hint = ticket.tickets[0].hint


func release_look() -> Dictionary:
	_seed()
	var tint := Die.color(hint) if not hint.is_empty() else PINK
	return {"chunks":[GOLD,PINK,tint],"sparks":[tint,GOLD],"light":tint,"n":13}


func start() -> void:
	if not is_instance_valid(source) or not source.alive or not is_instance_valid(ev.caster) or ev.caster.f!=source or ev.slot!=source.slot:
		retire()
		return
	_seed()
	if ticket.get("origin","")!="chaos+alchemy" or ticket.get("form","")!=spec.form or ticket.get("payer",-1)!=source.get_instance_id() or ticket.get("tickets",[]).size()!=1:
		retire()
		return
	var card: Dictionary = ticket.tickets[0]
	var pool := Cards.pool(home.table(),spec.form,true,bool(ticket.stock),bool(ticket.slots),false,bool(ticket.arm))
	if card.id not in pool or card.hint not in pool or card.order!=Cards.order(card.id,true) or bool(ticket.blood)!=(card.order=="blood+alchemy"):
		retire()
		return
	if ticket.blood:
		var price := float(Grammar.extras(spec).get("blood_price",0.0))
		if price<=0.0 or ev.blood_debt+0.0001<price or ev.wound_bleed+0.0001<price*Tuning.f("blood.debt_bleed_per_mana") or ev.has_meta(&"paid_from_bowl"):
			retire()
			return
	court.hits.landed.connect(_settle)
	super()
	if retired or not is_instance_valid(actor) or actor.retired:
		return
	if spec.form=="imbue" and not actor.told.has("no_prop"):
		_patch(source,source.torso,source.torso.global_position)
	elif spec.form in ["raise","wall","rune"]:
		var base := ground(ev.lock_point)
		if base.is_finite() and sees(ev.tip,base+UP*0.22):
			_lay(base)


func _event(rolled: SpellSpec,_index: int,_total: int) -> CastEvent:
	var draw := CastEvent.new()
	for field: Dictionary in ev.get_property_list():
		if int(field.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE:
			draw.set(field.name,ev.get(field.name))
	for key: StringName in ev.get_meta_list():
		draw.set_meta(key,ev.get_meta(key))
	draw.spec = rolled
	return draw


func _actual(id: String) -> SpellSpec:
	var rolled := super(id)
	rolled.name = Grammar.name_from_parts(Grammar.name_parts(rolled.subject,rolled.payload,rolled.form,false,"",rolled.size_class))
	return rolled


func _settle(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or spec.form=="imbue" or not is_instance_valid(source) or not source.alive or h.caster_id!=source.slot or h.get_meta(&"pair","")!="chaos+alchemy" or h.get_meta(&"ord_quilt_cast",-1)!=cast_id:
		return
	if not is_instance_valid(f) or not is_instance_valid(p) or not Garden.opponent(self,f) or not struck.has(f.get_instance_id()):
		return
	if res.is_empty() or res.get("blocked",false) or res.get("clot",false) or res.get("stone",false) or res.get("cocoon",false):
		return
	_patch(f,p,h.point)


func _patch(f: Fighter,p: VoxelPart,at: Vector3) -> void:
	if not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed or f is Creature or f.has_meta(LABEL) or f.has_meta(&"ord_iron_coat") or assigned.has(f.get_instance_id()):
		return
	var lp := p.to_local(at)
	var radius := float(cfg.radius_m)*f.S
	var cap := int(cfg.plate_cells)
	var live := {}
	var cell := Plate.pick(f,p,at,radius,false)
	var cloth: ClothSurface
	if not cell.is_empty():
		if not Plate.take(self,cell,false):
			return
		for near: Array in f._armor_near(p,lp,radius):
			if not is_same(near[0],cell.ad) or cell.ad.get("anvil",{}).has(near[1]):
				continue
			live[int(near[1])] = cell.ad.pts[near[1]]
			if live.size()>=cap:
				break
	else:
		cloth = ClothLayer.surface(p)
		if not is_instance_valid(cloth) or not cloth.live():
			return
		for i: int in cloth.lay.near(lp,radius):
			if not cloth.opened(i) and cloth.is_cloth(i) and cloth.over_live(i):
				live[i] = cloth.lay.pos[i]
				if live.size()>=cap:
					break
	if live.is_empty():
		Plate.release(self,cell)
		return
	var squares := {}
	var index := {}
	var baseline := 0.006 if cell.is_empty() else float(Data.material(cell.ad.mat).get("mass",0.016))
	var size := float(cfg.cube_m) if cell.is_empty() else float(cfg.cube_m)*1.28
	for i: int in live:
		var key := Palette.swatch(live[i],size)
		index[i] = key
		if not squares.has(key):
			squares[key] = Palette.draw(key,cast_id,home.room.seed_of())
	var q := {"p":p,"f":f,"lp":lp,"cell":cell,"cloth":cloth,"live":live,"index":index,"blocks":squares,
		"kg":0.0,"base":baseline,"max":p.mass*0.43,"until":age+float(cfg.quilt_s),"born":age,"born_frame":Engine.get_physics_frames()}
	var id := f.get_instance_id()
	assigned[id] = true
	quilts[id] = q
	f.set_meta(LABEL,self)
	_adjust(q)
	note("squares",squares.size())
	note("stitched",id)
	cue("brand_clang",at)


func _valid(q: Dictionary) -> bool:
	if retired or age>=float(q.until) or not is_instance_valid(q.f) or not is_instance_valid(q.p) or not q.f.alive or q.p.fighter!=q.f or q.p.missing or q.p.severed:
		return false
	if not q.f.has_meta(LABEL) or q.f.get_meta(LABEL)!=self or not is_instance_valid(source) or not source.alive or (q.f!=source and not Garden.still_opposed(source,q.f)):
		return false
	if not q.cell.is_empty():
		return Plate.attached(q.cell) and q.cell.ad.get("forge_owner",0)==get_instance_id()
	return is_instance_valid(q.cloth) and q.cloth.live() and ClothLayer.surface(q.p,false)==q.cloth


func _solid(q: Dictionary,i: int) -> bool:
	if not q.cell.is_empty():
		return bool(q.cell.ad.on[i])
	return not q.cloth.opened(i) and q.cloth.over_live(i)


func _adjust(q: Dictionary) -> void:
	var delta := 0.0
	for i: int in q.live:
		delta += float(q.blocks[q.index[i]].mass)-float(q.base)
	delta = clampf(delta,-float(q.max),float(q.max))
	q.p.mass = maxf(0.01,q.p.mass+delta-float(q.kg))
	q.kg = delta


func load_of(f: Fighter) -> float:
	var q: Dictionary = quilts.get(f.get_instance_id(),{})
	return float(q.kg) if not q.is_empty() and _valid(q) else 0.0


func conductor(f: Fighter) -> VoxelPart:
	var q: Dictionary = quilts.get(f.get_instance_id(),{})
	if not q.is_empty() and _valid(q):
		for i: int in q.live:
			if q.blocks[q.index[i]].metal and _solid(q,i):
				return q.p
	return null


func iron_wet(f: Fighter) -> bool:
	return is_instance_valid(f) and conductor(f)!=null


func _pluck(q: Dictionary,key: Vector3i) -> void:
	if not q.blocks.has(key):
		return
	var mat: Dictionary = q.blocks[key]
	var holes := PackedInt32Array()
	for i: int in q.live.keys():
		if q.index[i]==key:
			if holes.size()<4:
				scraps.append({"at":q.p.to_global(q.live[i]),"born":age,"tint":mat.tint})
			q.live.erase(i)
			holes.append(i)
	if not holes.is_empty() and q.cell.is_empty() and is_instance_valid(q.cloth) and q.cloth.live():
		q.cloth.open_all(holes)
	q.blocks.erase(key)
	_adjust(q)
	note("cracked",mat.name)


func response(f: Fighter,p: VoxelPart,lp: Vector3,kind: String,j: float,res: Dictionary) -> float:
	var q: Dictionary = quilts.get(f.get_instance_id(),{})
	if q.is_empty() or not _valid(q) or q.p!=p:
		return 1.0
	var nearest := 0.097*f.S
	var choice := -1
	for i: int in q.live:
		var d: float = q.live[i].distance_to(lp)
		if d<nearest and _solid(q,i):
			choice = i
			nearest = d
	if choice<0:
		return 1.0
	var key: Vector3i = q.index[choice]
	var mat: Dictionary = q.blocks[key]
	res["quilt"] = mat.name
	if (kind=="blunt" and mat.breaks and j>0.15) or mat.name=="feather" or (kind=="edge" and mat.hard<0.21):
		_pluck(q,key)
		return 1.0
	if kind=="edge" and mat.hard>=0.67:
		return 1.0-float(cfg.stiff_k)
	if kind=="blunt" and mat.name in ["spring","rubber"]:
		return 0.59
	return 1.0-0.16*float(mat.hard)


func _off(id: int) -> void:
	var q: Dictionary = quilts[id]
	quilts.erase(id)
	if is_instance_valid(q.p):
		q.p.mass = maxf(0.01,q.p.mass-float(q.kg))
	if is_instance_valid(q.f) and q.f.has_meta(LABEL) and q.f.get_meta(LABEL)==self:
		q.f.remove_meta(LABEL)
	Plate.release(self,q.cell)
	note("undone",id)


func _lay(base: Vector3) -> void:
	var right := flat_aim().cross(UP)
	var size := float(cfg.tile_m)
	for i in range(-2,3):
		for j in range(-1,2):
			var at := ground(base+(right*i+flat_aim()*j)*size,0.42)
			if at.is_finite() and sees(base+UP*0.22,at+UP*0.19):
				var mat := Palette.draw(Vector3i(i,j,17),cast_id,home.room.seed_of())
				tiles.append({"at":at,"mat":mat})
	end_at = maxf(end_at,age+float(cfg.quilt_s))


func _tread() -> void:
	if tiles.is_empty() or age>=float(cfg.quilt_s):
		tiles.clear()
		return
	for f: Fighter in others():
		if not is_instance_valid(f) or not f.alive or not struck.has(f.get_instance_id()) or f.in_air() or DuelDodge.passing(f) or not Garden.opponent(self,f):
			continue
		for tile: Dictionary in tiles.duplicate():
			if tile.has("spent") or flat_gap(f,tile.at)>float(cfg.tile_m)*0.56 or not sees(tile.at+UP*0.13,f.torso.global_position):
				continue
			tile["spent"] = true
			if tile.mat.name in ["fish","quicksilver","glass","spring","rubber"] and not assigned.has(-f.get_instance_id()):
				var dir := f.torso.linear_velocity.slide(UP).normalized()
				if dir.is_zero_approx():
					dir = flat_aim()
				pay_off(f,dir,float(cfg.slip_mps),Etch.pay(false),"alchemy")
				assigned[-f.get_instance_id()] = true
				note("slipped",f.get_instance_id())
			if tile.mat.breaks:
				tiles.erase(tile)


func step(dt: float) -> void:
	super(dt)
	if retired:
		return
	_tread()
	for id: int in quilts.keys():
		var q: Dictionary = quilts[id]
		if not _valid(q):
			_off(id)
			continue
		for i: int in q.live.keys():
			if not _solid(q,i):
				q.live.erase(i)
		if q.live.is_empty():
			_off(id)
		else:
			_adjust(q)
	while not scraps.is_empty() and age-float(scraps.front().born)>0.31:
		scraps.pop_front()


func flame(at: Vector3,r: float) -> void:
	for q: Dictionary in quilts.values():
		if not _valid(q):
			continue
		for i: int in q.live.keys():
			if not q.live.has(i) or not q.blocks[q.index[i]].burns:
				continue
			var spot: Vector3 = q.p.to_global(q.live[i])
			if spot.distance_to(at)<=r and sees(spot,at):
				_pluck(q,q.index[i])
	super(at,r)


func unmake(at: Vector3,r: float) -> void:
	for id: int in quilts.keys():
		var q: Dictionary = quilts[id]
		if is_instance_valid(q.p) and q.p.to_global(q.lp).distance_to(at)<=r+0.23 and sees(q.p.to_global(q.lp),at):
			_off(id)
	for tile: Dictionary in tiles.duplicate():
		if at.distance_to(tile.at)<=r and sees(at,tile.at+UP*0.11):
			tiles.erase(tile)
	super(at,r)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if school=="time":
		unmake(at,r)
	super(school,at,r,energy,from)


func over() -> bool:
	return super() and quilts.is_empty() and scraps.is_empty() and tiles.is_empty()


func retire() -> void:
	if retired:
		return
	for id: int in quilts.keys():
		_off(id)
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_settle):
		court.hits.landed.disconnect(_settle)
	scraps.clear()
	tiles.clear()
	super()


func _exit_tree() -> void:
	if not retired:
		retire()


func _marks(out: Array) -> void:
	if not retired and spec.form=="beam":
		for gleam_play: Node in _live_plays():
			if not "held" in gleam_play or float(gleam_play.get("held"))<0.0:
				continue
			for gleam_key: String in ["jet","strand","ray"]:
				if not gleam_key in gleam_play:
					continue
				var gleam_path: Variant = gleam_play.get(gleam_key)
				if not gleam_path is Dictionary or not gleam_path.get("from") is Vector3 or not gleam_path.get("to") is Vector3 or not gleam_path.get("hit",{}) is Dictionary or gleam_path.has("turn"):
					continue
				var gleam_from: Vector3 = gleam_path.from
				var gleam_to: Vector3 = gleam_path.to
				var gleam_axis := gleam_from.direction_to(gleam_to)
				var gleam_span := gleam_from.distance_to(gleam_to)
				var gleam_side := gleam_axis.cross(UP if absf(gleam_axis.y)<0.97 else Vector3.FORWARD).normalized()
				var gleam_steps := clampi(ceili(gleam_span/0.087),1,268)
				var gleam_phase := 0.0 if quiet else age*2.81
				for facet_ix: int in gleam_steps:
					var facet_u := (facet_ix+0.5)/float(gleam_steps)
					var facet_lit := fposmod(facet_u*4.0-gleam_phase,1.0)<0.21
					var facet_p := gleam_from.lerp(gleam_to,facet_u)
					out.append(VoxelShape.cube(facet_p,0.111 if facet_lit else 0.092,Color("fff3cf") if facet_lit else Color("e291d4"),1.39 if facet_lit else 0.81))
				# A stopped ray folds back against the pane. Open air gets no impact burst.
				var gleam_hit: Dictionary = gleam_path.get("hit",{})
				if gleam_hit.get("ward",false) and gleam_span>0.24:
					for fold_side: int in [-1,1]:
						for fold_ix: int in 4:
							var folded := gleam_to-gleam_axis*(0.044+0.036*fold_ix)+gleam_side*fold_side*(0.067+0.054*fold_ix)
							out.append(VoxelShape.cube(folded,0.084,Color("b9fcff"),1.41))
				break
	# Sew two offset diamonds around the real tiled footprint.
	for quilt_tile: Dictionary in tiles:
		var quilt_at: Vector3 = quilt_tile.at+UP*0.079
		var quilt_size := float(cfg.tile_m)*0.43
		for quilt_ix: int in 8:
			var quilt_arm := flat_aim().rotated(UP,TAU*quilt_ix/8.0)
			out.append(VoxelShape.cube(quilt_at+quilt_arm*quilt_size*(1.0 if quilt_ix%2==0 else 0.72),0.089,quilt_tile.mat.tint if quilt_ix%2 else PINK,1.1))
	for quilt_piece: Dictionary in quilts.values():
		if not _valid(quilt_piece):
			continue
		var quilt_age := clampf((age-float(quilt_piece.born))/maxf(0.01,float(cfg.settle_s)),0.0,1.0)
		var stitch_ix := 0
		for stitch_cell: int in quilt_piece.live:
			if _solid(quilt_piece,stitch_cell) and stitch_ix%6==0:
				var stitch_local: Vector3 = quilt_piece.live[stitch_cell]
				var stitch_at: Vector3 = quilt_piece.p.to_global(stitch_local+stitch_local.normalized()*0.059)
				out.append(VoxelShape.cube(stitch_at,0.053+0.025*(1.0-quilt_age),Color("fff1cf"),1.01))
			stitch_ix += 1
	var t := 0.0 if quiet else age
	if age<float(cfg.mark_s) and not hint.is_empty():
		var side := flat_aim().cross(UP)
		for i in range(-1,2):
			for j in range(-1,2):
				var a := ev.tip+side*i*0.123+UP*j*0.123
				out.append(VoxelShape.cube(a,0.107,PINK if (i+j)%2 else Die.color(hint),1.27))
	for q: Dictionary in quilts.values():
		if not _valid(q):
			continue
		var u := smoothstep(0.0,float(cfg.settle_s),age-float(q.born))
		for i: int in q.live:
			if not _solid(q,i):
				continue
			var lp: Vector3 = q.live[i]
			var at: Vector3 = q.p.to_global(lp+lp.normalized()*0.022)
			var tone: Color = q.blocks[q.index[i]].tint
			out.append(VoxelShape.cube(at,float(cfg.cube_m)*1.25,PINK.lerp(tone,u),0.47))
	for tile: Dictionary in tiles:
		var axis := flat_aim().cross(UP)
		for i in range(-1,2):
			var a: Vector3 = tile.at+UP*0.044+axis*float(cfg.tile_m)*0.26*i
			Etch.line(out,a-flat_aim()*0.19,a+flat_aim()*0.19,0.119,tile.mat.tint,0.52+0.17*cos(t*3.1+i))
	for bit: Dictionary in scraps:
		var u := age-float(bit.born)
		var a: Vector3 = bit.at+flat_aim()*u*0.74+UP*(u-4.91*u*u)
		out.append(VoxelShape.cube(a,0.062,bit.tint,1.1))
