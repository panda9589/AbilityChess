extends Node2D

const BOARD_SIZE := 8
const OUTER_MARGIN := 32.0
const PANEL_GAP := 28.0
const SIDE_PANEL_WIDTH := 420.0
const SETUP_PANEL_WIDTH := 520.0
const SETUP_PANEL_HEIGHT := 560.0
const SUPPORTED_AUDIO_EXTENSIONS := ["ogg", "wav", "mp3"]
const NORMAL_MOVE_ANIMATION_DURATION := 0.24
const NORMAL_MOVE_HOP_SCALE := 1.4
const ABILITY_CINEMATIC_SPEED_MULTIPLIER := 1.0
const ABILITY_CINEMATIC_BAR_HEIGHT := 96.0
const ABILITY_CINEMATIC_PIECE_SIZE := 168.0

var square_size := 112.0
var board_origin := Vector2(64.0, 64.0)
var board_pixel_size := 896.0

var game_manager: GameManager
var board_root: Node2D
var ui_root: CanvasLayer
var game_panel: PanelContainer
var setup_overlay: Control
var setup_panel: PanelContainer
var turn_label: Label
var status_label: Label
var ability_label: Label
var ability_button: Button
var game_mode_option: OptionButton
var human_color_option: OptionButton
var theme_option: OptionButton
var theme_status_label: Label
var bgm_toggle: CheckButton
var sfx_toggle: CheckButton
var setup_status_label: Label
var bgm_player: AudioStreamPlayer
var sfx_player: AudioStreamPlayer
var post_move_prompt: HBoxContainer
var post_move_accept_button: Button
var post_move_decline_button: Button
var promotion_popup: PopupPanel
var squares: Dictionary[Vector2i, SquareView] = {}
var piece_views: Dictionary[String, PieceView] = {}
var pending_promotion_move: MoveAction = null
var pending_command_promotion_move: MoveAction = null
var pending_pawn_advance_promotion_move: MoveAction = null
var ability_mode: String = ""
var game_started: bool = false
var game_mode: String = "pvp"
var human_color: int = PieceData.PieceColor.WHITE
var current_theme_id: String = "classic"
var bgm_enabled: bool = true
var sfx_enabled: bool = true
var is_animating: bool = false

func _ready() -> void:
	game_manager = GameManager.new()
	add_child(game_manager)
	_create_audio_players()
	_calculate_layout()
	_create_board_root()
	_create_ui()
	_create_squares()
	_show_setup_screen()
	_refresh_board()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_SIZE_CHANGED:
		_apply_layout()

func _unhandled_input(event: InputEvent) -> void:
	if not game_started or is_animating:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var square = _screen_to_square(event.position)
		if square != Vector2i(-1, -1):
			_handle_square_clicked(square)

func _create_board_root() -> void:
	board_root = Node2D.new()
	board_root.position = board_origin
	add_child(board_root)

func _create_ui() -> void:
	ui_root = CanvasLayer.new()
	add_child(ui_root)

	game_panel = PanelContainer.new()
	ui_root.add_child(game_panel)

	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	game_panel.add_child(box)

	turn_label = Label.new()
	turn_label.add_theme_font_size_override("font_size", 22)
	box.add_child(turn_label)

	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(status_label)

	ability_label = Label.new()
	ability_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(ability_label)

	ability_button = Button.new()
	ability_button.text = "Use Ability"
	ability_button.pressed.connect(_on_ability_button_pressed)
	box.add_child(ability_button)

	post_move_prompt = HBoxContainer.new()
	post_move_prompt.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(post_move_prompt)

	post_move_accept_button = Button.new()
	post_move_accept_button.text = "Use Ability"
	post_move_accept_button.pressed.connect(_on_post_move_ability_accepted)
	post_move_prompt.add_child(post_move_accept_button)

	post_move_decline_button = Button.new()
	post_move_decline_button.text = "Skip"
	post_move_decline_button.pressed.connect(_on_post_move_ability_declined)
	post_move_prompt.add_child(post_move_decline_button)

	_create_setup_panel()
	_create_promotion_popup()
	_apply_layout()

func _create_audio_players() -> void:
	bgm_player = AudioStreamPlayer.new()
	bgm_player.name = "BgmPlayer"
	add_child(bgm_player)

	sfx_player = AudioStreamPlayer.new()
	sfx_player.name = "SfxPlayer"
	add_child(sfx_player)

func _calculate_layout() -> void:
	var viewport_size = get_viewport_rect().size
	var available_height = max(320.0, viewport_size.y - OUTER_MARGIN * 2.0)
	var available_width = max(320.0, viewport_size.x - OUTER_MARGIN * 2.0 - SIDE_PANEL_WIDTH - PANEL_GAP)
	board_pixel_size = floor(min(available_height, available_width))
	square_size = floor(board_pixel_size / float(BOARD_SIZE))
	board_pixel_size = square_size * BOARD_SIZE
	board_origin = Vector2(
		OUTER_MARGIN,
		floor((viewport_size.y - board_pixel_size) / 2.0)
	)

