# Time Echo automated test data

On 21 December 2026, the team ran the same 18 test scripts against the source project and the exported Windows game pack. Each target completed **2,091 checks with zero failures**. The second level, Double Echo, was cleared at all nine tested combinations of relay timing on both targets.

The two CSV files contain results from scripted game inputs. They contain no participant data. The counts measure checks performed by the scripts, including repeated checks along different routes. They cannot establish player success rates, difficulty, or performance on other computers.

## Provenance

- The team tested game snapshot `c192fc063ddc2763321dafeaacf7bd4a5b17aad7` from its development history. The [public project](../GAME/) uses a team credit in place of individual names. It includes the same [test scripts](../GAME/tests/) used for the original runs.
- The test machine ran Windows x64 and Godot `4.7.2.stable.official.ed1daf0bf` with matching Windows release templates. The scripts ran headlessly with `--fixed-fps 60`. The game used 60 physics ticks per second.
- Both files use UTF-8, a header row and comma separators. In both files, `target` is either `src` for the imported source project or `pck` for the exported game pack loaded by Godot. Both runs used the same computer. The standalone executable's startup checks are outside this dataset.
- Only the extracted results are published. The original logs remain local. Instructions below describe how to generate new logs from the supplied code.

## [Suite results](suite_results.csv)

This file contains 36 rows, one per `target` and `suite` pair. Each row comes from the final summary of a separate log named `<target>-<script stem>.log`. All 36 summaries match the run manifest, which records exit code 0 for each process.

| Column | Definition |
| --- | --- |
| `suite` | File name of the test script in `GAME/tests/`. |
| `checks` | Integer count of assertions evaluated by the script, including failures. |
| `failures` | Integer count of assertions that failed. |

Sum the two count columns separately for each target. The 181 checks in `double_echo_test.gd` already include the timing trials below.

## [Double Echo relay timing](relay_timing.csv)

Each of the 18 rows represents one scripted attempt to reach the exit by jumping from a stack on a box. Echo 1 jumps first, Echo 2 jumps from Echo 1, and the player jumps from Echo 2. The first two numeric columns are test inputs. The next two are observed time differences between jump events. All four use physics ticks. Divide a tick count by 60 to convert it to seconds.

| Column | Definition |
| --- | --- |
| `activation_delay` | Scheduled delay from activating Echo 1 to activating Echo 2, in ticks. |
| `player_delay` | Additional delay after tick 306 relative to Echo 2's activation, used to schedule the player's jump input. |
| `echo1_to_echo2_ticks` | Tick of Echo 2's jump minus tick of Echo 1's jump. |
| `echo2_to_player_ticks` | Tick of the player's jump minus tick of Echo 2's jump. |
| `level_completed` | Boolean result of the route check. A successful trial requires the player to land on the exit platform and the level to register completion. |

The [test script](../GAME/tests/double_echo_test.gd) runs a nested loop in `run()`. For each activation delay of 154, 160 and 166 ticks, it tries player delays of 13, 16 and 22 ticks, in that order. We paired these inputs with the nine consecutive jump and completion results from the loop in each log. The script records the physics tick at each `jumped` signal in `note_relay_jump()`. Its `check_relay_order()` function reports the differences. For example, inputs of 160 and 16 ticks produced jump intervals of 16 and 15 ticks.

Before the loop, the script runs the 160 and 16 combination once to check the transition to the next level. The CSV excludes this earlier repetition. It also excludes three control routes that did not reach the exit on either target.

| Control route | Outcome |
| --- | --- |
| The player jumped from the box after the Echo disappeared. | The player fell short. |
| The player jumped from two stationary Echoes on the box. | The player fell short. |
| All three jumped in sequence from the floor, with observed intervals of 35 and 20 ticks. | The player fell short. |

The floor route used different timing as well as a different starting height. These comparisons show what happened on the tested routes. They do not isolate the effect of height or establish the full range of successful timings.

## Reproduce the runs

Use a clean Windows profile with Godot 4.7.2 and its Windows release templates installed. Run the following blocks in the same PowerShell 7 session from the repository root. Set `$godot` to the path of the Godot editor's console executable if it is unavailable as `godot` on the command line. The commands place the export, external test copies and logs in a new temporary directory.

```powershell
$ErrorActionPreference = 'Stop'
$godot = 'godot'
$work = Join-Path ([IO.Path]::GetTempPath()) ("TimeEcho-" + [guid]::NewGuid())
$external = Join-Path $work 'tests'
New-Item -ItemType Directory -Path $external -Force | Out-Null
$tests = Get-ChildItem -LiteralPath 'GAME/tests' -File -Filter '*_test.gd' | Sort-Object Name
& $godot --headless --path GAME --import
if ($LASTEXITCODE -ne 0) { throw 'Project import failed' }
foreach ($test in $tests) {
    $log = Join-Path $work ("src-" + $test.BaseName + ".log")
    & $godot --headless --fixed-fps 60 --path GAME --script "res://tests/$($test.Name)" *> $log
    if ($LASTEXITCODE -ne 0) { throw "Inspect $log" }
}
```

The [Windows Desktop preset](../GAME/export_presets.cfg) excludes the tests. To run the same suites against the exported pack, copy every test script, including the audio cleanup helper, to the external directory. The replacement below redirects only the copies' references to other test scripts. All game resources still come from the pack.

```powershell
$exe = Join-Path $work 'Time Echo.exe'
$pack = Join-Path $work 'Time Echo.pck'
& $godot --headless --path GAME --export-release 'Windows Desktop' $exe
if ($LASTEXITCODE -ne 0) { throw 'Windows export failed' }
$prefix = $external.Replace('\', '/') + '/'
foreach ($file in Get-ChildItem -LiteralPath 'GAME/tests' -File -Filter '*.gd') {
    $text = Get-Content -LiteralPath $file.FullName -Raw -Encoding utf8
    $copy = Join-Path $external $file.Name
    Set-Content -LiteralPath $copy -Value $text.Replace('res://tests/', $prefix) -Encoding utf8NoBOM -NoNewline
}
foreach ($test in $tests) {
    $log = Join-Path $work ("pck-" + $test.BaseName + ".log")
    $script = Join-Path $external $test.Name
    & $godot --headless --fixed-fps 60 --main-pack $pack --script $script *> $log
    if ($LASTEXITCODE -ne 0) { throw "Inspect $log" }
}
Write-Output $work
```

Compare each log's final `checks` and `failures` counts with the corresponding suite row. To verify the timing data, open each `*-double_echo_test.log` and locate the ground relay control with gaps of 35 and 20 ticks. The following nine interval reports and their completion lines correspond to the nine rows for that target, in file order.
