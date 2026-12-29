class_name Feeding
extends RefCounted
## Owns outstanding snacks, tummy reservations, the Auto Bowl and meal credit.
## Ported from snekfeed/feeding.py. The garden only draws what this reports.

enum Phase { FALLING, WAITING, CLAIMED }


class Snack:
	var id: int
	var key: String
	var source: String  ## manual | bowl | feast
	var ordinal: int
	var phase := Phase.FALLING
	var chewed := 0.0

	func _init(p_id: int, p_key: String, p_source: String, p_ordinal: int) -> void:
		id = p_id
		key = p_key
		source = p_source
		ordinal = p_ordinal

	func bite() -> float:
		return minf(1.0, chewed / (Data.CHEW_SECONDS * 0.9))


var snacks := {}  ## id -> Snack, in arrival order. Read only for callers.
var _state: GameState
var _next_id := 0
var _claimed := -1


func _init(state: GameState) -> void:
	_state = state
	for key in state.pending_snacks:
		_offer(key, "manual")


## Why a purchase would be refused: "" (allowed), cap, locked, full or hearts.
func denial(key: String) -> String:
	if snacks.size() >= Data.MAX_SNACKS_ON_FLOOR:
		return "cap"
	if not _state.snack_unlocked(key):
		return "locked"
	if not _state.has_room(reserved_fill()):
		return "full"
	if _state.hearts < Data.snack(key).cost:
		return "hearts"
	return ""


## Each snack reserves its fill immediately, including the last one that tops off the tummy.
func available(key: String) -> int:
	if denial(key) != "":
		return 0
	var row := Data.snack(key)
	var left := Data.MAX_SNACKS_ON_FLOOR - snacks.size()
	var room := ceili((Data.TUMMY_MAX - _state.tummy - reserved_fill()) / row.fill)
	return floori(minf(mini(left, room), _state.hearts / row.cost))


## Charge for and offer a snack. Returns its id, or -1 when denied.
func buy(key: String) -> int:
	if denial(key) != "":
		return -1
	_state.buy_snack(key, reserved_fill())
	_state.pending_snacks.append(key)
	return _offer(key, "manual")


func feast() -> void:
	var key := _state.best_snack()
	for i in 3:
		_offer(key, "feast", i)


func shed() -> int:
	var gain := _state.shed()
	if gain > 0:
		snacks.clear()
		_claimed = -1
	return gain


func reserved_fill() -> float:
	var total := 0.0
	for s: Snack in snacks.values():
		total += Data.snack(s.key).fill
	return total


func land(id: int) -> void:
	if snacks.has(id) and snacks[id].phase == Phase.FALLING:
		snacks[id].phase = Phase.WAITING


## Snek starts chewing. Only one waiting snack can be claimed at a time.
func claim(id: int) -> bool:
	if _claimed >= 0 or not snacks.has(id) or snacks[id].phase != Phase.WAITING:
		return false
	snacks[id].phase = Phase.CLAIMED
	_claimed = id
	return true


## Advance the meal clock. Returns {} or the finished meal {id, key, levels, bonus}.
func advance(dt: float) -> Dictionary:
	if not is_finite(dt) or dt < 0.0:
		push_error("elapsed time must be finite and nonnegative")
		return {}
	# Checked before credit, so a finished meal is replaced on the next frame.
	if snacks.is_empty():
		var key := _state.auto_bowl_pick(0.0)
		if key != "":
			_state.pending_snacks.append(key)
			_offer(key, "bowl")
	if _claimed < 0:
		return {}
	var s: Snack = snacks[_claimed]
	s.chewed += dt
	if s.chewed < Data.CHEW_SECONDS:
		return {}
	if s.source != "feast":
		_state.pending_snacks.erase(s.key)
	snacks.erase(_claimed)
	_claimed = -1
	var bonus := _state.grant_wish(s.key)
	return {id = s.id, key = s.key, levels = _state.eat(s.key, bonus), bonus = bonus}


func _offer(key: String, source: String, ordinal := 0) -> int:
	var id := _next_id
	_next_id += 1
	snacks[id] = Snack.new(id, key, source, ordinal)
	return id
