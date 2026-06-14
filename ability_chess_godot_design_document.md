# Ability Chess: Godot Design Document

**Version:** 1.2  
**Date:** 2026-06-12  
**Target engine:** Godot 4.x  
**Primary goal:** Create a local chess-like game where every original chess piece has exactly one active ability that can be used once per game.

---

## 1. Claude Handoff Prompt

Paste this section into Claude before asking it to code:

> Build a Godot 4.x project based exactly on the design document below. Implement the game as a local chess variant with player-vs-player hotseat and player-vs-computer modes. Standard chess movement applies unless this document overrides it. There is no check, checkmate, stalemate, pin, or king-safety filtering. The only win condition is capturing the opponent's king. Each original piece has one once-per-game active ability. Promoted pieces receive no ability. Include a pre-game setup screen with game mode selection, toggleable BGM, toggleable sound effects, and selectable themes that group piece skins, audio, and animations. Prioritize correctness, clean architecture, testable rule logic, and deterministic behavior over visual polish. Do not add extra abilities, cooldowns, online multiplayer, random effects, or balance changes unless explicitly asked later.

---

## 2. One-Page Concept Summary

**Working title:** Ability Chess

Ability Chess is an 8x8 chess variant built in Godot. It starts from normal chess, but every original piece has one special active ability. Abilities are powerful, tactical, and limited: each physical original piece can use its ability once per game. Pawns that promote become normal promoted pieces with no active ability.

The game should feel like chess first and an ability tactics game second. Normal chess movement, castling movement, promotion, and en passant should still work, but the game does not enforce check, checkmate, stalemate, pins, or king-safety filtering. Kings are capturable, and the game ends immediately when a king is captured. Abilities are layered on top of the rules engine as alternate actions or compound move extensions.

Before a match starts, players should choose between local player-vs-player and player-vs-computer. The pre-game setup should also expose BGM and sound-effect toggles plus theme selection. Computer AI should be implemented late, after the rules engine and all abilities are stable.

### Core design pillars

1. **Readable chess foundation:** The board state should always be understandable as a chess position.
2. **One-time tactical powers:** Abilities should feel important because each piece can only use its ability once.
3. **No hidden randomness:** No chance-based outcomes. Every move is deterministic.
4. **King capture decides the game:** Kings are ordinary capturable targets for victory purposes.
5. **Implementation clarity:** Every ability has a clear trigger, target rule, validation rule, resolution rule, and expiration rule.
6. **Generic ability naming for now:** User-facing UI, move logs, and current session documentation should call powers `ability` rather than using final ability names. Final names can be added in a later session.

---

## 3. Game Scope

### MVP scope

The first playable version should include:

- Local two-player hotseat mode.
- Player-vs-computer mode.
- Pre-game setup screen for mode, audio, and theme choices.
- Standard 8x8 chess board.
- Standard starting chess position.
- Full chess-like movement legality without check restrictions.
- King-capture win detection.
- Castling, en passant, and promotion.
- Active abilities for original kings, queens, rooks, bishops, knights, and pawns.
- Once-per-game ability state per original piece.
- Promoted pieces with no ability.
- Toggleable background music.
- Toggleable sound effects.
- Multiple selectable themes.
- Basic move history.
- Basic UI indicators for selected piece, legal moves, available abilities, active wall effects, active sanctuary effects, and used abilities.

### Out of scope for MVP

Do not implement these unless requested later:

- Online multiplayer.
- Ranked matchmaking.
- Puzzle editor.
- Campaign mode.
- Extra board sizes.
- Extra piece types.
- Random ability generation.
- Ability cooldowns.
- Multiple abilities per piece.
- Abilities for promoted pieces.

---

## 4. Board, Coordinates, and Terminology

### Board orientation

Use a standard chess board with 8 files and 8 ranks.

For implementation, use zero-based board coordinates:

| Coordinate | Meaning |
|---|---|
| `x = 0` | file `a` |
| `x = 7` | file `h` |
| `y = 0` | rank 8, Black back rank |
| `y = 7` | rank 1, White back rank |

White begins at the bottom of the screen and moves upward in coordinate space.

```text
Godot board coordinate view:

 y=0   a8 b8 c8 d8 e8 f8 g8 h8
 y=1   a7 b7 c7 d7 e7 f7 g7 h7
 y=2   a6 b6 c6 d6 e6 f6 g6 h6
 y=3   a5 b5 c5 d5 e5 f5 g5 h5
 y=4   a4 b4 c4 d4 e4 f4 g4 h4
 y=5   a3 b3 c3 d3 e3 f3 g3 h3
 y=6   a2 b2 c2 d2 e2 f2 g2 h2
 y=7   a1 b1 c1 d1 e1 f1 g1 h1
       x=0 ...                 x=7
```

### Forward direction

`front` always means toward the opponent's side of the board, not the direction a piece just moved.

| Color | Forward vector | Example |
|---|---:|---|
| White | `(0, -1)` | White front from `e4` is `e5` |
| Black | `(0, +1)` | Black front from `e5` is `e4` |

This definition is especially important for the Knight ability and Pawn ability.

### Distance

When an ability says `within N squares`, use Chebyshev distance:

```text
max(abs(dx), abs(dy)) <= N
```

When an ability says `adjacent`, use Chebyshev distance exactly 1:

```text
max(abs(dx), abs(dy)) == 1
```

This means adjacent includes all 8 surrounding squares: orthogonal and diagonal.

---

## 5. Core Chess Rules

Standard chess movement applies unless this document explicitly overrides it.

### Required normal chess features

- White moves first.
- Players alternate turns.
- A piece may not move onto a square occupied by an allied piece.
- A piece may capture an enemy piece on its destination square if its movement rules allow it.
- Sliding pieces cannot move through pieces or active wall squares.
- Knights jump over pieces and walls, but cannot land on an occupied allied square or active wall square.
- A player may make moves that would be illegal in orthodox chess because of check, pins, or exposed kings.
- A king may move onto attacked squares.
- The game does not detect check, checkmate, or stalemate.
- Castling requires unmoved king/rook and empty path squares; it does not check whether the king is in, passes through, or lands in check.
- En passant must follow normal chess restrictions.
- Pawn promotion must follow normal chess restrictions.

### King capture and win rule

Kings are capturable pieces. If a normal move or ability captures the opponent's king, the captured king is removed from the board and the capturing player wins immediately.

### No-check rule

The rules engine must not calculate check for move legality, game end, or ability legality. Attack maps may be added later as a debug or UI tool, but they must not restrict legal actions.

---

## 6. Global Ability Rules

### One use per original piece

Every original piece starts with one active ability use available.

- Each original king has one ability use.
- Each original queen has one ability use.
- Each original rook has one ability use.
- Each original bishop has one ability use.
- Each original knight has one ability use.
- Each original pawn has one ability use.

An ability is consumed only when it successfully resolves. Selecting an ability and cancelling target selection does not consume it.

### Promoted pieces get no ability

When a pawn promotes into a queen, rook, bishop, or knight, the promoted piece has no active ability.

Important implementation rule:

- A promoted queen cannot use an ability.
- A promoted rook cannot use an ability.
- A promoted bishop cannot use an ability.
- A promoted knight cannot use an ability.
- A pawn that promotes loses any unused ability.

### Original piece identity