func _apply_layout() -> void:
	_calculate_layout()

	if board_root != null:
		board_root.position = board_origin

	for square in squares:
		squares[square].setup(square, square_size)
		var piece = squares[square].get_piece()
		if piece != null:
			piece.position = Vector2(square_size / 2.0, square_size / 2.0)

	var panel_x = board_origin.x + board_pixel_size + PANEL_GAP
	var panel_y = board_origin.y
	var panel_width = max(SIDE_PANEL_WIDTH, get_viewport_rect().size.x - panel_x - OUTER_MARGIN)
	var panel_height = min(board_pixel_size, get_viewport_rect().size.y - panel_y - OUTER_MARGIN)

	if game_panel != null:
		game_panel.position = Vector2(panel_x, panel_y)
		game_panel.custom_minimum_size = Vector2(panel_width, panel_height)
		game_panel.size = game_panel.custom_minimum_size

	if setup_panel != null:
		var viewport_size = get_viewport_rect().size
		var panel_size = Vector2(
			min(SETUP_PANEL_WIDTH, max(320.0, viewport_size.x - OUTER_MARGIN * 2.0)),
			min(SETUP_PANEL_HEIGHT, max(320.0, viewport_size.y - OUTER_MARGIN * 2.0))
		)
		setup_panel.custom_minimum_size = panel_size
		setup_panel.size = panel_size
		setup_panel.position = Vector2(
			max(OUTER_MARGIN, floor((viewport_size.x - panel_size.x) / 2.0)),
			max(OUTER_MARGIN, floor((viewport_size.y - panel_size.y) / 2.0))
		)

	if setup_overlay != null:
		setup_overlay.size = get_viewport_rect().size

	if squares.size() > 0:
		_refresh_board()

func _create_setup_panel() -> void:
	setup_overlay = Control.new()
	setup_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(setup_overlay)

	setup_panel = PanelContainer.new()
	setup_overlay.add_child(setup_panel)

	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	setup_panel.add_child(margin)

	var scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)

	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	scroll.add_child(box)

	var title = Label.new()
	title.text = "Setup"
	title.add_theme_font_size_override("font_size", 22)
	box.add_child(title)

	var mode_label = Label.new()
	mode_label.text = "Mode"
	box.add_child(mode_label)

	game_mode_option = OptionButton.new()
	game_mode_option.add_item("Player vs Player", 0)
	game_mode_option.add_item("Player vs Computer", 1)
	game_mode_option.item_selected.connect(_on_game_mode_selected)
	box.add_child(game_mode_option)

	var human_color_label = Label.new()
	human_color_label.text = "Human Color"
	box.add_child(human_color_label)

	human_color_option = OptionButton.new()
	human_color_option.add_item("White", PieceData.PieceColor.WHITE)
	human_color_option.add_item("Black", PieceData.PieceColor.BLACK)
	human_color_option.item_selected.connect(_on_human_color_selected)
	box.add_child(human_color_option)

	var theme_label = Label.new()
	theme_label.text = "Theme"
	box.add_child(theme_label)

	theme_option = OptionButton.new()
	theme_option.custom_minimum_size = Vector2(0.0, 36.0)
	_populate_theme_options()
	theme_option.item_selected.connect(_on_theme_selected)
	box.add_child(theme_option)

	theme_status_label = Label.new()
	theme_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(theme_status_label)
	_update_theme_status_label()

	var refresh_themes_button = Button.new()
	refresh_themes_button.text = "Refresh Themes"
	refresh_themes_button.pressed.connect(_on_refresh_themes_pressed)
	box.add_child(refresh_themes_button)

	bgm_toggle = CheckButton.new()
	bgm_toggle.text = "BGM"
	bgm_toggle.button_pressed = bgm_enabled
	bgm_toggle.toggled.connect(_on_bgm_toggled)
	box.add_child(bgm_toggle)

	sfx_toggle = CheckButton.new()
	sfx_toggle.text = "Sound Effects"
	sfx_toggle.button_pressed = sfx_enabled
	sfx_toggle.toggled.connect(_on_sfx_toggled)
	box.add_child(sfx_toggle)

	setup_status_label = Label.new()
	setup_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	setup_status_label.text = "Computer turns are planned for a later phase."
	box.add_child(setup_status_label)

	var start_button = Button.new()
	start_button.text = "Start"
	start_button.pressed.connect(_on_start_pressed)
	box.add_child(start_button)

func _add_theme_option(theme_id: String, label: String) -> void:
	theme_option.add_item(label)
	theme_option.set_item_metadata(theme_option.item_count - 1, theme_id)

