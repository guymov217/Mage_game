class_name ClothSurface
extends RefCounted
## One damaged part's cloth (docs/DESIGN.md "הגוף והבגדים"; docs/tech/clothes.md 2.2-2.4), or a hat's: made on the part's
## first cloth event, nothing before (a whole robe costs nothing). Its state is four bytes a cell, kept as the very bytes
## the shader reads (cloth_tex: flags, char, wet, frost; voxel_body.gdshader), so an upload is one copy. The shader
## applies it by INSTANCE_ID, so whatever the C++ core writes into the cells (a bruise's swell, a repaint, a voxel shown
## again) a cut-off cell stays gone. Nothing here touches a body voxel, an organ, a bone or a collider.
##
## Never hollow: a tight cell whose robe is gone is drawn as the linen under it (shirt or trousers, sunk a little); a loose
## cell (a bell, the skirt) is gone, and the limb under it is drawn in linen from the voxels' own skin cells (`sub`, the
## naked wizard's skin: FineBody's), placed as a wound's skin cells are (FineBody.mapped), so through a cut sleeve or
## skirt the forearm or the leg shows in its shirt or trousers, never the robe's empty inside. A wound bares a voxel:
## its linen goes and the wound's own cells (skin, fat, flesh, bone) are drawn.

const GONE := 1
const EDGE := 2
const BURN := 4
const FROZEN := 8
const FLAP := 16
const LINEN := 32
const CLOTH := 64
const SOAKED := 128     # its inside is wet with his blood: beside a wound of the trunk (open_wound)
const ROW := 256
const BLOODED := Color(0.42, 0.06, 0.055)   # linen soaked with his blood
const FineSmooth := preload("res://scripts/fighter/fine_smooth.gd")
static var _headless := DisplayServer.get_name() == "headless"   # (no drawn transforms to read back there)

var p: VoxelPart                     # the part (for a hat, his head)
var hat: WizardHat = null            # a hat's surface
var lay: ClothLayout
var n := 0
var px := PackedByteArray()          # 4 bytes a cell: flags, char, wet, frost (the shader's cloth_tex)
var wear := PackedFloat32Array()     # a touch's wear, per cell (cloth.wear_tear opens it)
var fine_ref: Dictionary = {}        # (the fine look this was made over: drawn anew, the surface is made anew)
var mi: MultiMeshInstance3D = null
var img: Image = null
var tex: ImageTexture = null
var mat: ShaderMaterial = null
var dirty := false
var fronts: Array = []               # cloth fires: {c, r, t_left, age, seq, skin, heat}
var flaps: Array = []                # ClothFlap nodes hanging off this part
var lin_want := {}                   # voxel -> true: the linen asked for over it (a loose cell gone over it)
var lin := {}                        # voxel -> slot: drawn now
var lin_free: Array = []
var lin_n := 0
var lin_mm: MultiMesh = null
var lin_mi: MultiMeshInstance3D = null
var lin_dirty := false
var lin_pack := {}                   # (bent at a break: the linen's cells past it as they lie unbent, FineBody._wound_pack's rows)
var far_mi: MultiMeshInstance3D = null   # a broken limb: the drawing of the half past the break (FineBody.dangle_on), and its own copy of the state,
var far_mat: ShaderMaterial = null       # for its cells are numbered apart (without it the robe torn off him hung on his broken shin again)
var far_tex: ImageTexture = null
var slot_i := 0                      # the part's index in his parts (15: the hat), for the ops and the hash
var tick_phase := 0.0
var events := 0
var damp := false                    # wet or frost somewhere on it (the slow step dries and thaws it)
var soaked := PackedByteArray()      # (1: SOAKED already, not looked at again)
var damp_cells := {}                 # cell -> true: the wet or frosted ones


static func make(part: VoxelPart, L: ClothLayout, h: WizardHat = null) -> ClothSurface:
	var s := ClothSurface.new()
	s.p = part
	s.hat = h
	s.lay = L
	s.n = L.n
	s.px.resize(s.n * 4)
	s.wear.resize(s.n)
	for c in s.n:
		var k := ClothLayout.cls(L.cl[c])
		if k != ClothLayout.NONE:
			s.px[c * 4] = CLOTH
	if h == null:
		s.fine_ref = part.fine
		s.mi = part.fine.get("mi")
	else:
		s.mi = h.mi
	var f = part.fighter
	if f != null and "parts" in f:
		s.slot_i = (f.parts as Array).find(part) if h == null else 15
	s.tick_phase = fposmod(float(s.slot_i) * Tuning.f("cloth.tick_stagger_s"), 1.0 / maxf(1.0, Tuning.f("cloth.tick_hz")))
	return s


