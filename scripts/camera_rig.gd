class_name CameraRig
extends Node3D

var camera: Camera3D
var _smoothed_target: Vector3 = Vector3.ZERO
var _smoothed_forward: Vector3 = Vector3(0, 0, -1)
var _initialized: bool = false

# 1.0-second Slow-Mo X-Ray Fracture Closeup state (measured in real wall-clock seconds!)
var closeup_active: bool = false
var _closeup_elapsed: float = 0.0
var _closeup_duration: float = 1.0
var _closeup_cooldown: float = 0.0
var _closeup_side_sign: float = 1.0
var _closeup_zone: String = ""
var _closeup_severity: int = 2
var _shake_amp: float = 0.0

signal closeup_started(zone_id: String, severity: int)
signal closeup_ended()

func _ready() -> void:
	camera = Camera3D.new()
	camera.fov = 56.0
	camera.near = 0.15
	camera.far = 1950.0
	add_child(camera)
	camera.current = true

func reset_to_aim(spawn_pos: Vector3, forward: Vector3) -> void:
	closeup_active = false
	_closeup_elapsed = 0.0
	_closeup_cooldown = 0.0
	_shake_amp = 0.0
	Engine.time_scale = 1.0
	_smoothed_target = spawn_pos + Vector3(0, 1.35, 0)
	_smoothed_forward = Vector3(forward.x, 0.0, forward.z).normalized()
	_initialized = true

	var cam_pos := spawn_pos - _smoothed_forward * 5.2 + Vector3(0.45, 2.75, 0)
	camera.global_position = cam_pos
	camera.look_at(spawn_pos + _smoothed_forward * 10.0 + Vector3(0, 0.4, 0), Vector3.UP)
	camera.fov = 58.0

func try_trigger_fracture_closeup(zone_id: String, severity: int) -> bool:
	# Snappy, punchy 0.46s X-Ray bone-snap flash with 2.6s cooldown so downhill speed NEVER feels draggy!
	if closeup_active or _closeup_cooldown > 0.0:
		return false
	closeup_active = true
	_closeup_elapsed = 0.0
	_closeup_duration = 0.46
	_closeup_cooldown = 2.6
	_closeup_zone = zone_id
	_closeup_severity = severity
	_closeup_side_sign = -1.0 if randf() < 0.5 else 1.0
	_shake_amp = 0.12 if severity >= 3 else 0.06
	closeup_started.emit(zone_id, severity)
	return true

func add_light_impact_shake() -> void:
	_shake_amp = maxf(_shake_amp, 0.05)

