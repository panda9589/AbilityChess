class_name SquareView
extends Node2D

var square: Vector2i
var square_size: float = 80.0
var is_light: bool = false
var is_selected: bool = false
var is_legal_move_target: bool = false
var is_ability_target: bool = false
var has_wall: bool = false
var has_piece: bool = false
var piece_view: PieceView = null

func _ready() -> void:
	set_position(Vector2(square.x * square_size, square.y * square_size))
	queue_redraw()

func setup(p_square: Vector2i, p_size: float) -> void:
	square = p_square
	square_size = p_size
	# Determine if square is light or dark
	is_light = (square.x + square.y) % 2 == 0
	set_position(Vector2(square.x * square_size, square.y * square_size))
	queue_redraw()

func _draw_square() -> void:
	var color = Color(0.92, 0.86, 0.74) if is_light else Color(0.38, 0.50, 0.34)
	
	if is_legal_move_target:
		color = Color(0.50, 0.75, 0.48) if is_light else Color(0.30, 0.62, 0.32)
	if is_ability_target:
		color = Color(0.42, 0.68, 0.90) if is_light else Color(0.23, 0.48, 0.72)
	
	draw_rect(Rect2(0, 0, square_size, square_size), color)
	if has_wall:
		draw_rect(Rect2(14, 14, square_size - 28, square_size - 28), Color(0.20, 0.20, 0.22))
		draw_rect(Rect2(14, 14, square_size - 28, square_size - 28), Color(0.78, 0.78, 0.82), false, 2.0, true)
	if is_selected:
		draw_rect(Rect2(3, 3, square_size - 6, square_size - 6), Color(1.0, 0.82, 0.18), false, 4.0, true)
	draw_rect(Rect2(0, 0, square_size, square_size), Color(0.12, 0.12, 0.12), false, 1.0, true)

func update_display() -> void:
	queue_redraw()

func set_legal_move_target(is_target: bool) -> void:
	is_legal_move_target = is_target
	update_display()

func set_ability_target(is_target: bool) -> void:
	is_ability_target = is_target
	update_display()

func set_wall(wall_active: bool) -> void:
	has_wall = wall_active
	update_display()

func set_selected(selected: bool) -> void:
	is_selected = selected
	update_display()

func add_piece(piece: PieceView) -> void:
	piece_view = piece
	has_piece = true
	piece.set_position(Vector2(square_size / 2, square_size / 2))
	add_child(piece)

func remove_piece() -> PieceView:
	if piece_view != null:
		remove_child(piece_view)
		has_piece = false
		var temp = piece_view
		piece_view = null
		return temp
	return null

func get_piece() -> PieceView:
	return piece_view

func _draw() -> void:
	_draw_square()