## Still the drawing it was made over (a part drawn anew by FineBody.build is a new drawing).
func live() -> bool:
	if p == null or not is_instance_valid(p):
		return false
	if hat != null:
		return is_instance_valid(hat)
	return is_same(p.fine, fine_ref)


# ------------------------------------------------------------------------------------------------ the drawing

func _material() -> void:
	if mi == null or not is_instance_valid(mi) or DisplayServer.get_name() == "headless":
		return
	var base: Material = mi.material_override
	if base == null:
		base = FineHead.material()
	mat = (base as ShaderMaterial).duplicate()
	if FineSmooth.is_skin(base):
		FineSmooth._skins.append(weakref(mat))
	var rows := maxi(1, (n + ROW - 1) / ROW)
	var data := px.duplicate()
	data.resize(ROW * rows * 4)
	img = Image.create_from_data(ROW, rows, false, Image.FORMAT_RGBA8, data)
	tex = ImageTexture.create_from_image(img)
	mat.set_shader_parameter("cloth_on", true)
	mat.set_shader_parameter("cloth_tex", tex)
	var robe := _robe_colour()
	mat.set_shader_parameter("cloth_inside", _inside_colour(robe))
	mat.set_shader_parameter("cloth_linen", linen_colour())
	mat.set_shader_parameter("cloth_own", Tuning.f("cloth.own_light"))
	mat.set_shader_parameter("cloth_thread", robe.lerp(Color(1, 1, 1), Tuning.f("cloth.thread_light")))
	mat.set_shader_parameter("cloth_char", Fire.CHAR)
	mat.set_shader_parameter("cloth_frost", Fire.FROST)
	mat.set_shader_parameter("cloth_ember", Fire.EMBER)
	mat.set_shader_parameter("cloth_ember_glow", Tuning.f("cloth.ember_glow"))
	mat.set_shader_parameter("cloth_wet_dark", Tuning.f("cloth.wet_dark"))
	mat.set_shader_parameter("cloth_linen_sink", Tuning.f("cloth.linen_sink"))
	mat.set_shader_parameter("cloth_linen_size", Tuning.f("cloth.linen_size"))
	mi.material_override = mat


## The robe's colour on this wizard (his build's palette, robe slot).
func _robe_colour() -> Color:
	if hat != null:
		return WizardLook.hat_color(hat.get_parent()) if hat.get_parent() != null and hat.get_parent().get("robe") != null else Color(0.2, 0.2, 0.25)
	var pal: Array = (p.fine.d as Dictionary).get("palette", [])
	if pal.size() > WizardLook.SLOT_ROBE:
		var e: Array = pal[WizardLook.SLOT_ROBE]
		return Color(float(e[0]), float(e[1]), float(e[2]))
	return Color(0.3, 0.3, 0.35)


## The inside of the cloth (the faces seen through a hole, a sleeve's mouth, the hem's lip): the build's inside slot
## (the look's lining graded darker inward, docs/style/title_and_maker.md 4.6; an identity's: its robe x INSIDE_K).
func _inside_colour(robe: Color) -> Color:
	var inside_k := WizardLook.INSIDE_K
	if hat == null:
		var pal: Array = (p.fine.d as Dictionary).get("palette", [])
		if pal.size() > WizardLook.SLOT_INSIDE:
			var e: Array = pal[WizardLook.SLOT_INSIDE]
			# (Never much darker than the same lining is drawn in a whole robe's mouth, voxel_body.gdshader: one hole in it and the whole
			# inside went from cloth in the shade to a black pit, and he looked hollow.)
			var least := robe.srgb_to_linear() * Tuning.f("cloth.inside_least")
			var own := Color(float(e[0]), float(e[1]), float(e[2])).srgb_to_linear()
			return Color(maxf(own.r, least.r), maxf(own.g, least.g), maxf(own.b, least.b)).linear_to_srgb()
	return Color(robe.r * inside_k, robe.g * inside_k, robe.b * inside_k)


