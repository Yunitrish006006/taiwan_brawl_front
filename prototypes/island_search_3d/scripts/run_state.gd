class_name SearchRun
extends RefCounted
const CAPACITY := 6
const SPOT_IDS := ["shed_box", "shore_box", "palm_cache", "grass_cache", "barrel_cache", "dock_cache"]
var revealed: Dictionary = {}
var collected: Dictionary = {}
var bag: Array[String] = []
var delivered: Array[String] = []
func search(id: String) -> bool:
	if not SPOT_IDS.has(id) or revealed.has(id): return false
	revealed[id] = true
	return true
func pickup(id: String) -> bool:
	if not revealed.has(id) or collected.has(id) or bag.size() >= CAPACITY: return false
	collected[id] = true
	bag.append(id)
	return true
func unload() -> int:
	var count := bag.size()
	delivered.append_array(bag)
	bag.clear()
	return count
func complete() -> bool:
	return delivered.size() == SPOT_IDS.size()
func result() -> Dictionary:
	var items: Array[Dictionary] = []
	for id in delivered: items.append({"item_id": "salvage_" + id, "quantity": 1})
	return {"schema_version": 1, "completed": complete(), "items": items}
