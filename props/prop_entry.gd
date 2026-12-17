class_name PropEntry
extends Resource
## One kind of prop. Save it as a .tres in the spawner's Entries Folder to add it to the dungeon.

enum Placement {
	FLOOR,       # anywhere on the floor, one tile away from the walls
	WALL_EDGE,   # standing against a wall
	CORNER,      # in a corner of the room
	CENTER,      # near the middle of the room
	WALL_FACE,   # a decoration on the top wall (torches, banners)
}

@export var scene: PackedScene
@export var placement: Placement = Placement.FLOOR
@export var weight: float = 1.0           # higher = appears more often
@export var min_level: int = 1            # first dungeon level it can appear on
@export var max_per_room: int = 2
## Tiles the prop covers (width, height). The scene's origin is the BASE (bottom centre) of that area.
@export var footprint: Vector2i = Vector2i(1, 1)
