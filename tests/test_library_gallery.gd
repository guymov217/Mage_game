extends Node
## Exercise real LibraryDuel props through the same byte stream that a
## spectator reads. The spectator never receives the source hall or IDs.
const Kit := preload("res://tests/duel_c_kit.gd")
const Feed := preload("res://scripts/duel/league/gallery_feed.gd")
const Board := preload("res://scripts/duel/league/gallery_board.gd")
const Stage := preload("res://scripts/duel/league/gallery_stage.gd")
const Library := Stage.Library
var t


class Mail extends RefCounted:
	var feed := Feed.new()
	var packet := {}
	var tick := 0

	func send_to(_peer: int, _kind: String, data: Dictionary, _reliable: bool) -> void:
		packet = bytes_to_var(var_to_bytes(data))

	func sample(m: DuelMatch) -> Dictionary:
		feed.audience[3] = true
		tick += 200
		feed.update(self,m,"library",tick,11)
		return packet


func _inside(stage: Stage) -> bool:
	if stage.eye.projection!=Camera3D.PROJECTION_ORTHOGONAL:
		return false
	var height := stage.eye.size*0.5
	var width := height*float(stage.size.x)/stage.size.y
	for sx: float in [-1.0,1.0]:
		for sz: float in [-1.0,1.0]:
			for world: Vector3 in [Vector3(12.6*sx,-0.92,10.6*sz),Vector3(11.8*sx,12.5,9.8*sz)]:
				var p := stage.eye.to_local(world)
				if absf(p.x)>width or absf(p.y)>height or -p.z<stage.eye.near or -p.z>stage.eye.far:
					return false
	return true


func _match_model(stage: Stage, prop: Breakable) -> Node3D:
	for piece: Node3D in stage.cover.get_children():
		if String(piece.name).begins_with(prop.model+"_") and piece.position.distance_to(prop.global_position)<0.01 \
				and piece.basis.y.distance_to(prop.global_basis.y)<0.001 and piece.basis.z.distance_to(prop.global_basis.z)<0.001:
			return piece
	return null


func _strike(prop: Breakable, side: float) -> void:
	var dir := prop.global_basis.z*side
	prop.struck(prop.global_position+Vector3.UP*1.3-dir*0.3,Tuning.f("cover.strong_hit_J"),dir)


func _moves(m: DuelMatch, hall: GreatLibrary, mail: Mail, board: Board) -> void:
	var stage := board.stage
	var first: Breakable = hall.cases.front()
	var last: Breakable = hall.cases.back()
	var retired := _match_model(stage,first)
	var kept := _match_model(stage,last)
	var cart := _match_model(stage,hall.nave_props[0])
	var desk := _match_model(stage,hall.tables[1])
	if not t.check(retired!=null and kept!=null and cart!=null and desk!=null,"live models before the strike"):
		return
	_strike(first,-1.0)
	_strike(last,1.0)
	await Kit.steps(self,1)
	var sample := mail.sample(m)
	board.accept(sample)
	t.check(hall.leaned.size()==2 and retired==_match_model(stage,first) and kept==_match_model(stage,last),
		"both directions pivot on the real feet, retaining object identity")
	if not t.check(retired.has_node("Leaning") and kept.has_node("Leaning"),"both hazards marked"):
		return
	var mark := kept.get_node("Leaning")
	var books := mark.get_children().filter(func(n): return n is Library.FallingBook)
	t.check(books.size()==3,"one short visual spill on each observed hit")
	if not books.is_empty():
		var book: Node3D = books[0]
		var here := book.global_position
		book._process(0.2)
		t.check(book.global_position.y<here.y and (book.global_position-here).dot(last.global_basis.z)>0,
			"the first book falls out on the same side as the lean")
	var late := Board.new()
	add_child(late)
	late.accept(sample)
	late.toggle_stage()
	var joined := _match_model(late.stage,last)
	t.check(joined!=null and joined.has_node("Leaning") and joined.get_node("Leaning").get_child_count()==2,
		"late join reconstructs the hazard without replaying an unwitnessed fall")
	late.free()
	# Drop a case at the front of the public array and one cart further
	# down. Rows compact and two different props now enter the budget.
	first.away()
	hall.nave_props[0].away()
	board.accept(mail.sample(m))
	t.check(not is_instance_valid(retired) and not is_instance_valid(cart) and kept==_match_model(stage,last) \
		and desk==_match_model(stage,hall.tables[1]) and kept.get_node("Leaning")==mark,
		"compaction cannot move the warning to a neighbour or restart the spill")
	var wide := stage.library.edges
	t.check(wide[Vector3.FORWARD].visible and wide[Vector3.LEFT].visible \
		and not wide[Vector3.BACK].visible and not wide[Vector3.RIGHT].visible,"wide cutaway opens toward the camera")
	var player: Node3D = stage.actors[0].root
	player.position = Vector3(-9.5,1,-5.0)
	player.rotation.y = PI*0.25
	board.choose(1)
	t.check(stage.selected==0 and stage.eye.projection==Camera3D.PROJECTION_PERSPECTIVE \
			and not wide[Vector3.FORWARD].visible and not wide[Vector3.LEFT].visible,
			"follow from the opposite corner opens that pair of walls")
	player.position = kept.position+Vector3.UP+kept.basis.z
	player.rotation.y = kept.rotation.y
	stage.follow(0)
	t.check(stage.eye.position.y>player.position.y+7.0 and kept.visible,
		"follow looks over nearby stacks without erasing real cover")
	board.choose(0)
	t.check(_inside(stage),"return to the complete wide view")
	last.away()
	board.accept(mail.sample(m))
	t.check(not is_instance_valid(kept) and not is_instance_valid(mark),"removing the shelf takes its warning and books")


