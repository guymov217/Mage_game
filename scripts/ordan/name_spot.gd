extends RefCounted
## WHERE A CASTER READS HIS OWN SPELL'S NAME (docs/tech/glyph_reading.md B9): one rule for the campaign's label
## (SpellLabel, in the world) and the duel's (OrdanHud, on his own screen only). It stands over his hat; when that would
## cover the aim point, a foe, a foe's own name tag or a glyph being drawn, beside his head, left (the wand is on his
## right) or right, or across his back. It stays where it is while that spot is clear, so it does not hop about.
const Vision := preload("res://scripts/ordan/vision.gd")


static func box(cam: Camera3D, points: Array[Vector3]) -> Rect2:
	var out := Rect2(cam.unproject_position(points[0]), Vector2.ZERO)
	for p in points:
		out = out.expand(cam.unproject_position(p))
	return out


## `w` on the screen, hat to feet, arms out as when he casts (Rect2() when he is behind the camera).
static func body_box(cam: Camera3D, w: Wizard) -> Rect2:
	var mid := w.f.torso.global_position
	var points: Array[Vector3] = [w.f.head.global_position + Vector3.UP * 0.4, mid, Vector3(mid.x, w.global_position.y, mid.z)]
	for p in points:
		if cam.is_position_behind(p):
			return Rect2()
	var man := box(cam, points)
	return man.grow_individual(man.size.y * 0.22, 0.0, man.size.y * 0.22, 0.0)


## The corners in the world of what `trace` has drawn.
static func corners(trace: WandTrace) -> Array[Vector3]:
	if trace == null or not is_instance_valid(trace) or trace.pts.is_empty():
		return []
	var lo := trace.pts[0]
	var hi := lo
	for p in trace.pts:
		lo = lo.min(p)
		hi = hi.max(p)
	return [trace.world_of(lo), trace.world_of(Vector2(hi.x, lo.y)), trace.world_of(hi), trace.world_of(Vector2(lo.x, hi.y))]


## The glyph `input` is drawing now, on `cam`'s screen (Rect2() when none).
static func glyph_box(cam: Camera3D, input: CasterInput) -> Rect2:
	if input == null or not is_instance_valid(input) or not input.drawing:
		return Rect2()
	var at := corners(input.trace)
	for p in at:
		if cam.is_position_behind(p):
			return Rect2()
	return box(cam, at) if not at.is_empty() else Rect2()


## The aim point and what is drawn round it (the reticle, its fuse; the held spell's seals under it in an assisted view).
static func aim_box(view: Vector2) -> Rect2:
	var r := Tuning.f("name_label.aim_clear_px") * view.y / 900.0
	return Rect2(view * 0.5 - Vector2(r, r), Vector2(2.0 * r, r * (2.0 if Vision.mode() == "standard" else 3.0)))


## Where a name of `size` goes: {at: its top left corner, side: 0 over the hat | 1 left | 2 right | 3 on his back}. `hat` and `head` on
## the screen, `rise` how far (px) it has drifted up, `blocked` what it may not cover, `was` the side it is on now (-1 new).
static func place(hat: Vector2, head: Vector2, size: Vector2, view: Vector2, blocked: Array[Rect2], rise := 0.0, was := -1) -> Dictionary:
	var gap := Tuning.f("name_label.gap_px") * view.y / 900.0
	var over := hat - size * 0.5
	var top := over.y - rise
	for b in blocked:   # (the drift stops under what is above it)
		if b.has_area() and b.end.y <= over.y and b.position.x < over.x + size.x and b.end.x > over.x:
			top = maxf(top, b.end.y)
	var off := absf(head.y - hat.y) + gap
	var me := Rect2(head, Vector2.ZERO).grow((off - gap) * 0.4)   # (his own head: a name pushed in from the edge may reach it)
	var spots := [Vector2(over.x, top), Vector2(head.x - off - size.x, head.y - size.y * 0.5), Vector2(head.x + off, head.y - size.y * 0.5),
		Vector2(head.x - size.x * 0.5, head.y + off)]
	var best := 0
	var least := INF
	for side: int in ([was, 0, 1, 2, 3] if was >= 0 else [0, 1, 2, 3]):
		var at: Vector2 = spots[side]
		at = at.clamp(Vector2(gap, gap), (view - size - Vector2(gap, gap)).max(Vector2(gap, gap)))
		spots[side] = at
		var covered := Rect2(at, size).intersection(me).get_area()
		for b in blocked:
			covered += Rect2(at, size).intersection(b).get_area()
		if covered < least:
			least = covered
			best = side
		if covered <= 0.0:
			break
	return {"at": spots[best], "side": best}
