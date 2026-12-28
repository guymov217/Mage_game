extends RefCounted
## Resolve only liquid still exposed to the field. A brittle cloth cell
## uses the ordinary ClothLayer fracture, never a frozen body joint.
const Zone := preload("res://scripts/duel/pairs/floor_zone.gd")
const Delay := preload("res://scripts/duel/pairs/liquid_delay.gd")
const Salt := preload("res://scripts/duel/pairs/salt_ground.gd")
const UP := Vector3.UP


static func freeze_people(c: Node, fraction: float, sleeve: VoxelPart) -> void:
	for f: Fighter in c.Growth.bodies():
		if not c.home.can_hit(f) or c.blocked.has(f.get_instance_id()) or DuelDodge.passing(f):
			continue
		for p: VoxelPart in f.parts:
			if not c._live(p) or (c.spec.form == "imbue" and sleeve != p):
				continue
			var pos := p.global_position
			if not c.contains_liquid(pos, fraction) or Delay.holds(c, pos):
				continue
			if is_instance_valid(Matter.current) and float(Matter.current.read(p).wet) > 0.05:
				Matter.current.add_part(p, "wet", -1.0)
				Matter.current.add_part(p, "cold", 0.13)
				c.splash(pos, UP, 3, 0.82, 0.038, c.Frost.BLUE, 0.45)
				c.note("dew", p)
			if f is Creature or not ClothLayer.on():
				continue
			for cloth: ClothSurface in [ClothLayer.surface(p, false), ClothLayer.hat_surface(f, false) if p == f.head else null]:
				if cloth == null or not cloth.damp or not cloth.live():
					continue
				var frame := p.global_transform if cloth.hat == null else cloth.mi.global_transform
				var frozen := []
				for cell: int in cloth.damp_cells.keys():
					if cloth.wet_of(cell) <= 0.035 or cloth.opened(cell) or cloth.has(cell, ClothSurface.FROZEN):
						continue
					var point: Vector3 = frame * cloth.lay.pos[cell]
					if point.distance_to(pos) > 0.16 and not c.contains_liquid(point, fraction):
						continue
					cloth.set_wet(cell, 0.0)
					cloth.set_frost(cell, 1.0)
					cloth.set_flag(cell, ClothSurface.BURN, false)
					cloth.set_flag(cell, ClothSurface.FROZEN)
					frozen.append(cell)
				if not frozen.is_empty():
					c.shirts.append({"cloth": cloth, "cells": frozen})
					c.note("brittle", p)


static func thaw(c: Node, at: Vector3, radius: float) -> void:
	for q: Dictionary in c.shirts:
		var cloth: ClothSurface = q.cloth
		if not cloth.live() or not is_instance_valid(cloth.p):
			continue
		var frame := cloth.p.global_transform if cloth.hat == null else cloth.mi.global_transform
		for cell: int in q.cells.duplicate():
			if (frame * (cloth.lay.pos[cell] as Vector3)).distance_to(at) > radius:
				continue
			q.cells.erase(cell)
			if cloth.has(cell, ClothSurface.FROZEN):
				cloth.set_flag(cell, ClothSurface.FROZEN, false)
				cloth.set_frost(cell, 0.0)
				cloth.set_wet(cell, maxf(cloth.wet_of(cell), Tuning.f("cloth.melt_wet")))
				c.note("thawed", cloth.p)


## Sample the actual wet region, never pour fresh water into dry cells.
## Project once per small tile group, then require each cell to be wet.
static func freeze_floor(c: Node, fraction: float) -> void:
	var seen := {}
	var count := 0
	for q: Dictionary in c.pockets:
		var a: Vector3 = q.a
		var b: Vector3 = q.b
		var length_ := a.distance_to(b)
		var steps := clampi(ceili(length_ / 1.14), 1, 14) if length_ > 0.05 else 0
		for i in steps + 1:
			var centre := a.lerp(b, i / float(maxi(1, steps)))
			var reach := float(q.r) * fraction
			var mid := Zone.key_of(centre)
			var n := ceili(reach / Zone.CELL)
			for x in range(-n, n + 1, 2):
				for z in range(-n, n + 1, 2):
					var tile := mid + Vector2i(x, z)
					if seen.has(tile) or count >= 198:
						continue
					# Both cell corners and centres can lie exactly on a
					# floor seam. Take one off-axis depth sample inside
					# the cell, then check wetness and sight at each centre.
					var at := Vector3((tile.x + 0.625) * Zone.CELL, centre.y, (tile.y + 0.375) * Zone.CELL)
					var foot: Vector3 = c.ground(at, reach + 0.24)
					count += 1
					if not foot.is_finite() or not c.sees(centre, foot + UP * 0.057):
						continue
					seen[tile] = true
					for off: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
						var key := tile + off
						var p := Vector3((key.x + 0.5) * Zone.CELL, foot.y, (key.y + 0.5) * Zone.CELL)
						var from: Vector3 = c.closest(q, p)
						if p.distance_to(from) > reach or Salt.here(c, p) or Delay.holds(c, p) or not c.home.soaked(p) or not c.sees(from, p + UP * 0.057):
							continue
						if c.ice == null:
							c.make_ice(float(c.cfg.ice_s))
							c.ice.cap = int(c.cfg.cap_cells)
							c.ice.first = p
							c.note("sheet", p)
						c.ice.cells[key] = {"y": p.y, "t": 0.0, "s": 1.0, "n": hash(key) & 0xffff}
						if c.ice.cells.size() >= c.ice.cap:
							return


static func hail(c: Node, fraction: float) -> void:
	var count := 0
	for p: SolidPieces.Piece in c.court.solid.live():
		if p.state != SolidPieces.LOOSE or p.ground or p.mat != "water" or p.has_meta(&"water_globe"):
			continue
		if not c.contains_liquid(p.pos, fraction) or Delay.holds(c, p.pos):
			continue
		var size := clampf(p.size_m, 0.042, 0.103)
		var shard: SolidPieces.Piece = c.court.solid.spawn({"mat": "ice_shard", "form": "hail", "school": "ice",
			"cast": c.cast_id, "pos": p.pos, "vel": p.vel * 0.31 + Vector3.DOWN * 0.92,
			"size_m": size, "mass_kg": minf(p.mass_kg, 0.08), "heat": 0.0, "can_sever": false,
			"cubes": [VoxelShape.cube(Vector3.ZERO, size, Color("c9fdff"), 0.51, 1.0, 0.9)]})
		shard.state = SolidPieces.LOOSE
		shard.hits = 1
		p.state = SolidPieces.GONE
		count += 1
		c.note("hail", shard)
		if count >= 12:
			return
