# Time Echo development record

Use **Table 4 on page 13 of the submitted report** to match each contributor code with a team member. We use the same codes throughout this record. The source and tests linked below are available without a GitHub account.

[P1’s work from proposal to release](docs/contributions.md) · [Issues and merged pull requests](docs/work-items.csv) · [Commits](docs/commits.csv) · [File changes](docs/file-history.csv)

## Who did what

| Contributor | Responsibilities |
|---|---|
| **P1** | Led the project and completed most of the development work. Converted the proposal into a technical specification, opened every issue, set priorities, mapped dependencies, and wrote acceptance criteria. Designed Levels 0–2 and programmed and integrated all five levels. Directed character art, cutscenes, story, music, sound, localization, and hints. First contributed 17 of 18 release test files. Packaged the Windows release, prepared the demo media, instructions, and presentation prompt, revised the slides, fixed video playback, and led the talk and report preparation. |
| **P2** | Designed Levels 3 and 4. Set up the Godot project and built the initial player controller and test room. Fixed a duplicate restart, playtested the game, and assembled the first demo deck using P1’s materials and instructions. |
| **P3** | Playtested the game during development. |
| **P4** | Built the initial menus, level selection, results, retry, and two-slot recording, playback, and reset prototype. Initiated slot tests. Playtested the game. |

P1 opened all 32 issues and 22 of the 25 merged pull requests. These include planning, reversions, fixes, and handoffs. [All 57 work items](docs/work-items.csv) are indexed by original number and type. The team used AI assistance for implementation, debugging, candidate assets, tests, and drafts. P1 set the requirements, reviewed the builds, and made final production decisions.

## How to read the record

The tables cover two groups of deliverables. P1 led **13 of 16** core development and verification tasks and **all 10** production tasks below. P2 led T01. P4 led T04 and T07. We credit each deliverable once, using the original task description, implementation commits, and test records. The tasks differ in scope. These counts cannot measure hours, design input, or playtesting effort.

- **Prototype and integration.** P4 implemented the two-slot prototype in `368805a`. After a revert, P1 restored and integrated it in `35ce8a2`, corrected reset behavior in `3d748d5`, and later implemented blocked-spawn checks. T07 credits the prototype to P4. See [slot logic](GAME/test_room.gd) and [retry tests](GAME/tests/echo_slots_test.gd).
- **Design and implementation.** P2 designed Shoulder Switch and Final Echo. P1 programmed the rooms, including the [takeoff condition](GAME/shoulder_switch.gd), [final room](GAME/final_echo.tscn), and [route tests](GAME/tests/final_echo_test.gd). The task tables credit implementation.
- **Scope.** We excluded the specification (`#1`), parent tracking issue (`#18`), release checklist (`#50`), music and hint discussions (`#53`, `#55`), and canceled reminder adjustment (`#54`). The final [score](docs/audio.md) and [hints](GAME/guidance.gd) include later work from `85c1f40` and `d86cd16` without counting those discussions as additional features.

## Core development and verification

| Task · issue | Lead | Deliverable and released code | Related file | Original commits |
|---|---|---|---|---|
| `T01` · `#2` | P2 | [Initial player controller, movement and restart handling](GAME/player.gd) | [test_room.tscn](GAME/test_room.tscn) | `2209b13`, `5c61d48` |
| `T02` · `#3` | P1 | [Single-Echo recording, playback and crate rewind](GAME/test_room.gd) | [echo_slots_test.gd](GAME/tests/echo_slots_test.gd) | `5ac6232`, `ea11a93` |
| `T03` · `#4` | P1 | [Crates and two-plate door logic](GAME/pressure_plate_door.gd) | [first_echo_test.gd](GAME/tests/first_echo_test.gd) | `55fad87`, `da146b1` |
| `T04` · `#5` | P4 | [First menu, level selection, completion and retry flow](GAME/main_menu.gd) | [menu_test.gd](GAME/tests/menu_test.gd) | `21411df` |
| `T05` · `#6` | P1 | [Three-character support and collision handling](GAME/player.gd) | [double_echo_test.gd](GAME/tests/double_echo_test.gd) | `44e1752`, `c9c5da3` |
| `T06` · `#7` | P1 | [Switch range and timed doors](GAME/timed_door.gd) | [timed_door_test_room.tscn](GAME/timed_door_test_room.tscn) | `5fc6239` |
| `T07` · `#8` | P4 | [Two-slot prototype, independent activation and reset](GAME/test_room.gd) | [echo_slots_test.gd](GAME/tests/echo_slots_test.gd) | `368805a` |
| `T08` · `#9` | P1 | [First Echo, including the revised cooperation rules](GAME/first_echo.gd) | [first_echo_test.gd](GAME/tests/first_echo_test.gd) | `1988640`, `5ea05a5` |
| `T09` · `#10` | P1 | [Doors, crate jams and crushing rules](GAME/door_barrier.gd) | [first_echo_test.gd](GAME/tests/first_echo_test.gd) | `38ac236`, `013a498` |
| `T10` · `#11` | P1 | [Spawn checks before and after room reset](GAME/test_room.gd) | [echo_slots_test.gd](GAME/tests/echo_slots_test.gd) | `656c46c`, `8d6d7bb` |
| `T11` · `#12` | P1 | [Opposing pushes on the same crate](GAME/box.gd) | [echo_slots_test.gd](GAME/tests/echo_slots_test.gd) | `e111a99` |
| `T12` · `#13` | P1 | [Double Echo, relay jumps and shortcut testing](GAME/double_echo.tscn) | [double_echo_test.gd](GAME/tests/double_echo_test.gd) | `2369cbc`, `347023a` |
| `T13` · `#14` | P1 | [Slot status and pause behavior](GAME/echo_hud.gd) | [pause_hud_test.gd](GAME/tests/pause_hud_test.gd) | `6348c5b`, `b72f373` |
| `T14` · `#15` | P1 | [Windows verification of the first two rooms](GAME/tests/first_echo_test.gd) | [double_echo_test.gd](GAME/tests/double_echo_test.gd) | `14d24b4`, `297e20f` |
| `T15` · `#16` | P1 | [Shoulder Switch implementation, switch qualification and transitions](GAME/shoulder_switch.gd) | [shoulder_switch_test.gd](GAME/tests/shoulder_switch_test.gd) | `b7f7cff`, `fa817a8` |
| `T16` · `#17` | P1 | [Final Echo implementation and exit conditions](GAME/final_echo.tscn) | [final_echo_test.gd](GAME/tests/final_echo_test.gd) | `5378514`, `28bf420` |

