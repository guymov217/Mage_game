extends RefCounted
## VoxelPart owns one scalar flow. Keep the extra clot rule on the exact
## share made by each edge and let the remaining blood clot normally.
## Entries carry only numbers, never a fighter or a cast.
const KEY := &"edge_flow"
var rows := {}


static func tissue(result: Dictionary, part: VoxelPart) -> bool:
	if result.get("stopped", false) or result.get("blocked", false) or result.get("clot", false) or result.get("cloth_only", false):
		return false
	if float(result.get("dmg", 0.0)) <= 0.0 or part.stone or part.missing or part.severed:
		return false
	for group: Dictionary in result.get("removed", []):
		if group.get("part") == part and not group.get("indices", []).is_empty():
			return true
	return false


func owns(order: String, stamp: int) -> bool:
	return rows.has(order) and int(rows[order].owner) == stamp


func active_flow() -> float:
	var total := 0.0
	for q: Dictionary in rows.values():
		total += float(q.amount)
	return total


func own(order: String, stamp: int, amount: float, factor: float) -> void:
	rows[order] = {"owner": stamp, "amount": amount, "factor": factor}


func separate(p: VoxelPart, order: String, stamp: int, heal: bool) -> void:
	if not owns(order, stamp):
		return
	var take := float(rows[order].amount)
	rows.erase(order)
	if heal:
		p.bleed = maxf(0.0, p.bleed - take)
	if rows.is_empty() and p.has_meta(KEY) and is_same(p.get_meta(KEY), self):
		p.remove_meta(KEY)


func clot_step(before: float, clot: float, clot_k: float) -> float:
	var remainder := before
	var kept := 0.0
	for q: Dictionary in rows.values():
		var flow := minf(remainder, float(q.amount))
		remainder -= flow
		q.amount = maxf(0.0, flow - (clot + flow * clot_k) * float(q.factor))
		kept += float(q.amount)
	return kept + maxf(0.0, remainder - clot - remainder * clot_k)


## Restore just the ragged share once. A coincident stroke along the
## same groove is not a crossing. Both segments move with this limb.
static func across(s: Dictionary, h: HitEvent, tolerance: float, cosine: float) -> bool:
	var p: VoxelPart = s.p
	var e: Vector3 = s.edge
	var world := SpellHits.edge_of(h)
	if world.is_zero_approx():
		world = SpellHits.edge_line(h, SpellHits.dir_of(h)) * 2.0 * tolerance
	var edge := p.global_basis.inverse() * world
	if edge.length_squared() < 0.00001 or absf(e.dot(edge.normalized())) > cosine:
		return false
	if h.normal.dot(p.global_basis * (s.out as Vector3)) < 0.2:
		return false
	var at := p.to_local(h.point).clamp(-p.half_ext, p.half_ext)
	var a: Vector3 = s.a
	var first := e * float(s.len)
	var second := edge * 0.5
	var crossing := Geometry3D.get_closest_points_between_segments(a - first, a + first, at - second, at + second)
	return crossing[0].distance_to(crossing[1]) <= tolerance
