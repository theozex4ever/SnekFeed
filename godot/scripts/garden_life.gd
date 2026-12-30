class_name GardenLife
extends RefCounted
## Short, interruptible encounters. Only the completed memories belong in the save.

var returning := false
var _rain_seen := false
var _visitor: Critter
var _last_spot := ""
var _spot := ""


## Brief opportunities take precedence over repeatable visits to furniture.
func notice(garden: Garden) -> String:
	if not garden.weather.raining:
		_rain_seen = false
	if returning:
		return "welcome"
	if garden.critter and garden.critter != _visitor and garden.critter.can_reply():
		return "duet"
	if garden.weather.raining and not _rain_seen:
		return "raindrops"
	return ""


func begin(kind: String, garden: Garden) -> void:
	_spot = ""
	var target := Vector2.INF
	match kind:
		"welcome":
			returning = false
			target = garden.snek.pointer if garden.area.has_point(garden.snek.pointer) else garden.area.get_center()
		"duet":
			_visitor = garden.critter
			target = _visitor.position
		"raindrops":
			_rain_seen = true
	garden.snek.start_whim(kind, target, kind == "duet")


## Prefer discoveries, then familiar places that suit this Snek. Multiple copies
## of the same item only contribute one candidate, at the nearest visible spot.
func visit(garden: Garden, st: GameState, traits: Array[String]) -> bool:
	var options: Array[String] = []
	var nearest := {}
	for id: String in garden.pieces:
		var key := Plot.key_of(id)
		if not Data.SPOTS.has(key):
			continue
		var row: Dictionary = Data.SPOTS[key]
		if key == "rock" and garden.weather.raining:
			continue
		if row.key == _last_spot or row.get("night", garden.snek.night) != garden.snek.night:
			continue
		var pos: Vector2 = garden.pieces[id].position
		var distance := garden.snek.head().distance_to(pos)
		if nearest.has(key) and nearest[key].distance <= distance:
			continue
		nearest[key] = {id = id, distance = distance}
	for key: String in nearest:
		var row: Dictionary = Data.SPOTS[key]
		var weight := 1 + (4 if st.stories[row.key] == 0 else 0) + (2 if row.affinity in traits else 0)
		for i in weight:
			options.append(key)
	if options.is_empty():
		_last_spot = ""
		return false
	var key: String = options.pick_random()
	_spot = nearest[key].id
	_last_spot = Data.SPOTS[key].key
	garden.snek.start_whim(_last_spot, garden.pieces[_spot].position, true)
	return true


func valid(kind: String, garden: Garden) -> bool:
	match kind:
		"duet": return is_instance_valid(_visitor) and garden.critter == _visitor and _visitor.can_reply()
		"raindrops": return garden.weather.raining
		"welcome": return true
	return garden.pieces.has(_spot)


func respond(kind: String, garden: Garden) -> void:
	var face := garden.snek.face()
	var at := face + Vector2(0.8, -0.9) * garden.snek.head_radius()
	if kind == "duet":
		_visitor.reply(face)
		Sfx.play("pop", 0.85)
	elif kind == "splash":
		Sfx.play("plop")
	if Prefs.calm:
		return
	match kind:
		"welcome": garden.fx.hearts(at, 5)
		"duet":
			garden.fx.hum(at)
		"raindrops":
			garden.fx.ring(face, Data.SKY, 44)
			garden.fx.sparkles(at, 6, Data.SKY, 20)
		"sunbeam": garden.fx.zzz(at)
		"splash":
			garden.fx.ring(face, Data.SKY, 55)
			for i in 7:
				garden.fx.trail("bubble", face + Vector2(randf_range(-22, 22), 0))
		"firelight":
			garden.fx.sparkles(garden.pieces[_spot].position - Vector2(0, 36), 12, Data.BUTTER, 30)
			garden.fx.sparkles(at, 5, Data.BUTTER, 16)
		"tickle", "petals":
			var piece: Node2D = garden.pieces[_spot]
			var leaves := kind == "tickle"
			garden.fx.petals(piece.position - Vector2(0, 40 if leaves else 96), leaves)
			var sway := piece.create_tween()
			sway.tween_property(piece, "rotation", 0.09, 0.13)
			sway.tween_property(piece, "rotation", 0.0, 0.65).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
