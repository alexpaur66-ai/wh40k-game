# 0021: Screens laid out like Heroes 4

Date: 2026-12-09

## Decision
- **The army is shown as in Heroes: the hero and six places.** `UIKit.army_row` draws the hero's portrait in the gilt frame and one slot for each place in the army (`max_stacks` in `data/world.json`, six), the empty places dark under a dim frame, so a glance tells how many are free. The same row is used on the map's side panel (the hero standing beside two rows of three), in the stronghold (the garrison above, the visiting hero below, a click moves a unit across) and along the foot of the hero screen.
- **The map's side panel follows Heroes 4's order:** the whole map in small at the top (`scripts/ui/minimap.gd`: explored land in its terrain's colour, strongholds and captured sites in their holder's colour, unpurged lairs as red sparks, heroes as beads, a gilt box round what the screen shows; a click or a drag moves the view), then the side's heroes and strongholds as a row of portraits (a gold bar under each hero for the march left today and one in its discipline's colour for its power points; a click picks a hero, a second click opens its screen), then the chosen hero: name, its army row, XP, march and power bars, its numbers, skills, powers and relics.
- **The stronghold's bottom bar is a Heroes town bar:** the garrison's row (the stronghold's own picture where a hero's portrait would be) above the visiting hero's row, the troops ready to muster this week in the middle (each with how many are ready; a click opens recruiting), and the panels' buttons on the right.
- **Forged mouse cursors say what a click would do**, as on an old strategy map: a gilt arrow, a boot to march, crossed blades to attack, a reticle to shoot, a gate to enter a stronghold, a banner to claim a site or visit a place, the psychic star to cast, a red saltire where nothing can go, and an hourglass while a march or the computer is busy. `tools/ui/make_ui.py` forges them (group `cursors`, outlined in black so they read on gilt, ash and shroud alike); `scripts/ui/cursors.gd` puts each on one of Godot's cursor shapes and sizes them for the window. The map sets the cursor from what a click on the hovered hex would do (`main.map_cursor`); the battlefield from the plan of the hovered hex.
- **The battlefield's turn order shows each unit's portrait** with its number on it and a bar of how much of it still stands; the mouse on a line shows that unit on the field, as the field's own hover does.
- **What can be clicked answers the mouse:** picture slots light with a gilt ring and brighten under the mouse (`UIKit.hover_glow`, `UIKit.slot_button`), and every button sinks a little while held down (`UIKit.press_feel`).
- **Windows arrive softly:** every modal layer (stronghold, hero screen, dialogs, handover) fades in over the map and its window settles from a little smaller into place (`scripts/ui/screen_fade.gd`). Neither waits nor blocks the mouse, so the game and its tests go on at once.

## Why
- Saša asked, 2026-12-09, for the screens to feel closer to Heroes 4 before the next play-test, and graphics matter a lot to Saša.
- In Heroes the army's free places, the minimap and the cursor that changes over a target are what make the map readable at a glance. The side panel used to list the army as loose cards and the heroes as text buttons, and the map had no overview.

## Kept as it was
- The stronghold's town view, the build, recruit, heroes and vault panels, and the battlefield's columns and bottom bar keep their layout (decision 0019, decision 0017). Animations and effects are another thread's work (decisions 0018 and later).
- The forged look itself (decision 0017): every new piece is made by the forge or by UIKit, and screens make no StyleBoxFlat of their own.

## Found on the way
- Changing a control's cursor while its screen is being freed makes the window look for the control under the mouse while the controls are going, and Godot crashed (seen under xvfb when a played battle closed with the mouse on the field). The battlefield sets no cursor once it is queued for deletion.

## Known gaps
- Units in the army cannot be split or swapped between places yet; the rules move whole stacks between the garrison and the hero only.
- The cursors have been seen only in screenshots and under xvfb, not on a real Windows PC.
