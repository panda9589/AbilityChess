class_name PieceData

enum PieceColor { WHITE, BLACK }
enum PieceType { KING, QUEEN, ROOK, BISHOP, KNIGHT, PAWN }
enum AbilityType { ROYAL_ESCAPE, COMMAND, FORTRESS, SANCTUARY, CHARGE_STRIKE, ADVANCE, NONE }

var id: String
var type: PieceType
var color: PieceColor
var square: Vector2i
var has_moved: bool = false
var is_promoted: bool = false
var original_type: PieceType
var ability_type: AbilityType
var ability_eligible: bool = true
var ability_used: bool = false

func _init(p_id: String, p_type: PieceType, p_color: PieceColor, p_square: Vector2i) -> void:
	id = p_id
	type = p_type
	original_type = p_type
	color = p_color
	square = p_square
	
	# Set initial ability based on piece type
	match p_type:
		PieceType.KING:
			ability_type = AbilityType.ROYAL_ESCAPE
		PieceType.QUEEN:
			ability_type = AbilityType.COMMAND
		PieceType.ROOK:
			ability_type = AbilityType.FORTRESS
		PieceType.BISHOP:
			ability_type = AbilityType.SANCTUARY
		PieceType.KNIGHT:
			ability_type = AbilityType.CHARGE_STRIKE
		PieceType.PAWN:
			ability_type = AbilityType.ADVANCE
		_:
			ability_type = AbilityType.NONE

func promote_to(new_type: PieceType) -> void:
	"""Promote pawn to new piece type. Promoted pieces have no ability."""
	is_promoted = true
	type = new_type
	ability_type = AbilityType.NONE
	ability_eligible = false
	ability_used = true

func has_available_ability() -> bool:
	return ability_eligible and ability_type != AbilityType.NONE and not ability_used

func mark_ability_used() -> void:
	if has_available_ability():
		ability_used = true

func get_ability_name() -> String:
	return "Ability" if ability_type != AbilityType.NONE else "No Ability"

func get_ability_status_text() -> String:
	if is_promoted:
		return "Promoted piece: no ability."
	if ability_type == AbilityType.NONE or not ability_eligible:
		return "No ability."
	if ability_used:
		return "Ability used."
	return "Ability available."

func get_color_name() -> String:
	return "White" if color == PieceColor.WHITE else "Black"

func get_type_name() -> String:
	match type:
		PieceType.KING:
			return "King"
		PieceType.QUEEN:
			return "Queen"
		PieceType.ROOK:
			return "Rook"
		PieceType.BISHOP:
			return "Bishop"
		PieceType.KNIGHT:
			return "Knight"
		PieceType.PAWN:
			return "Pawn"
		_:
			return "Unknown"
