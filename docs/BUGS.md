# Known issues and open risks

Priorities: **P0** blocks release, **P1** should be resolved before a public
launch, **P2** is polish. Nothing here is hidden behind a passing test.

## P0

None known.

## P1

| # | Issue | Why it matters | What to do |
|---|---|---|---|
| 1 | Never run on a physical phone or tablet. | This is a two-thumb platformer: reach, comfort and accidental touches can only be judged with real hands. Everything was tested with scripted touches on a software renderer. | Run `docs/MANUAL_TEST.md` on real devices. |
| 2 | Audio has not been listened to by a person. | All sounds and the music loop are synthesised by code and checked only numerically (levels, length, loop seam). The "meow" and "woof" are approximations. | Listen on a phone speaker and headphones; tune `tools/make_audio.py` or replace files in `assets/audio`. |
| 3 | Bundle identifier is a placeholder (`com.harry0052.floodrunner`). | It cannot be changed after the first store upload. | Decide the final id before uploading. |
| 4 | Only a debug-signed APK was built. | Store builds need a release keystore (Android App Bundle) and a Mac with Xcode (iOS). | Follow `docs/EXPORT.md`. |
| 5 | Difficulty has only been played by scripts. | The reference climber is far faster than the water at its top speed, which proves every building can be climbed, not that the pace suits people. | Watch new players; tune `water_speed_start`, `water_speed_per_chunk` and `water_speed_max` in `data/tuning.json`. |

## P2

| # | Issue | Notes |
|---|---|---|
| 6 | "Larger text" applies from the next screen, not instantly. | A toast says so. |
| 7 | Shape edges are not anti-aliased (the Compatibility renderer has no 2D MSAA). | Invisible on high-density phone screens; slightly visible on low-density tablets. |
| 8 | One music loop for the whole game. | A second loop for the sanctuary would add variety. |
| 9 | English only. | All text is in code; no localisation tables yet. |
| 10 | Three building sections plus the lobby. | The launch content the blueprint asks for. They are mirrored and shuffled, but a long climb repeats them. |
| 11 | The two districts differ in colour only. | Harbor Heights uses the same sections as Brickwork Row. |
| 12 | A resumed climb starts on the first ledge of the section last reached, with the water reset below. | By design (a checkpoint is saved at each new section and each rescue). Animals already carried are kept; animals already rescued in that section do not reappear. |
| 13 | Ledges can be jumped through from below. | Intentional (one-way platforms keep the climb flowing) but it is a platformer convention new players may need a moment to learn; practice teaches it by doing. |
| 14 | The debug APK manifest lists `android.permission.DUMP` (from Godot's debug template). | Confirm it is absent from the release build's manifest before upload. |
| 15 | Safe-area insets were only exercised with simulated values. | Real cut-out shapes should be checked on a notched device. |
| 16 | On wide screens the building keeps its phone width, with dark walls either side. | Intentional so the climb is the same for everyone. |
| 17 | The sanctuary shows at most 14 animals at once. | The count above the room is always the real total. |
| 18 | The menu background (a live climb) is frozen when Reduce motion is on. | Intentional. |
