class_name GameManager
extends Node

var board: BoardState
var selected_piece: PieceData = null
var legal_moves: Array[MoveAction] = []
var command_target_piece_id: String = ""
var command_moves: Array[MoveAction] = []
var pawn_advance_moves: Array[MoveAction] = []
var queen_ability_moves: Array[MoveAction] = []
var pending_queen_ability_piece_id: String = ""
var pending_knight_ability_piece_id: String = ""
var pending_knight_ability_target_id: String = ""
var pending_knight_ability_target_square: Vector2i = Vector2i(-1, -1)
var is_game_over: bool = false
var winner_color: int = -1

func _init() -> void:
	board = BoardState.new()
	board.initialize_standard_position()

func select_piece(square: Vector2i) -> bool:
	"""Select a piece and generate legal moves."""
	if is_game_over:
		selected_piece = null
		legal_moves = []
		command_target_piece_id = ""
		command_moves = []
		pawn_advance_moves = []
		queen_ability_moves = []
		pending_queen_ability_piece_id = ""
		_clear_pending_post_move_ability()
		return false

	var piece = board.get_piece_at(square)
	
	if piece == null or piece.color != board.active_color:
		selected_piece = null
		legal_moves = []
		command_target_piece_id = ""
		command_moves = []
		pawn_advance_moves = []
		queen_ability_moves = []
		pending_queen_ability_piece_id = ""
		_clear_pending_post_move_ability()
		return false
	
	selected_piece = piece
	legal_moves = _get_legal_moves_for_piece(piece)
	command_target_piece_id = ""
	command_moves = []
	pawn_advance_moves = []
	queen_ability_moves = []
	pending_queen_ability_piece_id = ""
	_clear_pending_post_move_ability()
	return true

func _get_legal_moves_for_piece(piece: PieceData) -> Array[MoveAction]:
	"""Get movement-legal moves for a piece. This variant does not filter by check."""
	return MoveGenerator.get_pseudo_legal_moves(piece, board)

func get_all_legal_actions(color: PieceData.PieceColor) -> Array[Dictionary]:
	"""Get normal moves and available ability actions for a color. This never filters by check."""
	var actions: Array[Dictionary] = []
	if is_game_over:
		return actions

	for piece in board.get_pieces_of_color(color):
		for move in MoveGenerator.get_pseudo_legal_moves(piece, board):
			actions.append({
				"kind": "normal_move",
				"piece_id": piece.id,
				"move": move
			})
		actions.append_array(_get_ability_action_descriptions(piece))
	return actions

func player_has_legal_action(color: PieceData.PieceColor) -> bool:
	return get_all_legal_actions(color).size() > 0

func can_selected_piece_use_ability() -> bool:
	if selected_piece == null or is_game_over:
		return false
	if not selected_piece.has_available_ability():
		return false
	if selected_piece.ability_type == PieceData.AbilityType.CHARGE_STRIKE:
		return false
	return true

func selected_piece_has_ability_targets() -> bool:
	if selected_piece != null and selected_piece.ability_type == PieceData.AbilityType.COMMAND:
		return get_queen_ability_move_squares().size() > 0
	return get_ability_target_squares().size() > 0

func mark_selected_ability_used() -> bool:
	if not can_selected_piece_use_ability():
		return false
	selected_piece.mark_ability_used()
	return true

func get_ability_target_squares() -> Array[Vector2i]:
	var targets: Array[Vector2i] = []
	if not can_selected_piece_use_ability():
		return targets

	match selected_piece.ability_type:
		PieceData.AbilityType.ROYAL_ESCAPE:
			targets = _get_royal_escape_target_squares(selected_piece)
		PieceData.AbilityType.COMMAND:
			targets = _get_command_target_squares(selected_piece)
		PieceData.AbilityType.FORTRESS:
			targets = _get_fortress_target_squares(selected_piece)
		PieceData.AbilityType.SANCTUARY:
			targets = _get_sanctuary_target_squares(selected_piece)
		PieceData.AbilityType.ADVANCE:
			targets = _get_pawn_advance_target_squares(selected_piece)
	return targets

func use_selected_ability_on_square(square: Vector2i) -> bool:
	if not can_selected_piece_use_ability():
		return false

	match selected_piece.ability_type:
		PieceData.AbilityType.ROYAL_ESCAPE:
			return _use_royal_escape(square)
		PieceData.AbilityType.FORTRESS:
			return _use_fortress(square)
		PieceData.AbilityType.SANCTUARY:
			return _use_sanctuary(square)
		PieceData.AbilityType.ADVANCE:
			return _use_pawn_advance(square)
	return false

