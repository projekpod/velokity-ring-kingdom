extends RefCounted

const Puzzle := preload("res://scripts/rings/ring_puzzle.gd")
const CONTINUE_MOVES := 5

var puzzle: Puzzle
var used_continue := false
var used_booster := false
var moves_used := 0
var result_exit_claimed := false
var _history: Array[Dictionary] = []


func _init(board: Puzzle) -> void:
	puzzle = board


func turn(ring: int, direction: int) -> bool:
	var previous := puzzle.snapshot()
	if not puzzle.turn(ring, direction):
		return false
	_history.append(previous)
	moves_used += 1
	return true


func can_rewind() -> bool:
	return puzzle.status == Puzzle.Status.PLAYING and not _history.is_empty()


func rewind() -> bool:
	if not can_rewind():
		return false
	used_booster = true
	puzzle.restore(_history.pop_back())
	moves_used -= 1
	return true


func can_continue() -> bool:
	return puzzle.status == Puzzle.Status.LOST and not used_continue


func continue_run() -> bool:
	if not can_continue():
		return false
	used_continue = true
	for previous in _history:
		previous.moves_left += CONTINUE_MOVES
	puzzle.add_moves(CONTINUE_MOVES)
	return true


func use_key(ring: int) -> bool:
	if not puzzle.align_key(ring):
		return false
	used_booster = true
	if ring in puzzle.pending:
		_keep_booster_release(ring)
	else:
		for previous in _history:
			previous.frozen[ring] = 0
			if puzzle.rings[ring].unsealed:
				previous.unsealed[ring] = 1
	return true


func use_hammer(ring: int) -> bool:
	if not puzzle.break_ring(ring):
		return false
	used_booster = true
	_keep_booster_release(ring)
	return true


func _keep_booster_release(ring: int) -> void:
	# Rewind restores player turns without reversing a subsequent paid booster.
	for previous in _history:
		previous.remaining.erase(ring)


func claim_result_exit() -> bool:
	if result_exit_claimed:
		return false
	result_exit_claimed = true
	return true
