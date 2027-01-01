<img src=".github/logo.png" alt="Tomzopo Tools logo" width="128">

# Tomzopo Tools

Best-in-slot gear for World of Warcraft: Forever, previewed on your own character, with what you've collected ticked off.

- **Gear:** Tier 1 and Pre-Raid lists, with cheaper alternatives where there are any, and lists of your own to change and share
- **Consumables:** what to bring for your spec, and whether you have enough in your bags or bank

Gear data comes from WowSims. Healer lists are blank for now: copy one to fill it in.

## Using it

Open it with `/tzt`, the minimap button or the tab on
the character sheet. It opens on your own class and spec, with your favourite build there, or the first of your lists. Its settings are in the game's options under AddOns: click the gear under the portrait at the window's top left, or type `/tzt settings`.

The wardrobe opens at the left, where the game's own windows do. With one of those open, such as your professions,
it sits to its right, and moves as they open and close. Turn off **Snap to game windows** in the settings to drag
it anywhere; it then opens where you left it.

The dropdown under the list is for presets: combinations of the list's own items, such as what to wear for a boss, or **Realistic**, a Tier 1 that's easier to get. It's on **BiS**, and grey for
lists that have no presets yet. Where WowSims has a cheaper Pre-Raid list, its items are among the alternatives.

The Tier 1 and Pre-Raid lists can't be changed, but you can copy them. The **Manage lists** button, or the same at the end of the list dropdown, opens a window with
every list for the spec, with its builds under it (such as Melee and Ranged for Survival). Your lists are in sections of your own: click the plus on one to make a blank list there, and click the small gear on
one to share, duplicate or delete it, or to set its name, icon and tags (tank, healer, damage, PvE and PvP). Drag a list or section to move it. Click the star on any build, here or in the build dropdown, recommended ones too, to make it your favourite: opening the window or picking the spec then opens that one, and not the first list. **Share** gives you text to send to another player, who clicks the note icon on a section to import it there. The recommended lists are always in view at the bottom: drag the divider above them to give them less room or more.
Your lists can have builds too, each with its own items: pick **New build** in a list's menu, or in the build dropdown while the list is open. **Name and icon** in a build's menu changes those. Drag a build to move it within its list, or to another: the first is the one the list opens on. **Duplicate to** in a build's menu copies it to any of your lists, or to a new one. Delete the first, and the next takes its place. **Duplicate with its builds** in a list's menu copies all of it, recommended lists too. **Share** in a list's menu sends it with all its builds too, and in a build's menu just that one. The recommended lists have no Share, as they come with the addon.
It folds out of the main window's side if there's room. **Pop out** makes it a window you can drag anywhere, and **Attach** puts it back.
The minus on a list hides its builds, and the one on **Recommended** that whole section. They stay folded until you click the plus. **Hide all recommended lists** takes those out of Manage lists and the list dropdown, or untick it to pick just one of them. Gear and Consumables have their own, on their pages of the settings. The dropdown keeps them for a spec you have no lists of your own for.

To see in item tooltips which lists an item is on, click the pin beside the star of a gear list's build under **Manage lists** (it lights up while the build is tracked), or tick **Track in item tooltips** in its menu. It works for any number of lists, and each character tracks its own. The tooltip then has a line for
each list the item is on, and whether it's BiS, Situational or an Alternative there. The icons for those can be changed in the settings.

Consumables have lists of their own on their tab, made and shared the same way, with how many you want of each in them. A gear list can be linked to one under
**Linked consumables** in its menu: opening the gear list then opens those consumables too, and you can share the two together. A list with builds goes with every list they're linked to.

Click a slot to see its items and enchant. A slot has three sections: **Equipped** is the one in use, the best in normal situations unless you pick a preset,
**Situational** is for items that are best against some monsters or in some places, and **Alternatives** for ones worth considering while you gear up.
To change one of your lists, open the full window and click **Edit** at its top right, and **Done** when you've finished; closing the window does that too. The panel beside the character sheet is only for looking: there, right-clicking a slot shows or hides it on the model.
On a list that can't be changed, **Edit** makes you a copy. Then drop an item on a section's button to add it there, or click the button to add any number at once: shift-click them, or type their IDs. **Equipped** takes one. While editing, click an item to equip it. Every item has a grip at its right end: drag it to change
the order or move it to another section, and right-click it to equip or remove it. Drag the equipped item out to another section to leave the slot empty, and drag or drop another one in. The two ring slots share their choices, and so do the two trinket slots.
To swap what a slot uses, right-click it while editing and pick **Choose another item**, then click one from its list; **Add new item** takes item links or IDs.
**Add items** at the top of the item list, while editing, takes any number of items for any slots: shift-click them, or type their IDs. Each goes with its slot's alternatives, or in the slot if that's empty. A one-handed weapon goes with both hands' if your class can dual wield.
**Swap** on the enchant lists every one that fits.

The **Consumables** tab on the right lists what WowSims uses for the spec, one pick per slot. To change it, pick something else or type another amount, and name your own copy of the list. Type how many
you want of each: a row is green with enough in your bags, yellow if some of it is in the bank, and red
if you need more. The shopping list beside them has what you still need and where to get it. Click a slot for what else fits it. A stat in grey is already
covered by another elixir or scroll, so it doesn't add up.

## The website

