# P1’s work from proposal to release

The entries below describe decisions, iterations, and results. One issue may appear in several entries. For the assignment of individual deliverables see the [task tables](../DEVELOPMENT.md). The team reconstructed design decisions using project discussions, the game design documents, tests, and development history. Private discussions and student identities remain outside the public copy.

The short IDs refer to the [original commit log](commits.csv), including earlier versions and prototypes. They identify related changes. Planning, playtesting, and presentation credits also draw on the team’s account of its work. The [work-item index](work-items.csv) distinguishes original authors from task leads. These entries overlap and should not be counted as additional tickets.

## Planning, proposal, and project management

**01. Design goals and scope.** P1 made cooperation with a past self the design goal. Planned Godot onboarding, weekly assignments, review meetings, and milestones around the deadlines. Required both Echoes in the last two rooms and focused the challenge on discovering how to cooperate. `#1` `#18` `78e5e48` `5c1a84d`

**02. Game design documents.** Maintained GDD revisions from v1.1 to v1.9. Specified stacking, carrying, relay jumps, timed rooms, crate resets, slot activation, and routes. Reconciled the proposal, implementation, and acceptance criteria in a common glossary and decision records. `#1` `#9` `78e5e48` `5c1a84d` `f9d3b76` `b934873` `2584706` `3756e9e` `0a17b84`

**03. English proposal and diagrams.** Coordinated the APA 6 proposal, authorship, revisions, and layout. Prepared the proposal PDF, a 12-slide deck, and editable illustrations explaining recording, resets, assisted jumps, and puzzle solutions. `#1` `78e5e48` `5c1a84d` `aeb634a` `c11e773`

**04. Proposal film and narration.** Directed the concept film, narration, captions, and animation timing. Chose the Charon synthetic voice and revised the narration from 17 to 19 clips. Reworked the relay sequence and used a split screen to show why identical inputs can produce different outcomes. Flagged clipping, floating jumps, late takeoffs, and unreadable switch timing. Requested both recordings, offset landings, and a button-range comparison. `c11e773`

**05. Motion checks for the concept film.** Checked simultaneous character and crate resets, contact on vaults, relay takeoffs and landings, and loss of support when an Echo faded. Reviewed successive renders. These were animation checks for the proposal film, separate from game tests. `c11e773`

**06. Team onboarding.** Set up the private repository and invited collaborators. Planned parallel work for four people. Used the test room to prepare a 23-page beginner guide to cloning, updating main, branching by issue, AI review, commits, pushes, pull requests, acceptance, and merging. Considered macOS development and Windows delivery. `#1` `#2` `bb7b885` `b577ce6`

**07. Workflow and technical specification.** Converted the proposal into a technical specification and divided it into playable, testable tasks. Opened all 32 issues. Established dependencies, priorities, branch names, five labels, shared terms, acceptance criteria, and reporting conventions. Updated tickets and design documents as decisions changed. `#1` `#18` `bb7b885` `b577ce6` `e4f524a` `874d383` `b934873` `0a17b84` `fce3aca`

**08. Directing AI-assisted work.** P1 organized discussion, specification, ticketing, implementation, review, and playtesting. P1 set the constraints and acceptance cases, used AI to help with code, debugging, candidate assets, tests, and drafts, then played builds, rejected unsuitable versions, and made the final choices. `#1` `#18` `2f294ff`

**09. Implementation and review process.** Defined a repeatable process for checking the Godot version, baseline, and dependencies, isolating changes, and reviewing code and regressions against acceptance criteria. Prepared handoff instructions, test steps, expected outcomes, merge summaries, and next-task decisions. `#1` `#6` `#18` `bb7b885` `b577ce6` `2f294ff`

**10. Reviewing and integrating teammates’ work.** Reviewed the controller, menus, and two-slot prototype. Reported the same-frame death and restart bug on PR #19 for P2 to fix. Managed the merge order, reverted and restored the slot feature, then integrated reset behavior and added regression checks. `#2` `#5` `#8` `60e6696` `8579f3a` `f01d85e` `35ce8a2` `3d748d5` `4728448`

