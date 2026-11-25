class_name CarFx
extends Node2D
## Exhaust flames, tyre smoke and headlight halos that follow the car in screen space.

var vehicle: Vehicle
var _spec: VehicleSpec
var _flames: Array = []
var _flame_cores: Array = []
var _smoke: Array = []
var _halos: Array = []
var _trail: CPUParticles2D
var _burst_glow: Sprite2D
var _burst := 0.0
var _was_boosting := false

func setup(v: Vehicle) -> void:
	vehicle = v
	_spec = v.spec
	_build()

func _build() -> void:
	var half_l := _spec.length * 0.5
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for side in [-1.0, 1.0]:
		var flame := CPUParticles2D.new()
		flame.amount = 30
		flame.lifetime = 0.34
		flame.local_coords = false
		flame.direction = Vector2(-1.0, 0.08)
		flame.spread = 12.0
		flame.gravity = Vector2.ZERO
		flame.initial_velocity_min = 140.0
		flame.initial_velocity_max = 300.0
		flame.texture = FxTextures.glow()
		flame.scale_amount_min = 0.08
		flame.scale_amount_max = 0.2
		flame.material = additive
		var ramp := Gradient.new()
		ramp.set_color(0, Color("ffffff"))
		ramp.add_point(0.25, Color("8fd6ff"))
		ramp.add_point(0.6, Color("ff9d3c"))
		ramp.set_color(1, Color(1.0, 0.2, 0.1, 0.0))
		flame.color_ramp = ramp
		flame.emitting = false
		add_child(flame)
		_flames.append({"node": flame, "side": side, "half": half_l})

		var core := FxTextures.light_sprite(Color(1.0, 0.72, 0.32, 1.0), 6.0)
		core.modulate.a = 0.0
		add_child(core)
		_flame_cores.append({"node": core, "side": side})

		var smoke := CPUParticles2D.new()
		smoke.amount = 28
		smoke.lifetime = 1.0
		smoke.local_coords = false
		smoke.direction = Vector2(0, -1)
		smoke.spread = 48.0
		smoke.gravity = Vector2(0, -26)
		smoke.initial_velocity_min = 20.0
		smoke.initial_velocity_max = 78.0
		smoke.damping_min = 30.0
		smoke.damping_max = 70.0
		smoke.texture = FxTextures.glow()
		smoke.scale_amount_min = 0.22
		smoke.scale_amount_max = 0.42
		smoke.color = Color(0.93, 0.94, 0.96, 0.52)
		smoke.emitting = false
		add_child(smoke)
		_smoke.append({"node": smoke, "side": side})

		var halo := FxTextures.light_sprite(Color(1.0, 0.96, 0.84, 1.0), 15.0)
		add_child(halo)
		_halos.append({"node": halo, "side": side})

	_trail = CPUParticles2D.new()
	_trail.amount = 26
	_trail.lifetime = 0.42
	_trail.local_coords = false
	_trail.direction = Vector2(-1.0, 0.0)
	_trail.spread = 22.0
	_trail.gravity = Vector2.ZERO
	_trail.initial_velocity_min = 170.0
	_trail.initial_velocity_max = 320.0
	_trail.texture = FxTextures.glow()
	_trail.scale_amount_min = 0.05
	_trail.scale_amount_max = 0.12
	_trail.material = additive
	var trail_ramp := Gradient.new()
	trail_ramp.set_color(0, Color(0.85, 0.95, 1.0, 0.9))
	trail_ramp.add_point(0.35, Color(0.35, 0.68, 1.0, 0.55))
	trail_ramp.set_color(1, Color(0.2, 0.35, 1.0, 0.0))
	_trail.color_ramp = trail_ramp
	_trail.emitting = false
	add_child(_trail)

	_burst_glow = FxTextures.light_sprite(Color(0.45, 0.75, 1.0, 1.0), 12.0)
	_burst_glow.modulate.a = 0.0
	add_child(_burst_glow)

func _process(_delta: float) -> void:
	if vehicle == null or not is_instance_valid(vehicle):
		return
	if not is_visible_in_tree():
		return
	var heading := vehicle.rotation
	var back := IsoSpace.screen_dir(-Vector2.RIGHT.rotated(heading))
	var back_angle := back.angle()
	var half_w := _spec.width * 0.5
	var lit := clampf(vehicle.headlight_power * (0.22 + 0.7 * DayLight.headlight_level()), 0.0, 1.0)
	var moving := vehicle.velocity.length()
	if vehicle.boosting and not _was_boosting:
		_burst = 1.0
	_was_boosting = vehicle.boosting
	_burst = maxf(0.0, _burst - _delta * 3.2)

	for item in _flames:
		var node: CPUParticles2D = item["node"]
		var side: float = item["side"]
		node.rotation = back_angle
		node.position = _screen_offset(Vector3(-float(item["half"]) - 0.18, 0.48, side * half_w * 0.62), heading)
		node.emitting = vehicle.boosting
		node.visible = vehicle.boosting
		if vehicle.boosting:
			node.modulate.a = 0.75 + 0.25 * sin(Time.get_ticks_msec() / 26.0)

	for item in _flame_cores:
		var core: Sprite2D = item["node"]
		var side_c: float = item["side"]
		core.position = _screen_offset(Vector3(-float(_spec.length) * 0.5 - 0.2, 0.44, side_c * half_w * 0.62), heading)
		core.scale = Vector2.ONE * (0.09 + 0.018 * sin(Time.get_ticks_msec() / 24.0))
		core.modulate.a = 0.95 if vehicle.boosting else 0.0
		core.visible = vehicle.boosting

	for item in _smoke:
		var node2: CPUParticles2D = item["node"]
		var side2: float = item["side"]
		node2.position = _screen_offset(Vector3(-_spec.length * 0.32, 0.1, side2 * half_w * 0.42), heading)
		var sliding := vehicle.drifting or (vehicle.wheelspin > 0.35 and moving > 1.0)
		node2.emitting = sliding
		node2.visible = sliding

	for item in _halos:
		var halo: Sprite2D = item["node"]
		var side3: float = item["side"]
		halo.position = _screen_offset(Vector3(_spec.length * 0.40, 0.52, side3 * half_w * 0.62), heading)
		halo.modulate.a = lit
		halo.visible = lit > 0.03

	if _trail != null:
		_trail.position = _screen_offset(Vector3(-_spec.length * 0.52, 0.34, 0.0), heading)
		_trail.rotation = back_angle
		_trail.emitting = vehicle.boosting
		_trail.visible = vehicle.boosting
	if _burst_glow != null:
		_burst_glow.position = _screen_offset(Vector3(-_spec.length * 0.5, 0.42, 0.0), heading)
		_burst_glow.scale = Vector2.ONE * (0.22 + 0.18 * _burst)
		_burst_glow.modulate.a = _burst * 0.55
		_burst_glow.visible = _burst > 0.02

func _screen_offset(local: Vector3, heading: float) -> Vector2:
	return IsoSpace.to_screen(IsoSpace.local_to_world(local, heading))
