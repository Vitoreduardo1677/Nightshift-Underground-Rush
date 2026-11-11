class_name CarFx
extends Node2D
## Exhaust flames, tyre smoke and headlight halos that follow the car in screen space.

var vehicle: Vehicle
var _spec: VehicleSpec
var _flames: Array = []
var _smoke: Array = []
var _halos: Array = []

func setup(v: Vehicle) -> void:
	vehicle = v
	_spec = v.spec
	_build()

func _build() -> void:
	var half_l := _spec.length * 0.5
	for side in [-1.0, 1.0]:
		var flame := CPUParticles2D.new()
		flame.amount = 22
		flame.lifetime = 0.3
		flame.local_coords = false
		flame.direction = Vector2(-1.0, 0.08)
		flame.spread = 10.0
		flame.gravity = Vector2.ZERO
		flame.initial_velocity_min = 110.0
		flame.initial_velocity_max = 240.0
		flame.scale_amount_min = 0.6
		flame.scale_amount_max = 1.4
		var ramp := Gradient.new()
		ramp.set_color(0, Color("ffffff"))
		ramp.add_point(0.25, Color("8fd6ff"))
		ramp.add_point(0.6, Color("ff9d3c"))
		ramp.set_color(1, Color(1.0, 0.2, 0.1, 0.0))
		flame.color_ramp = ramp
		flame.emitting = false
		add_child(flame)
		_flames.append({"node": flame, "side": side, "half": half_l})

		var smoke := CPUParticles2D.new()
		smoke.amount = 20
		smoke.lifetime = 1.0
		smoke.local_coords = false
		smoke.direction = Vector2(0, -1)
		smoke.spread = 48.0
		smoke.gravity = Vector2(0, -26)
		smoke.initial_velocity_min = 20.0
		smoke.initial_velocity_max = 78.0
		smoke.damping_min = 30.0
		smoke.damping_max = 70.0
		smoke.scale_amount_min = 1.6
		smoke.scale_amount_max = 3.6
		smoke.color = Color(0.88, 0.89, 0.92, 0.42)
		smoke.emitting = false
		add_child(smoke)
		_smoke.append({"node": smoke, "side": side})

		var halo := FxTextures.light_sprite(Color(1.0, 0.96, 0.84, 1.0), 15.0)
		add_child(halo)
		_halos.append({"node": halo, "side": side})

func _process(_delta: float) -> void:
	if vehicle == null or not is_instance_valid(vehicle):
		return
	var heading := vehicle.rotation
	var back := IsoSpace.screen_dir(-Vector2.RIGHT.rotated(heading))
	var back_angle := back.angle()
	var half_w := _spec.width * 0.5
	var lit := clampf(vehicle.headlight_power * (0.22 + 0.7 * DayLight.headlight_level()), 0.0, 1.0)
	var slip := vehicle.slip
	var moving := vehicle.velocity.length()

	for item in _flames:
		var node: CPUParticles2D = item["node"]
		var side: float = item["side"]
		node.rotation = back_angle
		node.position = _screen_offset(Vector3(-float(item["half"]) - 0.18, 0.48, side * half_w * 0.62), heading)
		node.emitting = vehicle.boosting

	for item in _smoke:
		var node2: CPUParticles2D = item["node"]
		var side2: float = item["side"]
		node2.position = _screen_offset(Vector3(-_spec.length * 0.32, 0.1, side2 * half_w * 0.42), heading)
		var sliding := slip > 2.6 and moving > 4.0
		node2.emitting = sliding
		node2.amount = clampi(int(8.0 + slip * 2.2), 10, 30)

	for item in _halos:
		var halo: Sprite2D = item["node"]
		var side3: float = item["side"]
		halo.position = _screen_offset(Vector3(_spec.length * 0.40, 0.52, side3 * half_w * 0.62), heading)
		halo.modulate.a = lit
		halo.visible = lit > 0.03

func _screen_offset(local: Vector3, heading: float) -> Vector2:
	return IsoSpace.to_screen(IsoSpace.local_to_world(local, heading))
