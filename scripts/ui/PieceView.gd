class_name PieceView
extends Node2D

var piece_data: PieceData
var piece_size: float = 60.0
var is_selected: bool = false
var is_sanctuary_protected: bool = false
var theme_id: String = "classic"
var piece_texture: Texture2D = null

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	queue_redraw()

func setup(p_piece: PieceData, p_size: float, p_sanctuary_protected: bool = false, p_theme_id: String = "classic") -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	piece_data = p_piece
	piece_size = p_size
	is_sanctuary_protected = p_sanctuary_protected
	theme_id = p_theme_id
	piece_texture = _load_piece_texture()
	queue_redraw()

func _draw_piece() -> void:
	if piece_data == null:
		return

	var color = Color.WHITE if piece_data.color == PieceData.PieceColor.WHITE else Color.BLACK
	var symbol = _get_piece_symbol()
	var radius = piece_size / 2.0

	if piece_texture != null:
		var texture_size = piece_texture.get_size()
		var draw_size = _get_aspect_fit_size(texture_size, Vector2(piece_size, piece_size))
		var texture_rect = Rect2(-draw_size / 2.0, draw_size)
		draw_texture_rect(piece_texture, texture_rect, false)
	else:
		# Fallback drawing keeps the game usable before custom skin assets exist.
		draw_circle(Vector2.ZERO, radius, color, true, -1.0, true)
		draw_circle(Vector2.ZERO, radius, Color(0.08, 0.08, 0.08), false, 2.0, true)

		var font = ThemeDB.fallback_font
		var font_size = int(piece_size * 0.6)
		var text_color = Color.BLACK if piece_data.color == PieceData.PieceColor.WHITE else Color.WHITE
		var text_width = font.get_string_size(symbol, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var text_height = font.get_ascent(font_size) - font.get_descent(font_size)
		var text_pos = Vector2(-text_width / 2.0, text_height / 2.0)
		_draw_text_outline(font, text_pos, symbol, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 2, Color(0.08, 0.08, 0.08))
		draw_string(font, text_pos, symbol, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, text_color)
	
	if is_sanctuary_protected:
		draw_circle(Vector2.ZERO, radius + 7.0, Color(0.20, 0.65, 1.0), false, 3.0, true)
	
	_draw_ability_indicator()

func _draw_ability_indicator() -> void:
	var indicator_position = Vector2(piece_size / 3.0, -piece_size / 3.0)
	if piece_data.has_available_ability():
		draw_circle(indicator_position, 6.5, Color.GOLD, true, -1.0, true)
		draw_circle(indicator_position, 6.5, Color(0.08, 0.08, 0.08), false, 1.25, true)
	elif piece_data.ability_eligible and piece_data.ability_type != PieceData.AbilityType.NONE:
		draw_circle(indicator_position, 6.5, Color(0.35, 0.35, 0.35), true, -1.0, true)
		draw_line(indicator_position + Vector2(-5.0, 5.0), indicator_position + Vector2(5.0, -5.0), Color(0.9, 0.9, 0.9), 1.75, true)

func _get_piece_symbol() -> String:
	match piece_data.type:
		PieceData.PieceType.KING:
			return "K"
		PieceData.PieceType.QUEEN:
			return "Q"
		PieceData.PieceType.ROOK:
			return "R"
		PieceData.PieceType.BISHOP:
			return "B"
		PieceData.PieceType.KNIGHT:
			return "N"
		PieceData.PieceType.PAWN:
			return "P"
		_:
			return "?"

func _load_piece_texture() -> Texture2D:
	var base_name = "%s_%s" % [
		_get_piece_color_asset_name(),
		_get_piece_type_asset_name()
	]
	var root_theme_exact_path = "res://assets/%s/skins/%s.png" % [
		theme_id,
		base_name
	]
	var texture = _load_texture_from_path(root_theme_exact_path)
	if texture != null:
		return texture

	var found_path = _find_matching_texture_path("res://assets/%s/skins" % theme_id, base_name)
	if found_path != "":
		return _load_texture_from_path(found_path)

	var theme_exact_path = "res://assets/themes/%s/skins/%s.png" % [
		theme_id,
		base_name
	]
	texture = _load_texture_from_path(theme_exact_path)
	if texture != null:
		return texture

	found_path = _find_matching_texture_path("res://assets/themes/%s/skins" % theme_id, base_name)
	if found_path != "":
		return _load_texture_from_path(found_path)

	var legacy_exact_path = "res://assets/piece_skins/%s/%s.png" % [
		theme_id,
		base_name
	]
	texture = _load_texture_from_path(legacy_exact_path)
	if texture != null:
		return texture

	found_path = _find_matching_texture_path("res://assets/piece_skins/%s" % theme_id, base_name)
	if found_path == "":
		return null
	return _load_texture_from_path(found_path)

func _load_texture_from_path(path: String) -> Texture2D:
	if not FileAccess.file_exists(path):
		return null
	var texture = load(path)
	if texture is Texture2D:
		return texture

	var image = Image.load_from_file(path)
	if image == null:
		return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func _find_matching_texture_path(skin_path: String, base_name: String) -> String:
	var directory = DirAccess.open(skin_path)
	if directory == null:
		return ""

	var normalized_base_name = _normalize_asset_name(base_name)
	directory.list_dir_begin()
	var entry_name = directory.get_next()
	while entry_name != "":
		if not directory.current_is_dir() and _is_supported_texture_file(entry_name):
			var file_base = entry_name.get_basename()
			if _normalize_asset_name(file_base) == normalized_base_name:
				directory.list_dir_end()
				return "%s/%s" % [skin_path, entry_name]
		entry_name = directory.get_next()
	directory.list_dir_end()
	return ""

func _normalize_asset_name(value: String) -> String:
	return value.to_lower().replace("_", "").replace("-", "").replace(" ", "")

func _is_supported_texture_file(file_name: String) -> bool:
	var extension = file_name.get_extension().to_lower()
	return extension == "png" or extension == "jpg" or extension == "jpeg" or extension == "webp"

func _get_aspect_fit_size(source_size: Vector2, target_size: Vector2) -> Vector2:
	if source_size.x <= 0.0 or source_size.y <= 0.0:
		return target_size
	var scale = min(target_size.x / source_size.x, target_size.y / source_size.y)
	return source_size * scale

func _get_piece_color_asset_name() -> String:
	return "white" if piece_data.color == PieceData.PieceColor.WHITE else "black"

func _get_piece_type_asset_name() -> String:
	match piece_data.type:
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
			return "unknown"

func set_selected(selected: bool) -> void:
	is_selected = selected
	queue_redraw()

func update_display() -> void:
	queue_redraw()

func _draw() -> void:
	_draw_piece()

func _draw_text_outline(font: Font, pos: Vector2, text: String, alignment: HorizontalAlignment, 
		width: int, size: int, outline_width: int, outline_color: Color) -> void:
	"""Helper to draw outlined text."""
	for x in range(-outline_width, outline_width + 1):
		for y in range(-outline_width, outline_width + 1):
			if x != 0 or y != 0:
				draw_string(font, pos + Vector2(x, y), text, alignment, width, size, outline_color)
