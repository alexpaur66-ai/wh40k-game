class_name TacticalResolver
extends BattleResolver
## Fights a battle on the hex battlefield with the battle AI commanding both sides,
## with nothing on screen. The played battle (scripts/ui/tactical_scene.gd) runs the
## same rules with people at the controls; this is the version for tests, for balance
## tools, and for finishing a battle at once. Quick battles stay with AutoResolver,
## which also feeds the forecasts and the map's threat badges.


func resolve_now(battle: Dictionary) -> Dictionary:
	var tb := TacticalBattle.new(battle)
	tb.auto_finish()
	return tb.result()
