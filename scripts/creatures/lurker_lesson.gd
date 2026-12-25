extends Node3D
## Chapter 2 and its Master rematch. A tip hunts above the ground. The pose
## offset is read by CreatureTrace, so that tip can be hit in motion.
## There is no extra hitbox, clock gate or second health bar.
const STORY := 5
const U := Vector3.UP
const BURN_S := 2.0
const RESIST_S := 0.5
const IMMUNITY_S := 3.0
const DEAD_WEAR := 0.65
const Art := preload("res://scripts/creatures/lurker_marks.gd")
var a: Creature
var b
var marks: VoxelShape
var moving := false
var safe_until := -1.0
var resist := 0.0
var _away := 0.0
var _dest := Vector3.ZERO
var _stop := 0.0
var _dip := 0.0
var _glow_until := -1.0
var _ash := []
var _base := 0
var _lost := 0
var _take := 0
var _front := 0
var _at := -1.0
var _neck := Vector3i(-1,-1,-1)
var _still := false
var _paint := -1.0


func begin(root: Creature) -> void:
	a = root
	b = a.brain
	name = "RootLesson"
	a.add_child(self)
	a.memory.root_lesson = self
	# The export has one snare mesh from floor to talon. Keep real
	# craters and knockback, but decide its cut at the thin neck here.
	# Never edit the shared reaction row, even on chapter restart.
	a._row = a.react_row().duplicate(true)
	a._row.no_sever = true
	if not a.director.yard.headless:
		marks = VoxelShape.new()
		add_child(marks)
		var prefs: Variant = Save.get_value("settings",{})
		set_motion_preference(str(prefs.get("camera_motion","normal")) if prefs is Dictionary else "normal")
		add_to_group(&"ordan_motion_preferences")
	_find_neck()
	_chase()


func set_motion_preference(value: String) -> void:
	_still = value in ["reduced","off"]


func _find_neck() -> void:
	# The crook under the hooked talon in the .vox grid. Re-select a
	# neighbouring live cell if the old one was torn out by a shot.
	var mid := Vector3(a._grid)*Vector3(0.72,0.66,0.50)
	var best := INF
	_neck = Vector3i(-1,-1,-1)
	for k: Vector3i in a.visual.cells:
		if a._section(k) != "snare":
			continue
		var dist := mid.distance_squared_to(Vector3(k))
		if dist < best:
			best = dist
			_neck = k


func focus() -> Vector3:
	if not is_instance_valid(a) or not a.alive:
		return Vector3.INF
	if not a.visual.cells.has(_neck):
		_find_neck()
	return a.cell_world(_neck) if _neck.x >= 0 else a.pos()


func _chase() -> void:
	# Commit to one side before travelling. A sidestep can leave this
	# attack pointing at empty flagstones. Never snap to the player.
	var p: Vector3 = a.director.player().slide(U)
	var way := p.direction_to(a.pos().slide(U))
	var bend := 0.48 if p.z >= 0.0 else -0.48
	_dest = p + way.rotated(U,bend)*3.25
	_stop = a.age + a.pos().slide(U).distance_to(_dest)/b.specf("motion.burrow_mps",2.5) + 0.54
	moving = true
	b.set_mode("hunt")
	b.cue("submerge")


func pursue(dt: float) -> bool:
	_away += dt
	if _away < 1.2 or a.age<_glow_until:
		return false
	_away = 0.0
	_chase()
	return true


func _rise() -> void:
	moving = false
	_dip = 0.0
	b.set_mode("emerge")
	b.cue("emerge")


func _physics_process(_dt: float) -> void:
	# CreatureRig.drive reconstructs every articulated transform at the
	# end of the director step. As a child we apply the soil depth after
	# that reconstruction. CreatureTrace now sees the same moving tip.
	if moving and not a.director.finished:
		a.visual.position.y = -_dip


func released() -> void:
	safe_until = a.age + IMMUNITY_S
	resist = 0.0
	if a.director.challenge:
		# A missed or escaped grab exposes the same cut as a burn
		# without starting a fire or destroying any cells.
		_glow_until = maxf(_glow_until,a.age+BURN_S)


# While rooted trial_walk is zero. Read the caster's movement request,
# never infer a struggle from knockback or the vine dragging a body.
func _struggle(dt: float) -> void:
	var ci: CasterInput = a.director.yard.caster
	var k := ci.keys
	var axis := Vector2(float(k.d)-float(k.a),float(k.w)-float(k.s)) if ci.human else ci.move_axis
	var want := ci.cam.flat_forward()*axis.y + ci.cam.flat_right()*axis.x
	var away: Vector3 = (a.director.player()-a.pos()).slide(U).normalized()
	resist = resist + dt if want.dot(away)>0.43 else 0.0
	if resist+0.00001>=RESIST_S:
		b.Ordinary._release(a)
		a.director.flash(a.director.player()-U*0.55,Color("b0df76"),0.35)


