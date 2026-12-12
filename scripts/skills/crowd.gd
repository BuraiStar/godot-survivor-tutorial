class_name Crowd
## Finding groups of enemies (Punt kicks one into a group, Earth Wall
## falls on one).


## The middle of the biggest group near around: of the living characters
## in groups within search of around (minus exclude), the one with the most
## others within cluster of it; returns the average position of that one
## and its neighbours, and how many they are, as {"point", "count"}.
## {"point": Vector2.INF, "count": 0} if there's nobody.
static func densest(tree: SceneTree, groups: Array, around: Vector2, search: float, cluster: float,
		exclude: BaseCharacter = null) -> Dictionary:
	var candidates: Array[BaseCharacter] = []
	for c in BaseCharacter.find_living_near(tree, groups, around, search):
		if c != exclude:
			candidates.append(c)
	var best_point := Vector2.INF
	var best_count := 0
	var cluster_sq := cluster * cluster
	for c in candidates:
		var total := Vector2.ZERO
		var count := 0
		for other in candidates:
			if c.global_position.distance_squared_to(other.global_position) <= cluster_sq:
				total += other.global_position
				count += 1
		if count > best_count:
			best_count = count
			best_point = total / count
	return {"point": best_point, "count": best_count}
