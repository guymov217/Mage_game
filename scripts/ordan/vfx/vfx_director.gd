class_name VfxDirector
extends Node3D
## The one place spell effects are played from (bible 8.2 "fx_director"): it owns the light budget (LightPool), the decals
## (DecalPool), the sound cue hooks (SoundCues), combat feel (FeelService: hitstop and camera) and the clutter governor,
## counts rendered frames, and advances every live SpellFx once per frame in a fixed order (deterministic).
##   var d := VfxDirector.attach(scene_root)
##   d.play({"school": "fire", "form": "bolt", "size": 1, "charge": 1.0, "from": tip, "to": point, ...})
## Frame order: feel (the hitstop counts down) -> effects advance (held while a hitstop freezes the peak) -> lights ->
## decals -> sound cues (so a cue scheduled on an effect's beat plays on the same frame its picture changes) -> clutter.
## Tests drive it by hand (manual = true; step(dt)) with no SceneTree.

static var current: VfxDirector = null

var low_graphics := false
var manual := false
var frame := 0
var lights: LightPool
var decals: DecalPool
var cues: SoundCues
var feel: FeelService
var governor: ClutterGovernor
var palette: VfxPalette
var effects: Array = []            # SpellFx, in the order they were played
var camera: Camera3D = null        # the eye ribbons face and shake applies to (null: the viewport's)
var played := 0
var history: Array = []            # the last effects that ended: {id, school, form, beats} (tests, the lab's report)
const HISTORY_KEEP := 64
var floor_y := 0.0
var overlays: Array = []           # BodyOverlay: hit flashes and wound surfaces riding struck parts
var _next_id := 1


static func attach(holder: Node, low_graphics_ := false) -> VfxDirector:
	var d := VfxDirector.new(low_graphics_)
	holder.add_child(d)
	return d


func _init(low_graphics_ := false) -> void:
	name = "VfxDirector"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # (drawn per rendered frame, not per physics tick)
	low_graphics = low_graphics_
	palette = VfxPalette.get_default()
	lights = LightPool.new(low_graphics)
	add_child(lights)
	decals = DecalPool.new(low_graphics)
	add_child(decals)
	cues = SoundCues.new()
	add_child(cues)
	feel = FeelService.new()
	add_child(feel)
	governor = ClutterGovernor.new(low_graphics)
	process_priority = 50   # (after the rigs and the bodies: effects read where things are this frame)


func _enter_tree() -> void:
	current = self
	SolidLink.dust_hook = chip_dust   # (HitChips draws its wound dust through it)


func _exit_tree() -> void:
	if current == self:
		current = null
	if SolidLink.dust_hook.is_valid() and SolidLink.dust_hook.get_object() == self:
		SolidLink.dust_hook = Callable()


var dusts: Array = []                # VoxelEmitter: wounds' impact dust (chip_dust)
var _dust_n := 0


## A wound's impact dust (HitChips through SolidLink.dust_hook, every hit that takes voxels) in crisp shaded voxels (data vfx.chip_dust, bible: dust is
## L-size matter cubes, never a soft blob): a few cubes in the dust's tint (its school's accent over grey, Guy's
## glowing-dust decision) puffed off the wound along `normal`, settling and shrinking away.
func chip_dust(at: Vector3, normal: Vector3, n: int, tint: Color, _school: String) -> void:
	var raw: Dictionary = VfxData.dict("vfx.chip_dust").duplicate(true)
	var c := Color(tint.r, tint.g, tint.b)
	raw["colors"] = ["#" + c.to_html(false), "#" + c.darkened(float(raw.get("dark_k", 0.25))).to_html(false)]
	raw.erase("dark_k")
	var k := float(raw.get("per_grain", 0.5))
	raw.erase("per_grain")
	var sp := FxRecipes.to_spec(raw, 1.0, palette, "")
	sp["amount"] = clampi(int(round(float(n) * k)), 1, int(raw.get("amount", 8)))
	var e := VoxelEmitter.make(FxRecipes.emitter_spec(sp), VfxSeed.of(0x5d057, "dust", _dust_n), 0.5 if low_graphics else 1.0)
	_dust_n += 1
	e.transform = Transform3D(SpellFx._basis_fwd(normal), at)
	add_child(e)
	e.fire()
	dusts.append(e)


## A new spell effect. opts (all optional but school/form): school, form (bolt, burst, beam, wall, rune), size (0..2),
## charge (1..2.5), variant ("", perfect, crumble, backfire, echo, mix:<school>), from (the wand tip), to (the aim point),
## normal (the surface's), surface (stone, wood, body, ward, floor, none), hold_frames (the orb's wait before it fires),
## on_impact (Callable(fx, point, normal, J)), id (the spell's id: its seed), threat (aimed at the local player).
func play(opts: Dictionary) -> SpellFx:
	var fx := SpellFx.new()
	var id := int(opts.get("id", _next_id))
	_next_id = maxi(_next_id, id) + 1
	fx.setup(self, id, opts)
	add_child(fx)
	effects.append(fx)
	played += 1
	return fx