func get_queen_ability_move_squares() -> Array[Vector2i]:
	var destinations: Array[Vector2i] = []
	if not can_selected_piece_use_ability() or selected_piece.ability_type != PieceData.AbilityType.COMMAND:
		return destinations
	queen_ability_moves = _get_queen_ability_moves(selected_piece)
	for queen_move in queen_ability_moves:
		destinations.append(queen_move.to_square)
	return destinations

func start_queen_ability_move(square: Vector2i) -> bool:
	if not can_selected_piece_use_ability() or selected_piece.ability_type != PieceData.AbilityType.COMMAND:
		return false
	var queen_move = _get_queen_ability_move_to(square)
	if queen_move == null:
		return false

	var queen_piece = selected_piece
	var captured_piece = board.pieces_by_id.get(queen_move.captured_piece_id) if queen_move.captured_piece_id != "" else null
	var captured_king = captured_piece != null and captured_piece.type == PieceData.PieceType.KING
	MoveGenerator.apply_move(queen_move, board, false)
	board.move_history.append("Ability queen move: %s to %s" % [queen_piece.id, queen_move.to_square])
	selected_piece = board.pieces_by_id.get(queen_piece.id)
	legal_moves = []
	pending_queen_ability_piece_id = queen_piece.id
	queen_ability_moves = []

	if captured_king:
		is_game_over = true
		winner_color = queen_piece.color
		selected_piece.mark_ability_used()
		pending_queen_ability_piece_id = ""
	return true

func begin_command_for_target(square: Vector2i) -> bool:
	if not can_selected_piece_use_ability() or selected_piece.ability_type != PieceData.AbilityType.COMMAND:
		return false
	if pending_queen_ability_piece_id == "" or selected_piece.id != pending_queen_ability_piece_id:
		return false
	var target_piece = board.get_piece_at(square)
	if target_piece == null:
		return false
	if not _get_command_target_squares(selected_piece).has(square):
		return false

	command_target_piece_id = target_piece.id
	command_moves = _get_commanded_moves(target_piece)
	return command_moves.size() > 0

func get_command_destination_squares() -> Array[Vector2i]:
	var destinations: Array[Vector2i] = []
	for move in command_moves:
		destinations.append(move.to_square)
	return destinations

func get_command_move_to(square: Vector2i):
	for move in command_moves:
		if move.to_square == square:
			return move
	return null

func finish_command(move: MoveAction) -> bool:
	if not can_selected_piece_use_ability() or selected_piece.ability_type != PieceData.AbilityType.COMMAND:
		return false
	if pending_queen_ability_piece_id == "" or selected_piece.id != pending_queen_ability_piece_id or command_target_piece_id == "" or move == null:
		return false
	var matched_move = get_command_move_to(move.to_square)
	if matched_move == null:
		return false
	if matched_move.has_promotion:
		matched_move.promotion_type = move.promotion_type

	var commanded_piece = board.pieces_by_id.get(matched_move.piece_id)
	var captured_piece = board.pieces_by_id.get(matched_move.captured_piece_id) if matched_move.captured_piece_id != "" else null
	var captured_king = captured_piece != null and captured_piece.type == PieceData.PieceType.KING
	selected_piece.mark_ability_used()
	MoveGenerator.apply_move(matched_move, board)
	if captured_king:
		is_game_over = true
		winner_color = commanded_piece.color
	selected_piece = null
	legal_moves = []
	command_target_piece_id = ""
	command_moves = []
	pawn_advance_moves = []
	queen_ability_moves = []
	pending_queen_ability_piece_id = ""
	return true