## Production

| Task · issue | Lead | Deliverable and released code | Related file | Original commits |
|---|---|---|---|---|
| `T17.01` · `#40` | P1 | [English and Traditional Chinese interfaces](GAME/language.gd) | [language_test.gd](GAME/tests/language_test.gd) | `1ce314e` |
| `T17.02` · `#41` | P1 | [Rescuer and Echo animation](GAME/characters/rescuer.gd) | [character_animation_test.gd](GAME/tests/character_animation_test.gd) | `72c5003`, `473e65b` |
| `T17.03` · `#42` | P1 | [Recording rewind and Echo effects](GAME/characters/recording_effects.gd) | [time_effects_test.gd](GAME/tests/time_effects_test.gd) | `794a3a5`, `be325b6` |
| `T17.04` · `#43` | P1 | [Input timeline, hold timer and pause details](GAME/echo_track.gd) | [echo_timeline_test.gd](GAME/tests/echo_timeline_test.gd) | `10a4fe6`, `cbb65de` |
| `T17.05` · `#44` | P1 | [Circuit lighting and countdown warnings](GAME/mechanisms/circuit.gd) | [circuits_test.gd](GAME/tests/circuits_test.gd) | `91bc65c` |
| `T17.06` · `#45` | P1 | [Laboratory environments and visual cues](GAME/environment/time_core.gd) | [environment_test.gd](GAME/tests/environment_test.gd) | `c856afc`, `e34ab46` |
| `T17.07` · `#46` | P1 | [Music playback, effects and separate warning pitches](GAME/audio/level_audio.gd) | [audio_test.gd](GAME/tests/audio_test.gd) | `e6e01f6`, `d58f1af` |
| `T17.08` · `#47` | P1 | [Final menus, settings, pause and results screens](GAME/main_menu.gd) | [menu_test.gd](GAME/tests/menu_test.gd) | `87994d9`, `9698030` |
| `T17.09` · `#48` | P1 | [Calibration, second-slot unlock and progressive hints](GAME/calibration.gd) | [guidance_test.gd](GAME/tests/guidance_test.gd) | `44f5e2d`, `7ff8b75` |
| `T17.10` · `#49` | P1 | [Rescue sequence, broadcasts, ending and credits](GAME/cinema/film.gd) | [cinema_test.gd](GAME/tests/cinema_test.gd) | `c3c910b`, `a8d1d18`, `6e8908d`, `14139d4` |

## Checking the evidence

1. Pick a task and open its source and related file above. The links show the version included in this public snapshot. An early prototype may have changed during integration.
2. Look up the short commit ID in the [commit log](docs/commits.csv). It covers 113 non-merge commits and 26 merges through development revision `c52e591`, plus one separate playthrough commit (`cc0b11c`). P1 authored 108 of the 113 non-merge commits, P2 authored three, and P4 authored two. This is a history of activity, and includes planning, documentation, reversions, and fixes. The first seven characters identify the original commit. Dates and subject lines come from Git. Repository references in automated merge messages are redacted. We replaced contributor identities with codes and omitted emails and message bodies.
3. Filter the [file history](docs/file-history.csv) by commit ID or path to follow changes to scripts, scenes, and configuration files that still exist in the public game. Each row contains the file’s Git object ID after the change and the corresponding object ID at release. Equal IDs identify identical file contents. A deletion has no resulting ID. The history omits media, unpublished files, and merge commits.
4. To check behavior, run the [automated tests](data/README.md) and compare the [suite results](data/suite_results.csv) and [jump timing trials](data/relay_timing.csv).

Issue numbers and commit IDs refer to the original private project. This export allows readers to inspect the published code and compare recorded changes. Only people with access to the original repository can independently inspect its historical diffs and author metadata.

[Back to the project](README.md) · [Windows release](https://github.com/laqdbb07/Time-Echo-Public/releases/tag/v1.0.0)