func _populate_theme_options() -> void:
	theme_option.clear()
	var theme_ids = _get_available_theme_ids()
	for theme_id in theme_ids:
		_add_theme_option(theme_id, _format_theme_label(theme_id))
	var selected_index = theme_ids.find(current_theme_id)
	if selected_index == -1 and theme_ids.size() > 0:
		selected_index = 0
		current_theme_id = theme_ids[0]
	if selected_index >= 0:
		theme_option.select(selected_index)
	_update_theme_status_label()

func _get_available_theme_ids() -> Array[String]:
	var theme_ids: Array[String] = []
	_append_root_theme_ids(theme_ids)
	_append_theme_ids_from_path(theme_ids, "res://assets/themes")
	_append_theme_ids_from_path(theme_ids, "res://assets/piece_skins")

	theme_ids.sort_custom(Callable(self, "_sort_theme_ids"))
	if theme_ids.is_empty():
		theme_ids.append("classic")
	return theme_ids

func _append_theme_ids_from_path(theme_ids: Array[String], path: String) -> void:
	var directory = DirAccess.open(path)
	if directory == null:
		return

	directory.list_dir_begin()
	var entry_name = directory.get_next()
	while entry_name != "":
		if directory.current_is_dir() and not entry_name.begins_with(".") and not theme_ids.has(entry_name):
			theme_ids.append(entry_name)
		entry_name = directory.get_next()
	directory.list_dir_end()

func _append_root_theme_ids(theme_ids: Array[String]) -> void:
	var directory = DirAccess.open("res://assets")
	if directory == null:
		return

	directory.list_dir_begin()
	var entry_name = directory.get_next()
	while entry_name != "":
		if directory.current_is_dir() and not entry_name.begins_with(".") and entry_name != "themes" and entry_name != "piece_skins":
			if _root_theme_has_assets(entry_name) and not theme_ids.has(entry_name):
				theme_ids.append(entry_name)
		entry_name = directory.get_next()
	directory.list_dir_end()

func _root_theme_has_assets(theme_id: String) -> bool:
	return DirAccess.open("res://assets/%s/skins" % theme_id) != null or DirAccess.open("res://assets/%s/audio" % theme_id) != null

func _sort_theme_ids(a: String, b: String) -> bool:
	if a == b:
		return false
	if a == "classic":
		return true
	if b == "classic":
		return false
	return a.nocasecmp_to(b) < 0

func _format_theme_label(theme_id: String) -> String:
	if theme_id == theme_id.to_upper():
		return theme_id
	var words = theme_id.replace("_", " ").replace("-", " ").split(" ", false)
	for i in range(words.size()):
		words[i] = words[i].capitalize()
	return " ".join(words)

func _update_theme_status_label() -> void:
	if theme_status_label == null:
		return
	var theme_ids = _get_available_theme_ids()
	theme_status_label.text = "Detected themes: %s" % ", ".join(theme_ids)

func _on_refresh_themes_pressed() -> void:
	_populate_theme_options()
	_update_bgm()
	_refresh_board()

func _show_setup_screen() -> void:
	game_started = false
	if board_root != null:
		board_root.visible = false
	if game_panel != null:
		game_panel.visible = false
	if setup_overlay != null:
		setup_overlay.visible = true
	if setup_panel != null:
		setup_panel.visible = true

func _on_game_mode_selected(index: int) -> void:
	game_mode = "pvc" if index == 1 else "pvp"
	if setup_status_label != null:
		if game_mode == "pvc":
			setup_status_label.text = "Computer turns are planned for a later phase. This match will still use local input for now."
		else:
			setup_status_label.text = "Local player-vs-player hotseat."

func _on_human_color_selected(index: int) -> void:
	human_color = human_color_option.get_item_id(index)

func _on_theme_selected(index: int) -> void:
	var metadata = theme_option.get_item_metadata(index)
	current_theme_id = str(metadata) if metadata != null else "classic"
	_update_bgm()
	_refresh_board()

func _on_bgm_toggled(enabled: bool) -> void:
	bgm_enabled = enabled
	_update_bgm()

func _on_sfx_toggled(enabled: bool) -> void:
	sfx_enabled = enabled

func _update_bgm() -> void:
	if bgm_player == null:
		return
	if not bgm_enabled:
		bgm_player.stop()
		return

	var stream = _load_first_audio_stream([
		"res://assets/%s/audio/bgm" % current_theme_id,
		"res://assets/%s/audio/music/bgm" % current_theme_id,
		"res://assets/themes/%s/audio/bgm" % current_theme_id,
		"res://assets/themes/%s/audio/music/bgm" % current_theme_id
	])
	if stream == null:
		bgm_player.stop()
		bgm_player.stream = null
		return
	if bgm_player.stream != stream:
		bgm_player.stream = stream
	if not bgm_player.playing:
		bgm_player.play()

