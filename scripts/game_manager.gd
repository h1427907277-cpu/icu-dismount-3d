extends Node3D

enum GameState { AIMING, ROLLING, FINISHED }

var state: int = GameState.AIMING
var selected_route: int = TrackBuilder.ROUTE_SPIRAL
var selected_vehicle: int = LaunchVehicle.MODE_BED
var selected_outfit: int = RagdollPatient.OUTFIT_ELEMENTARY

var track: TrackBuilder
var hazards: StreetHazards
var patient: RagdollPatient
var vehicle: LaunchVehicle
var cam_rig: CameraRig
var hud: GameHUD
var audio_mgr: AudioManager
var _aim_dots: Array[MeshInstance3D] = []

# Aiming & Launch
var _aim_yaw: float = 0.0
var _charging: bool = false
var _charge_phase: float = 0.0
var _power_ratio: float = 0.65

# Medical scoring
var surgery_hours: float = 0.0
var doctors_exhausted: int = 0
var zone_max_state: Dictionary = {}
var zone_hit_count: Dictionary = {}
var reached_finish_icu: bool = false

# Smooth rolling & anti-stuck watchdog
var _run_time: float = 0.0
var _low_speed_timer: float = 0.0
var _hard_stuck_timer: float = 0.0
var _finish_settle_timer: float = 0.0
var _last_real_msec: int = 0
var _focus_bone_zone: String = "pelvis"

# Automated test mode (activated via --autotest CLI arg for QA verification)
var _autotest_mode: bool = false
var _autotest_route_idx: int = 0
var _autotest_stage_t: float = 0.0
var _autotest_screenshots_dir: String = ""
var _autotest_shot_taken: Dictionary = {}
var _autotest_fps_samples: Array[float] = []
var _autotest_out_of_bounds: int = 0
var _autotest_report: Array[String] = []

func _ready() -> void:
	_setup_lighting_and_sky()

	audio_mgr = AudioManager.new()
	add_child(audio_mgr)

	track = TrackBuilder.new()
	add_child(track)
	track.icu_glass_shattered.connect(_on_icu_glass_shattered)
	track.shop_reacted.connect(_on_shop_reacted)
	track.resident_threw_item.connect(_on_resident_threw_item)

	hazards = StreetHazards.new()
	add_child(hazards)
	hazards.hazard_triggered.connect(_on_hazard_triggered)

	cam_rig = CameraRig.new()
	add_child(cam_rig)
	cam_rig.closeup_started.connect(_on_closeup_started)
	cam_rig.closeup_ended.connect(_on_closeup_ended)

	hud = GameHUD.new()
	add_child(hud)
	hud.route_selected.connect(_on_route_selected)
	hud.vehicle_selected.connect(_on_vehicle_selected)
	hud.outfit_selected.connect(_on_outfit_selected)
	hud.restart_pressed.connect(_reset_run)
	hud.launch_button_down.connect(_start_charge)
	hud.launch_button_up.connect(_release_launch)

	_build_aim_trajectory_dots()
	_last_real_msec = Time.get_ticks_msec()

	# Check if launched with --autotest
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a == "--autotest":
			_autotest_mode = true
		elif a.begins_with("--shots="):
			_autotest_screenshots_dir = a.substr(8)

	_rebuild_level()

func _setup_lighting_and_sky() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	# Use real Poly Haven 2K Sunny Sky HDRI for photorealistic skybox, specular chrome & clearcoat reflections!
	var hdri_path := "res://assets/hdri/sunny_sky_2k.hdr"
	if ResourceLoader.exists(hdri_path):
		var pmat := PanoramaSkyMaterial.new()
		pmat.panorama = load(hdri_path)
		pmat.energy_multiplier = 1.05
		sky.sky_material = pmat
	else:
		var smat := ProceduralSkyMaterial.new()
		smat.sky_top_color = Color(0.24, 0.52, 0.86)
		smat.sky_horizon_color = Color(0.74, 0.86, 0.96)
		sky.sky_material = smat
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.55
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 0.98
	e.ssr_enabled = true
	e.ssr_max_steps = 48
	e.ssao_enabled = true
	e.ssao_radius = 1.25
	e.ssao_intensity = 1.75
	e.ssao_power = 1.4
	e.ssil_enabled = true
	e.ssil_radius = 4.5
	e.ssil_intensity = 0.85
	e.glow_enabled = true
	e.glow_intensity = 0.32
	e.glow_bloom = 0.05
	e.fog_enabled = true
	e.fog_light_color = Color(0.72, 0.84, 0.96)
	e.fog_density = 0.00028
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-42.0), deg_to_rad(36.0), 0.0)
	sun.light_color = Color(1.0, 0.95, 0.88)
	sun.light_energy = 1.32
	sun.shadow_enabled = true
	sun.shadow_bias = 0.05
	sun.directional_shadow_max_distance = 360.0
	add_child(sun)