func tick(dt: float) -> bool:
	if _take>0 and a.age>=_at:
		_scorch()
	if _spent():
		return true
	_lost = roundi(a.lost_fraction()*a._whole_cells)
	if b.snared():
		_struggle(dt)
	if marks and a.age>=_paint:
		_paint = a.age+1.0/24.0
		var cubes := Art.frame(a,b,focus(),moving,glowing(),resist,_still)
		marks.visible = not cubes.is_empty()
		if marks.visible:
			marks.set_cubes(cubes)
	if not moving:
		if a.pos().slide(U).distance_to(a.director.player().slide(U))<=float(a.cfg.reach):
			_away = 0.0
		return false
	var remaining := a.pos().slide(U).distance_to(_dest)
	if a.age>=_stop or remaining<0.29 or a.pos().slide(U).distance_to(a.director.player().slide(U))<2.15:
		_rise()
		return false
	b.go("burrow")
	# Lower the drawn pose, never teleport or hide the fighting body.
	_dip = 1.03*minf(1.0,remaining/0.85)
	a.seek(_dest,b.specf("motion.burrow_mps",2.5),dt)
	return true


func glowing() -> bool:
	return a.age < _glow_until


func contact(pair: Array, form: String, part: String, at: Vector3, power: float) -> void:
	if power<=0.0 or not a.alive:
		return
	if moving:
		_rise()
	var ev: CastEvent = a.director.projectiles.event_for(a.last_spell_id)
	var size: int = RecognitionResult.Size.MEDIUM
	if ev and ev.spec:
		size = ev.spec.size_class
	if "water" in pair:
		# Extinguish the remaining front, never put lost voxels back.
		_take = 0
		_ash.clear()
		_glow_until = -1.0
		b.statuses.erase("burning")
		if b.mode=="burning":
			b.set_mode("fight")
	elif "fire" in pair:
		# A spread can touch several voxels with one release. Only
		# distinct bolts add another portion to the burning front.
		if form=="bolt" and a.last_spell_id>0 and not b.Ordinary._once(a,form):
			return
		if a.memory.has("mount"):
			b.Ordinary._release(a)
		a.moves.interrupt("burning")
		b.set_mode("burning")
		b.hold("burning",BURN_S)
		_glow_until = a.age+BURN_S
		if form=="bolt" or _take==0:
			_light(size if form=="bolt" else RecognitionResult.Size.SMALL)
	elif form=="bolt" and part in ["snare","shoots","thorns"]:
		var cutting := "earth" in pair or "ice" in pair or "blades" in pair
		if cutting and (glowing() or size>=RecognitionResult.Size.MEDIUM) and _neck_hit(at):
			a.sever_piece("snare")
	_lost = roundi(a.lost_fraction()*a._whole_cells)
	_spent()


func _neck_hit(at: Vector3) -> bool:
	# The Bolt meets the near surface of the curved stalk. Resolve its
	# distance across the marked cut, not down the wand ray into the
	# stem. A separate depth bound rules out a far branch lining up.
	# The crater has already formed. Use the pre-impact marker's grid
	# slot, before focus() relocates it to a surviving neighbour.
	if _neck.x < 0:
		return false
	var marker := a.cell_world(_neck)
	var delta := at-marker
	var depth := delta.dot(a.director.hand().direction_to(marker))
	var across := maxf(0.0,delta.length_squared()-depth*depth)
	var cut := 0.325 if glowing() else 0.173
	return absf(depth)<=0.58 and across<=cut*cut


func _spent() -> bool:
	if not a.alive:
		return true
	if a.active_part("snare") and a.lost_fraction() <= DEAD_WEAR:
		return false
	if a.memory.has("mount"):
		b.Ordinary._release(a)
	visible = false
	a.director.defeat(a)
	return true


func _light(size: int) -> void:
	# Layered by botanical section, leaves first. Burn in a few batches,
	# not a model rebuild per cell, and include the impact crater in
	# this cast's fraction. Refeeding carries over only unburnt fuel.
	var layers := [[],[],[],[],[]]
	for k: Vector3i in a.visual.cells:
		match a._section(k):
			"shoots": layers[0].append(k)
			"thorns": layers[1].append(k)
			"snare":
				# Keep the shooting landmark while foliage and bark fall.
				layers[4 if absf(k.y-a._grid.y*0.66)<5.0 else 2].append(k)
			_: layers[3].append(k)
	_ash.clear()
	for layer: Array in layers:
		_ash.append_array(layer)
	_ash.reverse()
	var shares: Array = b.spec("schools.fire.burn_share",[0.25,0.35,0.60])
	var cells := roundi(a._whole_cells * float(shares[clampi(size,0,2)]))
	var lost: int = roundi(a.lost_fraction()*a._whole_cells)
	# Consecutive, distinct bolts can build on the same advancing front.
	_take = mini(a._whole_cells,maxi(_base+_take,_lost)+cells)
	_base = lost
	_take = maxi(0,_take-_base)
	_front = 0
	_at = a.age+BURN_S/5.0


func _scorch() -> void:
	_front += 1
	var goal := _base + roundi(_take*(_front/5.0))
	var count: int = goal - roundi(a.lost_fraction()*a._whole_cells)
	var removed := []
	while count>0 and not _ash.is_empty():
		var cell: Vector3i = _ash.pop_back()
		if a.visual.cells.has(cell):
			removed.append(cell)
			count -= 1
	if not removed.is_empty():
		a.erase_cells(removed)
	_at += BURN_S/5.0
	if _front>=5:
		_take = 0
		_ash.clear()
