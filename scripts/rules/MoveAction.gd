class_name MoveAction

var piece_id: String
var from_square: Vector2i
var to_square: Vector2i
var captured_piece_id: String = ""
var is_capture: bool = false
var is_castle: bool = false
var is_en_passant: bool = false
var promotion_type: PieceData.PieceType = PieceData.PieceType.QUEEN
var has_promotion: bool = false

func _init(p_piece_id: String, p_from: Vector2i, p_to: Vector2i) -> void:
	piece_id = p_piece_id
	from_square = p_from
	to_square = p_to

func _to_string() -> String:
	var from_notation = _square_to_notation(from_square)
	var to_notation = _square_to_notation(to_square)
	var notation = "%s%s%s" % [from_notation, "x" if is_capture else "-", to_notation]
	
	if has_promotion:
		var prom_str = "Q"
		match promotion_type:
			PieceData.PieceType.QUEEN:
				prom_str = "Q"
			PieceData.PieceType.ROOK:
				prom_str = "R"
			PieceData.PieceType.BISHOP:
				prom_str = "B"
			PieceData.PieceType.KNIGHT:
				prom_str = "N"
		notation += "=" + prom_str
	
	if is_castle:
		if from_square.x < to_square.x:
			notation = "O-O"
		else:
			notation = "O-O-O"
	
	return notation

func _square_to_notation(square: Vector2i) -> String:
	var file = char(ord('a') + square.x)
	var rank = str(8 - square.y)
	return file + rank