Track each physical piece with a stable unique ID.

Example IDs:

```text
W_KING_1
W_QUEEN_1
W_ROOK_A1
W_ROOK_H1
W_BISHOP_C1
W_BISHOP_F1
W_KNIGHT_B1
W_KNIGHT_G1
W_PAWN_A2
...
B_PAWN_H7
```

The ability-use flag belongs to this physical piece ID, not merely to a square or piece type.

### Ability timing categories

There are four categories of abilities:

| Category | Pieces | Meaning |
|---|---|---|
| Instead-of-moving ability | King, Rook, Bishop | The piece uses its ability as the player's action for the turn. The activating piece does not also make a normal move. |
| Queen compound ability | Queen | The queen opts into the ability, makes a normal queen move, then must command a nearby allied piece before the turn can end. |
| Targeted movement ability | Pawn | The pawn uses its ability from its current square, then the UI shows final reachable ability destinations. |
| After-normal-move ability | Knight | The piece first makes a legal normal move. Then it may optionally activate its ability if the trigger condition is satisfied. |

### Ability chaining

Abilities cannot trigger other abilities unless explicitly stated.

Examples:

- If the queen ability commands a pawn, that pawn may make the commanded move, but it may not then activate its own ability.
- If the queen ability commands a knight, that knight may make the commanded move, but it may not then activate its own ability.
- If a pawn uses its ability, it chooses one highlighted final destination and resolves the full ability move as its turn action.

### Abilities and king capture

Abilities use the same no-check legality model as normal moves. They are not filtered by whether either king is attacked before or after resolution.

If an ability captures the opponent's king, the acting player wins immediately. If an ability moves the acting player's king onto a square that an enemy piece could capture next turn, that move is still legal.

### Ability effect expiration

Temporary effects expire at the start of the effect owner's next turn, before that player selects an action.

Effects with this expiration timing:

- Rook ability wall.
- Bishop ability protection.

If the source piece is captured before the effect expires, the effect still remains until its normal expiration time.

---

## 7. Ability Summary

All abilities are once per original piece per game. Promoted pieces do not receive abilities.

### King Ability

- **Timing:** Instead of moving.
- **Effect:** Swap with the nearest allied non-king piece.

### Queen Ability

- **Timing:** Opt in before moving the queen.
- **Effect:** The queen first makes one normal legal queen move. After that move resolves, the player must choose one allied piece within 2 squares of the queen's new square. That piece immediately makes one legal non-castling normal move. Captures are allowed.

### Rook Ability

- **Timing:** Instead of moving.
- **Effect:** Place a temporary wall on one adjacent empty square until the start of your next turn.

### Bishop Ability

- **Timing:** Instead of moving.
- **Effect:** Choose one adjacent allied non-king piece. It becomes uncapturable until the start of your next turn.

### Knight Ability

- **Timing:** After a legal normal knight move.
- **Effect:** If an enemy piece is directly in front of the knight after landing, the knight may capture it by moving one square forward. Capturing the enemy king wins the game.

### Pawn Ability

- **Timing:** Activated from the selected pawn before moving.
- **Effect:** Show all legal final destinations reachable by making one legal normal pawn move followed by one additional non-capturing forward square. The player chooses a blue destination, the pawn moves there, and the ability is consumed.

---

## 8. Detailed Ability Specs

## 8.1 King Ability

### Flavor

When cornered, the king escapes danger by swapping positions with the nearest loyal piece.

### Trigger

The king ability may be used on the active player's turn if the original king's ability is unused.

### Timing

Instead of the king making a normal move.

### Target

The target must be the nearest allied non-king piece.

Nearest is calculated using Chebyshev distance from the king's current square.

Rules for ties:

- If multiple allied non-king pieces are equally nearest, the player may choose any of those tied nearest pieces.
- The player may not choose a farther allied piece while a nearer allied non-king piece exists.

### Validation

The king ability is legal only if all of these are true:

1. The king's ability is unused.
2. The king is an original king.
3. At least one allied non-king piece exists on the board.
4. The chosen target is one of the nearest allied non-king pieces.
5. The target square is not occupied by a wall.
6. The swap does not capture any piece.

### Resolution

When activated:

1. Store the king's current square.
2. Store the target allied piece's current square.
3. Move the king to the target's square.
4. Move the target allied piece to the king's old square.
5. Set the king's `ability_used = true`.
6. End the current player's turn.

### Special notes

- The swap ignores intervening pieces because it is a teleport/swap ability.
- The swap ignores whether either final square is attacked.
- The king ability can target promoted allied pieces as normal allied non-king pieces. The promoted piece simply does not have its own ability.

---

## 8.2 Queen Ability

### Flavor

The queen repositions, then orders a nearby ally to reposition immediately.

### Trigger

The queen may activate her ability on the player's turn if her ability is unused.

### Timing

Before moving the queen.

After the player chooses to use the queen's ability:

1. The queen must make one legal normal queen move.
2. The player cannot cancel the ability after the queen moves.
3. The player must then choose a valid allied target within 2 squares of the queen's new square.
4. The chosen allied target must make one legal non-castling normal move. Captures are allowed.
5. The turn ends after the commanded move resolves.

### Target

After the queen moves, choose one allied piece within 2 squares of the queen's new square, using Chebyshev distance.

Target rules:

- The target may be any allied piece except the queen who is using the ability.
- The target may be the allied king. The bonus move follows movement and occupancy rules only.
- The target may be a promoted piece. Promoted pieces still have no ability; they may only make the commanded move.

### Commanded move

The commanded target immediately makes one legal non-castling normal move. Captures are allowed.

The commanded move:

- Must follow the target piece's normal movement rules.
- Can capture enemy pieces using the target piece's normal capture rules.
- Cannot move onto an allied occupied square.
- Cannot move onto a wall square.
- Does not check whether the acting player's king is attacked after the move.
- Cannot be castling.
- Cannot trigger the target's own ability.

Pawn-specific queen ability rules:

- A commanded pawn may move one square forward if legal.
- A commanded pawn may move two squares forward from its starting rank if both squares are empty and all normal conditions are met.
- A commanded pawn may capture diagonally if a normal pawn capture is legal.
- A commanded pawn may capture en passant if a normal en passant capture is legal.
- A commanded pawn may promote if the commanded move reaches the final rank. The promoted piece receives no ability.

### Validation

The queen ability is legal only if all of these are true:

1. The activating queen is an original queen with `ability_used = false`.
2. The queen has at least one legal normal queen move that either captures the enemy king or leaves at least one valid command target afterward.
3. After the queen moves, the selected target is allied and within 2 squares of the queen's new square.
4. The selected target is not the activating queen.
5. The selected target has at least one legal non-castling normal move.
6. The chosen commanded move is movement-legal under the no-check rules.

### Resolution

When activated:

1. Player opts into the queen ability.
2. Player chooses a legal normal queen move.
3. Move the queen to the chosen destination.
4. Player chooses one valid allied target within 2 squares of the queen's new square.
5. Player chooses one legal non-castling commanded move for that target.
6. Move the target piece to the destination square.
7. Handle promotion if a pawn reaches the final rank.
8. Set the queen's `ability_used = true`.
9. End the current player's turn.

If the queen captures the enemy king during the queen-move step, the game ends immediately.

---

## 8.3 Rook Ability

