# Cheeki's Debug Menu for Mud and Blood

Press **F7** at the main menu to set up a campaign test or open a blank battlefield. Press **F7** during a battle to place units, vehicles, pickups and structures, or to target support effects.

In Trench mode, press **F7** and click **+25 Commander's Coins** in the upper right. Each click adds 25 spendable coins to your Classic profile. The game saves the new balance with your normal progress.

**Use a separate test profile and back up your save first.** Campaign settings and Recon profile edits can change your progress. The menu is designed primarily for Campaign. Classic has dedicated tools, but wider Classic compatibility is untested.

## Install

1. Install [QuarterMaster](https://github.com/Gamiseus/QuarterMaster) for Mud and Blood.
2. In **Mods > Browse**, search for **CheekisDebugMenuQM**. Alternatively, download the [v1.7.9 mod ZIP](https://github.com/cheekistrelok/MudandBloodDebugMenu/releases/download/v1.7.9/CheekisDebugMenuQM_v1.7.9.zip) and import it into QuarterMaster.
3. Enable the mod in your test profile, launch the game and press **F7**.

## Try a quick test

Choose **Test Map** from the F7 menu to start with a separate squad on a blank field. Open F7 again, select **Spawn soldiers**, choose a unit and click the field to place it. Click again for another copy. Press **F7** to stop placement. When you're finished, open the menu and choose **Leave Test Map**.

## Campaign setup

![The main menu with the biome selector open and campaign mission numbers beside each location](docs/campaign-menu.webp)

| Tool | What it changes |
| --- | --- |
| Battle conditions | Randomize the conditions or choose three specific ones, including registered custom conditions. Applying changes rebuilds the map. |
| Biome | Jump to a campaign location while preserving how far ahead or behind schedule you are. |
| Days ahead / behind | Adjust campaign timing independently of the biome. |
| Difficulty (NG+) | Change the New Game Plus difficulty for testing. |

## Battlefield tools

![The in-game F7 menu showing the soldier, vehicle, weapon, loot and support categories](docs/battlefield-menu.webp)

Use the mouse wheel to browse long lists. The available choices depend on the game mode and loaded mods.

- **Spawn soldiers** places Allied or Axis troops.
- **Spawn vehicles** places vehicles controlled by the game's AI.
  With a compatible Recon build, open **Axis vehicles** during a patrol to place a BTR-152, ZIL-151 or ZIL-151 DShK. The carrier starts on the road nearest your click, or at the clicked spot on a roadless map. One carrier can be active at a time.
- **Spawn weapons** and **Spawn loot** put pickups on the ground.
- **Spawn support** targets each click with an airburst, Dev blast, fire, smoke or a supply drop.
- **Place structure** adds battlefield objects. Right-click, press **Esc** or press **F7** to stop placing them.

The menu builds its lists from game data and can pick up content from other mods. If you're testing custom battle conditions, check that their IDs are unique.

## Mode-specific tools

**Classic** · During a Classic battle, add 5 tactical points or trigger a blitz wave. Refresh the wave list to pick up waves registered by other mods.

**[Recon](https://github.com/cheekistrelok/MudandBloodRecon)** · With Recon v0.41.1 or later enabled, open **F7 > Recon** between missions. Add 25 intel, raise or lower heat by 10 points, or change the profile rank. Changing rank sets career XP to the start of that rank and updates weapon and pistol unlocks without sending a promotion memo.

## Credits

Thanks to Urb for Mud and Blood and to Gamiseus for QuarterMaster.
