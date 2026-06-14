class_name MoveGenerator

static func get_all_pseudo_legal_moves(board: BoardState) -> Array[MoveAction]:
	"""Get all movement-legal moves for the active player."""
	var moves: Array[MoveAction] = []
	var pieces = board.get_pieces_of_color(board.active_color)
	
	for piece in pieces:
		moves.append_array(get_pseudo_legal_moves(piece, board))
	
	return moves

static func get_all_legal_normal_moves(color: PieceData.PieceColor, board: BoardState) -> Array[MoveAction]:
	"""Get all normal moves for a color. This no-check variant uses movement legality."""
	var moves: Array[MoveAction] = []
	for piece in board.get_pieces_of_color(color):
		moves.append_array(get_pseudo_legal_moves(piece, board))
	return moves

static func get_pseudo_legal_moves(piece: PieceData, board: BoardState) -> Array[MoveAction]:
	"""Get movement-legal moves for a piece. This variant ignores check."""
	var moves: Array[MoveAction] = []
	
	match piece.type:
		PieceData.PieceType.PAWN:
			moves = get_pawn_moves(piece, board)
		PieceData.PieceType.KNIGHT:
			moves = get_knight_moves(piece, board)
		PieceData.PieceType.BISHOP:
			moves = get_bishop_moves(piece, board)
		PieceData.PieceType.ROOK:
			moves = get_rook_moves(piece, board)
		PieceData.PieceType.QUEEN:
			moves = get_queen_moves(piece, board)
		PieceData.PieceType.KING:
			moves = get_king_moves(piece, board)
	
	return moves

static func get_pawn_moves(piece: PieceData, board: BoardState) -> Array[MoveAction]:
	"""Generate movement-legal pawn moves."""
	var moves: Array[MoveAction] = []
	var forward = board.get_forward_vector(piece.color)
	
	# One square forward
	var one_forward = piece.square + forward
	if board.is_on_board(one_forward) and board.is_empty(one_forward):
		var one_step_move = MoveAction.new(piece.id, piece.square, one_forward)
		_check_pawn_promotion(one_step_move, piece, board)
		moves.append(one_step_move)
		
		# Two squares forward from starting position
		var start_rank = 6 if piece.color == PieceData.PieceColor.WHITE else 1
		if piece.square.y == start_rank:
			var two_forward = one_forward + forward
			if board.is_on_board(two_forward) and board.is_empty(two_forward):
				var two_step_move = MoveAction.new(piece.id, piece.square, two_forward)
				moves.append(two_step_move)
	
	# Captures diagonally
	for dx in [-1, 1]:
		var capture_square = piece.square + Vector2i(dx, forward.y)
		if board.is_on_board(capture_square):
			var target = board.get_piece_at(capture_square)
			if target != null and target.color != piece.color and not board.is_sanctuary_protected(target.id):
				var capture_move = MoveAction.new(piece.id, piece.square, capture_square)
				capture_move.is_capture = true
				capture_move.captured_piece_id = target.id
				_check_pawn_promotion(capture_move, piece, board)
				moves.append(capture_move)
	
	# En passant
	if board.is_on_board(board.en_passant_square):
		for ep_dx in [-1, 1]:
			var target_square = piece.square + Vector2i(ep_dx, forward.y)
			var captured_square = piece.square + Vector2i(ep_dx, 0)
			var captured = board.get_piece_at(captured_square)
			if target_square == board.en_passant_square and captured != null:
				if captured.color != piece.color and captured.type == PieceData.PieceType.PAWN:
					if not board.is_sanctuary_protected(captured.id) and not board.is_wall_at(target_square):
						var en_passant_move = MoveAction.new(piece.id, piece.square, target_square)
						en_passant_move.is_capture = true
						en_passant_move.is_en_passant = true
						en_passant_move.captured_piece_id = captured.id
						moves.append(en_passant_move)
	
	return moves

static func get_knight_moves(piece: PieceData, board: BoardState) -> Array[MoveAction]:
	"""Generate movement-legal knight moves."""
	var moves: Array[MoveAction] = []
	var knight_offsets = [
		Vector2i(-2, -1), Vector2i(-2, 1), Vector2i(-1, -2), Vector2i(-1, 2),
		Vector2i(1, -2), Vector2i(1, 2), Vector2i(2, -1), Vector2i(2, 1)
	]
	
	for offset in knight_offsets:
		var target = piece.square + offset
		if board.is_on_board(target) and not board.is_wall_at(target):
			var occupant = board.get_piece_at(target)
			if occupant == null:
				moves.append(MoveAction.new(piece.id, piece.square, target))
			elif occupant.color != piece.color and not board.is_sanctuary_protected(occupant.id):
				var knight_capture_move = MoveAction.new(piece.id, piece.square, target)
				knight_capture_move.is_capture = true
				knight_capture_move.captured_piece_id = occupant.id
				moves.append(knight_capture_move)
	
	return moves