## The linen under the robe here: his shirt (the build's shirt slot) on the trunk and arms, the trousers (cloth.trouser_rgb)
## on the legs.
func linen_colour() -> Color:
	var c := Color(0.73, 0.7, 0.64)
	if hat == null:
		var pal: Array = (p.fine.d as Dictionary).get("palette", [])
		if pal.size() > 5:
			var e: Array = pal[5]
			c = Color(float(e[0]), float(e[1]), float(e[2]))
		var nm := String(p.part_name)
		if nm.begins_with("thigh") or nm.begins_with("shin"):
			var t: Array = Tuning.value("cloth.trouser_rgb")
			c = Color(float(t[0]), float(t[1]), float(t[2]))
	return c


## Sent to the drawing, once a frame at most (ClothLayer._process).
func upload() -> void:
	dirty = false
	if mat == null:
		_material()
	if tex == null:
		return
	var rows := maxi(1, (n + ROW - 1) / ROW)
	var data := px.duplicate()
	data.resize(ROW * rows * 4)
	img.set_data(ROW, rows, false, Image.FORMAT_RGBA8, data)
	tex.update(img)
	_upload_far()


## The same state for the half of a broken limb that is drawn apart.
func _upload_far() -> void:
	var fine: Dictionary = p.fine if hat == null else {}
	var to = fine.get("far_mi")
	if to == null or not is_instance_valid(to):
		far_mi = null
		return
	var slots: PackedInt32Array = fine.far_slot
	var count: int = (fine.far_mm as MultiMesh).instance_count
	var rows := maxi(1, (count + ROW - 1) / ROW)
	var from := px.to_int32_array()
	var out := PackedInt32Array()
	out.resize(ROW * rows)
	for s in mini(slots.size(), from.size()):
		if slots[s] >= 0:
			out[slots[s]] = from[s]
	var im := Image.create_from_data(ROW, rows, false, Image.FORMAT_RGBA8, out.to_byte_array())
	if to != far_mi:
		far_mi = to
		# (The plain material: a smooth skin's corners go by the cell's number too, FineSmooth.is_skin.)
		far_mat = (FineHead.material() as ShaderMaterial).duplicate()
		for k: String in ["cloth_on", "cloth_inside", "cloth_own", "cloth_linen", "cloth_thread", "cloth_char", "cloth_frost", "cloth_ember", "cloth_ember_glow", "cloth_wet_dark", "cloth_linen_sink", "cloth_linen_size"]:
			far_mat.set_shader_parameter(k, mat.get_shader_parameter(k))
		far_tex = ImageTexture.create_from_image(im)
		far_mat.set_shader_parameter("cloth_tex", far_tex)
		far_mi.material_override = far_mat
	else:
		far_tex.update(im)


## The limb is drawn bent at a break from now on, or straight again (FineBody.dangle_on, dangle_off).
func bent(on: bool) -> void:
	lin_pack = {}
	dirty = true
	if not on:
		for j in lin:
			_lin_write(j, lin[j])


## The linen past the break goes round the bend with the leg in it (FineBody.lay, as the wound's cells: `g` the bend, `nc` the core or null).
func lay_linen(g: Array, nc) -> void:
	if lin_mm == null or lin.is_empty():
		return
	if lin_pack.is_empty():
		var slots := PackedInt32Array()
		var rows := PackedFloat32Array()
		var pv := p._dangle_pivot()
		var tip: Vector3 = p._across()[2]
		for j: int in lin:
			var lp := p.local_positions()[j]
			if (lp - pv).dot(tip) <= 0.0:
				continue
			_lin_write(j, lin[j])
			for k in 8:
				var t := lin_mm.get_instance_transform(int(lin[j]) * 8 + k)
				var bx := t.basis
				slots.append(int(lin[j]) * 8 + k)
				rows.append_array([bx.x.x, bx.y.x, bx.z.x, t.origin.x, bx.x.y, bx.y.y, bx.z.y, t.origin.y, bx.x.z, bx.y.z, bx.z.z, t.origin.z, lp.x, lp.y, lp.z])
		lin_pack = {"slots": slots, "rows": rows}
	var at: PackedInt32Array = lin_pack.slots
	if at.is_empty():
		return
	var r: PackedFloat32Array = lin_pack.rows
	if nc != null and nc.has_method("lay_cells"):
		nc.lay_cells(lin_mm, r, at, g[0], g[2], g[1], g[6], g[7], g[5], g[3], g[4], p._bend_x)
		return
	var layers := {}
	for q in at.size():
		var o := q * 15
		var lp := Vector3(r[o + 12], r[o + 13], r[o + 14])
		lin_mm.set_instance_transform(at[q], p._bent(Transform3D(Basis(), lp), g, layers) * Transform3D(Basis(), -lp)
			* Transform3D(Basis(Vector3(r[o], r[o + 4], r[o + 8]), Vector3(r[o + 1], r[o + 5], r[o + 9]), Vector3(r[o + 2], r[o + 6], r[o + 10])), Vector3(r[o + 3], r[o + 7], r[o + 11])))


