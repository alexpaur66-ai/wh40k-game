extends RefCounted
## For the campaign's reports: the relics a campaign hero wears who has beaten every guard
## that holds one. guard_report.gd and hero_probe.gd use it for "relics=1".
##
## Which relic a guard gives is drawn when it is beaten, so there are many possible hauls;
## a report tries several (`kit` picks one) and gives the average. The rules themselves are
## the campaign's (Campaign.dress_hero), which dresses the ready-made heroes of a campaign
## begun at a later chapter the same way.

## How many hauls a report tries for one number.
const KITS := 10


## The relic pools on one player's side of each campaign map, chapter by chapter.
static func pools_by_chapter() -> Array:
	return Campaign.relic_pools()


## Gives `hero` what it would find at the guards of chapters 1 to `chapters` (a count: 0
## gives nothing), and has it wear the most valuable relic that fits each slot.
static func dress(gs: GameState, hero: Dictionary, chapters: int, kit: int) -> void:
	Campaign.dress_hero(gs, hero, chapters, kit)


## Puts on whatever in the pack is worth more than what is worn in a slot it fits.
static func wear_best(gs: GameState, hero: Dictionary) -> void:
	Campaign.wear_best(gs, hero)


## What the relics a hero wears are worth, in Requisition.
static func worth(hero: Dictionary) -> int:
	return Campaign.relics_worth(hero)