### Flavor

The rook creates a temporary defensive wall on a nearby square.

### Trigger

The rook may activate its ability on the player's turn if its ability is unused.

### Timing

Instead of the rook making a normal move.

The rook remains on its square.

### Target

Choose one adjacent empty square.

Adjacent means any of the 8 surrounding squares.

The target square must be:

- On the board.
- Empty of pieces.
- Empty of other walls.

### Wall behavior

The wall is a temporary board object, not a chess piece.

A wall:

- Blocks movement.
- Blocks sliding line-of-sight attacks from rooks, bishops, and queens.
- Blocks king movement onto that square.
- Blocks pawn movement onto that square.
- Blocks pawn captures onto that square because it is not a piece.
- Blocks knight landing, although knights may jump over it.
- Cannot be captured.
- Cannot be commanded.
- Cannot be protected by the bishop ability.
- Cannot be targeted by abilities unless a future ability explicitly says it can target walls.

### Expiration

The wall lasts until the start of the wall owner's next turn.

At the start of that turn, before the player selects any action, remove the wall.

### Validation

The rook ability is legal only if all of these are true:

1. The activating rook is an original rook with `ability_used = false`.
2. The target square is adjacent.
3. The target square is empty.
4. The target square has no active wall.
5. The placement is otherwise legal under the no-check rules.

### Resolution

When activated:

1. Create a `WallEffect` object on the target square.
2. Set its owner to the active player.
3. Set its expiration to the start of that owner's next turn.
4. Set the rook's `ability_used = true`.
5. End the current player's turn.

---

## 8.4 Bishop Ability

### Flavor

The bishop grants divine protection to a nearby ally.

### Trigger

The bishop may activate its ability on the player's turn if its ability is unused.

### Timing

Instead of the bishop making a normal move.

The bishop remains on its square.

### Target

Choose one adjacent allied non-king piece.

Adjacent means any of the 8 surrounding squares.

Important king-target rule:

- The bishop ability cannot target a king. Kings must remain capturable so the king-capture win condition stays clear.

### Effect

The target piece becomes uncapturable until the start of the ability owner's next turn.

An uncapturable piece:

- Cannot be captured by normal movement.
- Cannot be captured by the knight ability.
- Cannot be captured en passant if the protected piece is a pawn and en passant would otherwise apply.
- Still occupies its square normally.
- Still blocks movement normally.
- Can still be attacked for display/debug purposes, but capture actions against it are illegal.
- Can still be affected by movement-blocking board effects such as walls.

### Expiration

The protection lasts until the start of the bishop ability owner's next turn.

At the start of that turn, before the player selects any action, remove the bishop ability protection.

### Validation

The bishop ability is legal only if all of these are true:

1. The activating bishop is an original bishop with `ability_used = false`.
2. The target is allied.
3. The target is not a king.
4. The target is adjacent.
5. The target is not already protected by the bishop ability.
6. The activation is otherwise legal under the no-check rules.

### Resolution

When activated:

1. Add a protection effect to the target piece.
2. Set its owner to the active player.
3. Set its expiration to the start of that owner's next turn.
4. Set the bishop's `ability_used = true`.
5. End the current player's turn.

---

## 8.5 Knight Ability

### Flavor

After leaping into position, the knight performs a forward strike.

### Trigger

After an original knight makes a legal normal knight move, it may activate its ability if an enemy piece is directly in front of the knight's landing square.

### Timing

After the knight completes a legal normal knight move, before the turn ends.

The player should receive a prompt only if the knight ability is available.

### Front square

The front square is calculated using the knight's color, not the direction of the knight's previous move.

```text
front_square = knight_square + forward_vector_for_knight_color
```

White front is toward Black's back rank. Black front is toward White's back rank.

### Target

The front square must contain an enemy piece.

The ability cannot target:

- Empty squares.
- Allied pieces.
- Walls.
- Bishop-ability-protected pieces.

### Capture movement

When the knight ability is used, the knight moves one square forward onto the target's square and captures the enemy piece there.

This means the knight's full turn action is:

```text
normal knight move -> optional one-square forward ability capture
```

### Validation

The knight ability is legal only if all of these are true:

1. The knight is an original knight with `ability_used = false`.
2. The knight has just completed a legal normal knight move.
3. The front square is on the board.
4. The front square contains an enemy piece.
5. The enemy piece is not protected by the bishop ability.
6. The ability capture is movement-legal under the no-check rules.

The initial normal knight move must be legal by itself. Then the ability capture must also be legal. If the target is the enemy king, the game ends immediately after the capture.

### Resolution

When activated:

1. Identify the front square after the knight's normal move.
2. Remove the enemy piece on that front square.
3. Move the knight onto that front square.
4. Set the knight's `ability_used = true`.
5. End the current player's turn.

If the player declines to use the knight ability, the knight remains on the normal knight-move landing square, the ability remains unused, and the turn ends.

---

## 8.6 Pawn Ability

### Flavor

The pawn pushes forward with extra momentum as a committed ability move.

### Trigger

An original pawn may activate its ability from its current square if at least one final ability destination is legal.

### Timing

Instead of making a normal pawn move.

The player selects the pawn, clicks `Use Ability`, then chooses one highlighted blue final destination.

### Ability movement

The pawn ability is resolved as:

```text
one legal normal pawn move -> one additional non-capturing forward square
```

The highlighted destination is the final square after both parts resolve.

The additional forward square:

- Cannot capture.
- Requires the square directly ahead to be on the board.
- Requires the square directly ahead to be empty.
- Cannot move onto a wall.
- Does not check whether the acting player's king is attacked after the move.

### Legal base moves

The base normal pawn move can be:

- One-square forward pawn move.
- Two-square starting pawn move.
- Diagonal pawn capture.
- En passant capture.

### Promotion interaction

Promotion is handled as follows:

1. If a possible base normal pawn move would promote immediately, that base move is not an ability option.
2. If the pawn reaches the final rank because of the additional ability step, it promotes after the ability resolves.
3. The promoted piece receives no ability.
4. The pawn's ability is consumed when the ability resolves.

Examples:

- White pawn on `e2` can use its ability to reach `e4` through `e3` if both squares are empty.
- White pawn on `e2` can also use its ability to reach `e5` through a legal `e2-e4` base move if `e3`, `e4`, and `e5` are empty.
- White pawn on `e6` can use its ability to reach `e8` through `e7` if `e7` and `e8` are empty. It then promotes on `e8`; the promoted piece has no ability.
- White pawn on `e7` cannot use its ability through `e8` as a base move because the base move would promote immediately.

### Validation

The pawn ability is legal only if all of these are true:

1. The pawn is an original pawn with `ability_used = false`.
2. The selected base pawn move is legal under normal no-check movement rules.
3. The selected base pawn move does not promote.
4. The additional forward square is on the board.
5. The additional forward square is empty after the base move resolves.
6. The additional forward square has no wall.
7. The full ability movement is legal under the no-check rules.

### Resolution

When activated:

1. Apply any capture from the base pawn move.
2. Move the pawn to the final highlighted destination.
3. Set the pawn's `ability_used = true`.
4. If the pawn reaches the final rank, prompt for promotion.
5. Promote the pawn into the chosen piece type if applicable.
6. End the current player's turn.

If the player enters ability targeting and cancels or selects a different piece, the ability remains unused.