func make_move(move: MoveAction) -> bool:
	"""Execute a move if it's legal."""
	if is_game_over or has_pending_post_move_ability() or has_pending_queen_ability():
		return false

	# Verify move is in legal moves
	var matched_move: MoveAction = null
	for legal_move in legal_moves:
		if legal_move.piece_id == move.piece_id and legal_move.from_square == move.from_square and legal_move.to_square == move.to_square:
			matched_move = legal_move
			break
	
	if matched_move == null:
		return false
	if matched_move.has_promotion:
		matched_move.promotion_type = move.promotion_type
	
	var moving_piece = board.pieces_by_id.get(matched_move.piece_id)
	var captured_piece = board.pieces_by_id.get(matched_move.captured_piece_id) if matched_move.captured_piece_id != "" else null
	var captured_king = captured_piece != null and captured_piece.type == PieceData.PieceType.KING

	if moving_piece != null and _should_pause_for_post_move_ability(moving_piece, matched_move, captured_king):
		MoveGenerator.apply_move(matched_move, board, false)
		_setup_pending_post_move_ability(moving_piece)
	else:
		MoveGenerator.apply_move(matched_move, board)
	if captured_king:
		is_game_over = true
		winner_color = moving_piece.color

	selected_piece = null
	legal_moves = []
	command_target_piece_id = ""
	command_moves = []
	pawn_advance_moves = []
	queen_ability_moves = []
	pending_queen_ability_piece_id = ""
	return true

func has_pending_post_move_ability() -> bool:
	return pending_knight_ability_piece_id != ""

func get_pending_post_move_ability_piece() -> PieceData:
	if pending_knight_ability_piece_id == "":
		return null
	return board.pieces_by_id.get(pending_knight_ability_piece_id)

func has_pending_queen_ability() -> bool:
	return pending_queen_ability_piece_id != ""

func accept_pending_post_move_ability() -> bool:
	if not has_pending_post_move_ability():
		return false
	var piece = board.pieces_by_id.get(pending_knight_ability_piece_id)
	var target = board.pieces_by_id.get(pending_knight_ability_target_id)
	if piece == null or target == null:
		decline_pending_post_move_ability()
		return false

	var captured_king = target.type == PieceData.PieceType.KING
	board.remove_piece(target.id)
	board.piece_at.erase(piece.square)
	piece.square = pending_knight_ability_target_square
	board.piece_at[piece.square] = piece.id
	piece.mark_ability_used()
	board.move_history.append("Ability: %s to %s" % [piece.id, piece.square])
	_clear_pending_post_move_ability()

	if captured_king:
		is_game_over = true
		winner_color = piece.color
		return true

	_end_turn_after_ability()
	return true

func decline_pending_post_move_ability() -> void:
	if not has_pending_post_move_ability():
		return
	_clear_pending_post_move_ability()
	_end_turn_after_ability()

func _get_royal_escape_target_squares(piece: PieceData) -> Array[Vector2i]:
	var targets: Array[Vector2i] = []
	var nearest_distance = 99
	for ally in board.get_pieces_of_color(piece.color):
		if ally.id == piece.id or ally.type == PieceData.PieceType.KING:
			continue
		if board.is_wall_at(ally.square):
			continue
		var distance = board.chebyshev_distance(piece.square, ally.square)
		if distance < nearest_distance:
			nearest_distance = distance
			targets.clear()
			targets.append(ally.square)
		elif distance == nearest_distance:
			targets.append(ally.square)
	return targets

func _get_command_target_squares(piece: PieceData) -> Array[Vector2i]:
	return _get_command_target_squares_on_board(piece, board)

func _get_command_target_squares_on_board(piece: PieceData, check_board: BoardState) -> Array[Vector2i]:
	var targets: Array[Vector2i] = []
	for ally in check_board.get_pieces_of_color(piece.color):
		if ally.id == piece.id:
			continue
		if check_board.chebyshev_distance(piece.square, ally.square) <= 2:
			if _get_commanded_moves_on_board(ally, check_board).size() > 0:
				targets.append(ally.square)
	return targets

func _get_queen_ability_moves(piece: PieceData) -> Array[MoveAction]:
	var result: Array[MoveAction] = []
	for queen_move in MoveGenerator.get_pseudo_legal_moves(piece, board):
		var simulated = board.clone()
		var captured_piece = simulated.pieces_by_id.get(queen_move.captured_piece_id) if queen_move.captured_piece_id != "" else null
		var captured_king = captured_piece != null and captured_piece.type == PieceData.PieceType.KING
		MoveGenerator.apply_move(queen_move, simulated, false)
		var simulated_queen = simulated.pieces_by_id.get(piece.id)
		if captured_king:
			result.append(queen_move)
		elif simulated_queen != null and _get_command_target_squares_on_board(simulated_queen, simulated).size() > 0:
			result.append(queen_move)
	return result

func _get_queen_ability_move_to(square: Vector2i):
	queen_ability_moves = _get_queen_ability_moves(selected_piece)
	for queen_move in queen_ability_moves:
		if queen_move.to_square == square:
			return queen_move
	return null

