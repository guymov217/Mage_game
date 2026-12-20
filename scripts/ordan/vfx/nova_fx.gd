class_name NovaFx
extends SpellFx
## The NOVA ending (bible 4.6; DESIGN "הסיומים": "a wave around the wizard, or an aura that stays on him").
##   wave  gather (the glyph collapses into the tip, motes spiral in: the size's form frames) -> release N (the white
##         pinpoint at the tip, a core-white disc slammed on the floor at the feet, the light, the caster's push-back) ->
##         the ring of the school's burst runs along the floor at 8 m/s to its radius (NovaRing) and STRIKES what stands in
##         its way (the school's impact on the target's face, its surface layer, the hit flash and wound through the real
##         hit path, hitstop by energy) -> the front dies -> the aftermath (embers to char, wet floor, cracks, swept rim,
##         frost, crush ring) shrinks away; decals stay.
##   aura  gather -> release N (a small slam at the feet) -> the school's idle wraps on from the hem up, rides the robe
##         (AuraWrap), its light never beyond 0.5 m -> it comes off, every cube shrinking (never a pop).
## One VoxelShape draws the whole ring, its marks and its secondaries (1 draw call; secondaries are analytic), rebuilt
## every rendered frame from a seeded plan (bible 1.6: the same cast looks the same in a replay).
## Played through the director like every spell effect (it IS a SpellFx: the director advances, sheds and kills it):
##   NovaFx.play(director, {"school": "fire", "size": 1, "charge": 1.0, "from": tip, "origin": feet, "tip": Callable,
##     "targets": [{"name", "pos" (floor centre), "radius", "surface" (body stone wood)}], "on_hit": Callable(fx, target,
##     at, n, J), "view": "caster"})            # wave
##   NovaFx.play(director, {"school": "ice", "aura": true, "wizard": w, ...})                 # aura
## Files of its own (bible 8.2): nova_fx.gd, nova_ring.gd, aura_wrap.gd; data/vfx.json "vfx.form.nova.*", "vfx.nova.*",
## "vfx.aura.*".

var aura := false
var origin := Vector3.ZERO           # the caster's feet (the ring's centre, on the floor)
var r_max := 3.75
var k_size := 1.0
var targets: Array = []
var on_hit: Callable
var wizard: Node3D = null            # the aura's wearer (a Wizard: its Fighter's parts)
var hold_s := 1.6
var plan: Dictionary = {}
var anchors: Array = []
var shape: VoxelShape = null
var hits: Array = []                 # [{name, f, at}] in order
var peak_voxels := 0                 # the most cubes this effect drew in one frame (its shape + its emitters)
var peak_shape := 0
var peak_draws := 0                  # the most draw calls at once (shape + emitters + flashes/heroes)
var build_us := 0                    # the slowest frame's rasteriser + buffer time (us)
var _aura_light := -1
var _decals_left: Array = []


static func play(d: VfxDirector, opts: Dictionary) -> NovaFx:
	var fx := NovaFx.new()
	var id_ := int(opts.get("id", d._next_id))
	d._next_id = maxi(d._next_id, id_) + 1
	fx.setup(d, id_, opts)
	d.add_child(fx)
	d.effects.append(fx)
	d.played += 1
	return fx


func setup(d: VfxDirector, id_: int, o: Dictionary) -> void:
	var oo := o.duplicate()
	oo["form"] = "nova"
	oo.erase("on_impact")
	super.setup(d, id_, oo)
	aura = bool(o.get("aura", false))
	origin = o.get("origin", Vector3(from.x, director.floor_y, from.z))
	targets = (o.get("targets", []) as Array).duplicate(true)
	if o.has("on_hit"):
		on_hit = o.on_hit
	wizard = o.get("wizard", null)
	hold_s = float(o.get("hold_s", VfxData.dict("vfx.form.nova.aura").hold_s))
	r_max = NovaRing.radius_of(size, charge)
	if school == "blades":
		r_max = Tuning.f("blades.aura_radius_m") if aura else minf(r_max, Tuning.f("blades.nova_reach_m"))
	k_size = float(Tuning.arr("spell.size_radius")[size]) / float(Tuning.arr("spell.size_radius")[1]) * pow(charge, Tuning.f("spell.charge_radius_exp")) * size_k
	fire_f = form_frames
	var nf := VfxData.dict("vfx.form.nova.frames")
	if aura:
		var au := VfxData.dict("vfx.form.nova.aura")
		end_f = fire_f + int(au.wrap_frames) + int(hold_s * FPS) + int(au.unwrap_frames)
	else:
		end_f = fire_f + int(ceil(NovaRing.last_frame(r_max)))
		var m := mult / VfxData.at("vfx.size.secondary_mult", 1)
		plan = NovaRing.plan(school, r_max, k_size, m * (float(VfxData.dict("vfx.variant").echo.secondaries) if variant == "echo" else 1.0), VfxSeed.of(id, "nova"), pal)
		# the decals: dropped under the front as it passes their radius (it covers their first frame)
		var dc := VfxData.dict("vfx.form.nova.decals")
		var dn := int(dc.n)
		for i in dn:
			var th := TAU * (float(i) + 0.5) / float(dn) + float(id % dn) / float(dn)
			_decals_left.append(Vector3(cos(th), 0.0, sin(th)) * r_max * float(dc.at))
	hero_k = k_size
	speed = NovaRing.speed()
	var mass := Tuning.f("spell.missile_mass_kg") * float(Tuning.arr("spell.size_mass")[size])
	J = float(o.get("J", mass * float(Tuning.arr("spell.bolt_speed_mps")[1]) * float(VfxData.dict("vfx.form.nova.hit").J_frac)))
	impact_f = -1


