extends Node

const MAX_COINS := 2147483647

@onready var _save := get_node("/root/Save")
@onready var _events := get_node("/root/Events")


func balance() -> int:
	return _save.data.coins


func stars() -> int:
	return _save.data.stars


func earn(amount: int) -> bool:
	await _save.wait_for_pending_writes()
	return amount > 0 and amount <= MAX_COINS - balance() and await _set_balance(balance() + amount)


func spend(amount: int) -> bool:
	await _save.wait_for_pending_writes()
	return amount > 0 and amount <= balance() and await _set_balance(balance() - amount)


func _set_balance(value: int) -> bool:
	var snapshot: Dictionary = _save.data.duplicate(true)
	var earned := value > balance()
	snapshot.coins = value
	if await _save.commit(snapshot) != OK:
		return false
	_events.coins_changed.emit(value)
	if earned:
		_events.coins_earned.emit()
	return true
