extends RefCounted
class_name MapNode
## One room on the floor map.

enum RoomType { START, MONSTER, ELITE, EVENT, BOSS }

var layer: int
## Position within its layer, left to right.
var index: int
var type: RoomType
## Indexes of the rooms in the next layer this room leads to.
var next: Array[int] = []
var visited := false
## Small random nudge so the map doesn't look like a perfect grid.
var offset := Vector2.ZERO