## The governor counts the ring's own cubes as well as its emitters' (the shape is this effect's body).
func advance(dt: float, hold: bool, eye: Vector3) -> void:
	super.advance(dt, hold, eye)
	if done or not is_instance_valid(director):
		return
	var ne := 0
	var nv := shape.count if shape != null else 0
	var nd := 1 if shape != null and shape.count > 0 else 0
	for p: Dictionary in parts:
		if p.node is VoxelEmitter:
			ne += 1
			nv += (p.node as VoxelEmitter).voxels
			nd += 1
		elif p.node is VoxelShape or p.node is FxRibbon:
			nd += 1
	director.governor.set_load(id, ne, nv)
	director.governor.set_aabb(id, AABB(origin - Vector3(r_max, 0.0, r_max), Vector3(r_max * 2.0, 2.0, r_max * 2.0)))
	peak_voxels = maxi(peak_voxels, nv)
	peak_draws = maxi(peak_draws, nd)


func _frame(k: int) -> void:
	if k == 1:
		phase = "charge"
		_spawn("gather", "gather", orb_pos(), aim, 1.0, "")
	if k == fire_f:
		_nova_release()


## Release, frame N: the pinpoint at the tip, the slam on the floor (drawn by the ring), the light, the sound, the push.
func _nova_release() -> void:
	_beat("release")
	phase = "travel" if not aura else "tail"
	director.governor.set_kind(id, "release")
	var at := tip()
	_cue("release", at)
	var pin := VoxelShape.new()
	var v := float(VfxData.arr("vfx.voxel_m")[0])
	var cubes := []
	var fr := VfxData.dict("vfx.flash.release")
	for p: Vector3 in VoxelShape.shell_cells(Vector3.ONE * float(fr.radius_m) * (1.0 + float(fr.size_k) * float(size)), v):
		cubes.append(VoxelShape.cube(p, v, pal.color(school, "core"), float(fr.energy), 0.0))
	pin.set_cubes(cubes)
	pin.position = at
	add_child(pin)
	_part(pin, "flash", float(fr.frames) / FPS, {})
	var li: Dictionary = VfxData.school(school, "light")
	if aura:
		var au := VfxData.dict("vfx.form.nova.aura")
		if wizard != null and is_instance_valid(wizard) and wizard.get("f") != null:
			var fi: Object = wizard.get("f")
			anchors = AuraWrap.gather(fi.get("parts"), wizard.get("robe"), director.floor_y, int(au.anchors), VfxSeed.of(id, "aura"))
		# its light: on the body, never beyond 0.5 m (bible 4.6)
		_aura_light = director.lights.request("orb", pal.color(school, "light"), float(li.energy) * float(au.light_mult), minf(float(li.range), float(au.light_range_m)), origin + Vector3.UP)
	else:
		_light = director.lights.request("release", pal.color(school, "light"), float(li.energy) * light_k * 1.5, float(li.range), origin + Vector3.UP * 0.4)
	if view == "caster":
		director.feel.release_kick(size, charge, true)
	shape = VoxelShape.new()
	shape.name = "NovaShape" if not aura else "AuraShape"
	shape.position = Vector3.ZERO if aura else origin
	add_child(shape)


func _continuous(_dt: float, _eye: Vector3) -> void:
	if f < fire_f or shape == null:
		_follow("", orb_pos())
		return
	var a := t * FPS - float(fire_f)
	var t0 := Time.get_ticks_usec()
	var cubes: Array
	if aura:
		cubes = _aura_cubes(a)
	else:
		cubes = NovaRing.draw(plan, a)
		_check_hits(a)
		_drop_decals(a)
	shape.multimesh.instance_count = cubes.size()
	if not cubes.is_empty():
		shape.multimesh.buffer = NovaRing.to_buffer(cubes)
	shape.count = cubes.size()
	shape.set_fade(1.0, dim)
	build_us = maxi(build_us, Time.get_ticks_usec() - t0)
	peak_shape = maxi(peak_shape, cubes.size())