func update_camera(real_delta: float, mode_aiming: bool, patient_center: Vector3, focus_bone_pos: Vector3, road_tangent: Vector3, aim_yaw: float, speed_mps: float = 0.0, height_above_road: float = 0.0) -> void:
	if not _initialized:
		return

	if _closeup_cooldown > 0.0 and not closeup_active:
		_closeup_cooldown = maxf(0.0, _closeup_cooldown - real_delta)

	if _shake_amp > 0.001:
		_shake_amp = maxf(0.0, _shake_amp - real_delta * 0.45)

	if mode_aiming:
		Engine.time_scale = 1.0
		var aimed_fwd := _smoothed_forward.rotated(Vector3.UP, aim_yaw).normalized()
		var desired_pos := _smoothed_target - aimed_fwd * 4.8 + Vector3(0, 1.55, 0)
		camera.global_position = camera.global_position.lerp(desired_pos, minf(1.0, real_delta * 7.0))
		camera.look_at(_smoothed_target + aimed_fwd * 12.0 + Vector3(0, -1.6, 0), Vector3.UP)
		camera.fov = lerpf(camera.fov, 58.0, minf(1.0, real_delta * 6.0))
		return

	# Smoothly track patient position & road direction (anti-nausea exponential low-pass!)
	_smoothed_target = _smoothed_target.lerp(patient_center, minf(1.0, real_delta * 9.0))
	var horiz_tan := Vector3(road_tangent.x, 0.0, road_tangent.z)
	if horiz_tan.length_squared() > 0.01:
		horiz_tan = horiz_tan.normalized()
		_smoothed_forward = _smoothed_forward.slerp(horiz_tan, minf(1.0, real_delta * 2.8)).normalized()

	var right_vec := _smoothed_forward.cross(Vector3.UP).normalized()

	# Cinematic aerial pull-back when soaring high above the skyscrapers!
	var sky_pull := clampf((height_above_road - 6.0) * 0.16, 0.0, 5.2)
	var normal_pos := _smoothed_target - _smoothed_forward * (7.6 + sky_pull) + Vector3(0, 4.5 + sky_pull * 0.55, 0)
	var normal_look := _smoothed_target + _smoothed_forward * 4.2 + Vector3(0, -0.45 - sky_pull * 0.35, 0)
	var desired_pos := normal_pos
	var desired_look := normal_look
	# Dynamic speed & altitude FOV rush (58 deg -> 76 deg!)
	var speed_t := clampf((speed_mps - 10.0) / 30.0, 0.0, 1.0)
	var desired_fov := lerpf(58.0, 76.0, maxf(speed_t, sky_pull / 5.2 * 0.65))

	if closeup_active:
		_closeup_elapsed += real_delta
		var u := clampf(_closeup_elapsed / _closeup_duration, 0.0, 1.0)
		# Ultra-snappy zoom envelope: rapid punch-in (0..0.18), crisp snap hold (0.18..0.76), instant release (0.76..1.0)
		var zoom_weight: float
		if u < 0.18:
			zoom_weight = smoothstep(0.0, 0.18, u)
		elif u > 0.76:
			zoom_weight = 1.0 - smoothstep(0.76, 1.0, u)
		else:
			zoom_weight = 1.0

		# Crisp rhythmic slow-mo (0.38x instead of sluggish 0.20x) keeping thrilling momentum!
		Engine.time_scale = lerpf(1.0, 0.38, zoom_weight)

		var close_pos := focus_bone_pos - _smoothed_forward * 2.25 + right_vec * (_closeup_side_sign * 1.55) + Vector3(0, 1.05, 0)
		var close_look := focus_bone_pos
		desired_pos = normal_pos.lerp(close_pos, zoom_weight)
		desired_look = normal_look.lerp(close_look, zoom_weight)
		desired_fov = lerpf(56.0, 38.0, zoom_weight)

		if _closeup_elapsed >= _closeup_duration:
			closeup_active = false
			Engine.time_scale = 1.0
			closeup_ended.emit()
	else:
		Engine.time_scale = lerpf(Engine.time_scale, 1.0, minf(1.0, real_delta * 10.0))

	# Prevent camera clipping into parked cars, walls, or flying vehicles via raycast!
	var space_state := get_world_3d().direct_space_state
	if space_state:
		var ray_from := (focus_bone_pos if closeup_active else _smoothed_target) + Vector3(0, 0.4, 0)
		var query := PhysicsRayQueryParameters3D.create(ray_from, desired_pos, 1 | 4)
		var hit := space_state.intersect_ray(query)
		if not hit.is_empty():
			var hit_pos: Vector3 = hit["position"]
			desired_pos = hit_pos.lerp(ray_from, 0.22) + Vector3(0, 0.95, 0)

	# Subtle damped impact shake
	var shake_off := Vector3.ZERO
	if _shake_amp > 0.002:
		shake_off = Vector3(
			randf_range(-_shake_amp, _shake_amp),
			randf_range(-_shake_amp, _shake_amp),
			0.0
		)

	var follow_rate := 12.0 if closeup_active else 6.5
	camera.global_position = camera.global_position.lerp(desired_pos + shake_off, minf(1.0, real_delta * follow_rate))
	camera.look_at(desired_look, Vector3.UP)
	camera.fov = lerpf(camera.fov, desired_fov, minf(1.0, real_delta * 8.0))
