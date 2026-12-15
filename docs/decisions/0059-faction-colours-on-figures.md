# 0059: The battle models stand in their faction's colours

Date: 2026-12-15

Saša, after playing the builds of 13 and 14 December (translated): "the units should be far more distinct by their look, nearly all of them look alike." Decision 0058 gave each unit the sign of its role and let hosts stand three ways. This is the other half: whose a figure is must be seen from its colour, at the size the battlefield draws it (25 to 90 pixels tall).

Looks only. No rule, number or AI choice changes.

## What was measured first

The pose sheets (`BM-<id>.png`) were all painted in one warm brown light. Of the 41 battle models of the four factions (32 units, 9 hero classes), measured on the idle pose's solid pixels:

- Every figure's saturation-weighted hue sat between 0 and 60 degrees: red-brown to ochre, whatever the faction.
- The factions' mean colours were four browns: Sororitas 111 85 69, Space Marines 102 85 73, Orks 111 87 61, Chaos 97 74 64. With lightness taken out, the two nearest factions were 0.020 apart.
- Share of a figure that is blue: Marines 8% on average, the least 0.1%. Share that is green: Orks 0.2%. Share that is violet: Chaos 6%.

So a Tactical Marine, a Chaos Marine, a Battle Sister and an Ork Nob were told apart by outline alone, and in a host of 60 not even by that.

## The grade

`tools/art/grade_figures.py` shifts what each faction's armour or skin is made of toward the faction's own colour and leaves the rest of the painting alone. The colours are the palettes of the art prompt V12 (decision 0055), which Saša asked for ("everything terribly red, especially Adepta Sororitas who should be black"):

| Faction | What changes | What stays |
|---|---|---|
| Space Marines | dull armour, and what blue there was, becomes the Chapter's blue (hue 218) | skin, gold, red cloth, parchment |
| Orks | olive and khaki skin (hue 40 to 112) turns 36 degrees toward green and richer | rust, hazard yellow, iron, leather |
| Sororitas | dark bronze armour goes to black; red cloth a little richer; pale hair a little lighter | skin, bright gold |
| Chaos | dull dark armour goes to black with violet in it (hue 268); red glows hotter | skin, brass, bone |

Chaos is "black, gunmetal, brass" in the palettes; the violet is there so that it is not the Sisters' black (after the grade those two are still the nearest pair).

Every mask is soft: a pixel is graded by how much it belongs to "armour" or "skin", read from its hue, richness and lightness, so there is no edge between graded and kept. Skin is protected the same way and not by where it is: a dark-skinned Sister's face was measured (hue 17 to 24, richness 0.37 to 0.67) against her armour (richness 0.36, lightness 0.24) to set the Sisters' numbers, after a first try darkened her.

Neutral monsters are left as painted: they are nobody's army, and a player meets one family at a time. Their four families' mean colours are close to one another too (plague 107 88 65, cult 99 79 82, Necrons 102 97 77, Tyranids 121 99 97); grading them is a later step if they are found to look alike.

## Why baked into the pictures, not a shader

- All figures of a battle are drawn onto one canvas with one material (decision 0035: a host is batched rectangles), so a shader cannot be told per figure which faction it grades without splitting the batches.
- Shipping two sets (painted and graded) would add 6.7 MB for nothing: the painted ones can be made again from the sheets.
- A baked picture is the same everywhere the figure stands: the battlefield, the stronghold (TownMuster, TownLife), the hero and the workers on the world map, a hero's honour guard, the army places of the side panel (`UIKit`'s unit in an army place draws the idle pose). One change, no second place to keep in step.

The grade rewrites `assets/art/figures/<id>_<pose>.webp` in place (the silhouettes `_mask.webp` do not change: alpha is untouched). `tools/art/figure_grade.json` lists the figures done and the grade's version; a second run leaves those alone, and a run cut short loses nothing (the list is written after each figure). `tools/art/import_figures.py` takes a figure out of the list before it overwrites its first pose, and says to run the grade. The list is about the game's own folder only: poses read from another `--src` are graded whatever it says, and no record is kept of that folder.

To try other numbers: cut painted poses into a folder of their own (`import_figures.py --only <ids> --out /tmp/painted`) and grade them elsewhere (`grade_figures.py --src /tmp/painted --out /tmp/try --sheet /tmp/try.jpg`). To grade the game's figures again: bring the painted poses back (`python3 tools/art/import_figures.py --only <ids>`, or `git checkout 32e96fe -- assets/art/figures`), take the ids out of the list (the importer does), change the numbers, raise `VERSION`, run. A sheet repainted in its faction's colours needs no grade: leave its id out with `--only`.

One cost: the poses are decoded and saved once more at WebP quality 90. Looked at up close on all 41 (the tool's before/after sheet), no figure shows it.

## What it measures now

Same 41 figures, same counts:

| | before | after |
|---|---|---|
| Marines: share of a figure that is blue (mean, least) | 8%, 0.1% | 52%, 24% |
| Orks: share that is green | 0.2% | 12% (a Deff Dread with one grot in it: 2%) |
| Chaos: share that is violet | 6%, 0.2% | 47%, 16% |
| Sororitas: share that is black | 25%, 19% | 36%, 25%; blue, green and violet each under 1.5% |
| Least distance between two factions' mean colours (lightness out) | 0.020 | 0.042 |

Mean colours after: Sororitas 105 80 67, Space Marines 72 71 84, Orks 109 90 57, Chaos 90 66 65. The 205 files weigh 6.7 MB (were 6.4).

`tests/figure_colour_tests.gd` (run by `run_tests.gd` as `test_figure_colours`) reads the idle poses and holds these: every Marine figure at least a fifth blue, every Ork shows green, every Chaos figure a tenth violet, every Sister a fifth black and none of the three colours; each colour belongs to its faction five times over; and the list names every faction figure and no monster, so a newly imported sheet fails the test until it is graded.

## Seen

Stills of the same battles before and after (Marines against Orks, Marines against Chaos, Chaos against Sisters, 1600 x 900): the Marines' hosts and Dreadnoughts are blue with gold, the Orks green-skinned among rust, Chaos violet-black, the Sisters black and red. A Marine stronghold with its garrison: the figures match the town's blue roofs and banners.

## What this leaves

- **Sub-factions.** Every Marine is graded blue, also a Blood Angel or a White Scar; every Sister black, also the Bloody Rose. The interface already wears sub-faction colours (decision 0053). The armour of each faction is one clean hue now, which is what a sub-faction step needs: swap that one hue per sub-faction, either baked per sub-faction (about 1.6 MB a set) or baked on the GPU when a battle opens, as MapGround bakes the land (decision 0025). Not done here: it is a choice of its own.
- **Cards and portraits** are still the brown paintings. The small tokens of art prompt V12 (decision 0055, batches 144 to 149) are painted in these same palettes and will replace them at small sizes.
- **The cut-outs** (`assets/art/cutouts/`, decision 0020) are not graded: every faction unit and hero has a battle model, so none is shown.
- **Chaos Marines in a large host** still read warm from afar: their brass trim and bone are kept on purpose. If Saša finds them too close to the Sisters, the brass can be dulled in the grade.
- A repaint of the sheets in faction colours stays the better end (the rethink's choice 7); this is its cheap first step and needs no painting.
