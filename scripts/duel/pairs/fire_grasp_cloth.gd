extends RefCounted
## The hand grips a cell of the garment. Skin and bone never take the tear.
## The local cell follows the same limb even if it swings out of the flame.
var part: VoxelPart
var cloth: ClothSurface
var cell := -1
var offset := Vector3.ZERO
var dyed := Color("753335")
var wet := false


func point() -> Vector3:
	return part.to_global(offset)


func intact() -> bool:
	return is_instance_valid(part) and not part.severed and not part.missing and (cloth == null or cloth.live())


func _choose(p: VoxelPart, s: ClothSurface, i: int) -> void:
	part = p
	cloth = s
	cell = i
	offset = s.lay.pos[i]


## At the end of each strip find the first surviving thread. Only the nearest
## strip on the side facing the caster can be seized. A boot has no loose bins.
func take(f: Fighter, struck: VoxelPart, at: Vector3, from: Vector3, kind: String) -> void:
	part = struck
	offset = part.to_local(at).clamp(-part.half_ext,part.half_ext)
	if f is Creature or not ClothLayer.on():
		return
	var best := INF
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var layout := ClothLayout.of_part(p)
		if layout == null:
			continue
		var local := p.to_local(from)
		if kind == "boot":
			if not (String(p.part_name).begins_with("foot") or String(p.part_name).begins_with("shin")):
				continue
			var boot := ClothLayer.surface(p)
			for i in layout.n:
				if ClothLayout.cls(layout.cl[i]) != ClothLayout.BOOT or boot.opened(i):
					continue
				var gap := local.distance_squared_to(layout.pos[i])
				if gap < best:
					best = gap
					_choose(p,boot,i)
			continue
		var regions := [ClothLayout.R_BELL_L,ClothLayout.R_BELL_R] if kind == "sleeve" else [ClothLayout.R_HEM]
		for r: int in regions:
			if not layout.loose.has(r):
				continue
			var s := ClothLayer.surface(p)
			var strip: Dictionary = layout.loose[r]
			for bin_ in ClothLayout.BINS:
				for j in range(int(strip.start[bin_+1])-1,int(strip.start[bin_])-1,-1):
					var i := int(strip.cells[j])
					if s.opened(i):
						continue
					var gap := local.distance_squared_to(layout.pos[i])
					if gap < best:
						best = gap
						_choose(p,s,i)
					break
	if cloth != null:
		wet = cloth.wet_of(cell) >= Tuning.f("cloth.wet_stop")
		dyed = cloth.cell_colour(cell)


## Record the missing patch through the same operation as a hole made by
## a spell. The returned rag is drawn by the hand, not a second loose piece.
func tear(f: Fighter, r: float) -> int:
	if cloth == null or wet or not intact() or not ClothLayer.on():
		return 0
	var op := ClothLayer.current._op(f,cloth,"hole",{"c":offset,"r":r,"ld":Vector3.UP,"d":r})
	return int(op.get("_opened",0))