**11. Release planning and version control.** Opened 22 of 25 merged pull requests, including prototypes, reversions, fixes, and handoffs. Managed branches, merges, verification instructions, playtest forms, and fallback plans. Tracked music and hint revisions separately and canceled the proposed reminder change. `#15` `#18` `#50` `#53` `#54` `#55` `14d24b4` `2f294ff` `37d36fb` `dca8a66` `c192fc0` `c52e591`

## Gameplay programming and physics

**12. Input recording and replay.** Implemented input replay for movement, jumps, and interactions. Removed an autonomous test actor and aligned recording with physics updates. Spotted crates left in the wrong position and restored the player and crates together. `#3` `5ac6232` `ed76641` `ea11a93`

**13. Two-plate prototype.** Investigated asymmetric activation while pushing in both directions. Allowed crates, the player, and Echoes on either test plate. Restored inactive colors and checked apparent double activation pixel by pixel. Applied puzzle-specific restrictions in First Echo. `#4` `#9` `55fad87` `55b9dc7` `da146b1` `5ea05a5`

**14. Timed doors and interaction range.** Built a separate timed-door room. Recorded E at any position but checked range at playback. Started the five-second timer on opening, prevented extensions, allowed reopening after closure, and checked pause and reset behavior. `#7` `#10` `b934873` `2584706` `5fc6239`

**15. Two-slot integration.** Integrated P4’s two-slot prototype with menus and completion. Handled independent overwrites, resetting and locking only on the first valid activation, then preserving crates, doors, and timers on the second. Fixed restart and door restoration. `#5` `#8` `35ce8a2` `3d748d5` `4728448`

**16. Stacking and aerial relay.** Specified mutual support, side collisions, horizontal carrying, and three-person stacks. Corrected spacing as the middle actor left its support, reversed carrying, and landings on a rising actor. Identified and resolved lateral pass-through. `#6` `#41` `78e5e48` `44e1752` `4eff0a6` `22869bf` `92ab44d` `473e65b`

**17. Jump timing boundaries.** Followed up on three overlap cases, checked 31 timing patterns, and provided manual steps for Windows and Mac. Separately tested jump intervals and platform height in Double Echo. `#6` `#13` `22869bf` `c9c5da3` `2369cbc` `347023a`

**18. Crushing, jams, and recovery.** Defined common collision rules. A crate props the door until the threshold clears. A crushed player loses the attempt, while a crushed Echo disappears and spends its slot. Tested immediate closure, rescue, reopening, and retries. `#9` `#10` `f9d3b76` `2584706` `b31a167` `38ac236` `013a498`

**19. Blocked spawns and opposing pushes.** Predicted the post-reset layout for the first spawn and used live collisions thereafter. Preserved a blocked attempt and explained how to retry. Fixed drift when two Echoes pushed the same crate in opposite directions. `#11` `#12` `656c46c` `8d6d7bb` `e111a99`

## Tutorial and level development

**20. Level 0 · Calibration.** Designed and implemented a skippable, replayable tutorial. Taught movement, jumping, recording, replay, plate power, and E using one slot. Reserved crate pushing for Level 1. Allowed a replay after a missed input and handled first entry, skip, and replay. `#48` `281e208` `3e3bb58` `165e8ef` `d29cff8` `44f5e2d`

**21. Unlocking the second slot.** Identified an abrupt unlock and unclear lockdown. Compared timings and chose a 3.5-second wristband and slot animation with sound, then an 18-second incident. Consolidated the explanation on the control screen and had the rescuer walk into the next scene. `#48` `266859a` `7ff8b75`

**22. Level 1 · Predicting an open door.** P1 proposed holding D against a closed gate and pressing E into empty space. During replay, Echo 1 holds the gate open with a crate on A and its feet on B, letting Echo 2 reach the switch. Designed the five-second retrieval room and tested early and late presses. `#7` `#9` `5c1a84d` `1988640` `0a17b84`

**23. Level 1 · Closing shortcuts.** Found a solo shortcut. Added plate C and proposed raising the exit so the player had to retrieve the crate, catch Echo 2 on it, and jump from its helmet. Prioritized character collisions, closed another crate shortcut, simplified prompts, and recorded a new clear. `#1` `#6` `#9` `0a17b84` `fce3aca` `5ea05a5` `60fc91e` `53536a6`