func _build_aim_trajectory_dots() -> void:
	var m := SphereMesh.new()
	m.radius = 0.12
	m.height = 0.24
	var mat := MaterialLibrary.get_mat("aim_dot", Color(1.0, 0.86, 0.22), 0.2, 0.0, Color(1.0, 0.78, 0.15), 1.8)
	for i in range(12):
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_aim_dots.append(mi)

func _rebuild_level() -> void:
	track.build_route(selected_route)
	_reset_run()

func _reset_run() -> void:
	Engine.time_scale = 1.0
	state = GameState.AIMING
	_aim_yaw = 0.0
	_charging = false
	_charge_phase = 0.0
	_power_ratio = 0.68
	surgery_hours = 0.0
	doctors_exhausted = 0
	reached_finish_icu = false
	_run_time = 0.0
	_low_speed_timer = 0.0
	_hard_stuck_timer = 0.0
	_finish_settle_timer = 0.0
	_focus_bone_zone = "pelvis"

	for z in RagdollPatient.ZONE_NAMES.keys():
		zone_max_state[z] = 0
		zone_hit_count[z] = 0

	# Rebuild mountaintop glass intact if already broken
	if track._icu_glass_broken:
		track.build_route(selected_route)
	track._last_nearest_idx = 0
	hazards.build_hazards(track.samples, track.total_length, selected_route)

	if is_instance_valid(patient):
		patient.release_vehicle_grip(Vector3.ZERO, false)
		patient.queue_free()
	if is_instance_valid(vehicle):
		vehicle.queue_free()

	vehicle = LaunchVehicle.new()
	add_child(vehicle)
	vehicle.setup_vehicle(selected_vehicle)
	vehicle.global_position = track.start_spawn_pos
	vehicle.freeze = true

	patient = RagdollPatient.new()
	add_child(patient)
	patient.build_character(selected_outfit)
	patient.body_impacted.connect(_on_patient_impacted)
	patient.vehicle_grip_broken.connect(_on_vehicle_grip_broken)
	_position_patient_on_vehicle()

	cam_rig.reset_to_aim(track.start_spawn_pos, track.start_forward)
	hud.skeleton_diagram.reset_all()
	hud.hide_result_modal()
	hud.show_xray_overlay(false)
	hud.set_setup_visible(true)
	hud.set_selected_buttons(selected_route, selected_vehicle, selected_outfit)
	hud.set_power_ratio(_power_ratio)
	hud.update_live_stats(0.0, 0, 0.0, 0.0, 0, "状态：准备紧抓载具冲出山顶 ICU")
	audio_mgr.ecg_active = true

func _position_patient_on_vehicle() -> void:
	if not is_instance_valid(patient) or not is_instance_valid(vehicle):
		return
	var yaw_basis := Basis(Vector3.UP, _aim_yaw)
	vehicle.global_position = track.start_spawn_pos
	vehicle.global_basis = yaw_basis

	var local_off := vehicle.get_patient_local_offset()
	var pitch_rad := deg_to_rad(vehicle.get_patient_initial_pitch_deg())
	patient.global_position = track.start_spawn_pos + yaw_basis * local_off
	patient.global_basis = yaw_basis * Basis(Vector3.RIGHT, pitch_rad)

func _on_route_selected(r: int) -> void:
	if r == selected_route and state == GameState.AIMING:
		return
	selected_route = r
	_rebuild_level()

func _on_vehicle_selected(v: int) -> void:
	selected_vehicle = v
	_reset_run()

func _on_outfit_selected(o: int) -> void:
	selected_outfit = o
	_reset_run()

func _start_charge() -> void:
	if state != GameState.AIMING:
		return
	_charging = true

func _release_launch() -> void:
	if state != GameState.AIMING:
		return
	_charging = false
	_launch_patient()