func _play_move_sfx(piece: PieceData) -> void:
	if piece == null:
		return
	_play_theme_sfx("move", piece)

func _play_ability_sfx(piece: PieceData) -> void:
	if piece == null:
		return
	_play_theme_sfx("ability", piece)

func _play_theme_sfx(category: String, piece: PieceData) -> void:
	if not sfx_enabled or sfx_player == null:
		return
	var piece_name = _piece_type_audio_name(piece.type)
	var stream = _load_first_audio_stream([
		"res://assets/%s/audio/%s/%s_%s" % [current_theme_id, category, _piece_color_audio_name(piece.color), piece_name],
		"res://assets/%s/audio/%s/%s" % [current_theme_id, category, piece_name],
		"res://assets/%s/audio/%s" % [current_theme_id, category],
		"res://assets/themes/%s/audio/%s/%s_%s" % [current_theme_id, category, _piece_color_audio_name(piece.color), piece_name],
		"res://assets/themes/%s/audio/%s/%s" % [current_theme_id, category, piece_name],
		"res://assets/themes/%s/audio/%s" % [current_theme_id, category]
	])
	if stream == null:
		return
	sfx_player.stream = stream
	sfx_player.play()

func _load_first_audio_stream(base_paths: Array[String]):
	for base_path in base_paths:
		for extension in SUPPORTED_AUDIO_EXTENSIONS:
			var stream = _load_audio_stream("%s.%s" % [base_path, extension])
			if stream != null:
				return stream
	return null

func _load_audio_stream(path: String):
	if not FileAccess.file_exists(path):
		return null
	var stream = load(path)
	if stream is AudioStream:
		return stream
	return null

func _piece_color_audio_name(color: PieceData.PieceColor) -> String:
	return "white" if color == PieceData.PieceColor.WHITE else "black"

func _piece_type_audio_name(piece_type: PieceData.PieceType) -> String:
	match piece_type:
		PieceData.PieceType.KING:
			return "king"
		PieceData.PieceType.QUEEN:
			return "queen"
		PieceData.PieceType.ROOK:
			return "rook"
		PieceData.PieceType.BISHOP:
			return "bishop"
		PieceData.PieceType.KNIGHT:
			return "knight"
		PieceData.PieceType.PAWN:
			return "pawn"
		_:
			return "piece"

func _on_start_pressed() -> void:
	game_started = true
	game_manager.queue_free()
	game_manager = GameManager.new()
	add_child(game_manager)
	ability_mode = ""
	pending_promotion_move = null
	pending_command_promotion_move = null
	pending_pawn_advance_promotion_move = null
	if setup_panel != null:
		setup_panel.visible = false
	if setup_overlay != null:
		setup_overlay.visible = false
	if board_root != null:
		board_root.visible = true
	if game_panel != null:
		game_panel.visible = true
	_update_bgm()
	_refresh_board()

func _create_promotion_popup() -> void:
	promotion_popup = PopupPanel.new()
	promotion_popup.exclusive = true
	ui_root.add_child(promotion_popup)

	var box = VBoxContainer.new()
	box.custom_minimum_size = Vector2(220.0, 150.0)
	promotion_popup.add_child(box)

	var label = Label.new()
	label.text = "Promote pawn"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(label)

	var buttons = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(buttons)

	_add_promotion_button(buttons, "Q", PieceData.PieceType.QUEEN)
	_add_promotion_button(buttons, "R", PieceData.PieceType.ROOK)
	_add_promotion_button(buttons, "B", PieceData.PieceType.BISHOP)
	_add_promotion_button(buttons, "N", PieceData.PieceType.KNIGHT)

func _add_promotion_button(parent: Control, label: String, piece_type: PieceData.PieceType) -> void:
	var button = Button.new()
	button.text = label
	button.custom_minimum_size = Vector2(44.0, 44.0)
	button.pressed.connect(_on_promotion_selected.bind(piece_type))
	parent.add_child(button)

func _create_squares() -> void:
	for y in range(BOARD_SIZE):
		for x in range(BOARD_SIZE):
			var square = Vector2i(x, y)
			var square_view = SquareView.new()
			square_view.setup(square, square_size)
			board_root.add_child(square_view)
			squares[square] = square_view

