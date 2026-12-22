extends Node3D
## Two campaign rooms use the first pair from their chapter bestiary.
## Attach only after the course has named the story beat, before the first
## physics step. Practice, visitors, hard trials and online games keep their
## encounter tables. All actual attacks and counters belong to the brains.
const Kit = preload("res://scripts/ordan/maps/garden_views.gd")
const Atlas = preload("res://scripts/ordan/maps/atlas_hall.gd")
const SHELF := "Flank the bookcase. Throw both stars with Telekinesis."
const LEAP := "Two leeches. Sidestep when a blue trail appears."
const TWO := {14:"star_grain",17:"mana_leech"}
const GOLD := Color("ffc667")
const FROST := Color("b3faff")
const BLUE := Color("579de8")
const BRASS := Color("a66c43")
var shelf: Breakable
var trails := {}
var _director: CreatureDirector


static func open(d: CreatureDirector) -> Node3D:
	var step := int(d.get_meta("story_beat",-1))
	if not TWO.has(step) or d.active.size()!=1 or d.active[0].cid!=TWO[step] \
			or d.finished or d.mystery or d.activity!="" or d.has_meta("paired_hunt"):
		return null
	if (step==14 and not (d.yard is Atlas)) or (step==17 and d.yard.name!="InkVault"):
		return null
	var scene := new()
	scene.name = "PairedHunt"
	d.set_meta("paired_hunt",true)
	d.add_child(scene)
	scene._director = d
	scene._place(step)
	return scene


func _place(step: int) -> void:
	var d := _director
	var first := d.active[0]
	var middle := first.pos()
	var start: Vector3 = d.yard.spawns[0].position
	# Keep the initial camera centred between the two paths. No snap after
	# the player starts drawing. The second attack has its own tell.
	var offset := Vector3.BACK * 1.43 if step==14 else Vector3(-0.9,0,1.68)
	var second := d.spawn(first.cid, middle-offset)
	if second == null:
		return
	first.home = middle+offset
	var facing := d.player()-first.home
	first.set_pose(Transform3D(Basis(Vector3.UP,atan2(facing.x,facing.z)),first.home))
	if step==14:
		second.stagger = 1.45
		var hall := d.yard as Atlas
		shelf = hall._book_prop("lib_bookcase",start+Vector3.RIGHT*3.35,-PI*0.5,Vector3(2.4,2.7,0.6))
		shelf.name = "StarShelf"
		hall.columns.append(shelf)
		if not hall.headless:
			var carving := Kit.new()
			shelf.add_child(carving)
			_chart(carving)
			shelf.broke.connect(func(_item: Breakable): carving.queue_free(),CONNECT_ONE_SHOT)
		d.note(Loc.t(SHELF))
		set_physics_process(false)
	else:
		# The first can spring from the start. The other must crawl in from
		# the opposite bank. Its aim will lock AFTER the first sidestep.
		second.stagger = 0.55
		d.note(Loc.t(LEAP))
		for actor: Creature in [first,second]:
			actor.moves.phase.connect(_jump.bind(actor))


func _chart(art: Kit) -> void:
	# The face points down the lane. A pair of brass arrows frames a
	# little broken-line constellation inset in the back of the bookcase.
	const LAMP := Kit.Surface.LAMP
	const METAL := Kit.Surface.COPPER
	for side: float in [-1.0,1.0]:
		var centre := Vector3(0.0,1.56,0.345*side)
		art._block(centre,Vector3(0.53,0.53,0.045),BRASS,METAL,Basis(Vector3.BACK,PI/4))
		art._block(centre+Vector3.BACK*side*0.03,Vector3(0.21,0.21,0.04),GOLD,LAMP,Basis(Vector3.BACK,PI/4))
		for k in 8:
			var a := k*PI/4
			var ray := Vector3(cos(a),sin(a),0)
			art._block(centre+ray*0.25+Vector3.BACK*side*0.03,Vector3(0.11,0.027,0.035),FROST,LAMP,Basis(Vector3.BACK,a))
		for hand: float in [-1.0,1.0]:
			for i in 2:
				var point := centre+Vector3(hand*(0.75+0.27*i),0,0)
				for tilt: float in [-1.0,1.0]:
					art._strut(point,point+Vector3(-0.19*hand,tilt*0.21,0),0.047,GOLD if i else FROST,LAMP)
	art._flush(0)


func _jump(move: String, phase: String, actor: Creature) -> void:
	if move not in ["leap_latch","swarm_cling"]:
		return
	if phase!="tell":
		_hide(actor.serial)
		return
	if _director.finished or not actor.alive or not actor.memory.has("aim"):
		return
	_hide(actor.serial)
	# The same locked point the ballistic leap uses. A spell can still
	# interrupt it. These chevrons never follow a dodging player.
	var aim: Vector3 = actor.memory.aim
	var art: Kit
	if not _director.yard.headless:
		art = Kit.new()
		add_child(art)
		_path(art,actor.pos(),aim)
	trails[actor.serial] = {"actor":actor,"aim":aim,"art":art}


func _path(art: Kit, start: Vector3, aim: Vector3) -> void:
	var flat := (aim-start).slide(Vector3.UP)
	if flat.length_squared()<0.01:
		return
	var along := flat.normalized()
	var across := along.cross(Vector3.UP)
	for i in 7:
		var front := start+flat*(0.12+i*0.14)
		front.y = 0.028
		for side: float in [-1.0,1.0]:
			var base := front-along*0.135+across*side*0.078
			art._strut(base,front,0.026,FROST if i%2==0 else BLUE,Kit.Surface.LAMP)
	var tip := Vector3(aim.x,0.034,aim.z)
	for side: float in [-1.0,1.0]:
		var arm := along*0.17+across*side*0.17
		art._strut(tip-arm,tip+arm,0.037,GOLD,Kit.Surface.LAMP)
	art._flush(0)


func _hide(serial: int) -> void:
	if not trails.has(serial):
		return
	var entry: Dictionary = trails[serial]
	if is_instance_valid(entry.art):
		entry.art.queue_free()
	trails.erase(serial)


func _physics_process(_dt: float) -> void:
	for id: int in trails.keys():
		var a: Creature = trails[id].actor if is_instance_valid(trails[id].actor) else null
		if _director.finished or a==null or not a.alive or not _director.active.has(a):
			_hide(id)
