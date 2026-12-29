class_name PetCare
extends Node2D
## The bath is a short garden activity. Only the need for care survives leaving the game.

const POO := preload("res://art/fx/poo.svg")
const SPARK := preload("res://art/fx/spark.svg")

var bath: Bath
var bathing: bool:
	get: return bath != null
var mess := Vector2.INF
var _size := 1.0
var _clock := 0.0


func _init() -> void:
	z_index = 3
	var bright := CanvasItemMaterial.new()
	bright.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = bright


func sync(st: GameState, garden: Garden) -> void:
	var old_mess := mess
	var old_size := _size
	_size = garden.zoom
	var show := st.needs_cleanup() and not (bathing or garden.arranger.active or garden.trail.active or garden.bubbles.running)
	mess = garden.area.size * Vector2(-0.27, 0.19) if show else Vector2.INF
	if old_mess != mess or old_size != _size:
		queue_redraw()


func start(st: GameState, ui: GameUI) -> void:
	bath = Bath.new()
	ui.add_child(bath)
	ui.move_child(bath, 0)
	bath.setup(st, ui.free_rect)


func stop() -> void:
	if bath:
		bath.hide()
		bath.queue_free()
		bath = null


func _process(delta: float) -> void:
	if mess.is_finite() and not Prefs.calm:
		_clock += delta
		queue_redraw()


func _stamp(tex: Texture2D, at: Vector2, width: float) -> void:
	var size := Vector2.ONE * width * _size
	draw_texture_rect(tex, Rect2(at - size * 0.5, size), false)


func _draw() -> void:
	if mess.is_finite():
		_stamp(POO, mess, 44)
		_stamp(SPARK, mess + Vector2(20, -7) * _size, 10 + 3 * sin(_clock * 3))