func _aura_cubes(a: float) -> Array:
	var au := VfxData.dict("vfx.form.nova.aura")
	var on := float(au.wrap_frames)
	var hold := hold_s * FPS
	var off := float(au.unwrap_frames)
	var g := 0.0
	if a < on:
		g = NovaRing._ease(a / on)
	elif a < on + hold:
		g = 1.0
	else:
		g = 1.0 - clampf((a - on - hold) / off, 0.0, 1.0)
	var c := AuraWrap.axis(anchors, director.floor_y)[0] as Vector3 if not anchors.is_empty() else origin
	var cubes := []
	if school == "blades":
		var B := AuraWrap.cfg(school)
		var waist := c + Vector3.UP * float(NovaRing.cfg(school).waist_m)
		NovaRing.BladeForms.ring(cubes, waist, r_max, int(B.count), a * float(B.turns_s) / FPS, false, g, pal)
	else:
		cubes = AuraWrap.draw(school, anchors, director.floor_y, a, g, k_size, VfxSeed.of(id, "aura"), pal)
	# the slam at the feet on N (the aura's punctuation), small
	var mini_plan := {"school": school, "k": k_size * 0.6, "pal": pal}
	var sl := []
	NovaRing._slam(sl, mini_plan, a)
	for s: Array in sl:
		s[0] = (s[0] as Vector3) + c
	cubes.append_array(sl)
	if _aura_light > 0:
		if g <= 0.0 and a > on:
			director.lights.release(_aura_light)
			_aura_light = -1
		else:
			director.lights.move(_aura_light, c + Vector3.UP * 1.0)
			director.lights.set_dim(_aura_light, g)
	return cubes


## The front reaches a target: it strikes it (bible 4.1 impact at the front's height, the real hit path through on_hit).
func _check_hits(a: float) -> void:
	var R := NovaRing.radius_at(a, r_max)
	var hit: Dictionary = VfxData.dict("vfx.form.nova.hit")
	for tg: Dictionary in targets:
		if bool(tg.get("hit", false)):
			continue
		var p: Vector3 = tg.pos
		var flat := Vector3(p.x - origin.x, 0.0, p.z - origin.z)
		var dist := flat.length()
		if dist > r_max + float(tg.get("radius", 0.2)) or R < dist - float(tg.get("radius", 0.2)):
			continue
		tg["hit"] = true
		var d := flat.normalized() if dist > 0.01 else Vector3.FORWARD
		var h := float(NovaRing.cfg(school).waist_m) if school == "blades" else float(hit.height_m)
		var at := origin + d * maxf(0.0, dist - float(tg.get("radius", 0.2))) + Vector3.UP * h
		var n := -d
		_strike(tg, at, n, d)


func _strike(tg: Dictionary, at: Vector3, n: Vector3, d: Vector3) -> void:
	var hit: Dictionary = VfxData.dict("vfx.form.nova.hit")
	var surf := String(tg.get("surface", "stone"))
	if not beats.has("impact"):
		_beat("impact")
		director.governor.set_kind(id, "impact")
	hits.append({"name": String(tg.get("name", "")), "f": f, "at": at})
	_cue("impact", at)
	for sc: String in ["impact_" + surf, "impact_%s_%s" % [school, surf]]:
		if director.cues.cues.has(sc):
			_cue(sc, at)
	var hi := VoxelShape.new()
	hi.name = "HeroImpact"
	add_child(hi)
	var hb := SpellFx._basis_up(n)
	_part(hi, "hero", HeroFx.life(school, "impact") / FPS, {"beat": "impact", "at": at + n * 0.01, "basis": hb, "k": hero_k * float(hit.mult) * 1.4,
		"seed": VfxSeed.of(id, "hero_" + String(tg.get("name", ""))), "up": hb.inverse() * Vector3.UP, "surface": surf})
	var m := mult * float(hit.mult)
	_spawn(school + ".impact", "impact_" + String(tg.get("name", "")), at, n, m, "")
	if surf == "body":
		_spawn(school + ".body", "body_" + String(tg.get("name", "")), at, n, m, "")
	_spawn("surface." + surf, "surface_" + String(tg.get("name", "")), at, n, m, "")
	var li: Dictionary = VfxData.school(school, "light")
	if _light > 0:
		director.lights.release(_light)
	_light = director.lights.request("impact", pal.color(school, "light"), float(li.energy) * light_k * float(hit.light_mult), float(li.range) * 0.8, at + n * 0.3,
		{"flicker_hz": float(li.flicker_hz), "flicker_amp": float(li.flicker_amp)})
	var flags := {"charge": charge}
	director.feel.hit(J, flags)
	director.feel.impact_near(FeelService.klass_of(J, flags), director.eye_pos().distance_to(at))
	aim = d
	if on_hit.is_valid():
		on_hit.call(self, tg, at, n, J)


func _drop_decals(a: float) -> void:
	var R := NovaRing.radius_at(a, r_max)
	var kind := String(VfxData.school(school, "decal"))
	var k := 0
	while k < _decals_left.size():
		var p: Vector3 = _decals_left[k]
		if p.length() <= R:
			director.decals.place(kind, origin + p, Vector3.UP, k_size * float(VfxData.dict("vfx.form.nova.decals").size_k), id + k)
			_decals_left.remove_at(k)
			continue
		k += 1


func finish_now() -> void:
	if _aura_light > 0 and is_instance_valid(director):
		director.lights.release(_aura_light)
		_aura_light = -1
	super.finish_now()