func _refresh_board() -> void:
	_clear_piece_views()
	_clear_square_highlights()

	var board = game_manager.get_board_state()
	for piece in board.pieces_by_id.values():
		var piece_view = PieceView.new()
		piece_view.setup(piece, square_size * 0.92, board.is_sanctuary_protected(piece.id), current_theme_id)
		piece_views[piece.id] = piece_view
		squares[piece.square].add_piece(piece_view)

	var selected = game_manager.get_selected_piece()
	if selected != null:
		squares[selected.square].set_selected(true)
		piece_views[selected.id].set_selected(true)

	if ability_mode == "":
		for move in game_manager.get_legal_moves():
			squares[move.to_square].set_legal_move_target(true)

	for square in board.walls.keys():
		if squares.has(square):
			squares[square].set_wall(true)

	if ability_mode == "ability_target":
		for square in game_manager.get_ability_target_squares():
			squares[square].set_ability_target(true)
	elif ability_mode == "queen_ability_move":
		for square in game_manager.get_queen_ability_move_squares():
			squares[square].set_ability_target(true)
	elif ability_mode == "command_destination":
		for square in game_manager.get_command_destination_squares():
			squares[square].set_ability_target(true)

	if game_manager.is_game_over:
		turn_label.text = "%s wins" % game_manager.get_winner_name()
		status_label.text = "The enemy king was captured."
		ability_label.text = ""
		ability_button.visible = false
		post_move_prompt.visible = false
	elif ability_mode == "queen_ability_move":
		turn_label.text = "%s to move" % game_manager.get_active_player_name()
		status_label.text = "Move the queen."
		ability_label.text = "Ability in progress."
		ability_button.visible = false
		post_move_prompt.visible = false
	elif ability_mode == "ability_target" and game_manager.has_pending_queen_ability():
		turn_label.text = "%s to move" % game_manager.get_active_player_name()
		status_label.text = "Choose a piece to command."
		ability_label.text = "Ability in progress."
		ability_button.visible = false
		post_move_prompt.visible = false
	elif ability_mode == "command_destination":
		turn_label.text = "%s to move" % game_manager.get_active_player_name()
		status_label.text = "Move the commanded piece."
		ability_label.text = "Ability in progress."
		ability_button.visible = false
		post_move_prompt.visible = false
	elif game_manager.has_pending_post_move_ability():
		turn_label.text = "%s to move" % game_manager.get_active_player_name()
		status_label.text = "Use this piece's ability?"
		ability_label.text = "Ability available."
		ability_button.visible = false
		post_move_prompt.visible = true
	elif selected == null:
		turn_label.text = "%s to move" % game_manager.get_active_player_name()
		status_label.text = "Select a %s piece." % game_manager.get_active_player_name().to_lower()
		ability_label.text = ""
		ability_button.visible = false
		post_move_prompt.visible = false
	else:
		turn_label.text = "%s to move" % game_manager.get_active_player_name()
		status_label.text = "%s %s selected. %d legal moves." % [
			selected.get_color_name(),
			selected.get_type_name(),
			game_manager.get_legal_moves().size()
		]
		ability_label.text = selected.get_ability_status_text()
		ability_button.visible = game_manager.can_selected_piece_use_ability() and game_manager.selected_piece_has_ability_targets()
		post_move_prompt.visible = false

	if not game_started:
		turn_label.text = "Setup"
		status_label.text = "Choose match options, then start."
		ability_label.text = ""
		ability_button.visible = false
		post_move_prompt.visible = false

func _clear_piece_views() -> void:
	for square_view in squares.values():
		var existing = square_view.remove_piece()
		if existing != null:
			existing.queue_free()
	piece_views.clear()

func _clear_square_highlights() -> void:
	for square_view in squares.values():
		square_view.set_selected(false)
		square_view.set_legal_move_target(false)
		square_view.set_ability_target(false)
		square_view.set_wall(false)

