class_name FxTextures
extends RefCounted
## Small runtime textures shared by lights, glow and the HUD vignette.

static var _glow: GradientTexture2D
static var _vignette: GradientTexture2D

static func glow() -> GradientTexture2D:
	if _glow == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.35))
		_glow = GradientTexture2D.new()
		_glow.gradient = g
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(1.0, 0.5)
		_glow.width = 128
		_glow.height = 128
	return _glow

static func vignette() -> GradientTexture2D:
	if _vignette == null:
		var g := Gradient.new()
		g.set_color(0, Color(0, 0, 0, 0))
		g.set_color(1, Color(0, 0, 0, DayLight.vignette_alpha()))
		g.add_point(0.66, Color(0, 0, 0, DayLight.vignette_alpha() * 0.14))
		_vignette = GradientTexture2D.new()
		_vignette.gradient = g
		_vignette.fill = GradientTexture2D.FILL_RADIAL
		_vignette.fill_from = Vector2(0.5, 0.45)
		_vignette.fill_to = Vector2(1.05, 0.45)
		_vignette.width = 256
		_vignette.height = 256
	return _vignette

static func light_sprite(color: Color, radius: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = glow()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	s.material = mat
	s.modulate = color
	var k := radius * 2.0 / 128.0
	s.scale = Vector2(k, k)
	return s
