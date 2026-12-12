# Old saves

Saves written by the game as it was on main `4df76d2` (11 December 2026, `SAVE_VERSION` 5: before save slots, seats, teams, handicaps and the map places). `tests/seam_tests.gd` loads each through the save slots, checks that it has every key a new game has, plays three more days and checks the game still makes sense (`tests/sanity.gd`).

| File | What it is | Where that build kept it |
| --- | --- | --- |
| `hotseat_save.save` | Two people on The Ember Reach, day 8 | `user://hotseat_save.tres`, now the load window's "legacy" slot |
| `skirmish_day20.save` | A person against the Hard computer on The Ember Reach, day 20 | the same file |
| `campaign_chapter4.save` | A two-player campaign, day 7 of chapter 4 | `user://campaign_save.tres` |

Saves of version 8 (main `ba33bc2`, 12 December 2026, before the roaming bands of decision 0049), written the same way with `-- tag=v8_`; `tests/band_tests.gd` loads each, checks that its monsters stay in their lairs and plays on:

| File | What it is |
| --- | --- |
| `v8_hotseat_save.save` | Two people on The Ember Reach, day 8 |
| `v8_skirmish_day20.save` | A person against the Hard computer on The Ember Reach, day 20 |
| `v8_campaign_chapter4.save` | A two-player campaign, day 7 of chapter 4 |

They end in `.save` so that Godot does not try to import them as resources. `make_fixtures.gd` wrote them: the computer plays every side and the people's sides are handed back to people before saving. To write them again, or to keep saves of a later version beside these, run it on that build:

```
git worktree add /tmp/old 4df76d2 && cp tests/fixtures/make_fixtures.gd /tmp/old/tests/
godot --headless --path /tmp/old --import
godot --headless --path /tmp/old -s res://tests/make_fixtures.gd -- out=$PWD/tests/fixtures
```

Never write them with today's build: the point is that an older game wrote them.
