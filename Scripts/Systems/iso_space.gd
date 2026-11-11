class_name IsoSpace
extends RefCounted
## Single source of truth for the isometric projection of the whole game.
## Gameplay lives on the flat "plan" plane (Vector2, metres). Everything drawn for
## the player is projected with these helpers: orthographic, 45 deg yaw, 2:1 ground.

const SCALE := 20.0
const COS := 0.7071067811865476
const SIN := 0.4545194770949969
const UP := 0.7660444431189780
const DEPTH_UP := 1.1868
const VIEW := Vector3(0.5420, 0.5420, 0.6433)

## Transform for the ground layer: a plan-space point drawn inside it lands on the
## isometric ground plane automatically.
static func ground_basis() -> Transform2D:
	return Transform2D(Vector2(COS, SIN) * SCALE, Vector2(-COS, SIN) * SCALE, Vector2.ZERO)

## Project a plan point with a height (metres) to screen pixels.
static func to_screen(p: Vector3) -> Vector2:
	return Vector2((p.x - p.y) * COS, (p.x + p.y) * SIN - p.z * UP) * SCALE

static func from_plan(plan: Vector2, height: float = 0.0) -> Vector2:
	return to_screen(Vector3(plan.x, plan.y, height))

## Painter's-algorithm key: bigger value is closer to the camera.
static func depth(plan: Vector2, height: float = 0.0) -> float:
	return plan.x + plan.y + height * DEPTH_UP

## Screen direction (unit) of a plan direction: used for camera look-ahead.
static func screen_dir(dir: Vector2) -> Vector2:
	var d := Vector2((dir.x - dir.y) * COS, (dir.x + dir.y) * SIN)
	return d.normalized() if d.length_squared() > 0.000001 else Vector2.ZERO

## Local vehicle space (x forward, y up, z right) -> plan point + height.
static func local_to_world(p: Vector3, heading: float) -> Vector3:
	var c := cos(heading)
	var s := sin(heading)
	return Vector3(p.x * c - p.z * s, p.x * s + p.z * c, p.y)
