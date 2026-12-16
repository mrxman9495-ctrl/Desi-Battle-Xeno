extends Control
## Simple minimap: draws arena, safe zone, player (white) and bots (red).
var arena_half := 75.0
var player_pos := Vector3.ZERO
var zone_center := Vector3.ZERO
var zone_radius := 80.0
var bot_positions: Array = []

func _ready() -> void:
	custom_minimum_size = Vector2(150, 150)
	mouse_filter = MOUSE_FILTER_IGNORE

func _to_map(p: Vector3) -> Vector2:
	var s := size.x / (arena_half * 2.0)
	return Vector2(size.x * 0.5 + p.x * s, size.y * 0.5 + p.z * s)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.15, 0.08, 0.75))
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.6), false, 2.0)
	var s := size.x / (arena_half * 2.0)
	draw_arc(_to_map(zone_center), zone_radius * s, 0.0, TAU, 48, Color(0.3, 0.6, 1.0), 2.0)
	for bp in bot_positions:
		draw_circle(_to_map(bp), 3.0, Color(1, 0.25, 0.25))
	draw_circle(_to_map(player_pos), 4.5, Color(1, 1, 1))
	draw_circle(_to_map(player_pos), 2.0, Color(0.1, 0.6, 0.2))