func _launch_patient() -> void:
	state = GameState.ROLLING
	audio_mgr.ecg_active = false
	audio_mgr.play_sfx("launch_whoosh", -3.0, 1.0)
	hud.set_setup_visible(false)
	for d in _aim_dots:
		d.visible = false

	var launch_dir := track.start_forward.rotated(Vector3.UP, _aim_yaw).normalized()
	# High-energy thrilling launch speed (18.5..29.5 m/s) smashing straight out of ICU!
	var speed := lerpf(18.5, 29.5, _power_ratio)
	var v_vel := launch_dir * speed + Vector3(0, 2.0 + _power_ratio * 2.2, 0)

	if selected_vehicle != LaunchVehicle.MODE_ON_FOOT:
		vehicle.freeze = false
		vehicle.linear_velocity = v_vel
		vehicle.angular_velocity = Vector3.ZERO
		patient.apply_launch_velocity(v_vel, Vector3.ZERO)
		# Grip the ICU bed / wheelchair / skateboard tightly until a big crash snaps grip loose!
		patient.attach_grip_to_vehicle(vehicle)
		hud.show_event_feed("🚀 紧抓「%s」冲破落地窗！撞击强障后甩飞！" % LaunchVehicle.MODE_NAMES[selected_vehicle], Color(0.55, 0.98, 1.0))
	else:
		patient.apply_launch_velocity(v_vel, Vector3(randf_range(1.6, 3.2), randf_range(-1.4, 1.4), randf_range(-1.2, 1.2)))
		hud.show_event_feed("💥 徒步飞扑冲破山顶 ICU 落地窗！！", Color(0.55, 0.95, 1.0))

func _unhandled_input(event: InputEvent) -> void:
	if _autotest_mode:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R:
				_reset_run()
			KEY_1:
				_on_route_selected(TrackBuilder.ROUTE_SPIRAL)
			KEY_2:
				_on_route_selected(TrackBuilder.ROUTE_WAVE)
			KEY_3:
				_on_route_selected(TrackBuilder.ROUTE_TERRACE)
			KEY_F11:
				var m := DisplayServer.window_get_mode()
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if m == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
			KEY_M:
				var bus := AudioServer.get_bus_index("Master")
				var muted := not AudioServer.is_bus_mute(bus)
				AudioServer.set_bus_mute(bus, muted)
				hud.show_event_feed("🔇 已静音" if muted else "🔊 音效已开启", Color(0.8, 0.92, 1.0))
			KEY_Q:
				if state == GameState.AIMING:
					_on_vehicle_selected((selected_vehicle + 3) % 4)
			KEY_E:
				if state == GameState.AIMING:
					_on_vehicle_selected((selected_vehicle + 1) % 4)
			KEY_C:
				if state == GameState.AIMING:
					_on_outfit_selected((selected_outfit + 1) % 4)
			KEY_ESCAPE:
				get_tree().quit()
			KEY_SPACE:
				if state == GameState.AIMING:
					_start_charge()
				elif state == GameState.FINISHED:
					_reset_run()
	elif event is InputEventKey and not event.pressed:
		if event.keycode == KEY_SPACE and _charging and state == GameState.AIMING:
			_release_launch()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(hazards) or not is_instance_valid(patient):
		return
	if state == GameState.AIMING:
		hazards.update_hazards(delta, patient, track.start_spawn_pos, Vector3.ZERO, false)
	elif state == GameState.ROLLING:
		var ppos := patient.get_center_pos()
		var pvel := patient.get_pelvis().linear_velocity if patient.get_pelvis() else Vector3.ZERO
		hazards.update_hazards(delta, patient, ppos, pvel, true)

