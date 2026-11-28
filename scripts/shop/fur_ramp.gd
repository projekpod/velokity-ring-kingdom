extends RefCounted

const WHITE_VALUE := 0.85
const WHITE_SATURATION := 0.10
const RAMPS := {
	"cream": [Color("#796756"), Color("#c7af8c"), Color("#f6e9d3")],
	"smoky_black": [Color("#16141d"), Color("#484450"), Color("#9e98a7")],
	"lilac": [Color("#5b425f"), Color("#a47dae"), Color("#e1c6ea")],
	"golden_shaded": [Color8(96, 66, 34), Color8(206, 158, 88), Color8(250, 226, 170)],
}
const SAMPLES := 256

static var _textures: Dictionary = {}


static func sample(id: String, luminance: float) -> Color:
	var stops: Array = RAMPS[id]
	var dark: Color = stops[0]
	var middle: Color = stops[1]
	var light: Color = stops[2]
	if luminance <= 0.55:
		return dark.lerp(middle, clampf(inverse_lerp(0.16, 0.55, luminance), 0.0, 1.0))
	return middle.lerp(light, clampf(inverse_lerp(0.55, 0.88, luminance), 0.0, 1.0))


static func texture(id: String) -> Texture2D:
	if not RAMPS.has(id):
		return null
	if not _textures.has(id):
		var ramp := Image.create_empty(SAMPLES, 1, false, Image.FORMAT_RGB8)
		for index in SAMPLES:
			ramp.set_pixel(index, 0, sample(id, index / float(SAMPLES - 1)))
		_textures[id] = ImageTexture.create_from_image(ramp)
	return _textures[id]