func _animate_normal_move(move: MoveAction) -> void:
	if move == null or not piece_views.has(move.piece_id):
		return
	if not squares.has(move.from_square) or not squares.has(move.to_square):
		return

	is_animating = true
	var moving_view = piece_views[move.piece_id]
	var start_global_position = moving_view.global_position
	var end_global_position = squares[move.to_square].global_position + Vector2(square_size / 2.0, square_size / 2.0)
	var original_scale = moving_view.scale
	var original_z_index = moving_view.z_index

	_clear_square_highlights()
	_remove_captured_piece_view_for_animation(move)
	squares[move.from_square].remove_piece()
	board_root.add_child(moving_view)
	moving_view.global_position = start_global_position
	moving_view.z_index = 100

	var move_tween = create_tween()
	move_tween.tween_property(moving_view, "global_position", end_global_position, NORMAL_MOVE_ANIMATION_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	var scale_tween = create_tween()
	scale_tween.tween_property(moving_view, "scale", original_scale * NORMAL_MOVE_HOP_SCALE, NORMAL_MOVE_ANIMATION_DURATION * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	scale_tween.tween_property(moving_view, "scale", original_scale, NORMAL_MOVE_ANIMATION_DURATION * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await move_tween.finished

	moving_view.z_index = original_z_index
	if is_instance_valid(moving_view):
		moving_view.queue_free()
	piece_views.erase(move.piece_id)
	is_animating = false

func _remove_captured_piece_view_for_animation(move: MoveAction) -> void:
	if move.captured_piece_id == "" or not piece_views.has(move.captured_piece_id):
		return
	var captured_view = piece_views[move.captured_piece_id]
	var parent = captured_view.get_parent()
	if parent is SquareView:
		parent.remove_piece()
	captured_view.queue_free()
	piece_views.erase(move.captured_piece_id)

func _animate_ability_cinematic(piece: PieceData, highlighted_square: Vector2i = Vector2i(-1, -1)) -> void:
	if piece == null:
		return

	is_animating = true
	var viewport_size = get_viewport_rect().size
	var center_y = viewport_size.y * 0.5
	var bar_height = min(ABILITY_CINEMATIC_BAR_HEIGHT, viewport_size.y * 0.18)
	var timing_unit = NORMAL_MOVE_ANIMATION_DURATION * ABILITY_CINEMATIC_SPEED_MULTIPLIER

	var overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.size = viewport_size
	ui_root.add_child(overlay)

	var dim = ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.0)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.size = viewport_size
	overlay.add_child(dim)

	var highlighted_piece = PieceView.new()
	highlighted_piece.setup(piece, square_size * 0.92, game_manager.get_board_state().is_sanctuary_protected(piece.id), current_theme_id)
	var highlight_square = highlighted_square if highlighted_square != Vector2i(-1, -1) else piece.square
	highlighted_piece.position = _square_to_screen_center(highlight_square)
	overlay.add_child(highlighted_piece)

	var bar = Control.new()
	bar.clip_contents = true
	bar.position = Vector2(viewport_size.x, center_y - bar_height * 0.5)
	bar.size = Vector2(viewport_size.x, bar_height)
	overlay.add_child(bar)

	var bar_fill = ColorRect.new()
	bar_fill.color = Color(0.42, 0.78, 1.0, 0.92)
	bar_fill.size = bar.size
	bar.add_child(bar_fill)

	var top_line = ColorRect.new()
	top_line.color = Color(0.84, 0.96, 1.0, 1.0)
	top_line.size = Vector2(bar.size.x, 3.0)
	bar.add_child(top_line)

	var bottom_line = ColorRect.new()
	bottom_line.color = Color(0.04, 0.20, 0.34, 1.0)
	bottom_line.position = Vector2(0.0, bar_height - 3.0)
	bottom_line.size = Vector2(bar.size.x, 3.0)
	bar.add_child(bottom_line)

	var ability_name = Label.new()
	ability_name.text = _get_ability_display_name(piece)
	ability_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	ability_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ability_name.add_theme_font_size_override("font_size", int(bar_height * 0.42))
	ability_name.add_theme_color_override("font_color", Color(0.02, 0.12, 0.22))
	ability_name.modulate.a = 0.0
	ability_name.position = Vector2(viewport_size.x * 0.54, 0.0)
	ability_name.size = Vector2(viewport_size.x * 0.42, bar_height)
	bar.add_child(ability_name)

	var feature_piece = PieceView.new()
	feature_piece.setup(piece, ABILITY_CINEMATIC_PIECE_SIZE, game_manager.get_board_state().is_sanctuary_protected(piece.id), current_theme_id)
	feature_piece.position = Vector2(viewport_size.x + ABILITY_CINEMATIC_PIECE_SIZE, center_y)
	overlay.add_child(feature_piece)

	var enter_tween = create_tween()
	enter_tween.set_parallel(true)
	enter_tween.tween_property(dim, "color", Color(0.0, 0.0, 0.0, 0.66), timing_unit * 0.33)
	enter_tween.tween_property(bar, "position:x", 0.0, timing_unit * 0.58).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	await enter_tween.finished

	var piece_enter_tween = create_tween()
	piece_enter_tween.tween_property(feature_piece, "position:x", viewport_size.x * 0.42, timing_unit * 0.92).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	await piece_enter_tween.finished

	var name_tween = create_tween()
	name_tween.tween_property(ability_name, "modulate:a", 1.0, timing_unit * 0.33)
	await name_tween.finished
	await get_tree().create_timer(timing_unit * 1.17).timeout

	var exit_tween = create_tween()
	exit_tween.set_parallel(true)
	exit_tween.tween_property(feature_piece, "position:x", -ABILITY_CINEMATIC_PIECE_SIZE, timing_unit * 0.83).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_IN)
	exit_tween.tween_property(bar, "position:x", -viewport_size.x, timing_unit * 1.17).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_IN)
	await exit_tween.finished

	var fade_tween = create_tween()
	fade_tween.tween_property(dim, "color", Color(0.0, 0.0, 0.0, 0.0), timing_unit * 0.33)
	await fade_tween.finished

	overlay.queue_free()
	is_animating = false

func _square_to_screen_center(square: Vector2i) -> Vector2:
	return board_origin + Vector2(
		(float(square.x) + 0.5) * square_size,
		(float(square.y) + 0.5) * square_size
	)