func _get_fortress_target_squares(piece: PieceData) -> Array[Vector2i]:
	var targets: Array[Vector2i] = []
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			if dx == 0 and dy == 0:
				continue
			var square = piece.square + Vector2i(dx, dy)
			if board.is_on_board(square) and board.is_empty(square):
				targets.append(square)
	return targets

func _get_sanctuary_target_squares(piece: PieceData) -> Array[Vector2i]:
	var targets: Array[Vector2i] = []
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			if dx == 0 and dy == 0:
				continue
			var square = piece.square + Vector2i(dx, dy)
			var target_piece = board.get_piece_at(square)
			if target_piece != null and target_piece.color == piece.color:
				if target_piece.type != PieceData.PieceType.KING and not board.is_sanctuary_protected(target_piece.id):
					targets.append(square)
	return targets

func _get_pawn_advance_target_squares(piece: PieceData) -> Array[Vector2i]:
	var targets: Array[Vector2i] = []
	pawn_advance_moves = _get_pawn_advance_moves(piece)
	for advance_move in pawn_advance_moves:
		targets.append(advance_move.to_square)
	return targets

func _get_pawn_advance_moves(piece: PieceData) -> Array[MoveAction]:
	var result: Array[MoveAction] = []
	if piece.type != PieceData.PieceType.PAWN or not piece.has_available_ability():
		return result

	var forward = board.get_forward_vector(piece.color)
	for base_move in MoveGenerator.get_pawn_moves(piece, board):
		if base_move.has_promotion:
			continue
		var final_square = base_move.to_square + forward
		if not board.is_on_board(final_square):
			continue
		if not _is_square_empty_after_base_pawn_move(final_square, base_move):
			continue
		var advance_move = MoveAction.new(piece.id, piece.square, final_square)
		advance_move.is_capture = base_move.is_capture
		advance_move.is_en_passant = base_move.is_en_passant
		advance_move.captured_piece_id = base_move.captured_piece_id
		advance_move.has_promotion = _is_promotion_square(piece, final_square)
		result.append(advance_move)
	return result

func _is_square_empty_after_base_pawn_move(square: Vector2i, base_move: MoveAction) -> bool:
	if board.is_wall_at(square):
		return false
	var occupant = board.get_piece_at(square)
	if occupant == null:
		return true
	if occupant.id == base_move.piece_id:
		return true
	if base_move.is_capture and occupant.id == base_move.captured_piece_id:
		return true
	return false

func _is_promotion_square(piece: PieceData, square: Vector2i) -> bool:
	var final_rank = 0 if piece.color == PieceData.PieceColor.WHITE else 7
	return square.y == final_rank

func _get_commanded_moves(piece: PieceData) -> Array[MoveAction]:
	return _get_commanded_moves_on_board(piece, board)

func _get_commanded_moves_on_board(piece: PieceData, check_board: BoardState) -> Array[MoveAction]:
	var result: Array[MoveAction] = []
	for move in MoveGenerator.get_pseudo_legal_moves(piece, check_board):
		if not move.is_castle:
			result.append(move)
	return result

func _should_pause_for_post_move_ability(piece: PieceData, move: MoveAction, captured_king: bool) -> bool:
	if captured_king:
		return false
	if piece.type != PieceData.PieceType.KNIGHT:
		return false
	if not piece.has_available_ability():
		return false
	return _get_post_move_ability_target_from_square(piece, move.to_square) != null

func _setup_pending_post_move_ability(piece: PieceData) -> void:
	var target = _get_post_move_ability_target(piece)
	if target == null:
		return
	pending_knight_ability_piece_id = piece.id
	pending_knight_ability_target_id = target.id
	pending_knight_ability_target_square = target.square

func _get_post_move_ability_target(piece: PieceData):
	return _get_post_move_ability_target_from_square(piece, piece.square)

func _get_post_move_ability_target_from_square(piece: PieceData, square: Vector2i):
	return _get_post_move_ability_target_from_square_on_board(piece, square, board)

func _get_post_move_ability_target_from_square_on_board(piece: PieceData, square: Vector2i, check_board: BoardState):
	var front_square = square + check_board.get_forward_vector(piece.color)
	if not check_board.is_on_board(front_square):
		return null
	if check_board.is_wall_at(front_square):
		return null
	var target = check_board.get_piece_at(front_square)
	if target == null:
		return null
	if target.color == piece.color:
		return null
	if check_board.is_sanctuary_protected(target.id):
		return null
	return target