# ------------------------------------------------------------------------------------------------ state

func flags(s: int) -> int:
	return px[s * 4]


func has(s: int, f: int) -> bool:
	return (px[s * 4] & f) != 0


func set_flag(s: int, f: int, on := true) -> void:
	var v := px[s * 4]
	px[s * 4] = (v | f) if on else (v & ~f)
	dirty = true


func char_of(s: int) -> float:
	return float(px[s * 4 + 1]) / 255.0


func wet_of(s: int) -> float:
	return float(px[s * 4 + 2]) / 255.0


func frost_of(s: int) -> float:
	return float(px[s * 4 + 3]) / 255.0


func set_char(s: int, v: float) -> void:
	px[s * 4 + 1] = clampi(roundi(v * 255.0), 0, 255)
	dirty = true


func set_wet(s: int, v: float) -> void:
	px[s * 4 + 2] = clampi(roundi(v * 255.0), 0, 255)
	_damp(s)
	dirty = true


func set_frost(s: int, v: float) -> void:
	px[s * 4 + 3] = clampi(roundi(v * 255.0), 0, 255)
	_damp(s)
	dirty = true


## (The cells wet or frosted: the slow step dries and thaws only these.)
func _damp(s: int) -> void:
	if px[s * 4 + 2] > 0 or px[s * 4 + 3] > 0:
		damp_cells[s] = true
		damp = true
	else:
		damp_cells.erase(s)


## The cloth of cell `s` is open (gone, or linen showing, or in a flap): no robe there.
func opened(s: int) -> bool:
	return (px[s * 4] & (GONE | LINEN | FLAP)) != 0


func is_cloth(s: int) -> bool:
	return ClothLayout.cls(lay.cl[s]) != ClothLayout.NONE


## Its voxel is there (the body under it alive): a dead voxel's cells the core hides already.
func over_live(s: int) -> bool:
	var j := lay.par[s]
	return hat != null or j < 0 or p.alive[j] == 1


## Cell `s`'s cloth opened: a loose cell (a hat's) gone, a tight one showing the linen under it. False when it was open.
func open_cell(s: int) -> bool:
	if not is_cloth(s) or opened(s):
		return false
	if lay.is_loose(s) or hat != null:
		set_flag(s, GONE)
		set_flag(s, EDGE | BURN, false)
		if hat == null and lay.par[s] >= 0:
			lin_want[lay.par[s]] = true
			lin_dirty = true
	else:
		set_flag(s, LINEN)
		set_flag(s, EDGE, false)
	return true


const OPEN := GONE | LINEN | FLAP

## The rim round the cells `opened` (cloth still whole within cloth.edge_cells of them): a frayed edge.
func rim(opened_cells: PackedInt32Array) -> void:
	var skip := PackedByteArray()
	skip.resize(n)
	var at := PackedVector3Array()
	at.resize(opened_cells.size())
	for k in opened_cells.size():
		skip[opened_cells[k]] = int((px[opened_cells[k] * 4] & OPEN) != 0)
		at[k] = lay.pos[opened_cells[k]]
	for q in lay.near_any(at, lay.fsz * Tuning.f("cloth.edge_cells"), skip):
		var v := px[q * 4]
		if (v & OPEN) == 0:
			px[q * 4] = v | EDGE
	dirty = true


## Opens all of `cells` and frays their rim. Returns how many opened. (Each as open_cell does it.)
func open_all(cells: PackedInt32Array, fray := true) -> int:
	var done := PackedInt32Array()
	var cl := lay.cl
	for s in cells:
		var c := cl[s] & 7
		var v := px[s * 4]
		if c == ClothLayout.NONE or (v & OPEN) != 0:
			continue
		if c == ClothLayout.LOOSE or hat != null:
			px[s * 4] = (v | GONE) & ~(EDGE | BURN)
			if hat == null and lay.par[s] >= 0:
				lin_want[lay.par[s]] = true
				lin_dirty = true
		else:
			px[s * 4] = (v | LINEN) & ~EDGE
		done.append(s)
	if not done.is_empty():
		dirty = true
		if fray:
			rim(done)
		events += 1
	return done.size()


