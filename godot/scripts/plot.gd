class_name Plot
extends RefCounted
## Where every home piece stands. Plain geometry without nodes, so it can be tested alone.
##
## The middle of the garden is (0, 0). Until the player arranges anything, pieces have automatic
## spots that spread out as the terrarium grows. An arranged piece is saved as an offset from the
## middle, measured in terrariums of the usual size: growing then adds land around it and never
## moves it, and turning a phone stretches the arrangement instead of breaking it.

const WORLD_AREA := 428000.0  ## of a terrarium of the usual size
const BOWL := "bowl:0"
const BOWL_SIZE := 58.0
const FLAT: Array[String] = ["pond"]
const FARTHEST := 2.0  ## offsets beyond this are not from this game
## Chosen by eye for the big pieces, as fractions of the garden.
const FIXED := {
	"house": [Vector2(0.13, 0.30)],
	"dome": [Vector2(0.64, 0.25)],
	"tree": [Vector2(0.38, 0.31), Vector2(0.92, 0.72)],
	"pond": [Vector2(0.86, 0.36), Vector2(0.20, 0.86)],
}

var base := Vector2.ZERO  ## the garden at its usual size, in the shape of this screen
var area := Rect2()  ## the garden now

var _auto := {}  # id -> fraction of the area, from its middle


# --- pieces ---------------------------------------------------------------------------------


static func id(key: String, index: int) -> String:
	return "%s:%d" % [key, index]


static func key_of(piece: String) -> String:
	return piece.get_slice(":", 0)


static func exists(piece: String) -> bool:
	if piece == BOWL:
		return true
	var row := Data.find(Data.DECOR, key_of(piece))
	return not row.is_empty() and range(row.cap).any(func(i: int) -> bool: return id(row.key, i) == piece)


static func size_of(key: String) -> float:
	return BOWL_SIZE if key == "bowl" else Data.find(Data.DECOR, key).size


static func is_offset(v: Variant) -> bool:
	return (v is float or v is int) and is_finite(v) and absf(v) <= FARTHEST


## How much wider than usual the terrarium is at one of Data.PLOTS.
static func width(plot: int) -> float:
	return sqrt(Data.PLOTS[plot].area)


# --- shape ------------------------------------------------------------------------------------


## Fit a screen whose free part has these proportions. Returns whether that changed anything.
func shape(free: Vector2) -> bool:
	var next := free / sqrt(free.x * free.y / WORLD_AREA)
	if next.is_equal_approx(base):
		return false
	base = next
	_choose_spots()
	return true


func resize(grown: float) -> void:
	area = Rect2(-base * grown * 0.5, base * grown)


## Keep a piece of this kind fully inside. Standing pieces reach up from where they stand.
func keep_in(p: Vector2, key: String) -> Vector2:
	var size := size_of(key)
	var up := size * (0.31 if key in FLAT else 0.86)
	var down := size * 0.31 if key in FLAT else 8.0
	return p.clamp(area.position + Vector2(size * 0.5, up), area.end - Vector2(size * 0.5, down))


func spot(piece: String, places: Dictionary) -> Vector2:
	if places.has(piece) and not places[piece].is_empty():
		return keep_in(Vector2(places[piece][0], places[piece][1]) * base, key_of(piece))
	if piece == BOWL:
		return area.end - Vector2(64, 26)
	return keep_in(_auto[piece] * area.size, key_of(piece))


## The saved form of a position.
func offset(p: Vector2) -> Array:
	var o := p / base
	return [rounded(o.x), rounded(o.y)]


static func rounded(v: float) -> float:
	return snappedf(v, 0.0001)


## The ground a piece covers, as x, y and radius.
static func footprint(p: Vector2, key: String) -> Vector3:
	var size := size_of(key)
	return Vector3(p.x, p.y - (0.0 if key in FLAT else size * 0.25), size * 0.5)


## The clear spot closest to `want`, or the clearest one around when the garden is packed.
func clear_spot(want: Vector2, key: String, taken: Array[Vector3]) -> Vector2:
	var best := keep_in(want, key)
	var best_room := -INF
	for ring in 14:
		for step in maxi(1, ring * 6):
			var p := keep_in(want + Vector2.from_angle(TAU * step / maxf(1.0, ring * 6.0)) * ring * 36.0, key)
			var me := footprint(p, key)
			var room := INF
			for t in taken:
				room = minf(room, Vector2(t.x, t.y).distance_to(Vector2(me.x, me.y)) - t.z - me.z)
			if room >= 0.0:
				return p
			if room > best_room:
				best_room = room
				best = p
	return best


## Automatic spots for every piece there could ever be, chosen once per screen shape.
func _choose_spots() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var taken: Array[Vector3] = [Vector3(base.x - 64, base.y - 26, 44)]
	_auto.clear()
	for key: String in FIXED:
		var size := size_of(key)
		for i: int in FIXED[key].size():
			var p: Vector2 = FIXED[key][i] * base
			p.x = clampf(p.x, size * 0.5, base.x - size * 0.5)
			p.y = maxf(p.y, size * (0.45 if key in FLAT else 0.86))
			_auto[id(key, i)] = p / base - Vector2(0.5, 0.5)
			taken.append(footprint(p, key))
	for key: String in ["lantern", "rock", "mush", "fern", "pebble"]:
		var row := Data.find(Data.DECOR, key)
		var r: float = row.size * 0.5
		for i: int in row.cap:
			var best := Vector2.ZERO
			var best_room := -INF
			for _try in 60:
				var p := Vector2(
					rng.randf_range(row.size * 0.5, base.x - row.size * 0.5),
					rng.randf_range(row.size * 0.9, base.y - 14.0))
				var room := INF
				for t in taken:
					room = minf(room, Vector2(t.x, t.y).distance_to(p - Vector2(0, r * 0.5)) - t.z - r)
				if room > best_room:
					best_room = room
					best = p
				if room > rng.randf_range(4.0, 60.0):
					break
			_auto[id(key, i)] = best / base - Vector2(0.5, 0.5)
			taken.append(footprint(best, key))
