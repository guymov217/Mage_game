extends Node
## Compare the top-down silhouettes emitted by all three live renderers.
## No material, school key, order of submission, vertex count or caption
## contributes to a single pixel. Compare the ordinary hit masks separately.
const FloorArt := preload("res://scripts/duel/mixed_floor_art.gd")
const Path := preload("res://scripts/duel/mixed_floor.gd")
const Profile := preload("res://scripts/duel/contact_profile.gd")
const Ordered := preload("res://scripts/duel/ordered_ground.gd")
const Birds := preload("res://scripts/duel/paper_birds.gd")
const F := Vector3.FORWARD
var t


class Raster:
	var pixels := PackedByteArray()

	func _init() -> void:
		pixels.resize(65*65)

	func stamp(points: PackedVector2Array) -> void:
		var hull := Geometry2D.convex_hull(points)
		var bounds := Rect2(hull[0],Vector2.ZERO)
		for v in hull:
			bounds = bounds.expand(v)
		for y in range(maxi(-32,ceili(bounds.position.y)),mini(32,floori(bounds.end.y))+1):
			for x in range(maxi(-32,ceili(bounds.position.x)),mini(32,floori(bounds.end.x))+1):
				var slot := x+32+65*(y+32)
				if not pixels[slot] and Geometry2D.is_point_in_polygon(Vector2(x,y),hull):
					pixels[slot] = 1

	func box(centre: Vector3,frame: Basis,extent: Vector3) -> void:
		var points := PackedVector2Array()
		for i in 8:
			var offset := Vector3(i&1,(i>>1)&1,(i>>2)&1)-Vector3.ONE*0.5
			var p := centre+frame*(extent*offset)
			points.append(Vector2(p.x,p.z)*10.0)
		stamp(points)


class FieldProbe extends FloorArt:
	var raster := Raster.new()

	func _stone(p: Vector3, frame: Basis, ext: Vector3, tint: Color) -> void:
		if used<CAP:
			raster.box(p,frame,ext)
		super._stone(p,frame,ext,tint)


class GravityProbe extends "res://scripts/duel/ordered_ground_art.gd":
	var raster := Raster.new()

	func _box(p: Vector3, size: Vector3, col: Color, orient := Basis.IDENTITY) -> void:
		if used<CAP:
			raster.box(p,orient,size)
		super._box(p,size,col,orient)


class BirdProbe extends "res://scripts/duel/paper_bird_art.gd":
	var raster := Raster.new()

	func _fold(a: Vector3,b: Vector3,c: Vector3,ink: Color) -> void:
		raster.stamp(PackedVector2Array([Vector2(a.x,a.z)*10,Vector2(b.x,b.z)*10,Vector2(c.x,c.z)*10]))
		super._fold(a,b,c,ink)


func _contact_pixels(lines: Array,width: float) -> PackedByteArray:
	var out := PackedByteArray()
	for z in range(-14,15):
		for x in range(-10,11):
			out.append(int(Path.inside(lines,Vector3(x,0,z)*0.18,width)))
	return out


func test_714_visible_silhouettes_and_the_actual_hit_masks() -> void:
	var masks := {}
	var contacts := {}
	var court := Courtyard.new()
	var width := float(Tuning.value("lab.contact").field_edge)
	var peak := 0
	for key: String in GlyphShapes.all_symbols():
		var a := GlyphBank.school_of(key)
		for other: String in GlyphShapes.all_symbols():
			var b := GlyphBank.school_of(other)
			if not Profile.mixed(a,b):
				continue
			var label := a+"+"+b
			var raster: Raster
			if not Ordered.pattern(a,b).is_empty():
				var gravity := GravityProbe.new()
				gravity.setup(a=="levitation",1.0,F,true)
				gravity.draw_beat(0.8,-0.1,0.34)
				raster = gravity.raster
				gravity.free()
			elif Birds.accepts(a,b,1.0):
				var bird := BirdProbe.new()
				var dives := a=="beasts"
				bird.setup(dives,F,1.7 if dives else 3.0,1.7 if dives else 0.83,true)
				bird.pose(Vector3.UP*1.74 if dives else -F*3+Vector3.UP*0.82,0.8,0,0)
				raster = bird.raster
				bird.free()
			else:
				var lines := Path.path(a,b,F,1.0)
				var art := FieldProbe.new()
				art.mark(court,a,b,lines,width)
				art.field_frame(0.8,-0.1)
				peak = maxi(peak,art.used)
				t.check(art.used>0 and art.used<art.CAP and art.multimesh.visible_instance_count==art.used,"complete batch "+label)
				raster = art.raster
				art.free()
				var mask := _contact_pixels(lines,width)
				t.check(mask.count(1)>80 and mask.count(1)<330,"bounded active lanes "+label)
				t.check(Path.inside(lines,Vector3.ZERO,width) and not Path.inside(lines,Vector3.RIGHT*1.15,width) \
					and not Path.inside(lines,Vector3.LEFT*1.15,width),"escape on either side "+label)
				var hit := mask.hex_encode()
				t.check(not contacts.has(hit),"shared contact "+label+" "+str(contacts.get(hit,"")))
				contacts[hit] = label
			var signature := raster.pixels.hex_encode()
			t.check(raster.pixels.has(1) and not masks.has(signature),"shared projection "+label+" "+str(masks.get(signature,"")))
			masks[signature] = label
	t.eq(contacts.size(),710,"ordinary field and native side branches")
	t.eq(masks.size(),714,"including the two distinct gravity sculptures and both paper flights")
	print("   Floor projections ",masks.size()," ordinary contact masks ",contacts.size()," peak blocks ",peak)
	court.free()


class Barrier:
	func _clear(start: Vector3,finish: Vector3) -> bool:
		return minf(start.z,finish.z)>-0.4


func test_walls_cut_the_visible_and_physical_branch_together() -> void:
	var lines := Path.path("time","light",F,1.0)
	var blocked := Path.clip(lines,Barrier.new(),Vector3.ZERO)
	t.check(blocked.size()<lines.size() and not blocked.is_empty(),"far arm removed")
	t.check(Path.inside(lines,F*1.5,0.55) and not Path.inside(blocked,F*1.5,0.55),"no through-wall contact")
	t.check(Path.inside(blocked,-F*1.87,0.55),"clear arm survives")
	var reversed := Path.path("light","time",F,1.0)
	t.check(Path.inside(lines,F*2.26,0.55) and not Path.inside(reversed,F*2.26,0.55),"draw order changes reachable tiles")