**24. Level 2 · Double Echo.** Proposed offset footholds on a crate and a three-stage jump in which each rider jumps while the support is rising. Designed waits, space to climb, and timing tolerance. Raised the crate and exit to prevent a ground-level shortcut. `#13` `5c1a84d` `2369cbc` `347023a`

**25. Level 3 · Shoulder Switch prototype.** Converted P2’s v3 design into a checklist and a graybox. Compared switch heights of 240, 220, and 185 pixels. Verified that the first Echo could carry the second onto a crate for the final jump and interaction. `#16` `b7f7cff` `fa24baf`

**26. Levels 3 and 4 · Implementation.** Implemented P2’s room plans in Godot. Checked support at takeoff and horizontal tolerance in Shoulder Switch. Built the control room, plate pair, delayed activation, timed gates, and escape condition in Final Echo. Tested jump limits and Echo contact with exits. `#16` `#17` `0ee699b` `fa817a8` `5378514` `28bf420`

**27. Level access and continuous play.** Connected level selection and room transitions while keeping the original test rooms. Replaced the post-level menu with a walk through the door. Preserved access to the main menu through pause and fixed exit framing in the wide view. `#9` `#13` `#16` `#17` `#48` `1988640` `2369cbc` `0ee699b` `5378514` `7ff8b75`

## Visual direction, interface, and hints

**28. Character direction and animation.** Combined the silhouette of sketch A with the helmet of B. Chose the visor, blue suit, glowing wristband, and Echo colors. Reviewed motion previews and integrated three sheets with 84 frames across 13 actions each. Fixed turns, reversed support, and simultaneous interactions. `#41` `3907907` `3605e46` `72c5003` `473e65b` `7810c8a`

**29. Rewind and Echo effects.** Compared three rewind studies and combined A and C. Kept the origin projection, retracted afterimages along the route, and drew particles into the wrist. Handled spawn, input, holding, fade, and crushing. Removed false trails from glove motion and inspected 14 slow-motion clips. `#42` `3188f2c` `bb38d86` `a399f49` `794a3a5` `be325b6` `49d680a`

**30. Camera and legibility.** Compared a 0.75× camera, paused overview, and wide view with fixed text. Flagged blur after the sprite change. Preserved room size and introduced 2× tracking, V for wide play, M for overview, and remote insets that group stacked Echoes and avoid vital overlays. `#16` `#42` `#43` `5bb0ae9` `960015a` `2c17836` `a5794e9`

**31. Timeline and pause inspection.** Designed two bottom timelines with compact icons during play and millisecond timestamps on pause. Distinguished slot states, handled dense and simultaneous inputs, paginated details, and resumed the original timing. `#14` `#43` `6348c5b` `b72f373` `959d6a5` `10a4fe6`

**32. Revising hold indicators.** Found that only the last second appeared. After restoring the countdown, rejected the cluttered numbered rings and chose three shrinking bars above the helmet. Kept numbers on the timeline and pause details and used color in play and insets. `#42` `#43` `bb38d86` `cbb65de` `10a4fe6`

**33. Circuits and door feedback.** Implemented power feedback in Calibration and Levels 1, 3, and 4. Used separate branches, amber pulses, and independent red flashes and sounds in the last second. Checked repeats, pause, jams, camera changes, and failures. Removed floor markers and the crate stop and retested an earlier stop. `#44` `d29cff8` `cdeb871` `91bc65c`

**34. Environmental storytelling.** Reviewed the observation room before extending its style to the shaft, machine room, and core hall. Used dust, reversing debris, fans, and steam to foreshadow the failure. Chose the rotating core and alarm sweep, dimmed only the distance, and removed redundant or revealing labels. `#45` `bac73ab` `c856afc` `1c64c08` `e34ab46` `5d7fcf4`

**35. Localization and menus.** Chose English by default and supported 238 Traditional Chinese entries. Expanded P4’s menu into cold and dawn variants, level previews, controls, settings, pause, and results. Tested three volume buses, subtitles, fullscreen, cancel, persistence, and older saves. `#40` `#47` `1ce314e` `7f5404f` `45881eb` `87994d9` `000c464` `73e747c`

**36. Full-screen typography trials.** Requested complete screen comparisons of A, A+, and A++ after spotting inconsistent small type. Selected A++, integrated Cubic, Spleen, and QiuYeYuanTi, and checked 28 bilingual screens and two resolutions. `#47` `9698030`