static func get_bishop_moves(piece: PieceData, board: BoardState) -> Array[MoveAction]:
	"""Generate movement-legal bishop moves."""
	var directions = [
		Vector2i(-1, -1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(1, 1)
	]
	return get_sliding_moves(piece, board, directions)

static func get_rook_moves(piece: PieceData, board: BoardState) -> Array[MoveAction]:
	"""Generate movement-legal rook moves."""
	var directions = [
		Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)
	]
	return get_sliding_moves(piece, board, directions)

static func get_queen_moves(piece: PieceData, board: BoardState) -> Array[MoveAction]:
	"""Generate movement-legal queen moves."""
	var directions = [
		Vector2i(-1, -1), Vector2i(-1, 0), Vector2i(-1, 1),
		Vector2i(0, -1), Vector2i(0, 1),
		Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1)
	]
	return get_sliding_moves(piece, board, directions)

static func get_sliding_moves(piece: PieceData, board: BoardState, directions: Array) -> Array[MoveAction]:
	"""Generate movement-legal moves for sliding pieces."""
	var moves: Array[MoveAction] = []
	
	for direction in directions:
		var current = piece.square + direction
		while board.is_on_board(current) and not board.is_wall_at(current):
			var occupant = board.get_piece_at(current)
			if occupant == null:
				moves.append(MoveAction.new(piece.id, piece.square, current))
			else:
				if occupant.color != piece.color and not board.is_sanctuary_protected(occupant.id):
					var sliding_capture_move = MoveAction.new(piece.id, piece.square, current)
					sliding_capture_move.is_capture = true
					sliding_capture_move.captured_piece_id = occupant.id
					moves.append(sliding_capture_move)
				break  # Stop sliding, occupied square
			
			current += direction
	
	return moves

static func get_king_moves(piece: PieceData, board: BoardState) -> Array[MoveAction]:
	"""Generate movement-legal king moves including no-check castling."""
	var moves: Array[MoveAction] = []
	
	# Regular king moves
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			if dx == 0 and dy == 0:
				continue
			var target = piece.square + Vector2i(dx, dy)
			if board.is_on_board(target) and not board.is_wall_at(target):
				var occupant = board.get_piece_at(target)
				if occupant == null:
					moves.append(MoveAction.new(piece.id, piece.square, target))
				elif occupant.color != piece.color and not board.is_sanctuary_protected(occupant.id):
					var king_capture_move = MoveAction.new(piece.id, piece.square, target)
					king_capture_move.is_capture = true
					king_capture_move.captured_piece_id = occupant.id
					moves.append(king_capture_move)
	
	# Castling
	if not piece.has_moved:
		var rank = piece.square.y
		var kingside_key = "white_kingside" if piece.color == PieceData.PieceColor.WHITE else "black_kingside"
		var queenside_key = "white_queenside" if piece.color == PieceData.PieceColor.WHITE else "black_queenside"
		
		# Kingside castling
		if board.castling_rights.get(kingside_key, false):
			var kingside_rook_square = Vector2i(7, rank)
			var kingside_rook = board.get_piece_at(kingside_rook_square)
			if kingside_rook != null and kingside_rook.color == piece.color and kingside_rook.type == PieceData.PieceType.ROOK and not kingside_rook.has_moved:
				# Check if squares between are empty
				if board.is_empty(Vector2i(5, rank)) and board.is_empty(Vector2i(6, rank)):
					var kingside_castle_move = MoveAction.new(piece.id, piece.square, Vector2i(6, rank))
					kingside_castle_move.is_castle = true
					moves.append(kingside_castle_move)
		
		# Queenside castling
		if board.castling_rights.get(queenside_key, false):
			var queenside_rook_square = Vector2i(0, rank)
			var queenside_rook = board.get_piece_at(queenside_rook_square)
			if queenside_rook != null and queenside_rook.color == piece.color and queenside_rook.type == PieceData.PieceType.ROOK and not queenside_rook.has_moved:
				# Check if squares between are empty
				if board.is_empty(Vector2i(1, rank)) and board.is_empty(Vector2i(2, rank)) and board.is_empty(Vector2i(3, rank)):
					var queenside_castle_move = MoveAction.new(piece.id, piece.square, Vector2i(2, rank))
					queenside_castle_move.is_castle = true
					moves.append(queenside_castle_move)
	
	return moves