## A spell struck a wizard's part (the HitEvent path: P3-2 wires it from the hit; the lab calls it from its own): the hit
## flash over the struck voxels (bible 6.3) and the school's wound surface (6.4: embers round the burn, rime, the stuck
## shard, the wet robe, the bruise, the clean cut). Drawing only: the wound itself is the damage path's.
func body_hit(fx: SpellFx, part: Node3D, at: Vector3, n: Vector3) -> void:
	if part == null or not is_instance_valid(part):
		return
	var modes: Array = ["flash"] + ((VfxData.dict("vfx.wound.modes")).get(fx.school, []) as Array)
	for m: String in modes:
		var o := BodyOverlay.make(part, at, n, m, fx.school, fx.hero_k * fx.size_k, VfxSeed.of(fx.id, "body_" + m), fx.aim)
		add_child(o)
		overlays.append(o)


func _process(delta: float) -> void:
	if not manual:
		step(delta)


## One rendered frame of `dt` seconds (game time: Engine.time_scale already in it).
func step(dt: float) -> void:
	frame += 1
	# (the camera's kick and shake, and the sound, run on through a hitstop (bible 6.1): the feel service gets the frame's
	# time without the stop's dip. Only the dip is taken out: a lab slow-motion (base_time_scale) still slows the camera)
	var dip := 1.0
	if feel.mode == FeelService.Mode.OFFLINE and feel.drive_time_scale and Engine.time_scale > 0.0:
		dip = Engine.time_scale / maxf(feel.base_time_scale, 0.0001)
	feel.tick(dt / maxf(dip, VfxData.f("vfx.hitstop.time_scale")))
	var hold := feel.frozen
	var eye := eye_pos()
	decals.tick_scars(dt, eye)   # before effects, so a handoff this frame never ticks twice
	for fx: SpellFx in effects.duplicate():
		if is_instance_valid(fx):
			fx.advance(0.0 if hold else dt, hold, eye)
	var k := 0
	while k < effects.size():
		var fx: SpellFx = effects[k]
		if not is_instance_valid(fx) or fx.done:
			if is_instance_valid(fx):
				history.append({"id": fx.id, "school": fx.school, "form": fx.form, "beats": fx.beats.duplicate(true)})
				if history.size() > HISTORY_KEEP:
					history.pop_front()
				governor.release(fx.id)
				_drop(fx)
			effects.remove_at(k)
			continue
		k += 1
	var j := 0
	while j < overlays.size():
		var o: BodyOverlay = overlays[j]
		if not is_instance_valid(o) or not o.step(0.0 if hold else dt):
			if is_instance_valid(o):
				_drop(o)
			overlays.remove_at(j)
			continue
		j += 1
	var di := 0
	while di < dusts.size():
		var de: VoxelEmitter = dusts[di]
		if not is_instance_valid(de):
			dusts.remove_at(di)
			continue
		de.step(0.0 if hold else dt, hold)
		if de.finished():
			de.queue_free()
			dusts.remove_at(di)
			continue
		di += 1
	lights.tick(dt, hold)
	decals.tick(dt)
	cues.tick(frame, 0.0 if hold else dt)
	if frame % 6 == 0:
		var dims := governor.dims(frame)
		for fx: SpellFx in effects:
			fx.set_dim(float(dims.get(fx.id, 1.0)))


## Where the viewer's eye is (ribbons face it).
func eye_pos() -> Vector3:
	var cam := camera
	if cam == null and is_inside_tree():
		cam = get_viewport().get_camera_3d()
	if cam != null and is_instance_valid(cam) and cam.is_inside_tree():
		return cam.global_position
	return Vector3(0, 1.6, 6)


## Ends an effect now (the governor evicted it, or the lab clears the stage).
func kill(id: int) -> void:
	for fx: SpellFx in effects:
		if fx.id == id:
			fx.finish_now()


## The governor evicted an effect: it sheds its particles and keeps its body (SpellFx.shed).
func shed(id: int) -> void:
	for fx: SpellFx in effects:
		if fx.id == id and is_instance_valid(fx) and not fx.done:
			fx.shed()


func clear() -> void:
	for fx: SpellFx in effects:
		if is_instance_valid(fx):
			fx.finish_now()   # dispose of active sigils under the decal pool before dropping their effects
			governor.release(fx.id)
			_drop(fx)
	effects.clear()
	for o: BodyOverlay in overlays:
		if is_instance_valid(o):
			_drop(o)
	overlays.clear()
	lights.clear()
	decals.clear()
	cues.clear()


func live() -> int:
	return effects.size()


func _drop(n: Node) -> void:
	if n.is_inside_tree():
		n.get_parent().remove_child(n)
		n.queue_free()
	else:
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
		n.free()
