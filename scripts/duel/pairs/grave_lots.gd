extends RefCounted
## Matrix order is fixed at build time. Intersect with the installed
## registry, requested form and actual stock before taking the draw.
const Die := preload("res://scripts/duel/pairs/reprise_roll.gd")
const Fingers := preload("res://scripts/duel/pairs/bone_hands.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const COLD := ["necromancy","telekinesis","earth","gravity","space","animation"]
const TICKET := &"ord_bone_lottery"
const UP := Vector3.UP
const MASK := VoxelPart.LAYER_WORLD|Breakable.LAYER_RUBBLE


static func order(id: String,first: bool) -> String:
	return id+"+necromancy" if first else "necromancy+"+id


static func pool(cfg: Dictionary,table: Dictionary,form: String,first: bool,rich: bool,prop: bool) -> Array:
	var options := []
	for id: String in cfg.generated:
		if id=="chaos" or (first and not rich and id not in COLD):
			continue
		if first and id=="animation" and not prop:
			continue
		var key := order(id,first)
		var row: Dictionary = table.get(key,{})
		if row.is_empty() or form not in row.forms or row.get("script","")=="":
			continue
		if Grammar.matrix_entry(id if first else "necromancy","necromancy" if first else id).is_empty():
			continue
		options.append(id)
	return options


static func draw(options: Array,serial: int,seed_value: int,first: bool,index: int,confidence: float) -> Dictionary:
	if options.is_empty():
		return {}
	var label := "grave.body." if first else "grave.joint."
	var die := VfxSeed.rng(serial,label+str(index),seed_value)
	var id := Die.pick(options,die)
	var hint := id if options.size()==1 or die.randf()<confidence else Die.pick(options,die,id)
	return {"id":id,"hint":hint,"order":order(id,first)}


static func tariff(key: String) -> Dictionary:
	var ids := key.split("+")
	var base := maxf(float(Grammar.school(ids[0]).base_cost),float(Grammar.school(ids[1]).base_cost))
	var reaction := Grammar.matrix_entry(ids[0],ids[1])
	var tier := Tuning.f("combo.tier_cost_control") if reaction.get("tier")=="control" else 1.0
	return {"base":base,"tier":tier,"total":base*tier}


static func available(manager: Node,at: Vector3,distance: float) -> Array:
	if not at.is_finite():
		return []
	var stocks := []
	var court: Courtyard = manager.court
	for piece: SolidPieces.Piece in court.solid.pieces:
		if piece.cls=="bone" and piece.fade_s<=0.0 and piece.pos.distance_to(at)<=distance:
			stocks.append({"piece":piece,"part":null})
	var bodies := Fingers.Growth.bodies()
	var director := court.get_node_or_null("CreatureDirector") as CreatureDirector
	if director!=null:
		for fallen: Creature in director.fallen:
			if is_instance_valid(fallen) and fallen not in bodies:
				bodies.append(fallen)
	for f: Fighter in bodies:
		if not is_instance_valid(f):
			continue
		for p: VoxelPart in f.parts:
			if not is_instance_valid(p) or not court.is_ancestor_of(p) or (not p.severed and (f.alive or p!=f.torso)):
				continue
			if p.global_position.distance_to(at)<=distance and Fingers.has_bone(p):
				stocks.append({"part":p,"piece":null})
	var found := []
	var world := court.get_world_3d().direct_space_state
	for stock: Dictionary in stocks:
		var pt := Fingers.position(stock)
		if not pt.is_finite() or Fingers.buried(manager,pt) or pt.distance_to(at)>distance:
			continue
		var ray := PhysicsRayQueryParameters3D.create(at+UP*0.13,pt+UP*0.065,MASK)
		if world.intersect_ray(ray).is_empty():
			found.append(pt)
	found.sort_custom(func(a: Vector3,b: Vector3):return a.distance_squared_to(at)<b.distance_squared_to(at))
	return found


static func deal(manager: Node,s: SpellSpec,f: Fighter,at: Vector3,serial: int) -> Dictionary:
	var first := s.subject=="chaos"
	var key := s.subject+"+"+s.payload
	var table: Dictionary = manager.table()
	if not table.has(key) or s.form not in table[key].forms:
		return {}
	var cfg: Dictionary = Tuning.value(table[key].tuning)
	var sample := f.torso.global_position if s.form in ["nova","imbue"] or not at.is_finite() else at
	var radius := Tuning.f("combo.chaos.necro_reach_m") if first else float(cfg.stock_m)
	var spots := available(manager,sample,radius) if first or s.form=="raise" else []
	var rich := not spots.is_empty()
	var prop := first and not Stock.nearest(manager.court,f.torso.global_position,false).is_empty()
	var options := pool(cfg,table,s.form,first,rich,prop)
	if options.is_empty():
		return {}
	var n := 1
	if (not first and s.form=="raise") or (first and s.form=="nova" and rich):
		var slots := Tuning.i("duel.max_summons")
		for child: Node in manager.court.get_children():
			if not child.is_queued_for_deletion() and child.get_meta(&"raised_by",0)==f.get_instance_id():
				slots -= 1
		n = clampi(spots.size(),1,maxi(1,slots))
	var tickets := []
	var quote_ := {"total":0.0}
	for i: int in n:
		var choice := draw(options,serial,manager.room.seed_of(),first,i,float(cfg.tell))
		var price := tariff(choice.order)
		if float(price.total)>float(quote_.total):
			quote_ = price
		tickets.append(choice)
	return {"tickets":tickets,"price":quote_,"serial":serial,"sample":sample,"stock":spots.size(),"rich":rich,"count":options.size()}


static func quote(manager: Node,s: SpellSpec,f: Fighter,point: Vector3,mana: float) -> void:
	if s.has_meta(TICKET) or s.mana_cost<=0.0 or s.power<=0.0 or not is_instance_valid(f.torso):
		return
	var lottery := deal(manager,s,f,point,manager.serial+1)
	if lottery.is_empty():
		return
	var price: Dictionary = lottery.price
	var extra := Grammar.extras(s)
	var parts: Dictionary = extra.get("cost_parts",{})
	if not parts.has("base") or not parts.has("tier"):
		return
	# Keep stance, copies, quality, form, charge and the repeat tax.
	# One paid stroke pays the dearer rolled order exactly once.
	var scale_ := float(price.total)/maxf(0.01,float(parts.base)*float(parts.tier))
	parts.base = price.base
	parts.tier = price.tier
	s.mana_cost *= scale_
	s.blood_debt = maxf(0.0,s.mana_cost-maxf(mana,0.0))
	if extra.has("beam_mana_per_s"):
		extra.beam_mana_per_s *= scale_
	s.set_meta(TICKET,lottery)
