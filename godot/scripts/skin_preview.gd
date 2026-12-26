class_name SkinPreview
extends Control
## Snek's portrait in one skin and hat, for the wardrobe.

const BUDGET_US := 4000  ## loading time all portraits together may take per frame

static var _frame := -1
static var _spent := 0

var skin: Dictionary
var hat := ""
var known := true
var pose := SnekFace.Pose.new()

var _ready_to_draw := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## A whole wardrobe at once would freeze the game for a moment, so portraits take turns.
func _process(_delta: float) -> void:
	if Engine.get_process_frames() != _frame:
		_frame = Engine.get_process_frames()
		_spent = 0
	if _spent >= BUDGET_US:
		return
	var from := Time.get_ticks_usec()
	SnekFace.warm(skin, hat)
	_spent += Time.get_ticks_usec() - from
	_ready_to_draw = true
	set_process(false)
	queue_redraw()


func _draw() -> void:
	if not _ready_to_draw:
		return
	texture_filter = SnekFace.filter(skin)
	# Toppers and tall hats need more room above than chins do below.
	var r := minf(size.y / 3.35, size.x / 3.3)
	var mid := Vector2(size.x * 0.5, size.y * 0.66)
	SnekFace.draw(self, skin, hat, mid, r, pose)
	if not known:
		modulate = Color(0.42, 0.36, 0.48, 0.3)
