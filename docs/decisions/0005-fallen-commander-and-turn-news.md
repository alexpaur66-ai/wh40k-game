# 0005: A won battle always counts, and the defender hears about it

Date: 2026-11-03

## Decision
- **A won battle always counts, even if the winning hero fell in it.** Before this, a stormed stronghold stayed with its owner and a purged lair kept its loot (with no guards left) whenever the attacking hero died while their troops finished the fight, and the report still said "Victory!". Now the stronghold changes hands and the lair pays out. The fallen hero's surviving troops garrison a stronghold they fought in (attacking or defending); anywhere else they scatter, because an army cannot travel without a hero. A fallen hero earns no experience from the fight.
- **The defending player gets the news at the start of their next turn** ("While you were away"): who attacked whom, whether the attack succeeded, and which heroes fell. Gifts of the Dark Gods rolled by a defending Chaos hero are reported there too, instead of on the attacker's screen. The messages are stored per player in the save (`players[i].news`), so save version 3; version 2 saves load and are upgraded.
- Walking into an empty enemy stronghold now ends the hero's movement at 0 instead of a negative number.
- Loading says why a save cannot be used (none, damaged, older or newer version) instead of always "no save".

## Why
- Found in the second pre-test review (2026-11-03). In hotseat play only the attacker sees a battle, so without the news the other player found their hero simply gone.
- Heroes 4 lets a hero-less army survive a fight; we have no hero-less armies, so the win has to be applied some other way. Garrisoning the survivors keeps the most value for the player without adding a new piece to the map.

## Not changed
- Hero-less armies and multi-hero armies remain for after the alpha.