---

## 9. Turn Structure

Each turn should follow this state sequence.

```text
START_TURN
  -> expire temporary effects owned by active player
  -> SELECT_ACTION

SELECT_ACTION
  -> player selects a piece
  -> player chooses normal move or available ability

NORMAL_MOVE_SELECTED
  -> validate move
  -> execute normal move
  -> if piece is Knight and post-move ability is available, go to POST_MOVE_ABILITY_PROMPT
  -> otherwise handle promotion/king capture/end turn

ABILITY_SELECTED
  -> if queen ability, enter QUEEN_ABILITY_MOVE
  -> if other target-based ability, enter ABILITY_TARGETING
  -> validate ability action
  -> execute ability
  -> handle promotion/king capture/end turn

QUEEN_ABILITY_MOVE
  -> player chooses one legal queen move highlighted for the ability
  -> move queen without switching turns
  -> if queen captured the enemy king, enter GAME_OVER
  -> otherwise ability is locked in and cannot be cancelled
  -> player chooses a valid allied target near the queen
  -> player chooses that target's commanded move
  -> consume queen ability and end turn

POST_MOVE_ABILITY_PROMPT
  -> player may accept or decline
  -> if accepted, validate and execute ability
  -> if declined, ability remains unused
  -> handle promotion/king capture/end turn

PROMOTION_SELECTION
  -> if a pawn reached final rank, choose Queen, Rook, Bishop, or Knight
  -> created promoted piece has ability_eligible = false

END_TURN
  -> if a king was captured, enter GAME_OVER
  -> switch active player
```

### Turn start expiration order

At the start of a player's turn, before the player does anything:

1. Remove that player's expired walls.
2. Remove that player's expired bishop ability protection effects.
3. Allow the player to act.

---

## 10. Endgame Detection

The game has one win condition: capture the opponent's king.

### King capture

The active player wins immediately if their normal move or ability removes the opponent's king from the board.

Required behavior:

- Store the winner color.
- Stop accepting further moves or ability actions.
- Show a game-over message in the UI.
- Preserve the final board state for move log/debugging.

### No draw by stalemate

There is no stalemate rule. If a player has no movement-legal action, future handling may declare a draw or pass, but that is outside the current MVP. The current MVP should focus on king-capture victory.

### Legal action generation recommendation

Use a single `get_all_legal_actions(color)` method that returns both normal moves and ability actions for UI availability and future debugging. This method must not filter by check.

Current implementation note:

- `GameManager.get_all_legal_actions(color)` returns dictionaries describing normal moves and available ability actions.
- Queen ability entries include the queen move and, when needed, the commanded move.
- Knight ability entries include the required normal base move and the ability target.
- The method returns an empty list after game over.

---

## 11. Data Model

## 11.0 Project Structure

The project should keep game flow, rules, and visuals separate:

```text
scenes/main/          Playable entry scene.
scripts/app/         Scene bootstrap and board interaction wiring.
scripts/game/        Game flow, selection state, turns, and win detection.
scripts/rules/       Board state, piece data, move data, and move generation.
scripts/ui/          Visual board square and piece nodes.
```

Rules code must not depend on visual nodes. UI code may read rule data and call game-flow methods.

## 11.1 Enums

Recommended GDScript enums:

```gdscript
enum PieceColor { WHITE, BLACK }
enum PieceType { KING, QUEEN, ROOK, BISHOP, KNIGHT, PAWN }
enum AbilityType { ROYAL_ESCAPE, COMMAND, FORTRESS, SANCTUARY, CHARGE_STRIKE, ADVANCE, NONE }
enum EffectType { WALL, SANCTUARY }
enum GameMode { PLAYER_VS_PLAYER, PLAYER_VS_COMPUTER }
enum AudioToggle { OFF, ON }
enum TurnPhase { PRE_GAME_SETUP, START_TURN, SELECT_ACTION, SELECT_MOVE, ABILITY_TARGETING, POST_MOVE_ABILITY_PROMPT, PROMOTION_SELECTION, COMPUTER_THINKING, GAME_OVER }
```

## 11.1.1 GameConfig

Store pre-game choices separately from board/rule state.

```gdscript
class_name GameConfig

var game_mode: GameMode = GameMode.PLAYER_VS_PLAYER
var human_color: PieceColor = PieceColor.WHITE
var bgm_enabled: bool = true
var sfx_enabled: bool = true
var piece_skin_id: String = "default"
```

`GameConfig` should be read by UI/audio/AI systems. It should not be required by pure move generation except where turn ownership matters for player-vs-computer.

## 11.2 PieceData

Every piece should be represented by rule data separate from its visual node.

```gdscript
class_name PieceData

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
var sanctuary_protected: bool = false
var sanctuary_owner: PieceColor
```

### Ability eligibility rule

At creation:

```gdscript
if is_promoted:
    ability_type = AbilityType.NONE
    ability_eligible = false
    ability_used = true
else:
    ability_type = ability_for_piece_type(type)
    ability_eligible = true
    ability_used = false
```

## 11.3 BoardState

Recommended fields:

```gdscript
class_name BoardState

var pieces_by_id: Dictionary[String, PieceData]
var piece_at: Dictionary[Vector2i, String]
var active_color: PieceColor
var fullmove_number: int = 1
var halfmove_clock: int = 0
var en_passant_square: Vector2i = Vector2i(-1, -1)
var castling_rights: Dictionary
var active_effects: Array[EffectData]
var move_history: Array[ActionRecord]
```

## 11.4 WallEffect

```gdscript
class_name WallEffect

var type: EffectType = EffectType.WALL
var square: Vector2i
var owner: PieceColor
var source_piece_id: String
var expires_at_start_of_owner_turn: bool = true
```

## 11.5 SanctuaryEffect

```gdscript
class_name SanctuaryEffect

var type: EffectType = EffectType.SANCTUARY
var target_piece_id: String
var owner: PieceColor
var source_piece_id: String
var expires_at_start_of_owner_turn: bool = true
```

## 11.6 MoveAction

```gdscript
class_name MoveAction

var piece_id: String
var from_square: Vector2i
var to_square: Vector2i
var captured_piece_id: String = ""
var is_capture: bool = false
var is_castle: bool = false
var is_en_passant: bool = false
var promotion_type: PieceType
var has_promotion: bool = false
```

## 11.7 AbilityAction

```gdscript
class_name AbilityAction

var source_piece_id: String
var ability_type: AbilityType
var target_piece_id: String = ""
var target_square: Vector2i = Vector2i(-1, -1)
var bonus_move: MoveAction = null
var compound_base_move: MoveAction = null
var captured_piece_id: String = ""
```

---

## 12. Recommended Godot Project Structure

```text
res://
  scenes/
    Main.tscn
    Board.tscn
    Square.tscn
    PieceView.tscn
    UI.tscn
    PromotionDialog.tscn
    AbilityPrompt.tscn
  scripts/
    main/
      GameManager.gd
      InputController.gd
    rules/
      BoardState.gd
      PieceData.gd
      EffectData.gd
      MoveAction.gd
      AbilityAction.gd
      MoveGenerator.gd
      AttackMap.gd
      RulesValidator.gd
      AbilityManager.gd
      CheckDetector.gd
      GameSerializer.gd
    ui/
      BoardView.gd
      SquareView.gd
      PieceView.gd
      AbilityPanel.gd
      MoveLogView.gd
      PromotionDialog.gd
    tests/
      TestMoveGeneration.gd
      TestAbilities.gd
      TestCheckmate.gd
```

