class_name SolidDraw
extends VoxelShape
## The drawing of SolidPieces (scripts/spells/solid_pieces.gd): every piece of spell matter in flight, lodged in a wizard,
## skidding or lying at his feet, as ONE MultiMesh of shaded voxels (bible 6.11: one draw call for all of them; the pieces
## themselves have no physics body). A lodged piece is drawn on its part's interpolated transform, so it rides him through
## a stagger, a fall and a sever, frame by frame; a flying one between its last two physics steps. A piece that goes
## shrinks away (C4: no pops). At most lodge.scene_drawn_max lodged pieces are drawn (the newest).
## Drawing only: it never moves anything.

var src: SolidPieces = null
var drawn := 0                      # cubes drawn last frame (budget probes)
var drawn_lodged := 0
var cool_s := maxf(0.01, float(SolidMatter.rule("draw.cool_s")))
var cool_keep := float(SolidMatter.rule("draw.cool_keep"))
var _dark := {}                     # piece id -> the darkest of its matter colours (alpha 0: it has none: all of it glows)


static func attach(holder: Node, pieces: SolidPieces) -> SolidDraw:
	var d := SolidDraw.new()
	d.name = "SolidDraw"
	d.src = pieces
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	d.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # (it draws the interpolated places itself, per frame)
	holder.add_child(d)
	return d


func _process(_dt: float) -> void:
	redraw()


## The darkest of a piece's own matter colours (what its glowing cubes cool to), by piece id (its look never changes);
## alpha 0 when every cube of it glows (ice: no plain matter to cool to, so each cube keeps its colour, draw.cool_keep).
func darkest(p: SolidPieces.Piece) -> Color:
	if _dark.has(p.id):
		return _dark[p.id]
	var best := Color(0, 0, 0, 0)
	var lum := INF
	for c: Array in p.cubes:
		if float(c[3]) <= 0.0:
			var col: Color = c[2]
			if col.get_luminance() < lum:
				lum = col.get_luminance()
				best = col
	if _dark.size() > 512:
		_dark.clear()
	_dark[p.id] = best
	return best


func redraw() -> void:
	if src == null or not is_instance_valid(src):
		set_cubes([])
		return
	var out := []
	var lodged := src.pieces.filter(func(p: SolidPieces.Piece) -> bool: return p.state == SolidPieces.LODGED)
	var keep_l := int(SolidMatter.rule("lodge.scene_drawn_max"))
	var skip := {}
	if lodged.size() > keep_l:
		lodged.sort_custom(func(a: SolidPieces.Piece, b: SolidPieces.Piece) -> bool: return a.lodge_tick > b.lodge_tick or (a.lodge_tick == b.lodge_tick and a.id > b.id))
		for i in range(keep_l, lodged.size()):
			skip[(lodged[i] as SolidPieces.Piece).id] = true
	drawn_lodged = mini(lodged.size(), keep_l)
	for p: SolidPieces.Piece in src.pieces:
		if p.state == SolidPieces.GONE or p.fade <= 0.0 or skip.has(p.id) or p.cubes.is_empty() or (p.in_flight() and not p.draw_fly):
			continue
		var x := src.world_xform(p, true)
		if p.in_flight() and src.has_meta(&"stale_solid") and is_instance_valid(src.get_meta(&"stale_solid")):
			x = src.get_meta(&"stale_solid").old_flight(p,x)
		var k := p.draw_s * (p.fade if p.fade < 1.0 else 1.0)
		# (after its first contact its glow cools, draw.cool_s: then its glowing cubes are matter of its darkest colour, or,
		# when all of it glows (ice), keep their colours at draw.cool_keep of their glow, shaded by the scene)
		var u := clampf((p.age - p.hit_age) / cool_s, 0.0, 1.0) if p.hit_age >= 0.0 else 0.0
		var dark := darkest(p) if u > 0.0 else Color.BLACK
		for c: Array in p.cubes:
			var lp: Vector3 = c[0]
			if lp.z < p.cut.x or lp.z > p.cut.y:
				continue
			lp.z += p.shift_z
			var row := c.duplicate()
			row[0] = x * (lp * k)
			row[1] = float(c[1]) * k
			if u > 0.0 and float(c[3]) > 0.0:
				if dark.a <= 0.0:
					row[3] = float(c[3]) * lerpf(1.0, cool_keep, u)
					row[4] = 1.0
				elif u >= 1.0:
					row[2] = dark
					row[3] = 0.0
					row[4] = 1.0
				else:
					row[3] = float(c[3]) * (1.0 - u)
			out.append(row)
	drawn = out.size()
	set_cubes(out)
	set_fade(1.0, 1.0)
