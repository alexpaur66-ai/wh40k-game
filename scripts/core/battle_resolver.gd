class_name BattleResolver
extends RefCounted
## The one seam between the strategy map and battles. See docs/battle-interface.md.
##
## The map game builds a battle Dictionary, hands it to a resolver, and applies the
## result with GameState.finish_battle(battle, result). The alpha uses AutoResolver.
## A tactical battle mode can replace it by producing the same result shape.

## Emitted when a result is ready. Interactive resolvers emit it later; AutoResolver
## emits it straight away inside start().
signal finished(battle: Dictionary, result: Dictionary)


## Override in subclasses. Must eventually emit `finished` exactly once.
func start(battle: Dictionary) -> void:
	finished.emit(battle, resolve_now(battle))


## Synchronous resolution, used by tests and by the AI-free alpha. Override in subclasses.
func resolve_now(_battle: Dictionary) -> Dictionary:
	push_error("BattleResolver.resolve_now not implemented")
	return {}
