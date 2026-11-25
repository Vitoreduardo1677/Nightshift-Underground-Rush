class_name VehicleSpec
extends Resource
## Every car is data. Add a .tres in Data/vehicles and it is drivable.

@export var display_name: String = "Street Coupe"
@export var catalog_id: String = "street_coupe"
@export var price: int = 0

@export_group("Speed")
@export var max_speed: float = 52.0
@export var accel: float = 16.0
@export var brake_force: float = 34.0
@export var reverse_max_speed: float = 22.0
@export var rolling_resist: float = 2.6
@export var air_drag: float = 0.0009

@export_group("Handling")
@export var grip: float = 8.6
@export var drift_grip: float = 2.3
@export var turn_rate_low: float = 2.55
@export var turn_rate_high: float = 1.0
@export var turn_speed_ref: float = 30.0

@export_group("Nitro")
@export var nitro_capacity: float = 3.4
@export var nitro_accel_mult: float = 1.55
@export var nitro_speed_bonus: float = 0.16
@export var nitro_recharge: float = 0.1

@export_group("Body")
@export var length: float = 4.4
@export var width: float = 1.9
@export var ride_height: float = 0.26
@export var cabin_height: float = 0.62
@export var body_color: Color = Color("c8102e")
@export var accent_color: Color = Color("0a0b0f")