static func _check_pawn_promotion(move: MoveAction, piece: PieceData, board: BoardState) -> void:
	"""Check if a pawn move results in promotion."""
	var final_rank = 0 if piece.color == PieceData.PieceColor.WHITE else 7
	if move.to_square.y == final_rank:
		move.has_promotion = true

static func apply_move(move: MoveAction, board: BoardState, switch_turn: bool = true) -> void:
	"""Apply a move to the board state."""
	var piece = board.pieces_by_id[move.piece_id]
	var moving_piece_was_pawn = piece.type == PieceData.PieceType.PAWN
	var captured_piece = null
	if move.is_capture and move.captured_piece_id != "":
		captured_piece = board.pieces_by_id.get(move.captured_piece_id)
	
	# Remove captured piece
	if captured_piece != null:
		board.remove_piece(move.captured_piece_id)
	
	# Handle castling
	if move.is_castle:
		var rank = piece.square.y
		if move.to_square.x > piece.square.x:  # Kingside
			var kingside_rook = board.get_piece_at(Vector2i(7, rank))
			if kingside_rook != null:
				board.piece_at.erase(kingside_rook.square)
				kingside_rook.square = Vector2i(5, rank)
				board.piece_at[kingside_rook.square] = kingside_rook.id
				kingside_rook.has_moved = true
		else:  # Queenside
			var queenside_rook = board.get_piece_at(Vector2i(0, rank))
			if queenside_rook != null:
				board.piece_at.erase(queenside_rook.square)
				queenside_rook.square = Vector2i(3, rank)
				board.piece_at[queenside_rook.square] = queenside_rook.id
				queenside_rook.has_moved = true
	
	# Move piece
	board.piece_at.erase(piece.square)
	piece.square = move.to_square
	board.piece_at[piece.square] = piece.id
	piece.has_moved = true
	
	# Handle promotion
	if move.has_promotion:
		piece.promote_to(move.promotion_type)
	
	_update_castling_rights_after_move(move, piece, captured_piece, board)
	board.move_history.append(move)
	
	# Update en passant square
	board.en_passant_square = Vector2i(-1, -1)
	
	if moving_piece_was_pawn and abs(move.to_square.y - move.from_square.y) == 2:
		board.en_passant_square = Vector2i(
			move.from_square.x,
			int((move.from_square.y + move.to_square.y) / 2)
		)
	
	# Update halfmove clock
	if move.is_capture or moving_piece_was_pawn:
		board.halfmove_clock = 0
	else:
		board.halfmove_clock += 1
	
	if switch_turn:
		_switch_turn(board)

static func _switch_turn(board: BoardState) -> void:
	if board.active_color == PieceData.PieceColor.WHITE:
		board.active_color = PieceData.PieceColor.BLACK
	else:
		board.active_color = PieceData.PieceColor.WHITE
		board.fullmove_number += 1
	board.expire_effects_for_owner(board.active_color)

static func _update_castling_rights_after_move(move: MoveAction, piece: PieceData, captured_piece, board: BoardState) -> void:
	if piece.type == PieceData.PieceType.KING:
		if piece.color == PieceData.PieceColor.WHITE:
			board.castling_rights["white_kingside"] = false
			board.castling_rights["white_queenside"] = false
		else:
			board.castling_rights["black_kingside"] = false
			board.castling_rights["black_queenside"] = false

	if piece.type == PieceData.PieceType.ROOK:
		_disable_rook_castling_right(move.from_square, piece.color, board)

	if captured_piece != null and captured_piece.type == PieceData.PieceType.ROOK:
		_disable_rook_castling_right(captured_piece.square, captured_piece.color, board)

static func _disable_rook_castling_right(square: Vector2i, color: PieceData.PieceColor, board: BoardState) -> void:
	if color == PieceData.PieceColor.WHITE:
		if square == Vector2i(0, 7):
			board.castling_rights["white_queenside"] = false
		elif square == Vector2i(7, 7):
			board.castling_rights["white_kingside"] = false
	else:
		if square == Vector2i(0, 0):
			board.castling_rights["black_queenside"] = false
		elif square == Vector2i(7, 0):
			board.castling_rights["black_kingside"] = false
