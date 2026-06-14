class_name BoardState

var pieces_by_id: Dictionary[String, PieceData] = {}
var piece_at: Dictionary[Vector2i, String] = {}
var active_color: PieceData.PieceColor = PieceData.PieceColor.WHITE
var fullmove_number: int = 1
var halfmove_clock: int = 0
var en_passant_square: Vector2i = Vector2i(-1, -1)
var castling_rights: Dictionary = {
	"white_kingside": true,
	"white_queenside": true,
	"black_kingside": true,
	"black_queenside": true
}
var walls: Dictionary[Vector2i, Dictionary] = {}
var sanctuary_by_piece_id: Dictionary[String, Dictionary] = {}
var move_history: Array = []

func add_piece(piece: PieceData) -> void:
	"""Add a piece to the board."""
	pieces_by_id[piece.id] = piece
	piece_at[piece.square] = piece.id

func remove_piece(piece_id: String) -> void:
	"""Remove a piece from the board."""
	if piece_id in pieces_by_id:
		var piece = pieces_by_id[piece_id]
		piece_at.erase(piece.square)
		pieces_by_id.erase(piece_id)
		sanctuary_by_piece_id.erase(piece_id)

func get_piece_at(square: Vector2i) -> PieceData:
	"""Get piece at square, returns null if empty."""
	if square in piece_at:
		return pieces_by_id[piece_at[square]]
	return null

func is_on_board(square: Vector2i) -> bool:
	"""Check if square is within board bounds."""
	return square.x >= 0 and square.x <= 7 and square.y >= 0 and square.y <= 7

func is_empty(square: Vector2i) -> bool:
	"""Check if square is empty."""
	if not is_on_board(square):
		return false
	return square not in piece_at and not is_wall_at(square)

func is_wall_at(square: Vector2i) -> bool:
	return walls.has(square)

func is_blocked(square: Vector2i) -> bool:
	return not is_on_board(square) or square in piece_at or is_wall_at(square)

func is_sanctuary_protected(piece_id: String) -> bool:
	return sanctuary_by_piece_id.has(piece_id)

func add_wall(square: Vector2i, owner: PieceData.PieceColor, source_piece_id: String) -> void:
	walls[square] = {
		"owner": owner,
		"source_piece_id": source_piece_id
	}

func add_sanctuary(piece_id: String, owner: PieceData.PieceColor, source_piece_id: String) -> void:
	sanctuary_by_piece_id[piece_id] = {
		"owner": owner,
		"source_piece_id": source_piece_id
	}

func expire_effects_for_owner(owner: PieceData.PieceColor) -> void:
	var wall_squares_to_remove: Array[Vector2i] = []
	for square in walls:
		if walls[square].get("owner") == owner:
			wall_squares_to_remove.append(square)
	for square in wall_squares_to_remove:
		walls.erase(square)

	var protected_pieces_to_remove: Array[String] = []
	for piece_id in sanctuary_by_piece_id:
		if sanctuary_by_piece_id[piece_id].get("owner") == owner:
			protected_pieces_to_remove.append(piece_id)
	for piece_id in protected_pieces_to_remove:
		sanctuary_by_piece_id.erase(piece_id)

func get_forward_vector(color: PieceData.PieceColor) -> Vector2i:
	"""Get forward direction for color."""
	if color == PieceData.PieceColor.WHITE:
		return Vector2i(0, -1)  # White moves up (toward y=0)
	else:
		return Vector2i(0, 1)  # Black moves down (toward y=7)

func get_pieces_of_color(color: PieceData.PieceColor) -> Array[PieceData]:
	"""Get all pieces of a given color."""
	var result: Array[PieceData] = []
	for piece in pieces_by_id.values():
		if piece.color == color:
			result.append(piece)
	return result

func get_king(color: PieceData.PieceColor) -> PieceData:
	"""Get the king of a given color."""
	for piece in pieces_by_id.values():
		if piece.color == color and piece.type == PieceData.PieceType.KING:
			return piece
	return null

func chebyshev_distance(a: Vector2i, b: Vector2i) -> int:
	"""Calculate Chebyshev distance between two squares."""
	return max(abs(a.x - b.x), abs(a.y - b.y))

