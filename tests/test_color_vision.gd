extends "res://tests/duel_a_kit.gd"
const Vision := preload("res://scripts/ordan/vision.gd")
const Contact := preload("res://scripts/ordan/vfx/vision_impact.gd")
const Teams := preload("res://scripts/duel/team_insignia.gd")


func _light(c: Color, simulation: String) -> float:
	return VfxPalette.lstar(VfxPalette.simulate(c,simulation))


func test_signal_values_and_real_school_paths() -> void:
	for malformed in [null,12,"red",{"color_vision":true},{"color_vision":"arbitrary"}]:
		t.eq(Vision.read(malformed),"standard","malformed preferences fall back")
	t.eq(Vision.tone("standard",true,Teams.FOE),Teams.FOE,"unchanged default")
	var paths := {}
	for symbol: String in GlyphShapes.all_symbols():
		var id := GlyphBank.school_of(symbol)
		var points := Vision.path(id)
		if not t.check(points.size()>=2,id+" has a trace"):
			continue
		t.check(not paths.has(hash(points)),id+" has its own shape")
		paths[hash(points)] = id
		var source := GlyphShapes.build(symbol)
		var bounds := Rect2(source[0],Vector2.ZERO)
		for p in source:
			bounds = bounds.expand(p)
		var divisor := maxf(bounds.size.x,bounds.size.y)
		t.check(points[0].is_equal_approx((source[0]-bounds.get_center())/divisor),"true first point "+id)
		t.check(points[-1].is_equal_approx((source[-1]-bounds.get_center())/divisor),"true last point "+id)
	t.eq(paths.size(),28,"28 separate monochrome signatures")
	t.eq(Vision.order_of("earth","water","earth"),["earth","water","earth"],"repeated schools keep their order")
	t.eq(Vision.order_of("water","fire"),["water","fire"],"orders differ")
	t.eq(Vision.order_of("unknown"),[],"no invented fallback glyph")
	t.check(not Vision.school_ink("protan","water").is_equal_approx(Vision.school_ink("tritan","water")),"aid changes spell ink")
	t.eq(Vision.school_ink("contrast","water"),Color.WHITE,"pure white on dark in high contrast")
	for profile: String in Vision.INKS:
		var mode := "grey" if profile=="contrast" else profile
		var first := Vision.tone(profile,false,Color.WHITE)
		var second := Vision.tone(profile,true,Color.WHITE)
		for simulation: String in [mode,"normal","grey"]:
			var one := _light(first,simulation)
			var two := _light(second,simulation)
			var dark := _light(Vision.RIM,simulation)
			t.check(absf(one-two)>=15.0,profile+" separates channels under "+simulation)
			t.check(minf(one,two)-dark>=45.0,profile+" ink survives on rim under "+simulation)
			for school: String in paths.values():
				var c := Vision.school_ink(profile,school)
				t.check(_light(c,simulation)-dark>=32.0,profile+" glyph "+school+" under "+simulation)


func test_live_option_and_reentry() -> void:
	var before: Variant = Save.get_value("settings",{})
	var old: Variant = Save.get_value("hub_place","")
	Save.set_value("settings",{"arrive":"court","language":"en","camera_motion":"off","swap_buttons":true})
	var s := AcademySession.start(self,true)
	await frames(2)
	s.open_pause("settings")
	for i in range(1,Vision.MODES.size()):
		s.ui.pause_action.emit("vision")
		t.eq(Vision.mode(),Vision.MODES[i],"next visual preset")
		t.check(s.ui.items.has(["vision",Vision.LABELS[i]]),"matching English key in pause menu")
		t.eq(Teams.tint(true),Vision.INKS[Vision.MODES[i]][0],"live ally badge")
		t.eq(Teams.tint(false),Vision.INKS[Vision.MODES[i]][1],"live enemy badge")
	s.close_pause()
	s.queue_free()
	await frames(3)
	var again := AcademySession.start(self,true)
	await frames(2)
	again.open_pause("settings")
	t.eq(Vision.mode(),"contrast","choice survived a new session")
	t.check(again.ui.items.has(["vision",Vision.LABELS[-1]]),"current choice on reentry")
	again.ui.pause_action.emit("vision")
	t.eq(Vision.mode(),"standard","back to the game's native palette")
	t.eq(Teams.tint(false),Teams.FOE,"native team colour")
	t.check(again.scene.caster.swap_buttons,"hand setting unchanged")
	t.eq(Save.get_value("settings",{}).camera_motion,"off","motion setting unchanged")
	again.close_pause()
	again.queue_free()
	await frames(3)
	Save.set_value("settings",before)
	Save.set_value("hub_place",old)
	Physique.forced = ""