func _get_ability_display_name(piece: PieceData) -> String:
	var themed_name = _load_themed_ability_name(piece)
	if themed_name != "":
		return themed_name
	match piece.ability_type:
		PieceData.AbilityType.ROYAL_ESCAPE:
			return "ROYAL ESCAPE"
		PieceData.AbilityType.COMMAND:
			return "COMMAND"
		PieceData.AbilityType.FORTRESS:
			return "FORTRESS"
		PieceData.AbilityType.SANCTUARY:
			return "SANCTUARY"
		PieceData.AbilityType.CHARGE_STRIKE:
			return "CHARGE STRIKE"
		PieceData.AbilityType.ADVANCE:
			return "ADVANCE"
		_:
			return "ABILITY"

func _load_themed_ability_name(piece: PieceData) -> String:
	var piece_name = _piece_type_audio_name(piece.type)
	var ability_name = _ability_type_asset_name(piece.ability_type)
	var paths = [
		"res://assets/%s/ability_names/%s.txt" % [current_theme_id, piece_name],
		"res://assets/%s/ability_names/%s.txt" % [current_theme_id, ability_name],
		"res://assets/themes/%s/ability_names/%s.txt" % [current_theme_id, piece_name],
		"res://assets/themes/%s/ability_names/%s.txt" % [current_theme_id, ability_name]
	]
	for path in paths:
		if FileAccess.file_exists(path):
			var text = FileAccess.get_file_as_string(path).strip_edges()
			if text != "":
				return text
	return ""

func _ability_type_asset_name(ability_type: PieceData.AbilityType) -> String:
	match ability_type:
		PieceData.AbilityType.ROYAL_ESCAPE:
			return "royal_escape"
		PieceData.AbilityType.COMMAND:
			return "command"
		PieceData.AbilityType.FORTRESS:
			return "fortress"
		PieceData.AbilityType.SANCTUARY:
			return "sanctuary"
		PieceData.AbilityType.CHARGE_STRIKE:
			return "charge_strike"
		PieceData.AbilityType.ADVANCE:
			return "advance"
		_:
			return "ability"

func _handle_square_clicked(square: Vector2i) -> void:
	if is_animating:
		return
	if game_manager.has_pending_post_move_ability():
		return
	if pending_promotion_move != null or pending_command_promotion_move != null or pending_pawn_advance_promotion_move != null:
		return

	if ability_mode == "ability_target":
		_handle_ability_target_clicked(square)
		return
	if ability_mode == "queen_ability_move":
		_handle_queen_ability_move_clicked(square)
		return
	if ability_mode == "command_destination":
		_handle_command_destination_clicked(square)
		return

	var selected = game_manager.get_selected_piece()
	if selected != null:
		for move in game_manager.get_legal_moves():
			if move.to_square == square:
				if move.has_promotion:
					_show_promotion_picker(move)
					return
				var moving_piece = game_manager.get_board_state().pieces_by_id.get(move.piece_id)
				if game_manager.make_move(move):
					_play_move_sfx(moving_piece)
					if game_manager.has_pending_post_move_ability():
						status_label.text = "Use this piece's ability?"
					await _animate_normal_move(move)
					_refresh_board()
					return

	if game_manager.select_piece(square):
		ability_mode = ""
		_refresh_board()
		return

	game_manager.selected_piece = null
	game_manager.legal_moves = []
	ability_mode = ""
	_refresh_board()

func _on_ability_button_pressed() -> void:
	if not game_manager.can_selected_piece_use_ability():
		return
	var selected = game_manager.get_selected_piece()
	if selected != null and selected.ability_type == PieceData.AbilityType.COMMAND:
		ability_mode = "queen_ability_move"
		status_label.text = "Move the queen."
		_refresh_board()
		return
	ability_mode = "ability_target"
	status_label.text = "Choose an ability target."
	_refresh_board()

func _handle_queen_ability_move_clicked(square: Vector2i) -> void:
	var selected = game_manager.get_selected_piece()
	var ability_start_square = selected.square if selected != null else Vector2i(-1, -1)
	if not game_manager.start_queen_ability_move(square):
		_refresh_board()
		return
	_play_ability_sfx(selected)
	await _animate_ability_cinematic(selected, ability_start_square)
	if game_manager.is_game_over:
		ability_mode = ""
		_refresh_board()
		return
	ability_mode = "ability_target"
	status_label.text = "Choose a piece to command."
	_refresh_board()

func _on_post_move_ability_accepted() -> void:
	var piece = game_manager.get_pending_post_move_ability_piece()
	var ability_start_square = piece.square if piece != null else Vector2i(-1, -1)
	if game_manager.accept_pending_post_move_ability():
		_play_ability_sfx(piece)
		await _animate_ability_cinematic(piece, ability_start_square)
	_refresh_board()

