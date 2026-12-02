extends "res://care/CareDirector.gd"

func request(value: String) -> bool:
	if value in ["feed", "bed"]:
		_say("The bowl and cozy bed are at home")
		return false
	return super.request(value)

func tick() -> void:
	if phase != "idle":
		super.tick()
		return
	ledger.advance(1.0)
	changed.emit()
	if externally_reserved: return
	if float(ledger.data.needs.fun) < 45 and float(ledger.data.clock) >= float(ledger.data.cooldowns.ball) and not room.ball.dragging:
		request("ball")
