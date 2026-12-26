class_name SnekFace
extends RefCounted
## Draws Snek's head, face and hat onto any canvas item: the garden, the wardrobe, the banners.
##
## Art shares one canvas, 200 x 220 units with the middle of the head at (100, 140), and 50
## units equal the head radius. Soft skins are layered SVGs from tools/make_snek_art.py. Pixel
## skins are Aseprite strips whose frames are listed in FRAMES; hats are turned into pixels here.

const UNITS := 50.0
const CANVAS := Rect2(-100, -140, 200, 220)
const PIXELS_PER_RADIUS := 13.0
const GRID := Vector2i(52, 57)
const GRID_MID := Vector2(26, 36)
const FRAMES: Array[String] = [
	"back", "head", "top", "open", "blink", "happy", "sleep", "squint", "love", "star",
	"cat", "blep", "smile", "mouth", "chew", "tiny",
]
const EYE_SPREAD := 25.0

static var _textures := {}


## How Snek feels right now. Anything left alone is a calm, open-eyed Snek.
class Pose:
	var eyes := "open"  ## open, happy, sleep, squint, love, star
	var mouth := "cat"  ## cat, blep, smile, open, chew, tiny
	var mouth_open := 1.0  ## how far an open mouth is open
	var lid := 0.0  ## 1 is a closed blink
	var look := Vector2.ZERO  ## where the eyes point, up to length 1
	var lean := Vector2.ZERO  ## which way the head is turned, up to length 1
	var squash := 0.0
	var clock := 0.0  ## 0 keeps ears, toppers and halos still
	var glow := 0.0  ## golden blessing


static func draw(on: CanvasItem, skin: Dictionary, hat: String, at: Vector2, radius: float, pose: Pose) -> void:
	if is_pixel(skin):
		_draw_pixels(on, skin, hat, at, radius, pose)
	else:
		_draw_soft(on, skin, hat, at, radius, pose)
	on.draw_set_transform(Vector2.ZERO)


static func is_pixel(skin: Dictionary) -> bool:
	return skin.get("pixel", false)


## Pixel skins need hard edges. Set this on whatever node calls `draw`.
static func filter(skin: Dictionary) -> CanvasItem.TextureFilter:
	return CanvasItem.TEXTURE_FILTER_NEAREST if is_pixel(skin) else CanvasItem.TEXTURE_FILTER_PARENT_NODE


## Cached for good: a texture freed before the frame is drawn would show as a white box.
static func _art(path: String, type := "svg") -> Texture2D:
	if not _textures.has(path):
		var file := "res://art/%s.%s" % [path, type]
		_textures[path] = load(file) if ResourceLoader.exists(file) else null
	return _textures[path]


## Loads everything one portrait needs, so the slow part can be spread over several frames.
static func warm(skin: Dictionary, hat: String) -> void:
	for suffix: String in ["", "_back"]:
		if hat != "" and is_pixel(skin):
			_pixelate("hats/" + hat + suffix, skin)
		elif hat != "":
			_art("hats/" + hat + suffix)
		if not is_pixel(skin):
			_art("heads/" + skin.key + suffix)


# --- soft skins -----------------------------------------------------------------------------


static func _draw_soft(on: CanvasItem, skin: Dictionary, hat: String, at: Vector2, radius: float, pose: Pose) -> void:
	var k := radius / UNITS
	var stretch := Vector2(1.0 + pose.squash, 1.0 - pose.squash) * k
	var tilt := pose.lean.x * 0.1
	var tint := Color.WHITE.lerp(Color(1.0, 0.93, 0.7), pose.glow)
	var sway := sin(pose.clock * 2.1) * 0.025 - pose.squash * 0.3
	var layer := func(path: String, shift: Vector2, turn: float) -> void:
		var tex := _art(path)
		if tex:
			on.draw_set_transform(at + shift * stretch, tilt + turn, stretch)
			on.draw_texture_rect(tex, CANVAS, false, tint)

	# Things behind the head move against the turn and things on the face with it, for depth.
	layer.call("heads/%s_back" % skin.key, pose.lean * -4.0, sway)
	if hat != "":
		layer.call("hats/%s_back" % hat, pose.lean * -1.5, 0.0)
	layer.call("heads/" + skin.key, Vector2.ZERO, 0.0)

	var face := pose.lean * Vector2(8.0, 5.0)
	var part := func(name: String, spot: Vector2, size: Vector2, color := tint, flip := false) -> void:
		var rect := Rect2(face + spot - size * 0.5, size)
		if flip:
			rect.size.x = -rect.size.x
		on.draw_texture_rect(_art("face/" + name), rect, false, color)
	on.draw_set_transform(at, tilt, stretch)
	for s: float in [-1.0, 1.0]:
		part.call("blush", Vector2(s * 39.0, 19), Vector2(32, 24), tint, s < 0.0)
	for s: float in [-1.0, 1.0]:
		var spot := Vector2(s * EYE_SPREAD, 2)
		if pose.eyes != "open":
			var beat := 1.0 + 0.1 * sin(pose.clock * 11.0) if pose.eyes in ["love", "star"] else 1.0
			part.call("eye_" + pose.eyes, spot, Vector2(48, 48) * beat, tint, s > 0.0 and pose.eyes == "squint" or s < 0.0 and pose.eyes == "sleep")
		elif pose.lid > 0.75:
			part.call("eye_sleep", spot + Vector2(0, 3), Vector2(46, 40), tint, s < 0.0)
		else:
			var open := Vector2(48, 48 * (1.0 - pose.lid * 0.8))
			var gaze := spot + pose.look * Vector2(3.4, 2.6)
			part.call("eye", gaze, open, tint, s < 0.0)
			part.call("eye_glow", gaze + pose.look * -0.6, open, skin.eye)
			part.call("eye_shine", gaze + pose.look * 1.4, open)
	part.call("nose", Vector2(0, 8), Vector2(16, 8))
	var gape := Vector2(48, 40)
	if pose.mouth == "open":
		gape *= Vector2(0.6 + 0.4 * pose.mouth_open, pose.mouth_open)
	part.call("mouth_" + pose.mouth, Vector2(0, 19), gape)

	if hat == "":
		layer.call("heads/%s_top" % skin.key, pose.lean * 2.0, sway * -1.6)
	else:
		var hover := Vector2(0, sin(pose.clock * 2.6) * 3.0) if hat == "halo" else Vector2(0, pose.squash * -14.0)
		layer.call("hats/" + hat, pose.lean * 2.5 + hover, pose.lean.x * 0.03)


