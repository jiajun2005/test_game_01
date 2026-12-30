extends RefCounted

var limit := 3
var remaining := 0

func reset() -> void:
	remaining = limit

func can_pay(amount: int) -> bool:
	return amount >= 0 and amount <= remaining

func pay(amount: int) -> bool:
	if not can_pay(amount): return false
	remaining -= amount
	return true
