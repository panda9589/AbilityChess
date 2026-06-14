# Ability Chess

Ability Chess is a Godot 4.x chess variant with local player-vs-player and planned player-vs-computer modes. Pieces use chess-like movement and each original piece has one once-per-game ability.

This version does not use check, checkmate, stalemate, pins, or king-safety filtering. Kings are capturable pieces, and the only win condition is capturing the opponent's king.

The game is configured for a 1920x1080 viewport. The board layout is responsive: it grows to the largest square that fits the window height while leaving room for the right-side game panel.

## Project Structure

- `scenes/main/` - playable entry scene.
- `scripts/app/` - scene bootstrap and board interaction wiring.
- `scripts/game/` - game flow, selection state, turn state, and win detection.
- `scripts/rules/` - board state, piece data, move data, and move generation.
- `scripts/ui/` - visual board square and piece nodes.
- `assets/<theme_id>/` - selectable theme folders for skins, audio, and future animations.
- `assets/themes/` - alternate grouped theme location also supported.
- `assets/piece_skins/` - legacy piece skin folders still supported as fallback.
- `ability_chess_godot_design_document.md` - current design document.

## Setup Features

- Pre-game setup screen.
- Player-vs-player mode selection.
- Player-vs-computer mode selection for the later AI phase.
- Human color choice for player-vs-computer.
- Toggleable background music setting.
- Toggleable sound effects setting.
- Selectable themes before starting a match.

Computer AI is intentionally planned late, after all rules and abilities are stable.

## Theme Hot-Swap Contract

Each theme should live in `assets/<theme_id>/`.

A theme groups piece skins, move sounds, ability sounds, and future animation assets under one selectable setup option.

Preferred layout:

```text
assets/<theme_id>/
  skins/
  ability_names/
  audio/
    bgm.ogg
    move/
    ability/
  animations/
```

Every direct subfolder under `assets/` that contains `skins/` or `audio/` is auto-discovered in the setup dropdown, so adding `assets/BA/` creates a selectable `BA` option. `assets/themes/<theme_id>/` and legacy `assets/piece_skins/` folders are also detected.

Skin folders should use these preferred file names:

```text
white_king.png
white_queen.png
white_rook.png
white_bishop.png
white_knight.png
white_pawn.png
black_king.png
black_queen.png
black_rook.png
black_bishop.png
black_knight.png
black_pawn.png
```

The loader also accepts matching names with spaces or dashes, plus `.jpg`, `.jpeg`, and `.webp`. Missing images fall back to the built-in letter/circle drawing.

Skin images are drawn with aspect-ratio preservation and mipmap filtering. High-resolution transparent PNGs are preferred because they downscale cleanly into board tiles.

Move and ability sounds support `.ogg`, `.wav`, and `.mp3`. Use per-piece files like `audio/move/queen.ogg` and `audio/ability/queen.ogg`, or per-color files like `audio/move/white_queen.ogg`. A generic `audio/move.ogg` or `audio/ability.ogg` can be used as fallback.

Ability cinematic names can be customized with text files like `ability_names/queen.txt` or `ability_names/command.txt`. Missing files fall back to built-in names.

## Current Playable Scope

- Standard 8x8 board.
- Standard starting position.
- Click a piece for the active player to select it.
- Movement-legal destinations are highlighted.
- Click a highlighted destination to move.
- Capturing the opponent's king ends the game.
- Movement-legal moves for all standard chess pieces.
- No-check castling with normal unmoved king/rook and empty-path requirements.
- En passant.
- Promotion choice for queen, rook, bishop, or knight.
- Ability metadata on every original piece.
- Promoted pieces are marked abilityless.
- Selected-piece ability status in the UI.
- Gold piece marker for available abilities and gray marker for used abilities.
- Implemented abilities:
  - King ability swaps with the nearest allied non-king piece.
  - Queen ability moves the queen first, then forces a nearby allied piece to make a legal non-castling move before the turn can end. Captures are allowed.
  - Rook ability places a temporary wall on an adjacent empty square.
  - Bishop ability protects an adjacent allied non-king piece from captures.
- Pawn click-to-target ability:
  - Select pawn.
  - Click `Use Ability`.
  - Blue targets show final ability destinations.
  - Clicking a blue target moves the pawn and consumes the ability.
- Full legal action enumeration for rules/debug/future AI:
  - Normal moves and available abilities are returned from one no-check action API.
  - Action enumeration stops after game over.
  - Normal moves and abilities can trigger king-capture victory.
- Pre-game setup:
  - Mode selector.
  - Human color selector.
  - BGM and sound-effect toggles.
  - Theme selector with detected-themes status and refresh button.
  - Centered full-screen setup overlay with scroll support for shorter windows.

## Remaining Planned Phases

- Phase 8: Computer opponent.
- Phase 9: Polish and debugging, including ability sound effects and ability animations.
