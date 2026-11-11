class_name DayLight
extends RefCounted
## Central lighting/time-of-day config. The city art is baked from these values at
## build time, so switching the preset rebuilds colours, shadows and light levels.
## DAY is the shipping look; DUSK and NIGHT exist so a cycle can be added later.

enum Preset { DAY, DUSK, NIGHT }

static var preset: Preset = Preset.DAY

## Sun direction on the plan plane (from the city toward the sun).
static func sun_dir() -> Vector2:
	return Vector2(-0.42, -0.91).normalized()

static func is_day() -> bool:
	return preset == Preset.DAY

## How far a shadow of a given height is thrown across the ground.
static func shadow_offset(height: float) -> Vector2:
	var stretch := 1.55
	match preset:
		Preset.DUSK:
			stretch = 1.15
		Preset.NIGHT:
			stretch = 0.18
	return -sun_dir() * height * stretch

static func shadow_color() -> Color:
	match preset:
		Preset.DUSK:
			return Color(0.16, 0.10, 0.16, 0.42)
		Preset.NIGHT:
			return Color(0.02, 0.02, 0.04, 0.35)
		_:
			return Color(0.12, 0.16, 0.24, 0.40)

## Stylised facade lighting: both camera-facing walls stay lit, the sun side more.
static func facade_light(normal_plan: Vector2) -> float:
	var n := normal_plan.normalized()
	var sun := sun_dir()
	var facing := 0.5 + 0.5 * n.dot(-sun)
	match preset:
		Preset.NIGHT:
			return 0.72 + 0.35 * facing
		Preset.DUSK:
			return 0.82 + 0.5 * facing
		_:
			return 0.88 + 0.34 * facing

static func roof_light() -> float:
	match preset:
		Preset.NIGHT:
			return 1.15
		Preset.DUSK:
			return 1.2
		_:
			return 1.32

static func window_lit_chance() -> float:
	match preset:
		Preset.NIGHT:
			return 0.55
		Preset.DUSK:
			return 0.45
		_:
			return 0.12

static func window_glass() -> Color:
	match preset:
		Preset.NIGHT:
			return Color(0.05, 0.08, 0.12, 0.85)
		Preset.DUSK:
			return Color(0.12, 0.16, 0.24, 0.85)
		_:
			return Color(0.30, 0.34, 0.39, 0.85)

static func lamp_pool_alpha() -> float:
	return 0.0 if is_day() else 0.52

static func neon_pool_alpha() -> float:
	return 0.09 if is_day() else 0.26

## Ground light strength for headlights (0 = useless, 1 = full night beam).
static func headlight_level() -> float:
	match preset:
		Preset.NIGHT:
			return 1.0
		Preset.DUSK:
			return 0.75
		_:
			return 0.22

static func ambient_tint() -> Color:
	match preset:
		Preset.NIGHT:
			return Color(0.06, 0.09, 0.2, 0.1)
		Preset.DUSK:
			return Color(0.35, 0.16, 0.12, 0.12)
		_:
			return Color(1.0, 0.94, 0.82, 0.07)

static func vignette_alpha() -> float:
	return 0.32 if is_day() else 0.72

static func car_light_dir() -> Vector3:
	return Vector3(0.36, 0.42, 0.84).normalized()

static func car_ambient() -> float:
	return 0.62 if is_day() else 0.36