**37. Rewriting all four hint sequences.** Reduced intrusive instructions and made H reveal help on demand. Asked for a riddle, a clue to the least obvious mechanism, then a direct answer with a playful aside. The 12 bilingual hints address the closed gate, relay, carrying a partner back, and delayed activation. `#9` `#48` `#55` `60fc91e` `53536a6` `281e208` `44f5e2d` `d86cd16`

**38. Reminder timing and progress.** Changed the early 30-second reminder to 120 seconds for both the first and later prompts. Preserved hint depth across slot changes, recordings, replays, and gates. Canceled another timing experiment and retained the current setting. `#48` `#54` `#55` `266859a` `d86cd16`

## Story and cutscenes

**39. The last rescuer.** Developed the rescuer’s motive, the experiment to protect the last person through a door, and the accident in which the core repeatedly resets itself. Distributed the story across the opening, Calibration, room art, and farewell. `#18` `#49` `7f5404f` `45881eb` `2b9d9a8` `2f294ff`

**40. Opening rescue drill.** Flagged mismatched character scale and an unclear safety signal. Selected an orange vest and a wide establishing shot before the glove close-up. Staged two knocks, a release, the falling gate, and the rescuer pressing the switch again. `#49` `c3c910b` `a8d1d18` `14139d4`

**41. Volunteer scene and wristband simulation.** Identified the missing link between the drill and the lab. Added a time jump, recruitment terminal, voluntary enrollment, wristband fitting, and simulated door hold before the playable tutorial. `#49` `6e8908d` `14139d4`

**42. Radio dialogue and broadcasts.** Compared voices, radio filtering, and perceived distance. Left about eight seconds between the radio lines and delayed the score to second 21. Triggered calibration, lockdown, and instability messages separately, using bilingual displays and suppressing repeated warnings on retry. `#49` `#53` `2f294ff` `c3c910b` `a8d1d18` `14139d4` `85c1f40`

**43. Farewell and knock timing.** Shortened the last warning and brought the occupant count to zero. Staged two knocks and one reply from each Echo. Changed the particles and delayed departure until both faded. The #49 review recording showed a maximum 8.1 ms gap between the six knocks and their flashes. `#49` `a8d1d18` `6e8908d` `14139d4`

**44. First launch, credits, and replay.** Specified first-launch playback, skipping, and menu replay. Connected the last room to the farewell, credits, dawn menu, and unlocked ending. Investigated a missing intro after reinstallation and distinguished existing save behavior from a clean start. `#47` `#49` `#50` `99b8b32` `50c96b7` `87994d9` `a8d1d18` `ad98ed8`

## Sound effects, music direction, and mixing

**45. Sound palette and triggers.** Assigned Pulse to controls, Forge to machinery, and Prism to time effects after listening tests. Separated input markers from successful mechanism sounds. Fixed missing impacts, residual retry audio, and independent door resets. `#46` `aaf2125` `e6e01f6` `15881da`

**46. Two-door warning trials.** Balanced overlapping alarm levels. Chose the B mix, lifting the second gate by five semitones so the pair could be distinguished in mono. Checked the final flashes, ducking, pause, and reset. `#46` `7534c87` `d58f1af` `3092849`

**47. Revisiting the soundtrack.** First selected the four-note Afterimage motif, lowered Level 3, and tested layers driven by Echo count. Rejected a full transition demo for thin timbre, weak melody, and repetition. Reopened the music plan in #53, auditioned alternatives with effects, and selected two motifs. `#46` `#53` `b590a58` `33f2423` `e6e01f6` `85c1f40`

**48. Music for each puzzle.** Combined two studies for Level 1, chose call and response for Level 2, and moved to strings for Level 3. Compared three finales and replaced live layering with a fixed arrangement of the four-note lab and five-note rescuer themes. The loops run 96, 96, 108, and 132 seconds. `#53` `33f2423` `85c1f40`

**49. Music outside the four rooms.** Chose the opening cue, piano and strings for the cold menu, and a 69-second Calibration loop. Cut music on power failure and lowered the gate by 6 dB during lockdown speech. Left space for the knocks, then returned to piano and the dawn menu. `#49` `#53` `85c1f40`

