# Manual test plan (physical devices)

Automated tests cover the rules, the save file and a scripted play-through.
They cannot judge feel, frame rate, sound or real fingers. Run this list on
real hardware before publishing. Mark each line PASS / FAIL and note the
device.

Suggested devices: one small Android phone (about 5.5", mid-range), one recent
iPhone with a notch or Dynamic Island, and one tablet if you intend to support
tablets.

## Install and first launch

- [ ] Fresh install starts with no network connection and reaches the home screen.
- [ ] Nothing important sits under the notch, status bar or home indicator; the touch controls clear the home indicator.
- [ ] PLAY starts practice; the card disappears after about 3 seconds or on tap.
- [ ] The lobby can be climbed and the cat rescued without being told what to do (watch a new player, do not coach).
- [ ] Being caught by the water during practice puts the climber back on a ledge instead of ending the run.

## Core feel

- [ ] Holding an arrow runs at once; sliding the thumb to the other arrow turns round.
- [ ] Dragging anywhere else on the left half also moves; a resting thumb does not.
- [ ] A tap on the right half is a small hop; holding it is a clearly higher jump.
- [ ] Both thumbs work at the same time (run and jump together) with no missed presses.
- [ ] A jump pressed just before landing fires on touchdown; a jump just after running off an edge still works.
- [ ] With Jump assist off the game is noticeably stricter but still fair.
- [ ] Jumping up through a ledge and landing on it feels natural.
- [ ] Sliding planks carry you; you do not slip off while standing still.
- [ ] Rescue: the animal leaps into your arms, a sound plays, the paw counter goes up once.
- [ ] Live wires are obviously dangerous before you reach them.
- [ ] The water gauge and the arrows at the bottom make it clear how close the water is, including in bright light.
- [ ] In the water, the ring above the climber gives enough warning to escape.
- [ ] Play 10 runs: every game over has an obvious cause shown on the result screen.
- [ ] Frame rate looks smooth for a 5-minute climb.

## Interruptions

- [ ] Phone call / notification shade during a run: the game is paused when you return, and the water has not moved.
- [ ] Press the home button mid-run, reopen: the pause menu is showing; Resume continues.
- [ ] Force-close mid-run, reopen: home offers CONTINUE CLIMB in the section you had reached, with the same animals.
- [ ] Android back button: pauses during play, closes dialogs, leaves the app from home.
- [ ] Rotate the device: the game stays in portrait.

## Settings

- [ ] Music and sound sliders change volume independently; both at zero is silent.
- [ ] Vibration off stops all vibration.
- [ ] Reduce motion removes the screen flash and shake, calms the water and freezes the menu background; the game is still fully playable.
- [ ] Larger text applies on the next screen and nothing is clipped.
- [ ] How to play restarts practice.
- [ ] Reset progress asks first, then empties the sanctuary and unlocks but keeps settings.
- [ ] Privacy and Credits & licences open and scroll.

## Progress

- [ ] End a run: the animals shown on the result screen match the increase in the sanctuary count.
- [ ] The sanctuary shows cats and dogs in the numbers rescued; an empty sanctuary says so.
- [ ] Reaching a milestone is announced on the result screen and the item can then be selected.
- [ ] A locked item explains how many more rescues are needed.
- [ ] A selected outfit and district show in the next run; a selected room and mood show in the sanctuary.
- [ ] Close and reopen the app: sanctuary, unlocks, bests and settings are all still there.

## Sound (not yet reviewed by ear)

- [ ] Music loops without a gap or click.
- [ ] The cat and dog rescue sounds read as a cat and a dog.
- [ ] No effect is harsh, too loud relative to the others, or annoying after 5 minutes.
- [ ] Sound stops when the app goes to the background.

## Soak

- [ ] Play for 20 minutes including many quick retries: no crash, no slowdown, no stuck screen.
