extends "res://tests/duel_a_kit.gd"

const Garden := preload("res://scripts/ordan/hub/mirror_garden.gd")
const Art := preload("res://scripts/ordan/hub/mirror_garden_art.gd")


func test_waiting_mirrored_landings_and_non_destructive_hints() -> void:
	var g := Garden.new()
	var start := Garden.START+Vector3.UP
	g.step(start,0.25)
	g.step(Vector3.UP,0.1)
	t.check(not g.step(start,0.34) and not g.running,"walking past does not start a lesson")
	t.check(g.step(start,0.30) and g.running,"a deliberate pause wakes it")
	var first := g.source()
	var wrong := Garden.pad(first)+Vector3.UP
	var right := Garden.pad(g.target())+Vector3.UP
	t.check(wrong.x == -right.x and wrong.z == right.z,"same rune on opposite side")
	g.step(right,0.12)
	t.check(g.rescued.is_empty(),"no early credit during flight")
	g.step(wrong,1.1)
	t.check(g.hinted and g.rescued.is_empty(),"stepping under the moth shows the thread")
	g.step(right+Vector3.UP*2.5,0.2)
	g.step(right,0.08)
	g.step(start,0.1)
	t.check(not g.step(right,0.09),"partial landings never add up")
	t.check(g.step(right,0.09) and g.rescued.size()==1,"matching the mirror earns a companion")
	g.step(right,8.0)
	t.eq(g.rescued.size(),1,"holding a location cannot finish a route")
	g.step(Vector3.UP,1.4)
	t.check(not g.running and g.rescued.is_empty() and g.route==0,"leaving ends an unfinished game")
	g.free()


func test_routes_cycle_with_clear_distinct_tiles_and_bounded_motion() -> void:
	var g := Garden.new()
	var art := Art.new()
	g.add_child(art)
	art.build(g,BoxMesh.new())
	t.check(art.fixed_count>100 and art.fixed_count<=Art.STATIC,"one paving batch")
	for route in Garden.ROUTES.size():
		t.eq(g.route,route,"next pattern")
		var player := Garden.START+Vector3.UP
		t.check(g.step(player,0.7),"wake route")
		var last := -1
		for source: int in Garden.ROUTES[route]:
			t.eq(g.source(),source,"visible caller")
			var index := g.target()
			var a := Garden.pad(source)
			var b := Garden.pad(index)
			t.check(index!=last and a.x==-b.x and a.z==b.z,"different reflected target")
			last = index
			g.step(Garden.CENTRE+Vector3.UP,4.5)
			for mode: String in ["normal","reduced","off"]:
				g.set_motion_preference(mode)
				art.paint(g,player,Vector3(0,2.7,1),Vector3.BACK)
				t.check(g.still==(mode!="normal") and art.written>45 and art.written<=Art.MOVING,"bounded animation and assist")
			player = b+Vector3.UP
			t.check(g.step(player,0.22),"real landing")
		t.check(g.finale>0.0 and g.target()==-1,"no ghost target in finale")
		art.paint(g,player,Vector3(0,2.7,1),Vector3.BACK)
		t.check(art.written>100 and art.written<=Art.MOVING,"all companions visible")
		g.step(player,Garden.SHOW+0.01)
		t.check(not g.running and g.rescued.is_empty(),"new wake required")
	t.eq(g.route,0,"three patterns loop")
	g.free()


func _walk(hub: AcademyHub, point: Vector3) -> bool:
	hub.walk_path([Vector2(point.x,-point.z)],0.39)
	for tick in 700:
		await get_tree().physics_frame
		if not hub.walking():
			for rest in 98:
				await get_tree().physics_frame
			return true
	return false


func test_walking_through_the_arrival_arch_completes_the_first_dance() -> void:
	var h := AcademyHub.open(self,true,"court",false)
	t.check(not h.has_node("mirror_garden"),"no mounting in title")
	h.spawn_player("court",{})
	for tick in 40:
		await get_tree().physics_frame
	var g := h.get_node("mirror_garden") as Garden
	t.check(not g.running and g.art==null,"quiet spawn and headless play")
	var arrived := await _walk(h,Garden.START)
	if t.check(arrived and g.running,"walk out of the arch to wake the moth"):
		for i in 3:
			var destination := Garden.pad(g.target())
			arrived = await _walk(h,destination)
			if not t.check(arrived and g.rescued.size()==i+1,"walk to mirror "+str(i)):
				break
	t.check(g.finale>0.0 and h.queued=="" and not h.in_yard(),"festival without a duel queue")
	t.check(g.find_children("*","CollisionObject3D",true,false).is_empty(),"no added collision")
	h.queue_free()
	await frames(3)
	Physique.forced = ""
