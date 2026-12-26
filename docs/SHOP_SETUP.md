# Opening the shop

The shop is built, but everything in it says COMING SOON until its item exists on
Roblox and its ID is in the game. There are 26 items: 25 game passes, which are kept
forever, and 1 developer product (Skip Level), which can be bought again and again.

**Before you start:** the items belong to one game. If the game moves to another
account, they have to be made again there, and what players bought does not move.

## The quick way

1. Let the API key make items. Open
   [your API keys](https://create.roblox.com/dashboard/credentials), edit the key that
   publishes this game, and add two API systems for this game: **Game Passes** and
   **Developer Products**, each with **Read** and **Write**. Save. If Roblox shows a new
   key, put that in the `ROBLOX_API_KEY` secret on GitHub. Never paste it anywhere else.
2. On the repository's Actions page, open **Create shop items** and press
   **Run workflow**. Leave **dry run** ticked the first time: it only shows what it would
   make, and tests the key.
3. Run it again with **dry run** off. It makes the 26 items, on sale, with their
   pictures, and prints a list of IDs. Running it again is safe: it skips what exists.
4. Put the IDs in `src/shared/Config/MonetizationConfig.luau` (see below), and publish.

## By hand

In the [Creator Dashboard](https://create.roblox.com/dashboard/creations), pick the game,
then **Monetization**.

- For a pass: **Passes**, then **Create pass**. Add the picture, name, description and any
  fitting category. Put it on sale at its price; if the page did not ask for a price, open
  the pass again and look for its sales settings.
- For Skip Level: **Developer Products**, then **Create developer product**, with its
  picture, name, description, category and price.
- To get an ID: hover over or hold the item's picture, press **⋯**, then
  **Copy Asset ID**.

The pictures are in `assets/shop-icons`, named by the word in the "Goes in" column.

| | Name | Robux | Kind | Goes in | Description |
|---|---|---|---|---|---|
| 1 | Golden Bike | 149 | Pass | `goldenBike` | A black and gold motorcycle with glowing wings. Looks only: every bike rides the same. |
| 2 | Neon Bike | 99 | Pass | `neonBike` | A pitch black motorcycle lit up in electric blue. Looks only: every bike rides the same. |
| 3 | Ghost Bike | 199 | Pass | `ghostBike` | A pale, icy motorcycle with a tattered tail. Looks only: every bike rides the same. |
| 4 | Galaxy Bike | 249 | Pass | `galaxyBike` | A deep purple motorcycle dusted with stars. Looks only: every bike rides the same. |
| 5 | Cyber Bike | 299 | Pass | `cyberBike` | White armour, hot pink circuits and glowing rims. Looks only: every bike rides the same. |
| 6 | Fire Trail | 29 | Pass | `fireTrail` | Leaves a line of flames behind your bike. |
| 7 | Lightning Trail | 49 | Pass | `lightningTrail` | Crackling bolts chase your back wheel. |
| 8 | Rainbow Trail | 49 | Pass | `rainbowTrail` | Six bright bands that loop when you flip. |
| 9 | Lava Trail | 59 | Pass | `lavaTrail` | A molten streak that drips as it cools. |
| 10 | Galaxy Trail | 79 | Pass | `galaxyTrail` | A ribbon of night sky, full of twinkling stars. |
| 11 | Ninja Rider | 49 | Pass | `ninjaSkin` | Dresses your rider as a ninja, with a streaming red headband. |
| 12 | Skeleton Rider | 79 | Pass | `skeletonSkin` | Turns your rider into a skeleton with glowing eyes. |
| 13 | Robot Rider | 99 | Pass | `robotSkin` | Turns your rider into a robot with a glowing visor and an antenna. |
| 14 | Astronaut Rider | 149 | Pass | `astronautSkin` | A space suit for your rider, with a golden visor and an air pack. |
| 15 | Confetti Crash | 39 | Pass | `confettiCrash` | Every crash bursts into confetti. |
| 16 | Lightning Crash | 59 | Pass | `lightningCrash` | Lightning strikes wherever you crash. |
| 17 | Pixel Disintegration | 79 | Pass | `pixelCrash` | When you crash, your bike and rider break up into cubes. |
| 18 | Fireworks Crash | 99 | Pass | `fireworksCrash` | Rockets shoot out of every crash and burst overhead. |
| 19 | VIP | 299 | Pass | `vip` | The exclusive Royal Flame motorcycle, and a gold VIP tag over your rider and by your name in chat. |
| 20 | 2x Coins | 149 | Pass | `doubleCoins` | Every run pays double coins, for good. Star times and bikes stay the same. |
| 21 | Custom Bike Colors | 49 | Pass | `bikeColors` | Pick your own body and trim colors for any of your bikes. |
| 22 | Exclusive Stunt Animations | 79 | Pass | `stuntMoves` | Your rider does a Superman, a No Hander and more in big jumps. Just for show. |
| 23 | All Trails Bundle | 399 | Pass | `allTrails` | All five trails: Fire, Lightning, Rainbow, Lava and Galaxy. |
| 24 | All Cosmetics Bundle | 799 | Pass | `allCosmetics` | The Golden, Neon, Ghost, Galaxy and Cyber bikes, all 5 trails, all 4 riders, all 4 crash effects, Custom Bike Colors and Exclusive Stunt Animations. Does not include VIP, the Starter Pack or 2x Coins. |
| 25 | Starter Pack | 49 | Pass | `starterPack` | The exclusive Trailblazer motorcycle, the Fire Trail and 500 coins. The coins are given once. |
| 26 | Skip Level | 15 | Developer product | `skipLevel` | Opens the level after the one you are on. Gives no stars, time or coins, and you can still ride the skipped level later. |

## Where each ID goes

Everything goes in one file, `src/shared/Config/MonetizationConfig.luau`. Each line has the
word from the "Goes in" column. Replace its `0` with the ID, just the digits:

```lua
goldenBike = 0, -- before
goldenBike = 1234567890, -- after (an example, not a real ID)
```

An item left at `0` stays COMING SOON, so they can be opened a few at a time.

The prices in the shop come from Roblox. To change one, change it in the Creator
Dashboard; the game needs no update.

## Trying it

- In Roblox Studio, buying is free: its window says that it is a test purchase and that
  no Robux are taken. This is the way to check every button.
- In the live game, purchases are real, including the owner's.
- Free trials of passes are off unless you turn them on. If you do, a trial unlocks
  everything in the pass while it lasts, except the Starter Pack's 500 coins, which only
  come with buying it.