### Separation rule

The rules engine must not depend on visuals.

Good:

```text
BoardState + MoveGenerator + AbilityManager -> pure game logic
BoardView + PieceView -> visual representation only
GameManager -> coordinates between logic and UI
```

Avoid putting move legality directly inside `PieceView.gd`.

---

## 13. Core Rules Functions

## 13.1 Board helpers

```gdscript
func is_on_board(square: Vector2i) -> bool
func get_piece_at(square: Vector2i) -> PieceData
func is_empty(square: Vector2i) -> bool
func is_wall_at(square: Vector2i) -> bool
func is_blocked(square: Vector2i) -> bool # piece or wall
func get_forward_vector(color: PieceColor) -> Vector2i
func chebyshev_distance(a: Vector2i, b: Vector2i) -> int
```

## 13.2 Move generation

```gdscript
func get_pseudo_legal_moves(piece: PieceData, board: BoardState) -> Array[MoveAction]
func get_legal_moves(piece: PieceData, board: BoardState) -> Array[MoveAction]
func get_all_legal_normal_moves(color: PieceColor, board: BoardState) -> Array[MoveAction]
```

Pseudo-legal moves follow piece movement and occupancy rules. In this no-check variant, legal normal moves are pseudo-legal moves with wall and bishop ability protection restrictions applied, but they are not filtered by king safety.

## 13.3 Capture and game-over detection

```gdscript
func move_captures_king(move: MoveAction) -> bool
func is_king_captured(color: PieceColor, board: BoardState) -> bool
func get_winner(board: BoardState) -> PieceColor
```

Game-over detection is based on king capture only. Attack detection may exist for UI/debugging later, but it must not affect move legality.

Bishop ability protection does not remove the fact that a piece is attacked. It only prevents capture actions against the protected piece.

## 13.4 Ability generation

```gdscript
func get_available_ability_actions(piece: PieceData, board: BoardState) -> Array[AbilityAction]
func can_use_ability(piece: PieceData, board: BoardState) -> bool
func validate_ability_action(action: AbilityAction, board: BoardState) -> bool
func apply_ability_action(action: AbilityAction, board: BoardState) -> void
```

## 13.5 All legal actions

```gdscript
func get_all_legal_actions(color: PieceColor) -> Array[Dictionary]
```

This returns dictionaries that identify the action kind and include the relevant `MoveAction` values or target metadata. Compound abilities can include more than one move.

Use this for:

- UI availability.
- Debugging move generation.
- Future computer opponent action selection.

---

## 14. Ability Implementation Algorithms

## 14.1 King ability algorithm

```text
function get_king_ability_actions(king, board):
    if king.ability_used: return []
    if king.is_promoted: return []

    allies = all allied non-king pieces on board
    if allies empty: return []

    min_distance = minimum Chebyshev distance from king.square to ally.square
    nearest_allies = allies where distance == min_distance

    actions = []
    for target in nearest_allies:
        if target.square has no wall:
            actions.append(KingAbilityAction(target_piece_id=target.id))

    return actions
```

## 14.2 Queen ability algorithm

```text
function get_queen_ability_moves(queen, board):
    if queen.ability_used: return []
    if queen.is_promoted: return []

    queen_moves = movement-legal normal queen moves
    valid_queen_moves = []

    for queen_move in queen_moves:
        simulated = clone board
        apply queen_move on simulated without switching turns
        if queen_move captures enemy king:
            valid_queen_moves.append(queen_move)
            continue

        moved_queen = simulated piece with queen.id
        targets = get_queen_ability_command_targets(moved_queen, simulated)
        if targets not empty:
            valid_queen_moves.append(queen_move)

    return valid_queen_moves

function get_queen_ability_command_targets(queen, board):
    targets = allied pieces within Chebyshev distance <= 2 of queen.square
    remove queen itself from targets
    keep only targets with at least one movement-legal non-castling normal move
    return targets
```

## 14.3 Rook ability algorithm

```text
function get_rook_ability_actions(rook, board):
    if rook.ability_used: return []
    if rook.is_promoted: return []

    actions = []
    for each adjacent square around rook.square:
        if not on board: continue
        if square contains piece: continue
        if square contains wall: continue

        actions.append(RookAbilityAction(target_square=square))

    return actions
```

## 14.4 Bishop ability algorithm

```text
function get_bishop_ability_actions(bishop, board):
    if bishop.ability_used: return []
    if bishop.is_promoted: return []

    actions = []
    for each adjacent square around bishop.square:
        target = piece at square
        if target does not exist: continue
        if target.color != bishop.color: continue
        if target.type == KING: continue
        if target already has bishop ability protection: continue

        actions.append(BishopAbilityAction(target_piece_id=target.id))

    return actions
```

## 14.5 Knight ability algorithm

The knight ability is generated after a chosen legal normal knight move.

```text
function get_knight_ability_after_move(knight, base_move, board_after_base_move):
    if knight.ability_used: return null
    if knight.is_promoted: return null

    front = knight.square + forward_vector(knight.color)
    if front not on board: return null

    target = piece at front
    if target does not exist: return null
    if target.color == knight.color: return null
    if target has bishop ability protection: return null

    return KnightAbilityAction(compound_base_move=base_move, captured_piece_id=target.id)
```

## 14.6 Pawn ability algorithm

The pawn ability is generated when the player selects an original pawn and clicks `Use Ability`.

```text
function get_pawn_ability_actions(pawn, board):
    if pawn.ability_used: return []
    if pawn.is_promoted: return []
    if pawn.type != PAWN: return []

    actions = []
    forward = forward_vector(pawn.color)

    for base_move in legal normal pawn moves for pawn:
        if base_move promotes: continue

        final_square = base_move.to_square + forward
        if final_square not on board: continue
        if final_square contains wall: continue
        if final_square contains a piece after base_move resolves: continue

        action = PawnAbilityAction(
            source_piece_id=pawn.id,
            base_move=base_move,
            target_square=final_square
        )
        if final_square is promotion rank:
            action.requires_promotion = true
        actions.append(action)

    return actions
```

---

## 15. UI and UX Requirements

The primary desktop viewport target is 1920x1080. The playable board must fit fully inside the viewport without clipping at the bottom edge. The board should scale to the largest square that fits the current window while leaving room for the right-side game panel.

## 15.0 Pre-game setup

Before the board is shown, the player should see a setup screen.

Required controls:

- Game mode selector:
  - `Player vs Player`
  - `Player vs Computer`
- Side selector for player-vs-computer:
  - Human as White.
  - Human as Black.
- BGM toggle.
- Sound effects toggle.
- Theme selector.
- Start game button.

Current implementation note:

- The setup screen exists before play starts.
- The setup screen is a centered full-screen overlay with scroll support so controls remain reachable in shorter windows.
- Player-vs-computer can be selected and its human color can be stored, but computer turn execution remains a later phase.
- BGM and sound-effect toggles are stored as settings. Final audio playback/assets are part of polishing.
- Theme selection is applied immediately and at match start.
- The setup screen includes a detected-themes status line and a refresh button for newly added theme folders.

