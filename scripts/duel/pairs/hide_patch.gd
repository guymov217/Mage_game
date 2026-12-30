extends RefCounted
## One physical piece, exclusive ownership. Untouched cells of a
## seed patch keep their previous hardness and real carried weight.
const Forge := preload("res://scripts/duel/pairs/forge_contact.gd")
const Socket := preload("res://scripts/duel/pairs/emerald_socket.gd")
const LEASE := &"ord_tanned_skin"
const PIN := &"ord_leather_pin"
const BARK := Color("744031")
const GRAIN := Color("ce8541")
const PALE := Color("ffc786")


static func clear(p: VoxelPart) -> bool:
	if not is_instance_valid(p) or p.missing or p.severed:
		return false
	for key: StringName in [LEASE,&"transmute_locked",&"ord_lens",&"ord_steel_stitch",&"ord_glass_plate",&"kiln_skin",&"ord_calcified",&"ord_charcoal",&"ord_fools_gold"]:
		if p.has_meta(key):
			return false
	return true


static func heavy(f: Fighter) -> Dictionary:
	var best := {}
	var mass := 0.0
	for p: VoxelPart in f.parts:
		if not clear(p) or p.fighter!=f:
			continue
		for ad: Dictionary in p.get_meta(&"armor",[]):
			if Fighter._cosmetic(ad.id) or not ClashSound.is_metal(ad.mat) or ad.has("forge_owner") or not ad.get("anvil",{}).is_empty() or not is_instance_valid(ad.node):
				continue
			var kg := float(Data.material(String(ad.mat)).get("mass",0.03))*int(ad.alive)
			var i: int = ad.on.find(1)
			if i>=0 and kg>mass:
				mass = kg
				best = {"f":f,"p":p,"ad":ad,"ci":i,"lp":ad.pts[i]}
	return best


static func tan(c: Node,f: Fighter,p: VoxelPart,cell: Dictionary,whole: bool,ally: bool) -> Dictionary:
	if not is_instance_valid(f) or not f.alive or not clear(p) or p.fighter!=f:
		return {}
	var q := {"f":f,"p":p,"whole":whole,"ally":ally,"born":c.age,"end":c.age+float(c.cfg.wear_s)*(1.0 if whole else Tuning.f("combo.payload_share")),"cell":cell,"lp":Vector3.ZERO,"saved":{}}
	if not cell.is_empty():
		if cell.f!=f or cell.p!=p or not Forge.take(c,cell,whole):
			return {}
		q.lp = cell.lp
		var ad: Dictionary = cell.ad
		q.base = ad.mat
		var layer := {}
		var reach := maxf(0.048,Tuning.f("combo.alchemy.patch_m")*f.S)
		for i: int in ad.on.size():
			if ad.on[i] and (whole or cell.lp.distance_to(ad.pts[i])<=reach):
				layer[i] = true
		ad["tanned_cells"] = layer
		ad["hide_base"] = ad.mat
		ad.mat = "leather"
		f._armor_dirty = true
		f.armor_changed()
		c.note("soft_plate",p)
	elif not whole:
		var w := Socket.wand(f)
		if not is_instance_valid(w) or w.has_meta(&"ord_gem_owner") or w.has_meta(&"transmute_locked") or f.has_meta(PIN):
			return {}
		var pts := w.voxel_places()
		var indices := []
		for i: int in w.vox.size():
			if w.alive[i] and w.vox[i][4]!="grip" and w.vox[i][3]!="leather":
				indices.append(i)
		if indices.is_empty():
			return {}
		indices.sort_custom(func(a: int,b: int):return pts[a].length_squared()>pts[b].length_squared())
		indices.resize(maxi(1,ceili(indices.size()*Tuning.f("combo.payload_share"))))
		q["wand"] = w
		w.vox = w.vox.duplicate(true)
		w.set_meta(&"ord_gem_owner",c)
		f.set_meta(PIN,c)
		for i: int in indices:
			var old_mass := float(Data.material(str(w.vox[i][3])).get("mass",0.03))
			q.saved[i] = [w.vox[i][3],w._kg[i]]
			w._kg[i] *= float(Data.material("leather").mass)/maxf(old_mass,0.001)
			w.vox[i][3] = "leather"
			w.refresh_gem(i)
		w.reweigh()
		c.note("soft_wand",w)
	p.set_meta(LEASE,c)
	return q


static func live(c: Node,q: Dictionary) -> bool:
	if q.is_empty() or c.retired or c.age>=float(q.end) or not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.p) or q.p.missing or q.p.severed or q.p.fighter!=q.f or not q.p.has_meta(LEASE) or q.p.get_meta(LEASE)!=c:
		return false
	if not q.cell.is_empty():
		return Forge.live(c,q.cell) and q.cell.ad.mat=="leather"
	if q.has("wand"):
		return is_instance_valid(q.wand) and Socket.wand(q.f)==q.wand and q.wand.has_meta(&"ord_gem_owner") and q.wand.get_meta(&"ord_gem_owner")==c and q.saved.keys().any(func(i):return q.wand.alive[i] and q.wand.vox[i][3]=="leather")
	return true


static func drop(c: Node,q: Dictionary) -> void:
	if is_instance_valid(q.p) and q.p.has_meta(LEASE) and q.p.get_meta(LEASE)==c:
		q.p.remove_meta(LEASE)
	if not q.cell.is_empty():
		var ad: Dictionary = q.cell.ad
		if ad.get("forge_owner",0)==c.get_instance_id():
			if ad.mat=="leather":
				ad.mat = q.base
			ad.erase("tanned_cells")
			ad.erase("hide_base")
			Forge.release(c,q.cell)
			if is_instance_valid(q.f):
				q.f._armor_dirty = true
				q.f.armor_changed()
	if q.has("wand"):
		if is_instance_valid(q.f) and q.f.has_meta(PIN) and q.f.get_meta(PIN)==c:
			q.f.remove_meta(PIN)
		if not is_instance_valid(q.wand) or not q.wand.has_meta(&"ord_gem_owner") or q.wand.get_meta(&"ord_gem_owner")!=c:
			return
		var w: Weapon = q.wand
		w.remove_meta(&"ord_gem_owner")
		for i: int in q.saved:
			if i<w.vox.size() and w.vox[i][3]=="leather":
				w.vox[i][3] = q.saved[i][0]
				w._kg[i] = float(q.saved[i][1])
				w.refresh_gem(i)
		w.reweigh()


static func grain(out: Array,q: Dictionary,t: float) -> void:
	var p: VoxelPart = q.p
	if q.has("wand"):
		var w: Weapon = q.wand
		var pts := w.voxel_places()
		for i: int in q.saved:
			if w.alive[i]:
				out.append(VoxelShape.cube(w.to_global(pts[i]*w.vs),0.053,GRAIN if i%3 else PALE,0.57))
		return
	if q.cell.is_empty():
		return
	var ad: Dictionary = q.cell.ad
	var skip := maxi(1,ceili(ad.tanned_cells.size()/102.0))
	var count := 0
	for i: int in ad.tanned_cells:
		count += 1
		if not ad.on[i] or count%skip:
			continue
		var lp: Vector3 = ad.pts[i]
		var sag := sin(t*4.1+i*0.57)*0.008
		var pos := p.to_global(lp+lp.normalized()*0.026)-Vector3.UP*(0.017+sag)
		out.append(VoxelShape.cube(pos,0.068,GRAIN if i%5 else PALE,0.42))