# --- pixel skins ----------------------------------------------------------------------------


static func pixel_size(radius: float) -> float:
	return radius / PIXELS_PER_RADIUS


static func _draw_pixels(on: CanvasItem, skin: Dictionary, hat: String, at: Vector2, radius: float, pose: Pose) -> void:
	var px := pixel_size(radius)
	var strip := _art("heads/pixel/" + skin.key, "png")
	var home := (at / px).round() * px
	var tint := Color.WHITE.lerp(Color(1.0, 0.93, 0.7), pose.glow)
	var hop := Vector2(0, roundf(pose.squash * 9.0))
	var frame := func(name: String, shift := Vector2.ZERO) -> void:
		var i := FRAMES.find(name)
		var cell := Rect2(Vector2(i * GRID.x, 0), GRID)
		on.draw_texture_rect_region(strip, Rect2(home + (shift + hop - GRID_MID) * px, Vector2(GRID) * px), cell, tint)
	var hat_layer := func(path: String) -> void:
		var tex := _pixelate(path, skin)
		if tex:
			on.draw_texture_rect(tex, Rect2(home + (hop - GRID_MID) * px, Vector2(GRID) * px), false, tint)

	frame.call("back")
	if hat != "":
		hat_layer.call("hats/%s_back" % hat)
	frame.call("head")
	var face := (pose.lean * Vector2(2.0, 1.4)).round()
	var eyes := pose.eyes
	if eyes == "open" and pose.lid > 0.5:
		eyes = "blink"
	frame.call(eyes, face + (pose.look * 0.8).round() if eyes == "open" else face)
	var mouth := "mouth" if pose.mouth == "open" else pose.mouth
	frame.call("tiny" if mouth == "mouth" and pose.mouth_open < 0.5 else mouth, face)
	if hat == "":
		frame.call("top", Vector2(0, roundf(sin(pose.clock * 3.0) * 0.6)))
	else:
		hat_layer.call("hats/" + hat)


## Shrink a hat onto the pixel grid with hard edges and few colours. Skins with `tones` (dark to
## light) have a screen that can only show those.
static func _pixelate(path: String, skin: Dictionary) -> Texture2D:
	var tones: Array = skin.get("tones", [])
	var id: String = path + ("@pixels" if tones.is_empty() else "@" + skin.key)
	if _textures.has(id):
		return _textures[id]
	_textures[id] = null
	var tex := _art(path)
	if tex:
		var image := tex.get_image()
		if image.is_compressed():
			image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		image.resize(GRID.x, GRID.y, Image.INTERPOLATE_TRILINEAR)
		image.clear_mipmaps()
		for y in GRID.y:
			for x in GRID.x:
				var c := image.get_pixel(x, y)
				if c.a < 0.5:
					image.set_pixel(x, y, Color.TRANSPARENT)
				elif tones.is_empty():
					image.set_pixel(x, y, Color(snappedf(c.r, 0.125), snappedf(c.g, 0.125), snappedf(c.b, 0.125)))
				else:
					var level := clampf((c.get_luminance() - 0.3) / 0.62, 0.0, 0.999)
					image.set_pixel(x, y, tones[int(level * tones.size())])
		_textures[id] = ImageTexture.create_from_image(image)
	return _textures[id]