The setup screen must apply choices before the first turn begins. The current MVP can keep player-vs-computer disabled or marked as unavailable until the late AI milestone is implemented, but the final game must support it.

### Pre-game state rules

- Audio toggles should persist for the current session.
- Theme skin selection should apply to all pieces, including promoted pieces.
- Changing skin must not affect piece identity, ability state, move legality, or save/load data.
- Game mode must be stored separately from rule state.

## 15.1 Main board UI

The board should show:

- Standard chess board squares.
- Piece sprites or simple piece icons.
- Active player's turn.
- Selected piece.
- Legal normal moves for selected piece.
- Available ability targets for selected piece.
- Used ability indicator per piece.
- Active wall squares.
- Bishop-ability-protected pieces.
- Game-over indicator when a king has been captured.

## 15.2 Piece selection behavior

When the player clicks a piece they own:

1. Highlight legal normal moves.
2. If its ability can currently be activated, show an ability button or ability highlight.
3. If ability is unavailable, explain why in a small tooltip or status label.

Recommended unavailable reasons:

- `Ability already used.`
- `Promoted pieces have no ability.`
- `No valid target.`
- `Game is over.`

## 15.3 Targeted ability UX

For King, Rook, Bishop, and Pawn:

1. Player selects the piece.
2. Player clicks `Use Ability`.
3. UI enters ability targeting mode.
4. Valid targets or final destinations are highlighted in blue.
5. Player selects a target.
6. Ability resolves.
7. Turn ends.

## 15.4 Queen Ability UX

For Queen:

1. Player selects the queen.
2. Player clicks `Use Ability`.
3. UI highlights legal queen ability destinations in blue.
4. Player chooses one highlighted queen move.
5. The queen moves and the ability becomes locked in.
6. UI highlights valid allied command targets within 2 squares of the queen's new square.
7. Player chooses the target and then the target's commanded destination.
8. The commanded move resolves, the queen ability is consumed, and the turn ends.

## 15.5 Post-move ability UX

For Knight:

1. Player selects the piece.
2. Player makes a normal legal move.
3. If the ability is available after landing, show a prompt:
   - `Use Ability?`
4. If player accepts, resolve ability and consume it.
5. If player declines, turn ends and the ability remains unused.

## 15.6 Promotion UX

When a pawn reaches the final rank:

1. Show promotion dialog.
2. Allow Queen, Rook, Bishop, or Knight.
3. Create promoted piece with no ability.
4. Show no ability icon for promoted piece.

## 15.7 Move log UX

Record normal moves and abilities in readable notation.

Suggested examples:

```text
1. e4
1... e5
2. Ng1-f3 + Ability x f4
3. Bishop ability on Knight g1
4. Rook ability on e4
5. King ability with Rook h1
6. Queen ability: Qd1-d3, Pawn d2-d4
```

Exact notation can be refined later, but it must distinguish normal moves from abilities.

## 15.8 Audio UX

Audio is optional for rules clarity but required for the final game.

Required audio controls:

- BGM on/off toggle.
- Sound effects on/off toggle.

Recommended sound events:

- Piece selected.
- Normal move.
- Capture.
- King capture/game over.
- Ability activated.
- Ability resolved.
- Ability target rejected.
- Promotion selected.
- Wall/protection expiration.

Audio must not block turn flow or rules resolution. Muting sound effects must silence all non-music sounds. Muting BGM must stop or pause music without changing sound-effect state.

Ability sound effects should be added during final polishing. Each ability may share one generic sound at first, with more specific ability sounds added later if desired. Sound playback must happen after rule validation succeeds, not when the player merely enters targeting mode.

## 15.7.1 Ability Animation UX

Ability animations should be added during final polishing.

Recommended animation events:

- Ability targeting begins.
- Ability resolves successfully.
- Ability target is rejected.
- Temporary wall appears.
- Temporary wall expires.
- Protection appears on a piece.
- Protection expires.
- Post-move ability prompt appears.
- Post-move ability is accepted.
- Post-move ability is skipped.

Animations must never hide final board state, delay rules resolution in a way that causes input bugs, or make piece positions unclear. The board should update deterministically first; animation can visually follow or accompany the resolved state.

## 15.8 Themes

The game should support selectable themes before the match starts.

Minimum final requirement:

- At least two themes.
- A default readable theme.
- A second alternate theme with distinct visual, audio, and animation style.
- Theme selection applies consistently to both players.
- Promoted pieces use the selected theme's skin and remain abilityless.
- Move sounds and ability sounds are loaded from the selected theme.

Themes are presentation only. Skins, sounds, and animations must not encode hidden gameplay information or affect rule state.

### Theme folder contract

Each theme should live in:

```text
assets/<theme_id>/
```

The folder name is the theme ID used by code. Every direct subfolder under `assets/` that contains `skins/` or `audio/` is auto-discovered for the setup Theme dropdown. `assets/themes/<theme_id>/` is also supported as an alternate grouped location.

Preferred theme layout:

```text
assets/<theme_id>/
  skins/
  audio/
    bgm.ogg
    move/
    ability/
  animations/
```

Example: adding `assets/BA/` creates a selectable `BA` option in setup.

A complete `skins/` folder should use this preferred file list:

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

Loader behavior:

- Preferred names use underscores, such as `white_queen.png`.
- The loader also accepts matching names with spaces or dashes, such as `white queen.png` or `white-queen.png`.
- Supported image extensions are `.png`, `.jpg`, `.jpeg`, and `.webp`.
- If Godot's imported texture cache is invalid, the game tries to load the image file directly.
- Legacy `assets/piece_skins/<theme_id>/` folders are supported as fallback during migration.

Audio behavior:

- Supported audio extensions are `.ogg`, `.wav`, and `.mp3`.
- BGM is loaded from `audio/bgm.<ext>`.
- Move sounds are loaded from `audio/move/<piece_type>.<ext>`, such as `audio/move/queen.ogg`.
- Ability sounds are loaded from `audio/ability/<piece_type>.<ext>`, such as `audio/ability/queen.ogg`.
- Optional per-color files are supported with names such as `white_queen.ogg` and `black_pawn.ogg`.
- Generic fallback sounds can use `audio/move.<ext>` and `audio/ability.<ext>`.

Asset rules:

- Use transparent-background PNG files when possible.
- Recommended source size is 512x512.
- Keep the piece centered with even padding.
- Missing PNG files fall back to the built-in letter/circle drawing.
- Promoted pieces use the selected skin based on their promoted piece type.
- Skin rendering preserves aspect ratio and uses mipmap filtering so high-resolution art downscales cleanly into board tiles.
- Audio must not block rules resolution or turn flow.

Hot-swap workflow:

1. Replace files inside an existing theme folder, or add a new direct child folder under `assets/`.
2. Keep the exact skin and audio file names listed above.
3. Reopen or reimport the project in Godot if the editor does not auto-detect the changed images.

## 15.9 Computer opponent UX

Player-vs-computer mode should be implemented late, after all ability rules are stable.

Required behavior:

- Human can choose to play White or Black before starting.
- Computer takes its turn automatically.
- The UI should show when the computer is thinking.
- The player cannot move pieces during the computer turn.
- The computer must follow the same normal movement, ability, promotion, protection, wall, and king-capture rules as a human player.

