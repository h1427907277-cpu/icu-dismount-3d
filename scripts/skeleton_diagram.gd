class_name SkeletonDiagram
extends Control

# Zone injury state: 0=healthy, 1=light bruise, 2=hairline crack (骨裂), 3=severe fracture (严重骨折)
var zone_state: Dictionary = {}
# Brief red flash timer (0..1) when lightly hit ("轻微碰撞就红一下")
var zone_flash: Dictionary = {}
var _pulse_t: float = 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(158, 224)
	reset_all()

func reset_all() -> void:
	for z in RagdollPatient.ZONE_NAMES.keys():
		zone_state[z] = 0
		zone_flash[z] = 0.0
	queue_redraw()

func register_hit(zone_id: String, severity: int) -> void:
	zone_flash[zone_id] = 1.0 # Always flash red immediately on hit!
	if severity > zone_state.get(zone_id, 0):
		zone_state[zone_id] = severity
	queue_redraw()

func _process(delta: float) -> void:
	_pulse_t += delta
	var dirty := false
	for z in zone_flash.keys():
		if zone_flash[z] > 0.0:
			zone_flash[z] = maxf(0.0, zone_flash[z] - delta * 2.2)
			dirty = true
	for z in zone_state.keys():
		if zone_state[z] >= 3:
			dirty = true
	if dirty:
		queue_redraw()

func _zone_color(z: String) -> Color:
	var st: int = zone_state.get(z, 0)
	var fl: float = zone_flash.get(z, 0.0)
	var base: Color
	if st == 0:
		base = Color(0.55, 0.88, 0.82, 0.90) # Healthy medical cyan-green
	elif st == 1:
		base = Color(0.76, 0.86, 0.72, 0.92) # Light bruise settles softly after flashing red!
	elif st == 2:
		base = Color(1.0, 0.65, 0.14, 0.96) # Hairline bone crack (骨裂) amber-orange
	else:
		var pulse := 0.78 + 0.22 * sin(_pulse_t * 9.0)
		base = Color(1.0, 0.14 * pulse, 0.14 * pulse, 1.0) # Severe fracture pulsing crimson
	if fl > 0.0:
		return base.lerp(Color(1.0, 0.18, 0.18, 1.0), fl)
	return base

func _draw() -> void:
	var w := size.x
	var h := size.y
	# Dark translucent medical card backdrop
	draw_rect(Rect2(0, 0, w, h), Color(0.05, 0.10, 0.16, 0.76), true)
	draw_rect(Rect2(1, 1, w - 2, h - 2), Color(0.26, 0.68, 0.82, 0.55), false, 1.5)

	var font := MaterialLibrary.get_ui_font()
	draw_string(font, Vector2(12, 20), "骨骼伤情实时图", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.76, 0.94, 1.0))

	var cx := w * 0.5
	# Draw anatomical skeleton silhouette cleanly centered
	# 1. Head / Skull
	var c_head := _zone_color("head")
	draw_circle(Vector2(cx, 50), 15.0, c_head)
	draw_arc(Vector2(cx, 50), 15.0, 0, TAU, 24, Color(0.08, 0.15, 0.22), 1.5)

	# 2. Neck / Cervical spine
	var c_neck := _zone_color("neck")
	draw_line(Vector2(cx, 65), Vector2(cx, 78), c_neck, 6.0)

	# 3. Chest / Ribcage
	var c_chest := _zone_color("chest")
	draw_rect(Rect2(cx - 18, 78, 36, 36), c_chest, true)
	# Rib lines
	for ry in [86, 94, 102, 110]:
		draw_line(Vector2(cx - 14, ry), Vector2(cx + 14, ry), Color(0.06, 0.14, 0.20, 0.55), 1.6)
	draw_line(Vector2(cx, 78), Vector2(cx, 114), Color(0.95, 0.98, 1.0, 0.45), 2.5)

	# 4. Pelvis / Lower spine
	var c_pelvis := _zone_color("pelvis")
	draw_rect(Rect2(cx - 16, 116, 32, 16), c_pelvis, true)

	# 5. Arms (Left = viewer left, Right = viewer right)
	var c_al := _zone_color("arm_l")
	draw_line(Vector2(cx - 21, 82), Vector2(cx - 34, 108), c_al, 7.5)
	draw_line(Vector2(cx - 34, 108), Vector2(cx - 40, 134), c_al, 6.5)
	draw_circle(Vector2(cx - 34, 108), 4.0, c_al)

	var c_ar := _zone_color("arm_r")
	draw_line(Vector2(cx + 21, 82), Vector2(cx + 34, 108), c_ar, 7.5)
	draw_line(Vector2(cx + 34, 108), Vector2(cx + 40, 134), c_ar, 6.5)
	draw_circle(Vector2(cx + 34, 108), 4.0, c_ar)

	# 6. Legs
	var c_ll := _zone_color("leg_l")
	draw_line(Vector2(cx - 10, 132), Vector2(cx - 14, 164), c_ll, 8.5)
	draw_line(Vector2(cx - 14, 164), Vector2(cx - 16, 194), c_ll, 7.2)
	draw_circle(Vector2(cx - 14, 164), 4.5, c_ll)

	var c_lr := _zone_color("leg_r")
	draw_line(Vector2(cx + 10, 132), Vector2(cx + 14, 164), c_lr, 8.5)
	draw_line(Vector2(cx + 14, 164), Vector2(cx + 16, 194), c_lr, 7.2)
	draw_circle(Vector2(cx + 14, 164), 4.5, c_lr)

	# Draw tiny crack/fracture markers over cracked or fractured zones
	var zone_pts := {
		"head": Vector2(cx, 50),
		"neck": Vector2(cx, 72),
		"chest": Vector2(cx, 96),
		"pelvis": Vector2(cx, 124),
		"arm_l": Vector2(cx - 35, 114),
		"arm_r": Vector2(cx + 35, 114),
		"leg_l": Vector2(cx - 14, 168),
		"leg_r": Vector2(cx + 14, 168),
	}
	for z in zone_pts.keys():
		var st: int = zone_state.get(z, 0)
		if st >= 2:
			var p: Vector2 = zone_pts[z]
			var sym := "✕" if st >= 3 else "⚡"
			draw_string(font, p + Vector2(-6, 5), sym, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1))

	# Compact legend at bottom
	draw_circle(Vector2(14, h - 13), 4.0, Color(0.55, 0.88, 0.82))
	draw_string(font, Vector2(21, h - 9), "正常", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.82, 0.90, 0.94))
	draw_circle(Vector2(56, h - 13), 4.0, Color(1.0, 0.65, 0.14))
	draw_string(font, Vector2(63, h - 9), "骨裂", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.82, 0.45))
	draw_circle(Vector2(98, h - 13), 4.0, Color(1.0, 0.18, 0.18))
	draw_string(font, Vector2(105, h - 9), "骨折", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.48, 0.48))