## Opens the cloth round a wound. The linen that frames it is soaked with his blood (on a linen cell EDGE says that; a clean
## pale ring round a wound read as a badge sewn on his robe). Returns how many opened.
func open_wound(cells: PackedInt32Array) -> int:
	var k := open_all(cells)
	for s in cells:
		var v := px[s * 4]
		if (v & (LINEN | FLAP)) == LINEN:
			px[s * 4] = v | EDGE
			dirty = true
	# (Slantwise through the wound one sees along him under the robe, which stands a little off him: there its inside is wet with
	# his blood. In its own dark colour that strip read as an empty robe. Only near the wound: further off a gap at a seam shows the
	# inside of the cloth and no wound. Not a loose sleeve's or skirt's: its lining is seen whole.)
	if k > 0 and hat == null and not FineBody.lined(p):
		var pos := lay.pos
		var mid := Vector3.ZERO
		for s in cells:
			mid += pos[s] / cells.size()
		var r := 0.0
		for s in cells:
			r = maxf(r, pos[s].distance_to(mid))
		if soaked.is_empty():
			soaked.resize(n)
		for s in lay.near_set(mid, r + Tuning.f("cloth.soak_inside_m") * p.part_scale, soaked):
			soaked[s] = 1
			px[s * 4] |= SOAKED
		dirty = true
	return k


func gone_count() -> int:
	var k := 0
	for s in n:
		if (px[s * 4] & (GONE | LINEN | FLAP)) != 0:
			k += 1
	return k


## The state's hash (the bytes the shader reads): the same hits give the same hash, on every peer.
func state_hash() -> int:
	return hash(px)


# ------------------------------------------------------------------------------------------------ the linen under loose cloth

## The voxels the linen is drawn over now: asked for, alive, not bared by a wound (its own cells are drawn then), not
## covered by a whole cell of tight cloth drawn over it, and with skin of its own (the naked wizard's skin cells).
func linen_sync() -> void:
	lin_dirty = false
	if hat != null:
		return
	var fine: Dictionary = p.fine
	var code: PackedInt32Array = fine.get("code", PackedInt32Array())
	var wound: Dictionary = fine.get("wound", {})
	var of: Dictionary = fine.get("of", {})
	var reveal := p.vf * p.part_scale * Tuning.f("cloth.loose_reveal_k")
	var want := {}
	for j in lin_want:
		for k in p.voxels_within(p.local_of(int(j)), reveal):
			want[k] = true
	var keys: Array = want.keys()
	keys.sort()
	var drawn := {}
	for j: int in keys:
		if p.alive[j] == 0 or wound.has(j) or j >= code.size():
			continue
		var cd := code[j]
		if cd == 0 or cd == FineBody.DEEP or not _has_skin(cd):
			continue
		var covered := false
		for s in (of.get(j, []) as Array):
			if not opened(s) and not lay.is_loose(s) and is_cloth(s):
				covered = true
				break
			if not is_cloth(s) and not opened(s):
				covered = true   # (his own skin drawn there: a hand, a boot's top)
				break
		if not covered:
			drawn[j] = true
	for j in lin.keys():
		if not drawn.has(j):
			_lin_off(j)
	for j in drawn:
		if not lin.has(j):
			_lin_on(j)
	if fine.has("far_mm"):
		lin_pack = {}
		lay_linen(p._bend_geom(), Greedy.core())


static func _has_skin(cd: int) -> bool:
	for k in 8:
		if (cd >> (2 * k)) & 3 == 1:
			return true
	return false


func _lin_on(j: int) -> void:
	var slot := -1
	if not lin_free.is_empty():
		slot = lin_free.pop_back()
	else:
		slot = lin_n
		lin_n += 1
	lin[j] = slot
	_lin_write(j, slot)


func _lin_off(j: int) -> void:
	var slot: int = lin[j]
	lin.erase(j)
	lin_free.append(slot)
	if lin_mm != null and slot * 8 + 8 <= lin_mm.instance_count:
		var none := Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO)
		for k in 8:
			lin_mm.set_instance_transform(slot * 8 + k, none)


