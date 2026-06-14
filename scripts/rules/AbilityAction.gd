class_name AbilityAction

enum AbilityKind { ROYAL_ESCAPE, COMMAND, FORTRESS, SANCTUARY, CHARGE_STRIKE, ADVANCE }

var ability_kind: AbilityKind
var source_piece_id: String
var target_piece_id: String = ""
var target_square: Vector2i = Vector2i(-1, -1)
var base_move = null
var bonus_move = null

func _init(p_kind: AbilityKind, p_source_piece_id: String) -> void:
	ability_kind = p_kind
	source_piece_id = p_source_piece_id
