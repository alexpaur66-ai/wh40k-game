# 0076: The battlefield played as a new player: three findings, two fixed, and a fuzz

Date: 2026-12-20. No rule of the game changes: two buttons, one hint that no longer lies over the battlefield, and a test.

## Why

Since the rebuild began the battlefield took on thirteen pieces of rules in a few days (decisions 0062 to 0074), each with its own keys, plates and lines under the field, and no person has played them yet. Decision 0075 found the balance of played battles as close as it can be measured. Before more is added, the screen was gone through as a new player would meet it.

## How

- `tests/ui_tactical.gd -- shots=DIR` under xvfb: 84 stills of every piece on the real screen, each looked at for what overflows, what misleads and what is missing.
- A new test, `tests/ui_battle_fuzz.gd`: battles of random hero classes at a random Skirmish stage, with a person on one side or on both, played with random keys of the battlefield (W, D, C, O, G, E, P, F, H, Esc, Space), random clicks and hovers on enemies, on its own stacks and on any hex (off the field too), and now and then one of the buttons on the screen; after 160 such things the battle AI plays the battle out. It fails on any script error, on a battle that stops asking for orders, and on a result without a winner.

## What was found

1. **A hint about the map lay over the battlefield.** A hint card that belongs to no window (the first turn, a new week, a place, a band) stays until it is closed. When a battle opened before that, and the battlefield's own hint had been seen already or the card was younger than four seconds, the card stayed over the turn order for the whole battle. Fixed: `main._play_battle` and `main._present_battle` put such a card away when the battle opens (`Hints.clear()`); hints still waiting to be shown come again at their moment.
2. **A dark pact and the Chosen's blow had keys only.** The Oath, the Waaagh!, Chance for Glory and a Miracle die each have a button among the orders; a dark pact (P, decision 0069) and the Chosen striking hand to hand instead of walking out to fire (F, decision 0068) had none, so a person with the mouse could not give them. Fixed: the button "Pact  [P]" on the turn of a stack that may make a pact ("Pact sworn  [P]" while it is sworn), and "Strike  [F]" on the turn of Chosen with an enemy next to them ("Fire  [F]" while they are told to strike). The codex pages "Dark pacts" and "Specialists of the line" and the two showcases name the buttons.
3. **Buttons that come and go move the others.** The Oath's button leaves the column once the oath is sworn, and Automate and Speed move up a row; the Waaagh! and Glory do the same once spent. Left as it is: a column that always held every faction's buttons, most of them greyed, would say less.

The fuzz found nothing: 30 battles before the fixes (seeds 1 to 15 and 101 to 115; about 2,700 keys, clicks, hovers and presses) and 15 after them (seeds 201 to 215; about 1,400) ended with a winner and without a script error.

## Tests

- `tests/ui_tactical.gd`: a battle opened from the map with a hint about the map on the screen shows no such card on the battlefield.
- `tests/ui_pacts.gd`: the Pact button is offered, swears the pact and says so. `tests/ui_specialists.gd`: the Strike button is offered to the Chosen in a fight, plans the blow, and pressed again the walk out.
- `tests/ui_battle_fuzz.gd -- battles=40`: not in CI (about 5 seconds a battle); run it after a change to the battlefield screen.

## Still wrong

- Finding 3.
- On every turn of the Adepta Sororitas the line under the field says "No Miracle die is held. A die comes whenever one of your stacks is destroyed." It is true each time and long.
- The stills are of staged moments, and the fuzz knows script errors, not what a person finds confusing. A person's first evening with the battlefield will find what neither did.