---

## 16. Visual Design Guidance

The MVP can use simple placeholder art.

### Required visual states

| State | Visual requirement |
|---|---|
| Selected piece | Clearly highlighted square or outline. |
| Legal normal move | Highlight destination squares. |
| Legal capture | Highlight enemy piece or destination differently from quiet moves. |
| Ability available | Ability button visible or piece icon glow. |
| Ability used | Small dimmed icon, crossed icon, or status marker. |
| Wall | Obvious obstacle token on square. |
| Bishop ability | Shield/halo effect on protected piece. |
| Check | King square warning effect. |
| Last move | Optional but recommended highlight. |

### Visual priority

Rules clarity is more important than aesthetics. Avoid effects that hide the board or make piece positions unclear.

---

## 17. Save/Load Format

Use JSON for debug save/load.

Example structure:

```json
{
  "active_color": "WHITE",
  "fullmove_number": 12,
  "pieces": [
    {
      "id": "W_KING_1",
      "type": "KING",
      "color": "WHITE",
      "square": [4, 7],
      "has_moved": false,
      "is_promoted": false,
      "ability_type": "ROYAL_ESCAPE",
      "ability_eligible": true,
      "ability_used": false
    }
  ],
  "effects": [
    {
      "type": "WALL",
      "square": [4, 4],
      "owner": "WHITE",
      "source_piece_id": "W_ROOK_A1"
    }
  ],
  "castling_rights": {
    "white_kingside": true,
    "white_queenside": true,
    "black_kingside": true,
    "black_queenside": true
  },
  "en_passant_square": null,
  "move_history": []
}
```

---

## 18. Testing Requirements

## 18.1 General rule tests

Create automated tests for:

- Standard legal moves for every piece.
- Illegal moves blocked by allied pieces.
- Sliding pieces blocked by pieces.
- Sliding pieces blocked by walls.
- Knights jumping over walls but not landing on walls.
- King can move onto attacked squares because check is not enforced.
- Moves that expose the acting player's king are still legal.
- Capturing the opponent's king ends the game.
- Castling legal and illegal cases under no-check rules.
- En passant legal and illegal cases.
- Promotion creates abilityless piece.

## 18.2 Ability tests

### King ability tests

- Can swap with nearest allied non-king piece.
- Can swap even if the destination is attacked.
- If multiple nearest allies are tied, player can choose among tied allies.
- Cannot choose farther ally while nearer ally exists.
- Ability consumed after successful swap.

### Queen ability tests

- Original queen can opt into the ability, make a legal queen move, and then command an allied piece within 2 squares of the queen's new square.
- Promoted queen cannot use an ability.
- Queen ability destinations are only offered if the queen move captures the enemy king or leaves at least one valid command target afterward.
- After the queen moves during the ability, the player cannot cancel out and make a different normal action.
- Queen cannot command herself.
- Commanded move can capture using the commanded piece's normal capture rules.
- Commanded move cannot castle.
- Commanded pawn can move two squares from starting rank if legal.
- Commanded pawn can promote, and promoted piece has no ability.
- Queen ability cannot trigger the target's own ability.
- Queen ability does not perform check filtering.

### Rook ability tests

- Original rook can place wall on adjacent empty square.
- Promoted rook cannot place wall.
- Wall blocks rook, bishop, and queen line-of-sight.
- Wall blocks movement and landing.
- Knight can jump over wall but cannot land on wall.
- Wall expires at start of owner's next turn.
- Rook ability cannot be placed on occupied square.

### Bishop ability tests

- Original bishop can protect adjacent allied non-king piece.
- Promoted bishop cannot use an ability.
- Bishop ability cannot target king.
- Protected piece cannot be captured normally.
- Protected piece cannot be captured by the knight ability.
- Protected pawn cannot be captured en passant.
- Protection expires at start of owner's next turn.
- Bishop ability protection prevents captures but does not affect king-capture victory except by making protected non-king pieces uncapturable.

### Knight ability tests

- Original knight can use its ability after legal knight move if an enemy piece is directly in front.
- Promoted knight cannot use an ability.
- Front direction is based on color, not movement direction.
- Cannot activate if front square is empty.
- Cannot activate if front square has allied piece.
- Can activate against enemy king and wins immediately.
- Cannot activate against bishop-ability-protected piece.
- Knight ends on the captured piece's square.
- Ability consumed only if strike is accepted and resolved.
- If declined, ability remains unused.

### Pawn ability tests

- Original pawn can click `Use Ability` and see final ability destinations highlighted in blue.
- Promoted pieces cannot use an ability.
- Pawn ability can use a one-square pawn move as its base move.
- Pawn ability can use a two-square starting pawn move as its base move.
- Pawn ability can use a diagonal capture as its base move.
- Pawn ability can use en passant as its base move.
- Pawn ability's additional forward step cannot capture.
- Pawn ability's final destination cannot be occupied.
- Pawn ability's final destination cannot be a wall.
- If the base normal move would promote, that base move is not a pawn ability option.
- If pawn ability reaches final rank, promotion happens after the ability.
- Promoted piece has no ability.
- If ability targeting is cancelled, ability remains unused.

## 18.3 Pre-game, audio, and theme tests

- Player-vs-player can start a local hotseat game.
- Player-vs-computer setup stores the selected human color.
- BGM toggle disables and enables background music without affecting sound effects.
- Sound-effect toggle disables and enables non-music sound events without affecting BGM.
- Theme selection changes piece visuals and audio without changing rule state.
- Promoted pieces use the selected theme skin and have no ability.
- Starting a new game applies the currently selected setup options.

## 18.4 Computer opponent tests

Computer AI can be tested after the late AI milestone.

- Computer only acts on its own turn.
- Human input is ignored during computer thinking.
- Computer generates only legal actions under the no-check rules.
- Computer can use abilities only when legal.
- Computer can promote pawns.
- Computer can win by capturing the enemy king.
- Computer recognizes when the human has captured its king and stops acting.

---

## 19. Implementation Milestones

### Milestone 1: Board and pieces

- Create board scene.
- Create piece data and piece view.
- Initialize standard chess position.
- Click pieces and show square selection.

### Milestone 2: Normal chess rules

- Implement normal move generation.
- Implement no-check legal move generation.
- Implement king-capture win detection.
- Implement castling, en passant, and promotion.

### Milestone 3: Ability state system

- Add ability metadata to pieces.
- Display ability availability.
- Track ability usage.
- Ensure promoted pieces have no ability.

### Milestone 4: Core targeted and compound abilities

Implement and test:

1. King ability.
2. Queen two-step ability.
3. Rook ability.
4. Bishop ability.

### Milestone 5: Remaining movement abilities

Implement and test:

1. Knight post-move ability.
2. Pawn targeted ability.

### Milestone 6: Full action and game-over detection

- Update legal action generation to include abilities.
- Ensure normal moves and abilities can trigger king-capture victory.
- Stop accepting actions after game over.

Implementation status: complete for the current local player-vs-player rules surface.

### Milestone 7: Pre-game setup, audio, and themes

- Add pre-game setup screen.
- Add player-vs-player/player-vs-computer mode selector.
- Add human color selector for player-vs-computer.
- Add BGM on/off toggle.
- Add sound-effects on/off toggle.
- Add at least two selectable themes.
- Apply selected theme skin to all piece views and promoted pieces.
- Persist setup choices for the current session.

