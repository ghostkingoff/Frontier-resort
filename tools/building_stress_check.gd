extends Node

const MAIN_SCENE := preload("res://scenes/main.tscn")


func _ready() -> void:
	SaveManager.read_only = true
	SaveManager.begin_new_game(1, SaveManager.MODE_BUILDING_STRESS)
	var main := MAIN_SCENE.instantiate()
	add_child(main)
	for _frame in range(30):
		await get_tree().process_frame
	var world := get_tree().get_first_node_in_group("world") as World
	if world == null:
		_fail("world missing")
		return
	var non_stone := 0
	for y in range(world.grid_size.y):
		for x in range(world.grid_size.x):
			var cell := Vector2i(x, y)
			if world.ground_type(cell) != World.GROUND_STONE_TILE:
				non_stone += 1
	var reception := world.reception()
	var adjacent_errors := 0
	var building_count := 0
	var building_counts: Dictionary = {}
	for building_value in world.buildings:
		var building := building_value as Building
		if building == null or not is_instance_valid(building):
			continue
		building_count += 1
		building_counts[building.id] = int(
			building_counts.get(building.id, 0)) + 1
		for y in range(
				building.cell.y - 1,
				building.cell.y + building.footprint.y + 1):
			for x in range(
					building.cell.x - 1,
					building.cell.x + building.footprint.x + 1):
				var on_edge := x < building.cell.x \
					or y < building.cell.y \
					or x >= building.cell.x + building.footprint.x \
					or y >= building.cell.y + building.footprint.y
				if on_edge and world.occupancy.has(Vector2i(x, y)):
					adjacent_errors += 1
	var resource_ok := GameState.fame >= GameState.FULL_TEST_FAME \
		and GameState.money >= GameState.FULL_TEST_MONEY
	var manager_ok := world.render_chunk_manager != null
	var passed := non_stone == 0 \
		and building_count >= 100 \
		and reception != null \
		and adjacent_errors == 0 \
		and resource_ok and manager_ok
	var count_parts: Array[String] = []
	for id in building_counts.keys():
		count_parts.append("%s=%d" % [id, int(building_counts[id])])
	print("[building-stress-check] buildings=%d non_stone=%d adjacent_errors=%d reception=%s resources=%s chunks=%s result=%s" % [
		building_count,
		non_stone,
		adjacent_errors,
		str(reception != null),
		str(resource_ok),
		str(manager_ok),
		"PASS" if passed else "FAIL",
	])
	print("[building-stress-check] counts=%s" % ", ".join(count_parts))
	get_tree().quit(0 if passed else 1)


func _fail(reason: String) -> void:
	push_error("[building-stress-check] %s" % reason)
	get_tree().quit(1)
