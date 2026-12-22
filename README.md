# Time Echo

Time Echo is a single-player puzzle platformer for Windows. A rescuer can record two short sequences of actions and start each one at a chosen moment. A recorded walk into a closed door can carry an Echo through the same doorway once a teammate has opened it.

## Run the game

1. Download the repository and extract the archive, or clone it with Git.
2. Open [GAME/project.godot](GAME/project.godot) in Godot 4.7.2 Standard. Allow the editor to import the assets.
3. Press F5. On a fresh profile, Start Game opens Calibration. After completing or skipping the tutorial, Start Game opens First Echo. Level Select always offers Calibration and all four main rooms. The settings menu offers English and Traditional Chinese.

Use A and D to walk or push a box, Space to jump, and E to interact. Select a recording with 1 or 2. Press Q to start and stop recording. Press F to activate the selected Echo. The first successful activation locks both recordings. H reveals one hint at a time, M pauses for an overview, V switches camera views, and R restarts the room.

## Source and data

- [Recording and activation](GAME/test_room.gd) and [movement and support](GAME/player.gd) implement the shared rules.
- [First Echo](GAME/first_echo.tscn), [Double Echo](GAME/double_echo.tscn), [Shoulder Switch](GAME/shoulder_switch.tscn) and [Final Echo](GAME/final_echo.tscn) hold the level layouts.
- [Gameplay tests](GAME/tests/) include the routes, alternative inputs and failure conditions used in development.
- [Test data and reproduction instructions](data/) describe the [36 suite results](data/suite_results.csv) and [18 timed relay trials](data/relay_timing.csv). These records come from automated tests on two targets. They contain no player survey data.
- [Character animation metadata](GAME/characters/frames.json) and the [Traditional Chinese catalog](GAME/i18n/zh_TW.po) are runtime resources.

This public snapshot is based on the game build identified as `c192fc0` in the team's development history. It uses a team credit in place of individual names and removes an internal issue link from the prototype notes. Gameplay and test logic are unchanged. The original build history and student report are separate.

## Credits and notices

The Time Echo Project Team developed the game. See the [instrument sample credits](docs/audio.md), the [Godot Engine notice](notices/Godot.txt) and the font notices for [Cubic](GAME/fonts/Cubic-OFL.txt), [QiuYeYuanTi](GAME/fonts/QiuYeYuanTi-OFL.txt) and [Spleen](GAME/fonts/Spleen-LICENSE.txt).

The default project icon depicts the [Godot Engine logo](https://github.com/godotengine/godot/blob/master/misc/logo/LICENSE.txt), © 2017 Andrea Calabró, under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). It appears in the default project icon layout. Third-party notices apply to their respective materials.