func _lin_drawing() -> MultiMesh:
	if lin_mm != null or DisplayServer.get_name() == "headless" or not p.fine.has("mi"):
		return lin_mm
	lin_mm = MultiMesh.new()
	lin_mm.transform_format = MultiMesh.TRANSFORM_3D
	lin_mm.use_colors = true
	lin_mm.use_custom_data = true
	lin_mm.mesh = FineBody._box(float(p.fine.fsz))
	lin_mm.instance_count = 8 * Tuning.i("cloth.linen_slots")
	lin_mm.visible_instance_count = 0
	lin_mi = MultiMeshInstance3D.new()
	lin_mi.name = "ClothLinen"
	lin_mi.multimesh = lin_mm
	lin_mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	lin_mi.top_level = true
	lin_mi.custom_aabb = (p.fine.mi as MultiMeshInstance3D).custom_aabb
	lin_mm.custom_aabb = lin_mi.custom_aabb
	p.add_child(lin_mi)
	p.draw_with.append(lin_mi)
	lin_mi.global_transform = p.global_transform
	return lin_mm


func _lin_write(j: int, slot: int) -> void:
	var mm := _lin_drawing()
	if mm == null:
		return
	if slot * 8 + 8 > mm.instance_count:
		var old := mm.buffer
		mm.instance_count = mm.instance_count * 2
		var buf := mm.buffer
		for q in old.size():
			buf[q] = old[q]
		mm.buffer = buf
	mm.visible_instance_count = maxi(mm.visible_instance_count, lin_n * 8)
	var code: int = (p.fine.code as PackedInt32Array)[j]
	var fsz: float = p.fine.fsz
	var c := p.local_of(j)
	var col := linen_colour()
	col = Color(col.r, col.g, col.b) * (1.0 + 0.5 * Tuning.f("cloth.own_light"))   # (it lies in the robe's shade)
	# (Beside a wound it is soaked with his blood, as the tight linen is: through a hole the leg shows as a hurt leg.)
	var wound: Dictionary = p.fine.get("wound", {})
	for q in p.voxels_within(c, p.vf * p.part_scale * 2.3):
		if wound.has(q):
			col = BLOODED
			break
	var cu := VoxelPart.kind_data(1, 0, 0)
	for k in 8:
		var cc := (code >> (2 * k)) & 3
		var at := c + (Vector3(float(k & 1), float((k >> 1) & 1), float((k >> 2) & 1)) - Vector3(0.5, 0.5, 0.5)) * fsz
		var t := FineBody.mapped(p, p.fine.d, at, 0.97)
		var h := float(absi(hash(Vector2i(j, k))) % 1000) / 1000.0
		mm.set_instance_transform(slot * 8 + k, t if cc == 1 else Transform3D(Basis().scaled(Vector3.ZERO), t.origin))
		mm.set_instance_color(slot * 8 + k, Color(col.r * (0.94 + 0.1 * h), col.g * (0.94 + 0.1 * h), col.b * (0.94 + 0.1 * h), 1.0))
		mm.set_instance_custom_data(slot * 8 + k, cu)


# ------------------------------------------------------------------------------------------------ what the cells look like now

## Cell `s` where it is drawn now, in the world (for a piece cut off it), and its colour.
func cell_world(s: int) -> Transform3D:
	var base := p.global_transform if hat == null or mi == null else mi.global_transform
	if hat != null and mi != null and is_instance_valid(mi) and s < hat.cell_xf.size():
		return mi.global_transform * (hat.cell_xf[s] as Transform3D)
	if mi != null and not _headless and is_instance_valid(mi) and mi.multimesh != null and s < mi.multimesh.instance_count:
		var t := mi.multimesh.get_instance_transform(s)
		if t.basis.determinant() > 1e-12:
			return mi.global_transform * t
	if hat != null and mi != null and is_instance_valid(mi):
		return mi.global_transform * Transform3D(Basis(), lay.pos[s])
	return base * Transform3D(Basis().scaled(Vector3.ONE * lay.fsz / maxf(1e-5, lay.fsz)), lay.pos[s])


func cell_colour(s: int) -> Color:
	if mi != null and is_instance_valid(mi) and mi.multimesh != null and mi.multimesh.use_colors and s < mi.multimesh.instance_count:
		var c := mi.multimesh.get_instance_color(s)
		return Color(c.r, c.g, c.b, 1.0)
	return _robe_colour()
