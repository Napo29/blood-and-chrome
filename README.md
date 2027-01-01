![Blood & Chrome](images/banner.jpg)

# Blood & Chrome
*A Final Chapter MC career mod*

**A biker club career for GTA VI story mode.** Knock on the club's door, sit through the vote, earn your vest, then climb from Prospect to President of the Final Chapter MC.

*[Version française](README.fr.md)*

> Offline single player only. No game files are included.
> Available in **English** and in **French**: pick the zip you want.

## Features

- **Initiation at the table**: the club votes, the hammer falls, you take your vest off the table. A new vest for every rank.
- **Five ranks**: Prospect, Member, Sergeant-at-Arms, Vice President, President.
- **220 missions** spread across Leonida: arson with Molotovs, car chases, tailing, smashed cars, debts, deals, escorts, raids, deliveries.
- **Dealing**: take product from the club on credit, sell it on the street, or meet M7, San4San, the Guardias, the Kingfishers and a crooked deputy. Heat, debt and trust all count.
- **Attacks**: now and then, thirty rivals roll up on one of your places in cars, in three waves. You get a warning, two minutes to prepare, six brothers, and a crate with an assault rifle, a pistol and ammo.
- **Guard duty**: three one-minute watches with cars and bikes passing by, and a 30% chance that armed rivals jump out.
- **Bike workshop**: paint, repair and wash your bike in a workshop set up with props from the game.
- **Crash pad**: put a camp bed, a drinks machine and a snack machine in any club location. Sleep to pass the time, eat and drink to refill health, stamina and focus.
- **A brother in the van**: on van jobs, a club member rides shotgun and comments on your driving.
- **Brothers who talk**: ask for news, advice or a story, and give them a hard time. They also talk to you, and to each other, when you walk in, hang around or ride with them.
- **Jobs in real stores**: smash the display case of a jewelry store, or clean out a stash behind a gas station, with the game's own gestures and loot.
- **Your own GTA bag**: drugs or cash go in your loot bag, the one from the game. If it is on the ground, pick it up before loading or delivering.
- **Club businesses**: a bar, a garage, a warehouse and a farm. Buy your share, supply them by van, collect your percentage. No stock, no money.
- **Club bikes**: parked face to face in the yard. You start with an old Enduro, six more unlock with reputation, up to the big Westerns. Buy them in the yard, call them anywhere, repair them by hand.
- **Your brothers**: ride together, call for backup, or run into one who needs help on the road.
- **At home in the clubhouses**: sit at the table, order a drink at either bar, buy a round for the whole room.
- **Jason and Lucia**: the mod follows whoever you play, and each keeps their own vest.

## Gallery

| | |
| --- | --- |
| ![](images/route.jpg) | ![](images/pont.jpg) |
| ![](images/table.jpg) | ![](images/nuit.jpg) |
| ![](images/bar.jpg) | ![](images/depot.jpg) |
| ![](images/rue.jpg) | ![](images/soir.jpg) |
| ![](images/cour.jpg) | ![](images/fus.jpg) |
| ![](images/salon.jpg) | |

*Promotional images, retouched.*

## Requirements

- GTA VI **1.0.2.1** running on PC through a compatible port. Tested on **Vodka Continued**; other ports are untested.
- [VISE](https://github.com/letilav0/VISE) **1.2.2** or later, with `vise-luau.asi`.

## Install

1. Close the game and **back up your saves**.
2. Download the English or the French zip from the Releases page. Install only one.
3. Copy the `scripts` and `plugins` folders into the folder that contains `vise.ini`. Accept the merge.
4. Start the game in story mode. A nine-page guide opens the first time; you can read it again in *Settings*.

To update or switch language, copy the new files over the old ones. Your progress is kept.

To uninstall, delete `scripts/final_chapter_prospect.luau`, `scripts/lib/fc_*.luau`, `scripts/fc/` and `plugins/final-chapter-gang.asi`.

## Getting started

1. Press **End** to open the club menu and choose *Join the club*, or go to The Thirsty Wolf in Ambrosia and knock.
2. Stand at the end of the table and wait for the vote.
3. Take your vest, then use the club sign outside for your first job.

## Controls

| Input | Action |
| --- | --- |
| End | Club menu |
| Interact (F by default) | Take, drop, talk, knock, sit |
| Aim at a brother, unarmed | Brother menu |
| K (hold to rev) | Tinker with your bike, start it, rev it |
| L | Stop the engine |

## About the native plugin

`final-chapter-gang.asi` is optional but recommended. Without it, the game treats you as an intruder inside the clubhouses: suspense music, and saving can be refused.

- It only works on game build 1.0.2.1 and does nothing on any other version.
- It changes, in memory, the trespass rules of these clubhouses. It restores them when you leave.
- It never touches game files, saves or the network. The full source is in `plugin-src/`.

## Known limits

- This is a beta. Keep a backup of your saves.
- Messages in `vise.log` are in French.
- The workshop is made of props placed in an existing building, not a new building.
- Loading a script while you play can cause a short stutter. So can leaving a clubhouse.
- A store you already robbed stays closed for a while: sleep, then come back in the daytime.
- The mod's menus and texts are drawn in a separate window. To record them with OBS, use *Display Capture*, not *Game Capture*.
- The suspense music may still start near Irons Building Supply.

## Start over

Club menu > *Settings* > *My career* > *Erase everything and start over*, then restart the game. This clears the mod's progress, not your game save.

## Build

`python tools/build.py` builds `dist/en` and `dist/fr` from `src/`. Copy the content of one of them into the game folder.

```
zig cc -target x86_64-windows-gnu -O2 -shared -s -I <VISE>/sdk/include -o plugins/final-chapter-gang.asi plugin-src/fc_gang.c
```

## Credits

By Napo. Built on VISE. Not affiliated with Rockstar Games or Take-Two Interactive.