func clone() -> BoardState:
	"""Create a deep copy of board state for simulation."""
	var new_state = BoardState.new()
	new_state.active_color = active_color
	new_state.fullmove_number = fullmove_number
	new_state.halfmove_clock = halfmove_clock
	new_state.en_passant_square = en_passant_square
	new_state.walls = walls.duplicate(true)
	new_state.sanctuary_by_piece_id = sanctuary_by_piece_id.duplicate(true)
	
	# Clone castling rights
	for key in castling_rights:
		new_state.castling_rights[key] = castling_rights[key]
	
	# Clone pieces
	for piece_id in pieces_by_id:
		var old_piece = pieces_by_id[piece_id]
		var new_piece = PieceData.new(old_piece.id, old_piece.type, old_piece.color, old_piece.square)
		new_piece.has_moved = old_piece.has_moved
		new_piece.is_promoted = old_piece.is_promoted
		new_piece.original_type = old_piece.original_type
		new_piece.ability_type = old_piece.ability_type
		new_piece.ability_eligible = old_piece.ability_eligible
		new_piece.ability_used = old_piece.ability_used
		new_state.add_piece(new_piece)
	
	return new_state

func initialize_standard_position() -> void:
	"""Initialize the board with standard chess starting position."""
	# Clear any existing pieces
	pieces_by_id.clear()
	piece_at.clear()
	walls.clear()
	sanctuary_by_piece_id.clear()
	move_history.clear()
	
	# White pieces (y=7, rank 1)
	add_piece(PieceData.new("W_ROOK_A1", PieceData.PieceType.ROOK, PieceData.PieceColor.WHITE, Vector2i(0, 7)))
	add_piece(PieceData.new("W_KNIGHT_B1", PieceData.PieceType.KNIGHT, PieceData.PieceColor.WHITE, Vector2i(1, 7)))
	add_piece(PieceData.new("W_BISHOP_C1", PieceData.PieceType.BISHOP, PieceData.PieceColor.WHITE, Vector2i(2, 7)))
	add_piece(PieceData.new("W_QUEEN_1", PieceData.PieceType.QUEEN, PieceData.PieceColor.WHITE, Vector2i(3, 7)))
	add_piece(PieceData.new("W_KING_1", PieceData.PieceType.KING, PieceData.PieceColor.WHITE, Vector2i(4, 7)))
	add_piece(PieceData.new("W_BISHOP_F1", PieceData.PieceType.BISHOP, PieceData.PieceColor.WHITE, Vector2i(5, 7)))
	add_piece(PieceData.new("W_KNIGHT_G1", PieceData.PieceType.KNIGHT, PieceData.PieceColor.WHITE, Vector2i(6, 7)))
	add_piece(PieceData.new("W_ROOK_H1", PieceData.PieceType.ROOK, PieceData.PieceColor.WHITE, Vector2i(7, 7)))
	
	# White pawns (y=6, rank 2)
	for x in range(8):
		add_piece(PieceData.new("W_PAWN_%d" % x, PieceData.PieceType.PAWN, PieceData.PieceColor.WHITE, Vector2i(x, 6)))
	
	# Black pawns (y=1, rank 7)
	for x in range(8):
		add_piece(PieceData.new("B_PAWN_%d" % x, PieceData.PieceType.PAWN, PieceData.PieceColor.BLACK, Vector2i(x, 1)))
	
	# Black pieces (y=0, rank 8)
	add_piece(PieceData.new("B_ROOK_A8", PieceData.PieceType.ROOK, PieceData.PieceColor.BLACK, Vector2i(0, 0)))
	add_piece(PieceData.new("B_KNIGHT_B8", PieceData.PieceType.KNIGHT, PieceData.PieceColor.BLACK, Vector2i(1, 0)))
	add_piece(PieceData.new("B_BISHOP_C8", PieceData.PieceType.BISHOP, PieceData.PieceColor.BLACK, Vector2i(2, 0)))
	add_piece(PieceData.new("B_QUEEN_1", PieceData.PieceType.QUEEN, PieceData.PieceColor.BLACK, Vector2i(3, 0)))
	add_piece(PieceData.new("B_KING_1", PieceData.PieceType.KING, PieceData.PieceColor.BLACK, Vector2i(4, 0)))
	add_piece(PieceData.new("B_BISHOP_F8", PieceData.PieceType.BISHOP, PieceData.PieceColor.BLACK, Vector2i(5, 0)))
	add_piece(PieceData.new("B_KNIGHT_G8", PieceData.PieceType.KNIGHT, PieceData.PieceColor.BLACK, Vector2i(6, 0)))
	add_piece(PieceData.new("B_ROOK_H8", PieceData.PieceType.ROOK, PieceData.PieceColor.BLACK, Vector2i(7, 0)))
	
	# Reset game state
	active_color = PieceData.PieceColor.WHITE
	fullmove_number = 1
	halfmove_clock = 0
	en_passant_square = Vector2i(-1, -1)
	castling_rights = {
		"white_kingside": true,
		"white_queenside": true,
		"black_kingside": true,
		"black_queenside": true
	}