func _process(delta: float) -> void:
	var now_ms := Time.get_ticks_msec()
	var real_delta := clampf(float(now_ms - _last_real_msec) / 1000.0, 0.001, 0.05)
	_last_real_msec = now_ms

	if _autotest_mode:
		_step_autotest(real_delta)

	if state == GameState.AIMING:
		var yaw_in := 0.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			yaw_in += 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			yaw_in -= 1.0
		if yaw_in != 0.0:
			_aim_yaw = clampf(_aim_yaw + yaw_in * real_delta * 0.95, deg_to_rad(-22.0), deg_to_rad(22.0))
			_position_patient_on_vehicle()

		if _charging:
			_charge_phase += real_delta * 2.5
			_power_ratio = 0.5 + 0.5 * sin(_charge_phase - PI * 0.5)
			hud.set_power_ratio(_power_ratio)

		_update_aim_dots()
		track.update_environment(real_delta, track.start_spawn_pos, 0.0, false)
		cam_rig.update_camera(real_delta, true, patient.get_center_pos(), patient.get_center_pos(), track.start_forward, _aim_yaw)

	elif state == GameState.ROLLING:
		_run_time += delta
		var ppos := patient.get_center_pos()
		var pspd := patient.get_speed()
		var info := track.get_nearest_sample_info(ppos)

		# Responsive steering! Stronger lateral control while gripping the vehicle so player can aim into ramps/cars/peds!
		var steer := 0.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			steer -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			steer += 1.0
		if steer != 0.0:
			if patient.gripping_vehicle and is_instance_valid(vehicle):
				vehicle.apply_central_force((info["right"] as Vector3) * (steer * 780.0))
			else:
				patient.apply_gentle_nudge((info["right"] as Vector3) * (steer * 360.0))

		# Hide flying launch vehicle temporarily if it tumbles right into the camera lens!
		if is_instance_valid(vehicle) and selected_vehicle != LaunchVehicle.MODE_ON_FOOT:
			vehicle.visible = vehicle.global_position.distance_to(cam_rig.camera.global_position) > 2.8

		# Check Finish ICU arrival!
		var dist_finish := ppos.distance_to(track.finish_center)
		if dist_finish < track.finish_radius or info["progress"] >= 0.975:
			if not reached_finish_icu:
				reached_finish_icu = true
				audio_mgr.play_sfx("icu_arrive", -2.0, 1.0)
				hud.show_event_feed("🏥 成功滚入终点 ICU！+30% 黄金抢救加成！", Color(0.35, 1.0, 0.65))
				# Apply +30% golden rescue bonus to surgery hours!
				surgery_hours = maxf(surgery_hours * 1.30, surgery_hours + 3.0)
				doctors_exhausted = _calc_doctors(surgery_hours)
			_finish_settle_timer += real_delta
			if _finish_settle_timer >= 2.2:
				_finish_run()

		# Exhilarating high-speed downhill flow + zero stalling!
		if not reached_finish_icu and not cam_rig.closeup_active:
			# Keep momentum fast & exciting (target cruise >= 16 m/s ~ 58 km/h minimum downhill!)
			if pspd < 16.0:
				var to_center: Vector3 = (info["pos"] as Vector3) - ppos
				to_center.y = 0.0
				var flow_dir: Vector3 = ((info["tangent"] as Vector3) + to_center * 0.06).normalized()
				if patient.gripping_vehicle and is_instance_valid(vehicle):
					vehicle.apply_central_force(flow_dir * 650.0)
				else:
					patient.apply_gentle_nudge(flow_dir * 460.0)
			if pspd < 2.5:
				_low_speed_timer += delta
				_hard_stuck_timer += delta
				if _low_speed_timer > 0.7:
					var to_center2: Vector3 = (info["pos"] as Vector3) - ppos
					to_center2.y = 0.0
					var nudge_dir: Vector3 = ((info["tangent"] as Vector3) + to_center2 * 0.18).normalized()
					patient.apply_gentle_nudge(nudge_dir * 780.0)
				if _hard_stuck_timer > 1.8:
					if patient.gripping_vehicle:
						patient.release_vehicle_grip(Vector3(0, 3.0, 0), true, 8.0)
					var to_center3: Vector3 = (info["pos"] as Vector3) - ppos
					to_center3.y = 0.0
					var kick: Vector3 = ((info["tangent"] as Vector3) * 11.5 + to_center3 * 0.6 + Vector3(0, 2.2, 0))
					patient.apply_instant_velocity_bump(kick)
					_hard_stuck_timer = 0.0
			else:
				_low_speed_timer = maxf(0.0, _low_speed_timer - delta * 2.0)
				_hard_stuck_timer = maxf(0.0, _hard_stuck_timer - delta * 2.0)

			# NEVER teleport player while soaring high in the sky!
			# Use smooth aerodynamic canyon crosswind cushioning to curve high flights gracefully back over the street!
			var road_p: Vector3 = info["pos"]
			var right_v: Vector3 = info["right"]
			var offset_v: Vector3 = ppos - road_p
			var lat_signed := offset_v.dot(right_v)
			var lateral_dist := absf(lat_signed)
			var height_above_road := maxf(0.0, ppos.y - road_p.y)

			if lateral_dist > 8.8:
				var excess := lateral_dist - 8.8
				var inward := -signf(lat_signed) * right_v
				patient.apply_gentle_nudge(inward * (240.0 + excess * 180.0))
				# Softly damp outward lateral velocity so you arc smoothly back over the avenue instead of teleporting!
				for pname in patient.parts.keys():
					var rb: RigidBody3D = patient.parts[pname]
					var out_spd := rb.linear_velocity.dot(right_v * signf(lat_signed))
					if out_spd > 0.0:
						rb.linear_velocity -= right_v * signf(lat_signed) * (out_spd * minf(1.0, delta * 9.0))

			# Only emergency-rescue if literally clipped beneath the underground void (NEVER during sky-high flights!)
			if ppos.y < -28.0 or ppos.y < road_p.y - 24.0:
				_autotest_out_of_bounds += 1
				var cur_v := patient.get_pelvis().linear_velocity if patient.get_pelvis() else Vector3.ZERO
				var keep_spd := clampf(cur_v.length(), 14.0, 28.0)
				patient.teleport_all_parts(road_p + Vector3(0, 2.2, 0), (info["tangent"] as Vector3) * keep_spd + Vector3(0, 5.0, 0))

			# Hard run timeout safety (210s max for epic 1.1km tracks!)
			if _run_time > 210.0:
				_finish_run()

		track.update_environment(delta, ppos, pspd, true)
		var bone_pos := patient.get_zone_world_pos(_focus_bone_zone)
		var h_air := maxf(0.0, ppos.y - (info["pos"] as Vector3).y)
		cam_rig.update_camera(real_delta, false, ppos, bone_pos, info["tangent"], 0.0, pspd, h_air)
		if cam_rig.closeup_active and cam_rig.camera:
			var proj := cam_rig.camera.unproject_position(bone_pos)
			var u := clampf(cam_rig._closeup_elapsed / maxf(cam_rig._closeup_duration, 0.01), 0.0, 1.0)
			hud.update_xray_crack_screen(proj, u)
		var grip_txt := "🛏️ 紧抓「%s」狂飙中！(A/D操控)" % LaunchVehicle.MODE_NAMES[selected_vehicle] if patient.gripping_vehicle else "🌀 已脱手狂滚翻飞中！"
		hud.update_live_stats(surgery_hours, doctors_exhausted, pspd, info["progress"], hazards.get_knocked_ped_count(), grip_txt)

	else:
		# FINISHED state
		track.update_environment(real_delta, patient.get_center_pos(), 0.0, true)