The same lists are on the web, at https://tomzopo.github.io/TomzopoTools/, with the consumables and WowSims' talents for each. To build a list there, open a spec and choose
**Copy and edit** or **New list**, then click a slot to pick its item, enchant, and situational and alternative items. **Export to addon** gives you text to
paste in the game: open **Manage lists** and click the note icon on a section. It can export the consumables too, linked to the gear. **Import** takes a list
shared from the addon, and **Copy a link** makes one that opens the list for anybody. There are no builds there, so a list with several becomes a list for each. Lists made there are kept in that browser only.

## In the game

To take your own character to [WowSims](https://www.wowsims.com/forever/), use the WowSimsExporter addon.

When someone in your guild or group has a newer version, a line in the chat says so, and so does the window's title. Addons
can't go online to check, so they tell each other their version.

It comes as three addons in one download. **Tomzopo Tools** is the window, minimap button and settings; **TZT: Gear**
and **TZT: Consumables** are modules that need it. Turn off a module you don't want in the game's AddOns list.

- `TomzopoTools/`, `TomzopoTools_Gear/`, `TomzopoTools_Consumables/`: the addons, exactly as the game loads them.
  `Specs.lua` and `Data.lua` are generated.
- `tools/`: a Rust program that builds the data and releases, runs the tests, and switches which version the game loads.
- `site/`: the website, just files: open `site/index.html` to try it. `data.js` is generated. Pushing changes to it on `main` publishes it.
- `.cargo/config.toml`: makes `cargo addon` run it, from the top folder. Without arguments it lists the commands.

## Working on it

```
cargo addon setup     # once
cargo addon dev       # point the game at this checkout, then /reload after each change
cargo addon dev NAME  # or at another worktree, by its name or branch; "main" is the main checkout
cargo addon dev list  # the worktrees, and which one the game uses
cargo addon screenshots  # the newest release without its version, for screenshots
cargo addon test
```

All of these run from the top folder.

New files, or changes to the `.toc`, may need a full restart of the game.

The working copy has a small dev window under the main one, which releases leave out. It has a **Reload UI**
button, an **Open after reload** checkbox, and the version, worktree and branch as they were when
`cargo addon dev` was last run. For debugging it also has:

- **Show Lua errors**: the game's own setting, so it covers every addon.
- **Frame Stack** and **Event Trace**: the game's `/fstack` and `/etrace`.
- **Inspect**: the addon's tables, saved data and frames in the game's table inspector.
- **Errors**: how many Lua errors and warnings there have been since the last reload, from any addon, and a click to read them.
- The addon's memory, counted when the window opens, and its time per frame.
- **Show Advanced**: the settings pages' switches, with a dropdown for the core's or a module's, and a
  **Reset...** menu to put the settings, the lists or everything back to their defaults. Each asks first, and
  **Undo Reset** brings back what this character had before the last one.

## Releasing

The version is the Git tag. Each `.toc` says `@project-version@`, which is filled in when a release is
built; seeing that in the game's addon list means you're on the working copy. **Pushing a version's tag
publishes it right away**, on CurseForge and GitHub, and taking it back on CurseForge is by hand.

In Delta or Claude Code, `/release` goes through all of it: it checks `main`, drafts the version and notes, asks before it tags or publishes
anything, and checks what was published. Its steps are in `.agents/skills/release/SKILL.md`.

By hand, with everything merged and `main` the same as on GitHub:

```
cargo addon tag feature                   # the next beta; or "fix", or a version of your own
git push origin v0.8.0-beta               # the version it says; this publishes it
cargo addon check-zip FILE                # check a zip, such as the published one from the GitHub release
cargo addon release beta                  # put the newest one in the game; without "beta", the last full release
```

Every release gets a new version, betas too:

- The first number is for major releases, and only goes up by hand: `cargo addon tag v1.0.0`.
- The second is for new features: `cargo addon tag feature` goes from `v0.7.2-beta` to `v0.8.0-beta`.
- The third is for bug fixes and very minor features: `cargo addon tag fix` goes from `v0.8.0-beta` to `v0.8.1-beta`.

`cargo addon tag` builds a zip in `dist/` and checks it before it makes the tag. `check-zip` does the same for any release's zip: the versions, that every file
the `.toc` files name is there, that nothing from the working copy is left in, and the licences.

Pushing the tag runs `.github/workflows/release.yml`, which tests it, packages it again, and sends that to CurseForge and to a GitHub release. That's
turned on by the variable `CURSEFORGE_PROJECT_ID` in the GitHub repo's Actions settings, with a CurseForge API token as the secret
`CF_API_TOKEN`. Without the variable, as in a fork, nothing is published and the zip is only kept on the workflow run.

`v0.8.0-beta` is published as a beta (a pre-release on GitHub), `v0.8.0-alpha` as an alpha and `v0.8.0` as a
full release. Any other suffix is refused.

Dev and release share the same saved settings, since they are the same addon to the game.
The tests run against a fake WoW API: they check logic, not how things look.

## Licence

Copyright (C) 2026 Tomzopo and contributors. Tomzopo Tools is free software under the GNU General Public License,
version 3 or later: see `LICENSE`. You can use, change and share it, and build on it, as long as what you release stays
under the same licence, with its source. Contributions are accepted under that licence too: see `CONTRIBUTING.md`.

The gear data comes from [WowSims](https://github.com/wowsims/forever) and stays under its own MIT licence: see `THIRD_PARTY.md`.
