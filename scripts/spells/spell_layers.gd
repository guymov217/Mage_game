class_name SpellLayers
extends RefCounted
## The physics layer of the spells' own fields (phase 3): water curtains, air walls, telekinesis catch fields and runes are
## Area3D on this layer. Layers 1, 2, 4, 8, 16 and 32 are taken by the ported physics layer (VoxelPart.LAYER_WORLD, BODY,
## WEAPON, DEBRIS, CORPSE and Breakable.LAYER_RUBBLE); 64 is the first free one. Nothing solid is ever put on it.

const LAYER_SPELL := 64