func _update_aim_dots() -> void:
	var dir := track.start_forward.rotated(Vector3.UP, _aim_yaw).normalized()
	var spd := lerpf(18.5, 29.5, _power_ratio)
	var v0 := dir * spd + Vector3(0, 2.0 + _power_ratio * 2.2, 0)
	var p0 := track.start_spawn_pos + Vector3(0, 1.2, 0)
	for i in range(_aim_dots.size()):
		var t := float(i + 1) * 0.085
		var p := p0 + v0 * t + Vector3(0, -0.5 * 9.2 * t * t, 0)
		_aim_dots[i].visible = true
		_aim_dots[i].global_position = p

func _on_icu_glass_shattered(_pos: Vector3) -> void:
	audio_mgr.play_sfx("glass_shatter", -2.5, randf_range(0.95, 1.08))

func _on_resident_threw_item(item_kind: String, msg: String, world_pos: Vector3) -> void:
	if state != GameState.ROLLING:
		return
	audio_mgr.play_sfx("glass_shatter", -4.0, randf_range(0.92, 1.10))
	if item_kind == "cat":
		audio_mgr.play_sfx("cat_meow", -1.0, randf_range(0.92, 1.12))
	elif item_kind == "tv" or item_kind == "vase":
		audio_mgr.play_sfx("tv_crash", -1.5, randf_range(0.90, 1.08))
	else:
		audio_mgr.play_sfx("sign_clang", -2.0, 1.25)
	surgery_hours += 5.5
	doctors_exhausted = _calc_doctors(surgery_hours)
	hud.show_event_feed(msg, Color(1.0, 0.78, 0.24))
	# Knock patient hilariously back out into the road from the apartment window!
	var away := (patient.get_center_pos() - world_pos).normalized()
	patient.apply_instant_velocity_bump(away * 6.5 + Vector3(0, 3.8, 0))

func _on_vehicle_grip_broken(impact_speed: float, _world_pos: Vector3) -> void:
	audio_mgr.play_sfx("grip_snap", -1.5, 1.0)
	cam_rig.add_light_impact_shake()
	hud.show_event_feed("💥 抓不住了！强撞脱手甩飞！(%.1f m/s)" % impact_speed, Color(1.0, 0.52, 0.20))

