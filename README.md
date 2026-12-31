# Merge An Egg to Hatch

The code of my Roblox game. Merge matching eggs into better ones, hatch them, and fill your pen with animals that earn cash.

**Play it:** https://www.roblox.com/games/80222291985510

I designed and directed the game. The code was written with Claude, working live in Roblox Studio.

## What's in it

- 122 eggs to merge through and 165 animals to hatch
- A hatch where the egg flies up, the luck number climbs, and it crashes
- Upgrades, 10 rebirths, daily rewards, offline cash and a pet index
- Game passes, products and an endless Forever Pack
- A tutorial and layouts for phone, tablet and PC

## Where things are

| Folder | What it does |
| --- | --- |
| `src/server` | The game itself: eggs, hatching, cash, saving, purchases, analytics |
| `src/shared` | Balance numbers, shop items and number formatting, used by both sides |
| `src/client` | What players see: hatch animation, HUD, windows, tutorial |

## Good places to start

- [`Config.luau`](src/shared/Config.luau): every balance number, and the luck and odds math
- [`DataService.luau`](src/server/DataService.luau): saving with a lock, so two servers can't use one save at the same time
- [`Shop.luau`](src/server/Shop.luau): purchases, with receipts marked as done only once the reward is saved
- [`Analytics.luau`](src/server/Analytics.luau): the onboarding funnel, store funnel and economy tracking
- [`HatchShow.luau`](src/client/Controllers/HatchShow.luau): the hatch sequence

The server decides luck, cash and what hatches. The client only asks, and shows the result.

## Not included

This is the code only. Models, UI art, sounds and the map aren't in here, so it won't run on its own.
