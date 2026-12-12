# 0040: Build number, F8 feedback and the self-test

Date: 2026-12-11

Saša chose "Harden night" for 11 December: no new features, the seams between the pull requests of the night before, and a kit that tells us what happens when the game runs on Saša's PC. Before this nobody could say which build was running, a problem seen in play had to be described from memory, and nothing had ever measured the frame rate on Windows or tried F11 there. This is piece 3 of that night's briefs.

The game writes files on the PC and opens their folder. It sends nothing anywhere.

## Build number
- CI writes `data/build.json` before the import (`.github/workflows/build.yml`, "Stamp the build number"): the day, the short commit (the pull request's own head commit on a pull request run), the run number and the branch or pull request. `data/*.json` is already in the export's include filter. The copy in the repo says `dev`.
- `BuildInfo` (`scripts/core/build_info.gd`) reads it: `label()` ("Build 2026-12-11 · 385867a · run 212", or "Development build") on the title screen's bottom right corner, `stamp()` as the first line of every note, log and report the game writes for feedback, `short()` in a save's summary as the optional key `"build"` (no save version change).

## F8 feedback
- The `Feedback` autoload (`scripts/ui/feedback.gd`) reads F8 from the Input singleton, so no screen can swallow it: on the title, the map, in a stronghold, on the battlefield, over any dialog or window.
- F8 takes the screenshot first, then notes where the player is and copies the game, then opens a small panel: one line of text and a kind (Bug, Looks wrong, Idea). Enter writes, Esc cancels. The screen under it takes no input meanwhile (it counts as a modal, as the settings do).
- The panel is an embedded `Window` of its own. The codex, the spellbook and the settings take every key in `_input` while they are open; in the main viewport they would have eaten what is typed into the panel. A focused embedded window gets the keys before the main viewport's `_input`.
- A note is a folder `user://feedback/note-<date>-<time>-<kind>/` with `screenshot.png`, `note.txt` (the build, the kind, the text, the screen and what is open over it, the map, the day, the sides by seat, a battle's sides and round, the window, the frame rate, the PC in one line), `game.tres` (the game as a save, when there is a game) and `log.txt` (the game's last 300 log lines and every error since it started, kept by a `Logger`, and the end of the engine's log file when it can be read). `FeedbackFiles` (`scripts/ui/feedback_files.gd`) writes them.
- "Send feedback (N)" under the new-game window packs every folder not yet sent (notes and self-test reports) into one `crusade-feedback-<date>-<time>.zip` with a readme, moves the folders into `sent/` and opens the folder with the zip chosen. Saša drags that one file into the project chat.

### Nothing private
The repository is public and a note can end up in a test or a doc. So:
- No player is named: the note says "Player 1: Orks (a person)", and in the copy of the game every person's own name (not "Player N", not a computer's colours) is replaced by the seat, whole words only.
- No path from the PC: the game's own folder becomes `user://`, the game's install folder `<game folder>`, the home, app data and temp folders `<userprofile>`, `<appdata>` and the like, any other home folder `<home>`, any other absolute Windows path `<path>`, and the PC's user name `<user>`.
- No user name, host name, machine id or address is read at all.

## The self-test
- `SelfTest` (`scripts/ui/self_test.gd`): "Self-test" under the new-game window (it asks first), or the command line switch `--self-test` (the game quits when done, exit code 1 if the tour did not reach its end or met a script error).
- The tour, about two minutes: the title; a four-seat skirmish on The Four Spires with every seat a person, its first handover and the map with the camera gliding over it; the full screen switched on and back off once through `Prefs.set_fullscreen`, the very call F11 makes; each player's stronghold in turn, with the handovers between; a field battle (Sisters against Orks, the Warzone stage) and a siege (Space Marines against Chaos, Apocalypse) fought by the battle AI on the battlefield, finished at once after 25 seconds; a victory (the last player takes every other side's strongholds, the eliminations are told, the victory window leads to the title); the first campaign chapter's card; the title again.
- On each screen it measures every frame's time (average, 95th percentile, worst, frames over 33 ms) and notes the script errors met there. It keeps 13 pictures and what Godot can say of the PC: Windows version, processor, memory, graphics adapter, driver and API, renderer, screen size, refresh rate, scale and v-sync.
- It writes `user://feedback/self-test-<date>-<time>/` with `report.txt`, `report.html` (the same with the pictures), `log.txt` and the pictures, zips it beside the folder and opens the folder. The report is also packed by the next "Send feedback".
- It leaves the player's things as they were: saves, autosaves, the campaign save and the settings point at a scratch folder while it runs (hints off in the copy of the settings), and are put back after; the window goes back to how the player keeps it.
- Every wait follows a condition with a time limit in seconds (a screen open, a battle ended, a button there), never a count of frames, because the three build threads of 11 December add scenes to the battle and the victory. A wait that runs out is written in the report and the tour goes on to the next screen.

## Tests
`tests/ui_feedback.gd`, called by `tests/ui_smoke.gd` at its end: the build on the title and in a save's summary; the scrubbing; F8 on the title, the map, in a stronghold, over the codex (typing reaches the panel, Esc closes only the panel), over a dialog and on the battlefield, each note's contents and that none holds the player's name, the game's folder or the home folder; the copy of the game loads; Send feedback's zip; and the whole tour run quick (screens of a tenth of their length, battles at forty times speed) to its end, with every screen measured, no script error, the report and zip written, and the saves, settings and paths as they were. Headless it takes about 15 seconds.

## Not done here
- The settings panel's list of keys does not name F8 yet: `settings_panel.gd` belonged to the music thread that night.
- Nothing measures the frame rate of a real Windows PC until Saša runs the self-test there.