func _on_hazard_triggered(kind: String, msg: String, _world_pos: Vector3) -> void:
	if state != GameState.ROLLING:
		return
	match kind:
		"cannon_boost":
			audio_mgr.play_sfx("cannon_boom", -1.5, 1.0)
			surgery_hours += 2.5
			hud.show_event_feed(msg, Color(1.0, 0.65, 0.18))
		"cannon_fire":
			audio_mgr.play_sfx("cannon_boom", -5.0, 0.88)
			hud.show_event_feed(msg, Color(1.0, 0.45, 0.25))
		"cannon_hit":
			audio_mgr.play_sfx("cannon_boom", -0.5, 0.78)
			audio_mgr.play_sfx("bone_shatter", -1.5, 1.0)
			surgery_hours += 9.5
			hud.show_event_feed(msg, Color(1.0, 0.22, 0.18))
			_focus_bone_zone = "chest"
			cam_rig.try_trigger_fracture_closeup("chest", 3)
		"arrow_fire":
			audio_mgr.play_sfx("bow_twang", -4.5, randf_range(0.92, 1.12))
		"arrow_hit":
			audio_mgr.play_sfx("bow_twang", -1.5, 0.82)
			audio_mgr.play_sfx("bone_crack", -2.0, randf_range(0.95, 1.10))
			surgery_hours += 6.5
			hud.show_event_feed(msg, Color(0.55, 1.0, 0.62))
			_focus_bone_zone = "chest"
			cam_rig.try_trigger_fracture_closeup("chest", 2)
		"boing_pad":
			audio_mgr.play_sfx("boing_pad", -1.5, randf_range(0.95, 1.12))
			hud.show_event_feed(msg, Color(0.52, 1.0, 0.45))
		"boom_barrel":
			audio_mgr.play_sfx("boom_barrel", -0.5, randf_range(0.92, 1.08))
			audio_mgr.play_sfx("bone_shatter", -2.0, 0.95)
			surgery_hours += 12.0
			hud.show_event_feed(msg, Color(1.0, 0.35, 0.14))
			_focus_bone_zone = "pelvis"
			cam_rig.try_trigger_fracture_closeup("pelvis", 3)
		"fan_blast":
			audio_mgr.play_sfx("fan_whoosh", -3.0, randf_range(0.92, 1.10))
			hud.show_event_feed(msg, Color(0.68, 0.96, 1.0))
		"water_boost":
			audio_mgr.play_sfx("water_splash", -3.0, randf_range(0.95, 1.15))
			hud.show_event_feed(msg, Color(0.35, 0.90, 1.0))
		"pendulum":
			audio_mgr.play_sfx("pendulum_hit", -0.5, randf_range(0.88, 1.06))
			audio_mgr.play_sfx("bone_shatter", -1.5, 0.95)
			surgery_hours += 11.0
			hud.show_event_feed(msg, Color(1.0, 0.25, 0.20))
			_focus_bone_zone = "chest"
			cam_rig.try_trigger_fracture_closeup("chest", 3)
		"car_honk":
			audio_mgr.play_sfx("car_honk", -5.0, randf_range(0.92, 1.12))
			hud.show_event_feed(msg, Color(1.0, 0.88, 0.32))
		"ped_tackler":
			audio_mgr.play_sfx("ped_yell", -3.0, randf_range(0.88, 1.12))
			surgery_hours += 3.2
			hud.show_event_feed(msg, Color(1.0, 0.62, 0.25))
		"ped_knock":
			audio_mgr.play_sfx("ped_yell", -4.5, randf_range(0.95, 1.25))
			surgery_hours += 2.0
			hud.show_event_feed(msg, Color(1.0, 0.92, 0.48))
		"firework_launch":
			audio_mgr.play_sfx("firework_whistle", -3.0, randf_range(0.92, 1.15))
			hud.show_event_feed(msg, Color(1.0, 0.56, 0.95))
		"firework_stick":
			audio_mgr.play_sfx("firework_whistle", -1.0, randf_range(1.05, 1.28))
			surgery_hours += 4.5
			hud.show_event_feed(msg, Color(1.0, 0.42, 0.88))
		"firework_boom":
			audio_mgr.play_sfx("firework_boom", -0.5, randf_range(0.92, 1.10))
			audio_mgr.play_sfx("bone_crack", -2.0, 1.0)
			surgery_hours += 8.5
			hud.show_event_feed(msg, Color(1.0, 0.88, 0.25))
			_focus_bone_zone = "pelvis"
			cam_rig.try_trigger_fracture_closeup("pelvis", 3)
		"redlight_run":
			audio_mgr.play_sfx("truck_horn", -0.5, randf_range(0.94, 1.06))
			hud.show_event_feed(msg, Color(1.0, 0.22, 0.20))
		"redlight_hit":
			audio_mgr.play_sfx("truck_horn", -1.5, 0.88)
			audio_mgr.play_sfx("bone_shatter", -0.5, 0.95)
			surgery_hours += 16.0
			hud.show_event_feed(msg, Color(1.0, 0.18, 0.16))
			_focus_bone_zone = "chest"
			cam_rig.try_trigger_fracture_closeup("chest", 3)
		"greenlight_pass":
			hud.show_event_feed(msg, Color(0.32, 1.0, 0.55))
		"manhole_fall":
			audio_mgr.play_sfx("manhole_splash", -1.5, 0.96)
			surgery_hours += 4.0
			hud.show_event_feed(msg, Color(0.45, 0.88, 1.0))
		"manhole_geyser":
			audio_mgr.play_sfx("manhole_splash", -0.5, 1.18)
			audio_mgr.play_sfx("water_splash", -1.5, 0.90)
			surgery_hours += 6.5
			hud.show_event_feed(msg, Color(0.30, 0.96, 1.0))
	doctors_exhausted = _calc_doctors(surgery_hours)