func _room(seats: int, teams: bool, opened: bool) -> void:
	var m := Kit.start(self,{"mode":"net","arena":"library","party":true,"players":seats,
		"teams":teams,"open_arena":opened,"dedicated":true,"local_slot":1,"probe":true})
	m._fight()
	await Kit.steps(self,4)
	var hall := m.court.get("hall") as GreatLibrary
	var mail := Mail.new()
	var frame := mail.sample(m)
	var label := str(seats)+" seats"
	var fields := ["op","seq","session","arena","area","figures","round","scene","clock","score","teams","coop"]
	if not t.check(hall!=null and m.score.size()==seats and Feed.valid(frame,0) and frame.area==Library.AREA \
			and frame.size()==fields.size() and frame.has_all(fields) and var_to_bytes(frame).size()<=1200 \
			and frame.scene[0]==Feed.Frame.MAX_COVER,"only the existing bounded public fields "+label):
		await Kit.close(self,m)
		return
	var board := Board.new()
	add_child(board)
	var registered := Breakable.all.size()
	board.accept(frame)
	t.check(board.stage==null,"the map remains the default")
	board.toggle_stage()
	var stage := board.stage
	if t.check(stage!=null and stage.library!=null and stage.market==null,"dedicated Library scene "+label):
		t.check(_inside(stage) and stage.library.has_node("CisternWater") and stage.actors.size()==seats,
			"the entire nave, water and upper walls fit "+label)
		t.check(stage.own_world_3d and stage.library.get_world_3d()!=m.court.get_world_3d() \
			and stage.find_children("*","CollisionObject3D",true,false).is_empty() \
			and Breakable.all.size()==registered and DuelMatch.current==m,"isolated art only "+label)
		t.eq(hall.nave_props.size(),8,"all group equipment exists "+label)
		for prop: Breakable in hall.cases+hall.tables+hall.nave_props:
			t.check(_match_model(stage,prop)!=null,"real position, elevation and facing for "+prop.model+" "+label)
		t.eq(stage.cover.get_child_count(),Feed.Frame.MAX_COVER,"30 distinct reported pieces, including both storeys")
		var top: Breakable
		var ground: Breakable
		for item: Breakable in hall.props:
			if item.model=="lib_shelf_gallery" and top==null:
				top = item
			if item.model=="lib_shelf_wall" and ground==null:
				ground = item
		t.check(_match_model(stage,top)!=null and _match_model(stage,ground)!=null,"two real shelf heights")
		top.away()
		board.accept(mail.sample(m))
		t.check(_match_model(stage,ground)==null,"do not guess which of two levels remains")
		await _moves(m,hall,mail,board)
		var old := stage.library
		var legacy := mail.sample(m)
		legacy.erase("scene")
		board.accept(legacy)
		await get_tree().process_frame
		t.check(board.stage==null and not is_instance_valid(old),"map-only sample releases the entire model")
	board.free()
	await Kit.close(self,m)


func test_library_asymmetric_west_and_public_lean() -> void:
	await _room(3,false,false)


func test_library_triples_and_eight_have_split_dividers() -> void:
	await _room(6,true,false)
	await _room(8,false,true)


func test_library_requires_exact_public_bounds_and_supported_roster() -> void:
	for seats in range(3,9):
		t.check(Library.supports(Library.AREA,seats,false),"short or open "+str(seats))
	for patch in [[Library.AREA.grow(0.01),3,false],[Rect2(Library.AREA.position+Vector2.RIGHT,Library.AREA.size),3,false],
			[Library.AREA,0,false],[Library.AREA,2,false],[Library.AREA,5,true],[Library.AREA,9,false]]:
		t.check(not Library.supports(patch[0],patch[1],patch[2]),"unsupported model stays generic")
	var board := Board.new()
	add_child(board)
	var stage := Stage.new()
	stage.install(board,Library.AREA.grow(0.01),"library",3)
	t.check(stage.library==null and stage.market==null,"different hall dimensions never load fixed art")
	board.free()