func _clear_pending_post_move_ability() -> void:
	pending_knight_ability_piece_id = ""
	pending_knight_ability_target_id = ""
	pending_knight_ability_target_square = Vector2i(-1, -1)

func _use_royal_escape(square: Vector2i) -> bool:
	if not _get_royal_escape_target_squares(selected_piece).has(square):
		return false
	var target_piece = board.get_piece_at(square)
	if target_piece == null:
		return false
	var king_old_square = selected_piece.square
	board.piece_at.erase(selected_piece.square)
	board.piece_at.erase(target_piece.square)
	selected_piece.square = target_piece.square
	target_piece.square = king_old_square
	board.piece_at[selected_piece.square] = selected_piece.id
	board.piece_at[target_piece.square] = target_piece.id
	selected_piece.mark_ability_used()
	board.move_history.append("Ability: %s with %s" % [selected_piece.id, target_piece.id])
	_end_turn_after_ability()
	return true

func _use_fortress(square: Vector2i) -> bool:
	if not _get_fortress_target_squares(selected_piece).has(square):
		return false
	board.add_wall(square, selected_piece.color, selected_piece.id)
	selected_piece.mark_ability_used()
	board.move_history.append("Ability: %s on %s" % [selected_piece.id, square])
	_end_turn_after_ability()
	return true

func _use_sanctuary(square: Vector2i) -> bool:
	if not _get_sanctuary_target_squares(selected_piece).has(square):
		return false
	var target_piece = board.get_piece_at(square)
	if target_piece == null:
		return false
	board.add_sanctuary(target_piece.id, selected_piece.color, selected_piece.id)
	selected_piece.mark_ability_used()
	board.move_history.append("Ability: %s protects %s" % [selected_piece.id, target_piece.id])
	_end_turn_after_ability()
	return true

func _use_pawn_advance(square: Vector2i) -> bool:
	var advance_move = _get_pawn_advance_move_to(square)
	if advance_move == null:
		return false
	if advance_move.has_promotion:
		return false
	_apply_pawn_advance(advance_move)
	return true

func get_pawn_advance_move_to(square: Vector2i):
	return _get_pawn_advance_move_to(square)

func finish_pawn_advance(move: MoveAction) -> bool:
	if not can_selected_piece_use_ability() or selected_piece.type != PieceData.PieceType.PAWN:
		return false
	var advance_move = _get_pawn_advance_move_to(move.to_square)
	if advance_move == null:
		return false
	if advance_move.has_promotion:
		advance_move.promotion_type = move.promotion_type
	_apply_pawn_advance(advance_move)
	return true

func _get_pawn_advance_move_to(square: Vector2i):
	pawn_advance_moves = _get_pawn_advance_moves(selected_piece)
	for advance_move in pawn_advance_moves:
		if advance_move.to_square == square:
			return advance_move
	return null

func _apply_pawn_advance(advance_move: MoveAction) -> void:
	var piece = board.pieces_by_id.get(advance_move.piece_id)
	if piece == null:
		return
	var captured_piece = board.pieces_by_id.get(advance_move.captured_piece_id) if advance_move.captured_piece_id != "" else null
	var captured_king = captured_piece != null and captured_piece.type == PieceData.PieceType.KING
	if captured_piece != null:
		board.remove_piece(captured_piece.id)
	board.piece_at.erase(piece.square)
	piece.square = advance_move.to_square
	board.piece_at[piece.square] = piece.id
	piece.has_moved = true
	piece.mark_ability_used()
	if advance_move.has_promotion:
		piece.promote_to(advance_move.promotion_type)
	board.en_passant_square = Vector2i(-1, -1)
	board.halfmove_clock = 0
	board.move_history.append("Ability: %s to %s" % [piece.id, advance_move.to_square])
	if captured_king:
		is_game_over = true
		winner_color = piece.color
		selected_piece = null
		legal_moves = []
		pawn_advance_moves = []
		return
	_end_turn_after_ability()

func _end_turn_after_ability() -> void:
	if board.active_color == PieceData.PieceColor.WHITE:
		board.active_color = PieceData.PieceColor.BLACK
	else:
		board.active_color = PieceData.PieceColor.WHITE
		board.fullmove_number += 1
	board.expire_effects_for_owner(board.active_color)
	selected_piece = null
	legal_moves = []
	command_target_piece_id = ""
	command_moves = []
	pawn_advance_moves = []
	queen_ability_moves = []
	pending_queen_ability_piece_id = ""
	_clear_pending_post_move_ability()