func _on_shop_reacted(tier: int, shop_name: String, _pos: Vector3) -> void:
	if tier == 1:
		audio_mgr.play_sfx("sign_clang", -8.0, randf_range(0.9, 1.15))
		hud.show_event_feed("🪧 撞晃了「%s」的招牌！" % shop_name, Color(0.95, 0.90, 0.65))
	elif tier == 2:
		audio_mgr.play_sfx("glass_shatter", -4.0, randf_range(0.92, 1.1))
		hud.show_event_feed("💥 撞碎了「%s」的橱窗玻璃！" % shop_name, Color(0.65, 0.95, 1.0))
		surgery_hours += 1.2
	else:
		audio_mgr.play_sfx("sign_clang", -2.0, 0.78)
		audio_mgr.play_sfx("glass_shatter", -3.0, 0.88)
		hud.show_event_feed("🔥 「%s」招牌轰然砸落！门口桌椅横飞！" % shop_name, Color(1.0, 0.62, 0.28))
		surgery_hours += 2.5

func _on_patient_impacted(zone_id: String, severity: int, impact_speed: float, world_pos: Vector3) -> void:
	if state != GameState.ROLLING:
		return

	# Notify nearby shops/hydrants
	track.notify_player_impact(world_pos, impact_speed)

	zone_hit_count[zone_id] = zone_hit_count.get(zone_id, 0) + 1
	if severity > zone_max_state.get(zone_id, 0):
		zone_max_state[zone_id] = severity

	# Always update HUD skeleton diagram (flashes red immediately on light impact!)
	hud.skeleton_diagram.register_hit(zone_id, severity)
	var zname: String = RagdollPatient.ZONE_NAMES.get(zone_id, "骨骼")

	if severity == 1:
		# Tier 1: Light impact -> Just brief red flash + minor bruise time, NO fracture, NO slow-mo closeup!
		surgery_hours += randf_range(0.25, 0.55)
		audio_mgr.play_sfx("thud_light", -9.0, randf_range(0.90, 1.15))
		cam_rig.add_light_impact_shake()
		hud.show_event_feed("💢 %s · 轻微红肿" % zname, Color(1.0, 0.70, 0.62))
	elif severity == 2:
		# Tier 2: Medium impact -> Hairline bone crack (骨裂) + 1s Slow-Mo X-Ray Closeup!
		surgery_hours += randf_range(2.6, 4.8)
		audio_mgr.play_sfx("bone_crack", -2.5, randf_range(0.92, 1.08))
		hud.show_event_feed("⚡ %s · 清晰骨裂！(%.1f m/s)" % [zname, impact_speed], Color(1.0, 0.72, 0.18))
		_focus_bone_zone = zone_id
		cam_rig.try_trigger_fracture_closeup(zone_id, 2)
	else:
		# Tier 3: Heavy impact -> Severe fracture + 1s Slow-Mo X-Ray Closeup!
		surgery_hours += randf_range(8.5, 14.5)
		audio_mgr.play_sfx("bone_shatter", -1.0, randf_range(0.90, 1.05))
		hud.show_event_feed("💀 %s · 严重骨折！！(%.1f m/s)" % [zname, impact_speed], Color(1.0, 0.25, 0.22))
		_focus_bone_zone = zone_id
		cam_rig.try_trigger_fracture_closeup(zone_id, 3)

	doctors_exhausted = _calc_doctors(surgery_hours)

func _calc_doctors(hours: float) -> int:
	if hours < 2.0:
		return 0
	return int(ceil(hours / 6.5))

func _on_closeup_started(zone_id: String, severity: int) -> void:
	patient.set_xray_mode(true, zone_id, severity)
	hud.show_xray_overlay(true, zone_id, severity)

func _on_closeup_ended() -> void:
	patient.set_xray_mode(false)
	hud.show_xray_overlay(false)