Implementation status: complete for setup settings, theme selection, and basic theme audio hooks. Final BGM/sound-effect assets remain in the polish phase.

### Milestone 8: Computer opponent

- Implement player-vs-computer turn flow.
- Disable human input during computer turns.
- Add basic deterministic AI action selection.
- Ensure AI can make normal moves.
- Ensure AI can use abilities.
- Ensure AI can promote.
- Ensure AI can win by king capture.
- Keep AI implementation separate from pure rules code.

### Milestone 9: Polish and debugging

- Add move log.
- Add tooltips.
- Add test position loader.
- Add save/load.
- Add simple visual effects.
- Add final BGM and sound-effect assets.
- Add ability sound effects.
- Add ability activation and resolution animations.
- Add final theme skin assets.

---

## 20. Non-Negotiable Acceptance Criteria

The implementation is not correct unless all of the following are true:

1. Every original piece has exactly one ability use.
2. Ability use is tracked per physical original piece, not per square or type.
3. Promoted pieces never have abilities.
4. A pawn that promotes loses unused ability.
5. The game never filters moves or abilities by check.
6. King ability works as an instead-of-moving nearest-allied-piece swap.
7. King ability only targets the nearest allied non-king piece, with tie choice allowed.
8. Queen ability starts with a normal queen move, then requires a commanded allied move before the turn ends.
9. Queen ability can command captures but cannot command castling or trigger the target's ability.
10. Rook ability creates a temporary wall that blocks movement and sliding attacks.
11. Bishop ability makes an adjacent allied non-king piece uncapturable until the start of the owner's next turn.
12. Knight ability uses color-based front direction, not the knight's movement direction.
13. Knight ability moves the knight onto the captured piece's square.
14. Pawn ability moves the pawn one extra square forward without capturing.
15. Temporary wall and protection effects expire at the start of their owner's next turn.
16. Capturing the opponent's king by normal move or ability ends the game.
17. The rules engine is separate from visual nodes.
18. The game includes player-vs-player and player-vs-computer modes.
19. Computer AI acts only on its own turn and uses the same legal action rules as human players.
20. The pre-game setup screen exposes game mode, human side for player-vs-computer, BGM toggle, sound-effects toggle, and theme selection.
21. BGM can be toggled independently from sound effects.
22. Sound effects can be toggled independently from BGM.
23. Themes are presentation only and never affect rule state.
24. There is no online multiplayer, random effect, ability cooldown, or extra ability in the MVP.

---

## 21. Common Edge Cases and Required Outcomes

Use these as fixed implementation outcomes. Do not reinterpret them during coding.

- **Nearest allied piece's square is attacked:** King ability can still use that piece because check is not enforced.
- **Multiple allied pieces are equally nearest to the king:** The player may choose any tied nearest legal target.
- **A piece captures the enemy king:** The captured king is removed and the capturing player wins immediately.
- **Queen ability commands a pawn to the final rank:** The pawn promotes; the promoted piece has no ability.
- **Queen ability commands a pawn that has unused ability:** The pawn may not use its own ability after the commanded move.
- **Rook wall is placed between an enemy rook and the allied king:** The wall blocks future sliding movement through that square, but there is no check state to resolve.
- **Wall is adjacent to a knight:** The knight may jump over it but may not land on it.
- **Bishop protects a pawn that could be captured en passant:** En passant capture is illegal while bishop ability protection is active.
- **Knight lands with the enemy king directly in front:** Knight ability may capture the king and win immediately.
- **Pawn uses its ability from its starting square:** Blue targets may include the final square after one-square base movement plus the ability step and the final square after two-square base movement plus the ability step, if all required squares are empty.
- **Pawn reaches the promotion rank through its ability:** Promote after the ability resolves; the promoted piece has no ability.
- **Pawn would reach the promotion rank through the base normal move:** That base move is not a pawn ability option.
- **Player starts targeting an ability then cancels:** Ability remains unused.
- **Player declines a post-move Knight prompt:** Ability remains unused.
- **Source rook/bishop is captured after creating a wall/protection effect:** The existing effect still lasts until normal expiration.

---

## 22. Suggested Debug Tools

Add developer-only tools early because ability chess has many rule edge cases.

Recommended debug tools:

- Load board from JSON.
- Print legal actions for active player.
- Show attack map overlay.
- Show ability availability overlay.
- Toggle coordinate labels.
- Show active effects list.
- Show piece IDs on hover.
- Reset game button.
- Undo last action button for local testing.

---

## 23. Suggested Initial Test Positions

Use these as manual test scenarios.

### King ability test

```text
White: King e1, Rook h1
Black: Rook e8
Side to move: White
Expected: King ability may swap with the nearest allied non-king piece. Attacked destination squares do not matter.
```

### Rook ability block test

```text
White: King e1, Rook d1
Black: Rook e8
Side to move: White
Expected: Rook d1 may use its ability only on adjacent empty squares. The wall blocks future movement and sliding line of sight, but it does not resolve check because check does not exist.
```

Better rook ability setup:

```text
White: King e1, Rook d2
Black: Rook e8
Side to move: White
Expected: Rook d2 can place wall on e2 if e2 is empty. The wall blocks the e-file line for future sliding movement.
```

### Bishop ability test

```text
White: King g1, Bishop f1, Knight g2
Black: Queen g5
Side to move: White
Expected: Bishop f1 can use its ability on Knight g2. Black cannot capture the protected knight until the start of White's next turn.
```

### Knight ability test

```text
White: Knight g1
Black: Pawn e4
Side to move: White
Move: Knight g1-f3
White front from f3 is f4, so this does not strike e4.
Expected: No knight ability unless enemy is on f4.
```

Correct knight ability setup:

```text
White: Knight g1
Black: Pawn f4
Side to move: White
Move: Knight g1-f3
Expected: White may use the knight ability to capture pawn f4, ending with knight on f4.
```

### Pawn ability test

```text
White: Pawn e2
Side to move: White
Action: Select pawn, click Use Ability
Expected: Blue targets include e4 if e3 and e4 are empty, and e5 if e3, e4, and e5 are empty. Clicking a blue target moves the pawn there and consumes the ability.
```

---

## 24. Future Expansion Ideas

These are not MVP requirements. They are only ideas for later.

- Optional cooldown mode instead of once-per-game mode.
- Draft mode where players choose ability sets before game start.
- Additional BGM tracks.
- Additional sound-effect packs.
- Additional theme packs.
- Multiple AI difficulty levels.
- Smarter AI search/evaluation.
- Online multiplayer.
- Replay viewer.
- Puzzle editor.
- Balance telemetry showing which abilities are used most often.
- Alternate board themes.

Do not implement these in the first version unless requested.

---

## 25. Final Build Instruction for Claude

When generating code from this document, Claude should:

1. Start with a clean Godot 4.x project.
2. Implement data-first rule logic before visuals.
3. Build normal chess legality first.
4. Add abilities only after normal chess works.
5. Keep all rules code testable without relying on scene nodes.
6. Use piece IDs to track ability state.
7. Treat promoted pieces as abilityless.
8. Add tests or debug scenes for every ability.
9. Avoid adding unrequested features.
10. Ask for clarification only if implementation is impossible without it.