func get_active_player_name() -> String:
	return "White" if board.active_color == PieceData.PieceColor.WHITE else "Black"

func get_winner_name() -> String:
	if winner_color == PieceData.PieceColor.WHITE:
		return "White"
	if winner_color == PieceData.PieceColor.BLACK:
		return "Black"
	return ""

func is_king_captured(color: PieceData.PieceColor) -> bool:
	return board.get_king(color) == null

func move_captures_king(move: MoveAction) -> bool:
	if move == null or move.captured_piece_id == "":
		return false
	var captured_piece = board.pieces_by_id.get(move.captured_piece_id)
	return captured_piece != null and captured_piece.type == PieceData.PieceType.KING

func get_selected_piece() -> PieceData:
	return selected_piece

func get_legal_moves() -> Array[MoveAction]:
	return legal_moves

func get_board_state() -> BoardState:
	return board

func _get_ability_action_descriptions(piece: PieceData) -> Array[Dictionary]:
	var actions: Array[Dictionary] = []
	if not piece.has_available_ability():
		return actions

	match piece.ability_type:
		PieceData.AbilityType.ROYAL_ESCAPE:
			for target_square in _get_royal_escape_target_squares(piece):
				var target_piece = board.get_piece_at(target_square)
				if target_piece == null:
					continue
				actions.append({
					"kind": "ability",
					"ability_type": piece.ability_type,
					"piece_id": piece.id,
					"target_piece_id": target_piece.id,
					"target_square": target_square
				})
		PieceData.AbilityType.COMMAND:
			for queen_move in _get_queen_ability_moves(piece):
				var simulated = board.clone()
				var captured_piece = simulated.pieces_by_id.get(queen_move.captured_piece_id) if queen_move.captured_piece_id != "" else null
				var captured_king = captured_piece != null and captured_piece.type == PieceData.PieceType.KING
				MoveGenerator.apply_move(queen_move, simulated, false)
				if captured_king:
					actions.append({
						"kind": "ability",
						"ability_type": piece.ability_type,
						"piece_id": piece.id,
						"queen_move": queen_move,
						"captures_king": true
					})
					continue
				var simulated_queen = simulated.pieces_by_id.get(piece.id)
				if simulated_queen == null:
					continue
				for target_square in _get_command_target_squares_on_board(simulated_queen, simulated):
					var target_piece = simulated.get_piece_at(target_square)
					if target_piece == null:
						continue
					for commanded_move in _get_commanded_moves_on_board(target_piece, simulated):
						actions.append({
							"kind": "ability",
							"ability_type": piece.ability_type,
							"piece_id": piece.id,
							"queen_move": queen_move,
							"target_piece_id": target_piece.id,
							"target_square": target_square,
							"commanded_move": commanded_move
						})
		PieceData.AbilityType.FORTRESS:
			for target_square in _get_fortress_target_squares(piece):
				actions.append({
					"kind": "ability",
					"ability_type": piece.ability_type,
					"piece_id": piece.id,
					"target_square": target_square
				})
		PieceData.AbilityType.SANCTUARY:
			for target_square in _get_sanctuary_target_squares(piece):
				var target_piece = board.get_piece_at(target_square)
				if target_piece == null:
					continue
				actions.append({
					"kind": "ability",
					"ability_type": piece.ability_type,
					"piece_id": piece.id,
					"target_piece_id": target_piece.id,
					"target_square": target_square
				})
		PieceData.AbilityType.CHARGE_STRIKE:
			for base_move in MoveGenerator.get_pseudo_legal_moves(piece, board):
				if move_captures_king(base_move):
					continue
				var simulated = board.clone()
				MoveGenerator.apply_move(base_move, simulated, false)
				var moved_piece = simulated.pieces_by_id.get(piece.id)
				if moved_piece == null:
					continue
				var target = _get_post_move_ability_target_from_square_on_board(moved_piece, moved_piece.square, simulated)
				if target == null:
					continue
				actions.append({
					"kind": "ability",
					"ability_type": piece.ability_type,
					"piece_id": piece.id,
					"base_move": base_move,
					"target_piece_id": target.id,
					"target_square": target.square
				})
		PieceData.AbilityType.ADVANCE:
			for move in _get_pawn_advance_moves(piece):
				actions.append({
					"kind": "ability",
					"ability_type": piece.ability_type,
					"piece_id": piece.id,
					"move": move,
					"target_square": move.to_square
				})
	return actions