**50. Music continuity.** Compared three two-note transitions of about 2.75 seconds each. Kept playback continuous across menu pages. Filtered Esc and failure audio, softened the M overview, restored the mix over about 0.4 seconds, and preserved position on R. Documented instrument sample credits. `#53` `85c1f40`

## Testing, presentation, and release

**51. Regression suite ownership.** P1 first committed 17 of the 18 release test files. P4 started the slot tests, which P1 restored and extended. Covered routes, physics, failures, controls, cameras, interface, languages, and audiovisual behavior. Isolated saves and audio preferences. `#8` `#9` `#13` `#14` `#15` `#16` `#17` `#47` `35ce8a2` `1988640` `2369cbc` `6348c5b` `0ee699b` `5378514` `73e747c`

**52. Frame and timing comparisons.** Compared 7,667 motion and timing records across the four rooms to detect gameplay changes after the visual revisions. Checked transitions at two resolutions in both languages. Measured nine relay schedules against observed intervals and tested failed routes. `#13` `#41` `#42` `#47` `#48` `7810c8a` `49d680a` `9698030` `7ff8b75` `347023a`

**53. Playtesting and release decisions.** Repeatedly played builds, reviewed footage and feedback, and decided which changes needed rework or could be merged. All members playtested. Informal comments described the game as fun, challenging, and inventive. No participant count, times, or ratings were collected. `#6` `#9` `#41` `#44` `#45` `#46` `#49` `5ea05a5` `cbb65de` `d58f1af` `14139d4`

**54. Windows builds and verification.** Progressed from early room exports to a recoverable prototype and visual review builds. Locked c192fc0, reimported and exported Windows x64, and checked binaries, licenses, archives, CRC, backups, and SHA-256. The source and exported pack each passed the same 2,091 checks across 18 suites. `#15` `#40` `#41` `#42` `#50` `1988640` `14d24b4` `297e20f` `1ce314e` `7810c8a` `49d680a` `c192fc0` `ad98ed8`

**55. Continuous playthrough and extra footage.** Organized four room demonstrations. Recorded a 19,776-frame, 329.60-second scripted run from the opening to the dawn menu. Captured failure, retry, music, language, and pause examples with pauses for viewers. Kept scripted results separate from human playtests. `#50` `cc0b11c` `ad98ed8`

**56. Demo package and handoff.** Planned the eight-minute English demo. Supplied unadorned clips, stills, slide-by-slide content, playback notes, motivation, architecture, challenges, an AI prompt for assembly, and a fallback clip. Prepared input, slow-motion relay, and bilingual hint comparisons. Checked 23 videos and organized 81 source images. `#50` `ad98ed8` `c52e591`

**57. Revising the last two demonstrations.** Replaced abridged clips with full clears, compared wide views, then began close to the player. Delayed the Level 3 overview and waited for the Level 4 broadcast before widening. Updated slides 8 and 11, narration, and cue times. `#50` `ad98ed8`

**58. Slide assembly and playback repair.** P2 assembled the first deck using P1’s materials, instructions, and prompt. P1 revised it, investigated failed external links, and prepared a version with 12 embedded videos. File checks alone do not establish successful playback on the presentation computer. `#50` `ad98ed8`

**59. English presentation and Q&A.** Prepared an early two-minute progress talk and a timed final script. Revised openings, slide cues, pauses, and explanations of the gate puzzle, music, ending, and dawn menu. Prepared rehearsal materials and English answers on AI assistance, workflow, art, audio, and engineering challenges. `#50` `ad98ed8`

**60. Release and public review copy.** Arranged the development release and chose a separate public repository to protect student details. During reporting, prepared team credits, source, licenses, instructions, Windows v1.0.0, 36 suite records, and 18 timing records. Verified the public release separately. `#18` `#50` `c192fc0` `ad98ed8` `c52e591`

**61. Final report and attribution review.** Directed the English APA 6 report and Traditional Chinese counterpart. Requested the architecture figure, design challenges, iterations, and evidence links. Reviewed ownership of designs, prototypes, and integration. Separated tracking from deliverables and identified possible further development and a future Steam release.

[Back to the task tables](../DEVELOPMENT.md) · [Game source](../GAME/) · [Test data](../data/)