func _on_post_move_ability_declined() -> void:
	game_manager.decline_pending_post_move_ability()
	_refresh_board()

func _handle_ability_target_clicked(square: Vector2i) -> void:
	var selected = game_manager.get_selected_piece()
	if selected == null:
		ability_mode = ""
		_refresh_board()
		return
	var ability_start_square = selected.square
	if selected.ability_type == PieceData.AbilityType.COMMAND:
		if game_manager.begin_command_for_target(square):
			ability_mode = "command_destination"
			status_label.text = "Choose the commanded move."
		else:
			if not game_manager.has_pending_queen_ability():
				ability_mode = ""
		_refresh_board()
		return
	if selected.ability_type == PieceData.AbilityType.ADVANCE:
		var advance_move = game_manager.get_pawn_advance_move_to(square)
		if advance_move == null:
			ability_mode = ""
			_refresh_board()
			return
		if advance_move.has_promotion:
			_show_pawn_advance_promotion_picker(advance_move)
			return
		var pawn_ability_start_square = advance_move.from_square
		if game_manager.finish_pawn_advance(advance_move):
			_play_ability_sfx(selected)
			await _animate_ability_cinematic(selected, pawn_ability_start_square)
			await _animate_normal_move(advance_move)
		ability_mode = ""
		_refresh_board()
		return
	if game_manager.use_selected_ability_on_square(square):
		_play_ability_sfx(selected)
		await _animate_ability_cinematic(selected, ability_start_square)
		ability_mode = ""
		_refresh_board()
		return
	ability_mode = ""
	_refresh_board()

func _handle_command_destination_clicked(square: Vector2i) -> void:
	var command_move = game_manager.get_command_move_to(square)
	if command_move == null:
		_refresh_board()
		return
	if command_move.has_promotion:
		_show_command_promotion_picker(command_move)
		return
	game_manager.finish_command(command_move)
	ability_mode = ""
	_refresh_board()

func _show_promotion_picker(move: MoveAction) -> void:
	pending_promotion_move = move
	status_label.text = "Choose a promotion piece."
	var viewport_size = get_viewport_rect().size
	promotion_popup.position = Vector2i(int(viewport_size.x / 2.0 - 110.0), int(viewport_size.y / 2.0 - 75.0))
	promotion_popup.popup()

func _show_command_promotion_picker(move: MoveAction) -> void:
	pending_command_promotion_move = move
	status_label.text = "Choose a promotion piece."
	var viewport_size = get_viewport_rect().size
	promotion_popup.position = Vector2i(int(viewport_size.x / 2.0 - 110.0), int(viewport_size.y / 2.0 - 75.0))
	promotion_popup.popup()

func _show_pawn_advance_promotion_picker(move: MoveAction) -> void:
	pending_pawn_advance_promotion_move = move
	status_label.text = "Choose a promotion piece."
	var viewport_size = get_viewport_rect().size
	promotion_popup.position = Vector2i(int(viewport_size.x / 2.0 - 110.0), int(viewport_size.y / 2.0 - 75.0))
	promotion_popup.popup()

func _on_promotion_selected(piece_type: PieceData.PieceType) -> void:
	promotion_popup.hide()
	if pending_promotion_move == null:
		if pending_command_promotion_move == null and pending_pawn_advance_promotion_move == null:
			return
		if pending_command_promotion_move != null:
			pending_command_promotion_move.promotion_type = piece_type
			game_manager.finish_command(pending_command_promotion_move)
			pending_command_promotion_move = null
			ability_mode = ""
		elif pending_pawn_advance_promotion_move != null:
			var selected = game_manager.get_selected_piece()
			var pawn_ability_start_square = pending_pawn_advance_promotion_move.from_square
			pending_pawn_advance_promotion_move.promotion_type = piece_type
			if game_manager.finish_pawn_advance(pending_pawn_advance_promotion_move):
				_play_ability_sfx(selected)
				await _animate_ability_cinematic(selected, pawn_ability_start_square)
				await _animate_normal_move(pending_pawn_advance_promotion_move)
			pending_pawn_advance_promotion_move = null
			ability_mode = ""
	else:
		var moving_piece = game_manager.get_board_state().pieces_by_id.get(pending_promotion_move.piece_id)
		pending_promotion_move.promotion_type = piece_type
		if game_manager.make_move(pending_promotion_move):
			_play_move_sfx(moving_piece)
			await _animate_normal_move(pending_promotion_move)
		pending_promotion_move = null
	_refresh_board()

func _screen_to_square(screen_position: Vector2) -> Vector2i:
	var local_position = screen_position - board_origin
	var x = int(floor(local_position.x / square_size))
	var y = int(floor(local_position.y / square_size))
	var square = Vector2i(x, y)
	if x < 0 or x >= BOARD_SIZE or y < 0 or y >= BOARD_SIZE:
		return Vector2i(-1, -1)
	return square
