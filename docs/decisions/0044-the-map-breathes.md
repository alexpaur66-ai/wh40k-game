# 0044: The world map breathes: depth, life at the places, flowing sludge, clouds and sound

Date: 2026-12-11

## Why
Saša, 11 December: "the worldmap must be way more alive with animations and sounds so its like heroes 4, breathing, animated, with sounds. more 3d depth in the 2d space".

Before this the map already had guards outside the lairs, birds, moving sludge veins, dust devils (decision 0024), a baked painted ground with smoky fog (0025) and ash, smoke and lightning (0022). What it lacked: things drawn in a fixed order (a hero walked over a spire that stood in front of it), no shadows, a flat lit ground, still liquid, an empty sky, and no sound at all but one wind bed for the whole map.

## Decision
**Depth (`scripts/ui/map_depth.gd`, MapDepth).**
- Everything that stands on the land is drawn on one stage, back to front by where its feet are: crags, hills and ruins, decorations, sites, lairs, strongholds, the guards outside the lairs, the folk at the places and the heroes. A hero walks behind a spire and in front of the next; a place standing in front of a hero thins, so the hero still shows. The stage is a MapOverlay in "stage" mode; MapView now paints only the ground and the flat land under it.
- Each standing thing casts its own silhouette as a shadow on the land, down and to the right, away from one sun high in the upper left (`SUN`), over a soft contact shadow at its feet. Heroes, guards and walkers cast theirs from their current pose.
- Tall things lean a little out from the middle of the view (`LEAN`), as under a real camera looking down, so a pan shows them standing up from the land. Dead trees sway.
- Stronghold name plates and markers stay on the overlay above everything.

**The ground (`map_ground.gdshader`, `map_ground.gd`).** The bake lights the land's height with the same sun: each terrain has a height (crags highest, hills, ruins, plains, roads, sludge lowest), roughened by noise, and its slope shades the painting a little lighter toward the sun and darker away. The bake keeps, in each chunk's alpha, where the sludge lies as liquid.

**Flowing sludge (`map_liquid.gdshader`).** The chunks are drawn a second time over the sludge only: the surface churns (two layers of slow noise pull it about), a rippling surface catches the light in sick yellow-green glints, scum drifts on the wind and bands of light lap at the shores. The old shimmer veins stay over it.

**Clouds (`scripts/ui/map_clouds.gd` and `.gdshader`, `map_fog.gdshader`).** High thin clouds drift with the wind over the land, nearer the eye than the land, so they slide past faster when the view pans (parallax), with a faint haze over the far top of the view; they thin as the camera comes close. Their shadows drift over the known land (the fog shader draws the same cloud field, offset by the sun).

**Life at the places (`scripts/ui/map_folk.gd`, MapFolk).**
- A held site in sight has two of its holder's lowest troops at work outside it (novitiates, scouts, gretchin, cultists), walking to and fro, stopping, turning; a held stronghold has two on watch at its gate. They are the units' own battle figures (FigureRig).
- A servo-skull hovers over each place the Imperium holds.
- A beacon blinks on the highest point of every site and stronghold in sight, found from the painting itself: red over the Imperium's, amber over the Orks', violet over Chaos'.
- Forges, refineries and motor pools puff steam in a working rhythm.
- Searchlights sweep the land in front of held strongholds and the redoubts, only under a dark sky (the Black Hour chapter): in daylight they looked like white wedges.

**Sound (`scripts/ui/map_soundscape.gd`, MapSoundscape; `tools/audio/map_sounds.py`).**
- Every place on known land sounds from where it stands: a forge clanks, hisses and thrums; a refinery pumps over a boiling tank and a low hum; shrines and the campaign's choirs sing (a women's choir over men's); a waystone or warp nexus whispers over a beating drone; a relay chirps and crackles; camps crackle with fire, distant shouts and clanks; Ork camps shout and bang scrap. A lair sounds like its guards' family (plague: bubbles under a swarm of flies and a groan; Tyranids: snarls, chittering and a slow heartbeat underground; the cult: chanting and whispers; Necrons: a pulsing hum with crackles) and only while guarded and in sight. Each stronghold sounds like its faction. Sludge, crags and ruins have their own beds by the share of the heard land they cover; the ash plains keep Audio's `amb_map` wind under everything. Fires painted on places in sight crackle.
- The camera hears what it looks at: the nearest places loudest, fading out to about half the view's diagonal, panned to their side of the screen; zoomed out, more is heard, each fainter. Several places of one kind sound louder than one, up to 3 dB. At most seven loops play at once; they fade in and out as the view moves.
- One-off calls: crows from the flocks crossing the view and over the lairs in sight, a growl when a beast guard rears up (Tyranids, plague, cult), a bell now and then at a shrine or a Sororitas stronghold that is heard, thunder a second or two after a lightning flash.
- Everything plays on the Ambience bus (its slider in the settings), and falls silent when the map is hidden or another screen's music plays (a stronghold, a battle).
- The sounds are 19 loops and 11 one-offs, 1.4 MB, mono Vorbis at 32 kHz (loops -22 LUFS, calls -20 LUFS), made by `tools/audio/map_sounds.py` from 23 CC0 recordings (`tools/audio/map_sound_sources.json`: pack, author, page and SHA-256; taken from the zuujis-cc0 copy of OpenGameArt on GitHub) layered with the instruments of `synth.py`. Credits: `assets/audio/ambience/map/CREDITS.md`. Every loop is built on a circle (beds fitted to its length, events wrapped round it, circular reverb), so it has no seam.

## Judgment calls (Saša was not asked)
- One sun for the whole map, high in the upper left, so shadows fall down and to the right as in the paintings' light.
- The searchlights only in the dark chapter; beacons everywhere.
- Lairs are heard only in sight (their guards may have gone); every other place on explored land is heard.
- Which place sounds like what (the table `BY_TYPE` in `map_soundscape.gd`), for the campaign's places by what their texts say: road-shrines and the Ash Choir's wardens sing, the forge-hive's gates clank, the lost company's halls chirp like old machines, the Turned and the under-hive cultists chant, the feral Orks shout.
- The map's sounds sit under the music at the default volumes (the music bus 0.7, ambience 0.6); the Ambience slider raises them.
- `SAVE_VERSION` stays 8: nothing in the game's data changed.

## Not yet seen or heard
- The sounds were checked by measurement and spectrograms in the cloud and recorded through the game's own Movie Maker, but nobody has listened to them on a real PC yet.
- The cost of the stage, the shadows and the liquid layer on a real Windows PC is not measured (under the cloud's software renderer the map still runs).

## Tests
`tests/ui_map_breath.gd`, run by `tests/ui_smoke.gd` after the map's clicks: every place and stronghold on known land stands on the stage; the stage is sorted by the feet and draws back to front with the hero among the places; a held site in sight has its workers on the stage; every map sound file is there; each kind of place and each lair (by its guards' family, silent when cleared) has the sound the table says; with the camera on a site its sound is heard from there, among the loudest, and plays; no more than seven at once; a crow calls; thunder follows a flash; the hidden map is not heard and is heard again when it shows.

Review tool: `tools/dev/map_breath.gd` (stills; with `film=1` a tour; under `--write-movie` the tour with its sound).
