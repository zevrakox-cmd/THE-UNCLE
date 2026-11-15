extends Node
## Inventory (Resident Evil-style, limited slots). Holds item ids from EscapeItems; stackable items share one slot with a count.
## Owned by the StoryQuestDirector as `inventory`; the InventoryMenu shows it; the escape locks read and consume it.

signal changed

const EscapeItems := preload("res://scripts/systems/escape_items.gd")
const SLOTS := 15   # 3 rows of 5: every tool of every way out fits at once (no dead ends from a full bag)

var slots: Array = []        # [{"id": String, "n": int}]


func has(id: String) -> bool:
	return count(id) > 0


func count(id: String) -> int:
	for s in slots:
		if s.id == id:
			return int(s.n)
	return 0


func is_full() -> bool:
	return slots.size() >= SLOTS


func add(id: String, n: int = 1) -> bool:
	var stack := bool(EscapeItems.info(id).get("stack", false))
	if stack:
		for s in slots:
			if s.id == id:
				s.n = int(s.n) + n
				changed.emit()
				return true
	elif has(id):
		return true
	if is_full():
		return false
	slots.append({"id": id, "n": n if stack else 1})
	changed.emit()
	return true


func remove(id: String, n: int = 1) -> void:
	for i in slots.size():
		if slots[i].id == id:
			slots[i].n = int(slots[i].n) - n
			if int(slots[i].n) <= 0 or not bool(EscapeItems.info(id).get("stack", false)):
				slots.remove_at(i)
			changed.emit()
			return


## Combine two held items. Returns the result id or "" (they do not go together / no room).
func combine(a: String, b: String) -> String:
	var r := EscapeItems.combine_result(a, b)
	if r.is_empty() or not has(a) or not has(b):
		return ""
	remove(a, count(a) if bool(EscapeItems.info(a).get("stack", false)) else 1)
	remove(b, count(b) if bool(EscapeItems.info(b).get("stack", false)) else 1)
	add(String(r[0]), int(r[1]))
	return String(r[0])


func ids() -> Array:
	return slots.map(func(s: Dictionary) -> String: return String(s.id))


func capture() -> Array:
	return slots.duplicate(true)


func restore(data: Array) -> void:
	slots = []
	for s in data:
		if s is Dictionary and s.has("id"):
			slots.append({"id": String(s.id), "n": int(s.get("n", 1))})
	changed.emit()