func test_charge_keeps_private_geometry_and_spell() -> void:
	var before: Variant = Save.get_value("settings",{})
	Save.set_value("settings",{"color_vision":"standard"})
	var c := court(true,true)
	await frames(60)
	await charge_bolt(c,"wall")
	await frames(2)
	var overlay := c.magister.overlay
	var cs := c.casting
	if t.check(cs.charge!=null,"real hand charged a wall"):
		var view := cs.charge.view as ChargeView
		view._update(0.0)
		var original := cs.charge.ev.spec.to_dict()
		var normal := view.ghost_info.duplicate(true)
		var mana := cs.pool.mana
		var fraction := overlay.fuse
		var baseline := c.magister.look_dir()
		for profile: String in Vision.INKS:
			Save.set_value("settings",{"color_vision":profile})
			view._update(0.0)
			t.eq(view._profile,profile,"active preview updates")
			t.eq(view.ghost_info,normal,"actual aim and replacement footprints unchanged")
			t.eq(view.ghost.layers,MagisterCam.caster_layer(0),"same private eye")
			t.check((view.ghost.layers&MagisterCam.view_mask(1))==0,"other seat sees no ghost")
			t.check(overlay.held_spec==cs.charge.ev.spec,"reticle reads the local release")
			t.eq(overlay.held_spec.to_dict(),original,"no recolouring the spell itself")
			t.eq(cs.pool.mana,mana,"no second payment")
			t.eq(overlay.fuse,fraction,"same aim deadline")
			t.eq(c.magister.look_dir(),baseline,"same direction")
		cs.drop_charge("dropped")
		t.check(overlay.held_spec==null and overlay.fuse<0.0,"no stale hint after cancellation")
	done(c)
	await frames(3)
	Save.set_value("settings",before)


func test_signature_at_twelve_metres_and_occlusion() -> void:
	var before: Variant = Save.get_value("settings",{})
	var stage := Node3D.new()
	add_child(stage)
	var cam := Camera3D.new()
	cam.position = Vector3(0,1.5,12)
	stage.add_child(cam)
	cam.current = true
	var p := Vector3(0,1.5,0)
	var n := Vector3.BACK
	await frames(2)
	Save.set_value("settings",{"color_vision":"standard"})
	t.check(Contact.play(stage,p,n,"fire")==null,"no extra marks by default")
	Save.set_value("settings",{"color_vision":"deutan"})
	# Exercise the actual presenter path, including an advanced school
	# that could share a physical projectile appearance with another one.
	var d := VfxDirector.attach(stage,true)
	var o := SpellPresenter.opts_bare("beasts",Vector3(0,1.5,8),p,{"draw_only":true})
	var fx := SpellPresenter.play(d,"bolt",o)
	fx.strike(p,n,"stone")
	await frames(3)
	var mark := d.get_node_or_null("SpellSignature") as Contact
	if t.check(mark!=null and mark.visible,"visible actual contact"):
		t.eq(mark.schools,["beasts"],"the original school, never its particle stand-in")
		var surface := Contact.graphic("deutan","beasts").surface_get_material(0) as StandardMaterial3D
		t.check(surface!=null and not surface.no_depth_test,"real depth test")
		t.check(Contact.play(stage,p,n,"earth")==null,"coincident copies collapse")
		var pixels := cam.unproject_position(mark.global_position).distance_to(cam.unproject_position(mark.to_global(Vector3.UP)))
		var ratio := pixels/get_viewport().get_visible_rect().size.y
		t.check(absf(ratio-Contact.PIXELS/900.0)<0.005,"legible scale at 12 m")
	var wall := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(10,7,0.3)
	col.shape = slab
	wall.add_child(col)
	wall.position = Vector3(0,1.4,4)
	wall.collision_layer = VoxelPart.LAYER_WORLD
	stage.add_child(wall)
	await frames(4)
	t.check(not is_instance_valid(mark),"cover removes the cue")
	var hidden := Contact.play(stage,p,n,"water")
	await frames(4)
	t.check(not is_instance_valid(hidden),"no hint from a covered contact")
	stage.queue_free()
	await frames(3)
	Save.set_value("settings",before)
