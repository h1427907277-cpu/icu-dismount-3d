class_name FractureCrackOverlay
extends Control

# Clean, refined medical X-ray HUD frame (lets the actual 3D cracking & snapping bone shine cleanly!)
var active: bool = false
var focus_screen_pos: Vector2 = Vector2(640, 360)
var progress: float = 0.0
var severity: int = 2
var zone_label: String = ""

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func trigger_crack(p_zone_label: String, p_severity: int) -> void:
	active = true
	visible = true
	progress = 0.0
	severity = p_severity
	zone_label = p_zone_label
	queue_redraw()

func stop_crack() -> void:
	active = false
	visible = false

func update_crack(screen_pos: Vector2, p_progress: float) -> void:
	if not active:
		return
	var vp := get_viewport_rect().size
	if vp.x < 320.0:
		vp = Vector2(1280.0, 720.0)
	focus_screen_pos = Vector2(
		clampf(screen_pos.x, 150.0, vp.x - 150.0),
		clampf(screen_pos.y, 110.0, vp.y - 120.0)
	)
	progress = clampf(p_progress, 0.0, 1.0)
	queue_redraw()

func _draw() -> void:
	if not active:
		return
	var c := focus_screen_pos
	var alpha := 1.0 if progress < 0.78 else clampf((1.0 - progress) / 0.22, 0.0, 1.0)
	var main_col := Color(1.0, 0.24, 0.18, alpha) if severity >= 3 else Color(1.0, 0.72, 0.16, alpha)
	var cyan_col := Color(0.32, 0.92, 1.0, 0.72 * alpha)

	# Subtle localized medical X-ray bracket & pulse ring around the snapping 3D bone (NO giant messy lines!)
	var pulse_r := 44.0 + progress * 38.0
	draw_arc(c, pulse_r, 0, TAU, 40, Color(main_col.r, main_col.g, main_col.b, alpha * (1.0 - progress) * 0.65), 2.0)

	# Crisp medical corner brackets framing the injured bone
	var b := 56.0
	var tick := 14.0
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var corner := c + Vector2(sx * b, sy * b)
			draw_line(corner, corner - Vector2(sx * tick, 0), cyan_col, 2.0)
			draw_line(corner, corner - Vector2(0, sy * tick), cyan_col, 2.0)

	# Clean anatomical medical diagnosis callout beside the bone
	var vp := get_viewport_rect().size
	if vp.x < 320.0:
		vp = Vector2(1280.0, 720.0)
	var tag_off := Vector2(78, -48) if c.x < vp.x * 0.66 else Vector2(-286, -48)
	var tag_pos := c + tag_off
	draw_line(c + Vector2(56 if tag_off.x > 0 else -56, -24), tag_pos + Vector2(0 if tag_off.x > 0 else 208, 16), cyan_col, 1.6)
	var font := MaterialLibrary.get_ui_bold_font()
	var badge_rect := Rect2(tag_pos.x, tag_pos.y - 2, 208, 34)
	draw_rect(badge_rect, Color(0.03, 0.09, 0.14, 0.86 * alpha), true)
	draw_rect(badge_rect, main_col, false, 1.8)
	draw_string(font, tag_pos + Vector2(10, 20), zone_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.96, 0.90, alpha))
