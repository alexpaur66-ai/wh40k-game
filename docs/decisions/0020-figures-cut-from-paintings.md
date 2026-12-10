# 0020: Battle figures cut from the paintings, animated in code

Date: 2026-12-09

## Decision
- **Until a unit's battle model is painted, it fights as the figure cut out of its own painting.** `tools/art/cut_figures.py` takes every unit and hero painting in `tools/art/painted.json`, lifts the figures out of the scene with BiRefNet (rembg's `birefnet-general`; isnet, which cuts the map objects, loses most of an Ork mob or a Chaos squad in these busy paintings), drops specks, lets a figure fade out where the painting's frame cut it (a Captain cut at the knees stands in ash instead of ending in a straight line), trims and scales it, and writes `assets/art/cutouts/<id>.webp` and its white silhouette `<id>_mask.webp`. `<id>` is the unit id or `hero_<class>` (`hero_<class>_02` for a hero's second painting, so a hero fights as the same painting as its portrait). `tools/art/cutouts.json` says which way each painting faces and how many figures a squad shows; the tool writes that into `scripts/ui/cutout_table.gd`.
- **A real battle model always wins.** `Art.figure(id)` (pose sheets `BM-*`, decision 0018) is asked first; only a unit without one uses `Art.cutout(id)`, and a unit with neither stays a card. Dropping a pose sheet in and running `tools/art/import_figures.py` is still all it takes.
- **One picture, animated in code** (`scripts/ui/figure_rig.gd`, FigureRig). The picture is laid on a strip of quads from the feet up, and every frame the rig bends it (the upper body more than the legs), squashes or stretches it from the feet, tips it about its feet or sinks it into the ground. It reads only what the battle's animations already set on a token (pose, lean, lift, offset, flash, burn, alpha, facing) and keeps its own clocks, so the battle's animation code did not change:
  - waiting: it breathes and sways a little;
  - marching: it leans into each stride, stretches as it rises and squashes when it lands (a jump-pack landing too);
  - striking: it crouches before the blow, bends far into the lunge and leaves a short smear behind it;
  - hit: its silhouette flashes white, it bends away from the blow and springs back;
  - falling: it topples backwards and bounces once, chars from the feet up and sinks; a machine shudders and sinks instead.
  A cut-out bends 1.7 times as far as the battle's lean, a real model 0.6 times (its poses already lean). Every figure has a thin dark outline from its silhouette, gold and pulsing for the one whose turn it is.
- **Squads show up to three figures.** A painting of one model (Seraphim, Stormboyz, Killa Kans...) stands three times in its hex, the ones behind a little smaller and darker; a painting that already shows a group stands once. Each time a squad loses a third of its models one of its figures falls where it stood, the back ones first, and a squad healed or raised gets them back; heroes and the biggest units stand alone. Saša's pose sheets paint a squad as a group of three, so a sheet stands once.
- **The first pose sheets (2026-12-09).** Saša's first 16 `BM-*` sheets from ChatGPT (Battle Sisters, Celestian Sacresants, Dominions, Novitiates, Retributors, Seraphim, the Exorcist, Paragon Warsuits, Scouts, Tactical Marines, Boyz, Chaos Space Marines and the Canoness, Captain, Chaos Lord and Warboss) are in `assets/art/figures/`. `tools/art/import_figures.py` now cuts them with BiRefNet too: isnet lost the whole death pose of the Boyz and the Seraphim, and the sheets' grey is too noisy for `--plain`. With the sheets came Saša's own Tactical Marines card (`U-tactical_marines`) and the hab outbreak (`O-HABBLOCK`), which replace their stand-ins.
- **The second pose sheets (2026-12-10).** Eight more: Burna Boyz, Killa Kans, Meganobz, Possessed, the Helbrute, and the neutral Plague Zombies, Genestealers and Necron Warriors. Same tool, same checks (clear ground, one scale per sheet, feet on the line). `tools/dev/film_battle.gd` takes `units_a=`/`units_b=` to set an army and `b=none` for guards without a hero, so neutrals can be filmed too.
- **The third pose sheets (2026-12-10).** Sixteen more: Intercessors, Assault Intercessors, Terminators, Hellblasters, the Dreadnought, the Land Raider, Gretchin, Stormboyz, Nobz, the Deff Dread, Cultists, and the Hospitaller, Librarian, Weirdboy, Sorcerer and Chaos Spawn heroes. With them 40 units and heroes have battle models, and `tests/ui_tactical.gd` stands up a cut-out squad of its own, since its armies no longer have a unit without one.
- Figures are drawn about 2.5 hexes tall (big units 3, heroes 12% taller), larger than the old cards, and the unit layer smooths them with mipmaps.

## Why
- Saša wants battles to look as animated as possible before the next play-test, while the battle models are still being painted.
- Decision 0018 found that cut-outs of the paintings read as scenes, not figures. That was with isnet, which keeps the busy paintings' backgrounds or loses their figures; BiRefNet separates the figures cleanly, and the soft cut at the frame hides the rest.
- Animating the picture in code needs no new art, works the same on every unit, and keeps the battle's timing (wind-up, lunge, hit-stop) in one place.

## Known gaps
- The cut-outs are still parts of paintings: some figures are cut at the knees or the side, many face the viewer rather than the enemy, and a group painting cannot lose single figures. They are stand-ins for the `BM-*` sheets.
- Bending one picture is not a pose: a cut-out does not raise its weapon or swing its arm.
- BiRefNet needs about 8 GB of memory and 20 seconds a painting on four cores; its mattes are cached in `~/.cache/crusade-cutouts`.
- Not yet seen on a real Windows PC.
