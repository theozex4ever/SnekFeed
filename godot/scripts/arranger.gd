class_name Arranger
extends Node2D
## Arrange mode: pick up any home piece, carry it and set it down anywhere. This handles the hand;
## Game saves the result. Pieces may overlap freely: a lantern on a pond is the player's idea.

const TAP := 6.0  ## moving less than this leaves the piece where it was

var active := false
var held := ""  ## the piece in the player's hand
var over_basket := false  ## letting go now would put it away
var moved := false

var _garden: Garden
var _node: Node2D
var _grip := Vector2.ZERO  # from the finger to the piece
var _finger := Vector2.ZERO  # where it picked the piece up
var _t := 0.0


func _init(garden: Garden) -> void:
	_garden = garden
	z_index = 3
	set_process(false)


func start() -> void:
	active = true
	set_process(true)
	_garden.lift_home(true)


func stop() -> void:
	cancel()
	active = false
	set_process(false)
	for node: Node2D in _garden.pieces.values():
		node.rotation = 0.0
	_garden.lift_home(false)
	queue_redraw()


## Take hold of the piece under `p`. Returns whether there is one.
func grab(p: Vector2, slack := 0.0) -> bool:
	cancel()
	held = _piece_at(p, slack) if active else ""
	if held == "":
		return false
	_node = _garden.pieces[held]
	_finger = p
	_grip = _node.position - p
	_garden.place()  # the others stop walking
	moved = false
	over_basket = false
	_node.z_index = 2 if _node.get_parent().z_index > 0 else 5
	_node.rotation = 0.0
	_node.create_tween().tween_property(_node, "scale", Vector2(1.12, 1.12), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return true


func carry(p: Vector2, basket := false) -> void:
	if not moved and not basket and p.distance_to(_finger) < TAP:
		return
	moved = true
	over_basket = basket
	_node.position = _garden.plot.keep_in(p + _grip, Plot.key_of(held))
	_node.modulate.a = 0.45 if basket else 1.0


## Set the piece down, or back in its place if it hardly moved. Returns its position, for saving.
func drop() -> Vector2:
	var node := _node
	_node = null
	held = ""
	over_basket = false
	if not moved:
		_garden.place()
	node.z_index = 0
	node.modulate.a = 1.0
	node.create_tween().tween_property(node, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	return node.position


## Put whatever is held back where it was.
func cancel() -> void:
	if held != "":
		moved = false
		drop()


## Pieces stand before ponds, and between neighbours the closest one is meant.
func _piece_at(p: Vector2, slack: float) -> String:
	var best := ""
	var best_d := INF
	for id: String in _garden.pieces:
		var key := Plot.key_of(id)
		var size := Plot.size_of(key)
		var flat := key in Plot.FLAT
		var middle: Vector2 = _garden.pieces[id].position - Vector2(0, 0.0 if flat else size * 0.38)
		var reach := Vector2(size * 0.5, size * (0.31 if flat else 0.5)) + Vector2(slack, slack)
		var d := ((p - middle) / reach).length()
		if d < 1.0 and d + float(flat) < best_d:
			best_d = d + float(flat)
			best = id
	return best


## Loose pieces wobble a little, so it shows that they can be picked up.
func _process(delta: float) -> void:
	_t += delta
	for id: String in _garden.pieces:
		if Plot.key_of(id) not in Plot.FLAT:
			var still := Prefs.calm or id == held
			_garden.pieces[id].rotation = 0.0 if still else sin(_t * 7.0 + hash(id) % 7) * 0.028
	queue_redraw()


## Rings on the ground: a faint one under every piece, a bright one under the held piece.
func _draw() -> void:
	if not active:
		return
	for id: String in _garden.pieces:
		var key := Plot.key_of(id)
		if id == held or key in Plot.FLAT:
			_ring(_garden.pieces[id].position, Plot.size_of(key) * (0.56 if key in Plot.FLAT else 0.5), 0.62 if key in Plot.FLAT else 0.4, 0.95 if id == held else 0.6)


func _ring(at: Vector2, radius: float, flatness: float, alpha: float) -> void:
	draw_set_transform(at, 0.0, Vector2(1.0, flatness))
	var dashes := 14
	for i in dashes:
		var a := TAU * i / dashes + (0.0 if Prefs.calm else _t * 0.4)
		draw_arc(Vector2.ZERO, radius, a, a + TAU / dashes * 0.55, 5, Color(1, 1, 1, alpha), 4.0 * _garden.zoom, true)
	draw_set_transform(Vector2.ZERO)