func _finish_run() -> void:
	if state == GameState.FINISHED:
		return
	state = GameState.FINISHED
	Engine.time_scale = 1.0
	patient.set_xray_mode(false)
	hud.show_xray_overlay(false)
	doctors_exhausted = _calc_doctors(surgery_hours)
	hud.show_result_modal(reached_finish_icu, surgery_hours, doctors_exhausted, zone_max_state, zone_hit_count, hazards.get_knocked_ped_count())
	_autotest_stage_t = 0.0

# === AUTOMATED PHYSICS & VISUAL QA HARNESS ===
func _step_autotest(real_delta: float) -> void:
	_autotest_stage_t += real_delta
	var fps := Engine.get_frames_per_second()
	if fps > 0:
		_autotest_fps_samples.append(fps)

	if state == GameState.AIMING:
		if _autotest_route_idx == 0 and _autotest_stage_t > 0.6 and not _autotest_shot_taken.has("icu_start"):
			_autotest_shot_taken["icu_start"] = true
			_save_shot("01_start_icu.png")
		if _autotest_stage_t > 1.1:
			_power_ratio = 0.78
			_aim_yaw = 0.0
			_launch_patient()
			_autotest_stage_t = 0.0
	elif state == GameState.ROLLING:
		if cam_rig.closeup_active and cam_rig._closeup_elapsed >= 0.22 and not _autotest_shot_taken.has("xray"):
			_autotest_shot_taken["xray"] = true
			_save_shot("03_xray_closeup.png")
		if _autotest_route_idx == 0 and _autotest_stage_t > 5.0 and not cam_rig.closeup_active and not _autotest_shot_taken.has("mid_spiral"):
			_autotest_shot_taken["mid_spiral"] = true
			_save_shot("02_mid_spiral_street.png")
		if _autotest_route_idx == 1 and _autotest_stage_t > 5.0 and not cam_rig.closeup_active and not _autotest_shot_taken.has("wave_street"):
			_autotest_shot_taken["wave_street"] = true
			_save_shot("05_wave_shops_street.png")
		if _autotest_route_idx == 2 and _autotest_stage_t > 3.5 and not cam_rig.closeup_active and not _autotest_shot_taken.has("terrace"):
			_autotest_shot_taken["terrace"] = true
			_save_shot("06_terrace_jump.png")
		if _autotest_route_idx == 2 and track.get_nearest_sample_info(patient.get_center_pos())["progress"] > 0.88 and not _autotest_shot_taken.has("finish_ext"):
			_autotest_shot_taken["finish_ext"] = true
			_save_shot("07_finish_icu_approach.png")
	elif state == GameState.FINISHED:
		if _autotest_stage_t > 0.45 and not _autotest_shot_taken.has("result"):
			_autotest_shot_taken["result"] = true
			_save_shot("04_result_modal.png")
		if _autotest_stage_t > 1.5:
			var avg_fps := 0.0
			for f in _autotest_fps_samples:
				avg_fps += f
			avg_fps = avg_fps / maxf(float(_autotest_fps_samples.size()), 1.0)
			var line := "ROUTE %d (%s): reached_icu=%s | len=%.0fm | time=%.1fs | surgery=%.1fh | doctors=%d | peds_knocked=%d | max_joint_drift=%.4fm | oob=%d | avg_fps=%.1f" % [
				selected_route, TrackBuilder.ROUTE_NAMES[selected_route], str(reached_finish_icu),
				track.total_length, _run_time, surgery_hours, doctors_exhausted, hazards.get_knocked_ped_count(),
				patient.max_joint_drift_recorded, _autotest_out_of_bounds, avg_fps
			]
			print("AUTOTEST_RESULT: " + line)
			_autotest_report.append(line)
			_autotest_route_idx += 1
			if _autotest_route_idx < 3:
				selected_route = _autotest_route_idx
				selected_vehicle = _autotest_route_idx % 4
				selected_outfit = (_autotest_route_idx + 1) % 4
				_autotest_fps_samples.clear()
				_autotest_out_of_bounds = 0
				_autotest_stage_t = 0.0
				_rebuild_level()
			else:
				print("AUTOTEST_ALL_DONE")
				get_tree().quit(0)

func _save_shot(filename: String) -> void:
	if _autotest_screenshots_dir == "":
		return
	DirAccess.make_dir_recursive_absolute(_autotest_screenshots_dir)
	var img := get_viewport().get_texture().get_image()
	if img:
		img.save_png(_autotest_screenshots_dir.path_join(filename))
		print("SAVED_SHOT: " + _autotest_screenshots_dir.path_join(filename))
