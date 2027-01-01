# Tomzopo Tools

A World of Warcraft: Forever addon: best-in-slot sets for every spec, previewed on the
player's character, with collected tracking, and the consumables to go with them. README.md covers usage and releasing.

## Commands

All of them run from the top folder: `cargo addon` is an alias in `.cargo/config.toml`.

- `cargo addon setup`: builds the tools, which are in Rust. Optional: `test` and `data` build them too when needed
- `cargo addon test`: run after every change to the Lua or the tools
- `cargo addon dev [worktree or branch]` / `dev list` / `release [vX|beta]` / `status`: which version the game loads
- `cargo addon screenshots`: the newest release without its version in the title, for screenshots
- `cargo addon data`: refresh the gear lists; review the diff before committing. It ends with what changed in WowSims' lists: new ones, added or to add by hand, and renamed ones.
  It stops, with nothing written, if one of ours has gone missing
- `cargo addon tag feature|fix|vX`: test, build a zip, check it and tag this commit. `feature` and `fix` work out the next beta
- `cargo addon check-zip FILE`: check a release's zip, from `dist/` or published. Its name has to say the version

Never edit the copy in the game's AddOns folder: a release install is replaced on the next
switch, and a dev install is a link to this repo. Check `cargo addon status` first when a
change doesn't show up in game.

## Layout

Three addons in one repo and one download. The modules need the core and never each other; the core does nothing alone.

- `TomzopoTools/`: the core.
  - `Core.lua`: the global `TomzopoTools` that modules use, module registration, saved data and events. No UI.
  - `Lists.lua`: what the modules' own lists have in common: `ns.NewBook` (lists and their headings), links between them, and sharing as text. No UI.
  - `Widgets.lua`: rows, row lists, dropdowns, icon buttons, side tabs and the box that shows links.
  - `Window.lua`: the window, its tabs, class, spec, list and version, the character sheet tab, and where it all goes.
  - `Browser.lua`: the list browser, a window of its own for the open tab's lists, and the list dropdown's menu. `ListEditor.lua`: a list's name, icon
    and tags.
  - `Minimap.lua`: the minimap button, drawn like LibDBIcon's but without the library. Its place is
    `TomzopoToolsDB.minimapAngle`.
  - `Settings.lua`, and `Settings.xml` for its one template: the pages in the game's options, under AddOns: the core's, and one under it for each module with settings.
  - `Updates.lua`: says when there's a newer version, heard from guild and group members' addons.
  - `Dev.lua`: the dev window under the main one. Not in releases. Its switches come from `ns.ListSettings`, a page at a time by a dropdown, and its resets go by
    each module's `saved`, and the core's `ns.saved`: anything not named there counts as a setting, so add new saved lists to it. `DevInfo.lua`, git-ignored, is
    what it shows about the checkout; `cargo addon dev` writes it, so it's as of the last switch.
- `TomzopoTools_Gear/` ("TZT: Gear"): `Gear.lua` (slots, collected status, alternatives; no UI), `Lists.lua` (what's in the
  player's own lists, and sharing it; no UI), `UI.lua` (model, picker, item list, the preset, tier and reputation dropdowns)
  and `Tooltip.lua` (tracked lists in item tooltips, a module of its own without a tab).
- `TomzopoTools_Consumables/` ("TZT: Consumables"): `Consumables.lua` (picks, their options and what overlaps; no UI),
  `Lists.lua` (the player's own lists; no UI) and `UI.lua`.
- `TomzopoTools/Specs.lua`, and each module's `Data.lua`: **generated**. Change `tools/src/build_data.rs` and run `cargo addon data` instead.
- `tools/`: a Rust crate, one program with all the commands (`src/main.rs`); `cargo addon` runs it. Its build goes in `tools/target`, git-ignored.
- `tools/src/addon.rs`: `dev`, `release`, `status`, `tag`, and what `test` and `data` run. A dev install is symlinks, or junctions on
  Windows, where symlinks need admin rights. The game's folder is `WOW_ADDONS`, or the usual one on a Mac, or where Battle.net installed it on
  Windows. Its tests switch made-up folders, never the game's. A module that's dropped goes in `GONE`, so old installs of it are taken out.
- `tools/src/check_zip.rs`: what `check-zip` looks for, which `tag` runs on what it builds, and `test` on what the working copy would make.
- `.agents/skills/release/SKILL.md`: the `/release` skill, for doing a release. Delta reads skills from there. Claude Code reads `.claude/skills/`, where
  a short one of the same name only points to it, so change the steps in the first. The packager leaves out everything that starts with a dot.
- `tools/src/new_lists.rs`: adds lists that are on WowSims' pages but not in `classes` in `build_data.rs`, and keeps our names for them.
  `tools/wowsims_lists.json` is its record of them: commit it with the data.
- `tools/src/consumables.rs`: the consumables part of the data: slots, WowSims' picks and their options.
- `tools/src/factions.rs`: which side can get an item, and the other side's version of it.
- `tools/src/upgrades.rs`: the Tier 0.5 sets: their quests, and the dungeon set's pieces those take.
- `site/`: the website (GitHub Pages), plain files without a build or libraries; `index.html` works opened from disk. Not in releases.
  - `data.js`: **generated** by `tools/src/site.rs`, which `cargo addon data` runs: the addons' own data files as they are, and what the game would otherwise say about
    an item, from WowSims: stats, effects, sets, icons' names and talents. `cargo addon site <wowsims checkout>` makes it alone.
  - `lists.js`: the rules (what goes where, who can wear it) and sharing, a port of the modules' Lua. Nothing about the page. `app.js` is the page.
  - `.github/workflows/pages.yml` tests and publishes it when it changes on `main`. `site/logo.svg` is a copy of the logo.
- `.github/logo.svg` is the logo, and `logo.png` the README's copy. `.github/minimap.svg` is its round cut for the minimap button,
  drawn at 64x64 as `TomzopoTools/Media/Minimap.tga` (uncompressed, 32 bit): redraw that by hand after changing it.
- `tools/src/test_addon.rs`: loads the addons in Lua 5.1 against a fake WoW API (`tools/lua/api.lua`): all together
  (`checks.lua`), then each module alone (`alone*.lua`). The checks are Lua, built into the program.

## Modules

- A module is a table given to `TomzopoTools.RegisterModule`; the top of `Core.lua` lists its fields and the functions
  the core calls. A new one shouldn't need changes to the core, only its folder in `.pkgmeta`, and in `ALL`
  and `files` in `test_addon.rs`.
- In a module, `ns` is its own and `core` is the core's. Gear's `f` is the core's window; the modules hang their frames on it.
- Each has its own saved data: `TomzopoToolsDB`, `TomzopoToolsGearDB`, `TomzopoToolsConsumablesDB`, and `...CharDB` per character.
  Its settings go there too, and on its own page of the options: the core's page has only what's in `TomzopoToolsDB`.
- `core.selected` is the class, spec and version, from the core's `ns.Classes`. A module's own `ns.Classes` has its part
  of the same specs and versions, found by name. The tests check that they match.
- A tab can have lists (`module.lists`, described at the top of `Core.lua`). The core shows the open tab's in the list dropdown, always in the same place so
  the header doesn't jump, and in the list browser. Preset, tier and reputation are Gear's, and only on its tab.
- With one tab there are no tabs on the window's edge. A module without an `id` has none.
- `core.PlayerSpec` is the talent tree with the most points; `GetSpecialization` is 1 for everybody on this client. Druids have one spec for
  cat and bear, Feral, with Bear, Cat and Hybrid as its versions, in that order, and it opens like any other. They were two specs, and telling which by the talents was a guess.
- A spec that's made of several has their names in `was` (Specs.lua, from build_data.rs), for what was saved and shared under them. On login `book.MoveSpecs` moves the lists and
  sections, and `core.MoveSpecKeys` whatever goes by `class/spec`: **anything new that's saved by spec has to be moved there too**. Old shared text, and the website's lists and links, are read by either name.
  A version has a `sim` of its own where its page on WowSims isn't the spec's.

## How it works

- Gear's data is class > spec > version > list (`ns.Classes`). A list has `items` by inventory
  slot ID, and optionally `alts`, `situational`, `suffix` and `enchant`
  (IDs; `ns.Enchants` has their text and source by slot). A list's `url` is its source page; without one it is the
  spec's WowSims page (`sim` on the core's spec).
- The provided lists are read-only (`ns.CanChange`): only the player's own can be edited. Edit on a provided one asks for a name and
  makes a copy, opened in edit mode. Changes players had made to provided lists become lists of their own on login (`ns.MoveChanges`).
  Most of `checks.lua` edits provided lists, so it turns `CanChange` off; `browser.lua` checks the real rule.
- The player's own lists belong to a class and spec, whichever version is open (`TomzopoToolsGearDB.lists`, and `.headings` for the headings
  they made to keep them under). A list has an `id`, which the provided ones don't, and its `ns.SetKey` is `class/spec/#id`, so it can be renamed.
  It's a full copy, and later changes are saved apart under that key, so "Restore original item" goes back to what was copied or imported.
  Use `ns.ListName` for its name: one called "BiS" stays so.
- Picking a spec opens the player's favourite build for it, or else the first of their own, in the browser's order (`book.FirstList`), and a recommended one only without any. Gear does so each time the
  spec changes (`TomzopoToolsGearCharDB.listSpec` has the spec its open list was picked on), and Consumables until a list has been picked for that spec and version, or each time with a favourite, unless a gear list's link has just picked one. Changing only the version doesn't.
- The favourite (`favourites` in each module's saved data, by `class/spec`) is one build among all the spec's lists, recommended ones too: the id of one of the player's, or the names of a
  provided list and its version. It stays with its build when those are reordered. A provided one brings its version, the open tab's before another's (`FavouriteVersion` in Window.lua). The star for it is left of
  each build in the browser, where builds are indented: on the list's row was disliked. The build dropdown has it too, at the right of each build (`ns.StarRadios`), but the sheet's doesn't. It isn't copied or shared.
- Builds are dragged into order within their list (`book.PlaceBuild`). Put first, another build becomes the list (`HandOver`): the name, heading, tags, icon, being folded and the links to
  the list go over to it, and every `of`. The ids stay with what's in the builds, so what's saved by `ns.SetKey`, tracked, or open doesn't change. Anything new that's about
  the list and not a build has to go over there too. Deleting the first build (`book.DeleteBuild`) hands it over to the next, and the only build has no Delete. Dragged to another list (`book.MoveBuild`) the first does the same. The
  only build can be dragged there too, and its list is gone then, so that asks first. Code that keeps a list while the player can do other things should ask `book.MainList` again.
- Duplicate in a build's menu is a submenu (`DuplicateBuildMenu` in Browser.lua) of the lists the copy can go in, and a new one; in a list's menu it copies the whole list.
- The player's own lists can have builds, in place of the spec's versions. A build is a list of its own, with its own id, and `of`, the id of the list it
  belongs to, which is itself the first build (`list.build` names it, Standard without, and `list.buildIcon` is its icon). With one of the player's lists open the version dropdown has its builds
  (`ns.BuildsMenu`), and `core.selected.version` stays as it was underneath, and is what the provided lists in the list dropdown open. `book.MyLists` has the builds
  too, and `book.ListsUnder` doesn't. Share in a build's menu is for that one, and in the list's for all of them (`WholeList` in Browser.lua). The provided lists have no Share: everybody has them.
- A shared list is a line of text with a checksum (`TZT1!...` for gear and `TZC1!...` for consumables; the core's Lists.lua has the rest). It comes from
  other players, so each `ns.ReadList` trusts nothing in it. Change `FORMAT` if older versions couldn't read a new one.
- A list with all its builds is shared as a text for each, with a + between them, and `b:` or `o:` in it for the first build or another (`ns.PackList`'s `as`). Versions
  from before skip those and make a list of each, so `FORMAT` stayed. Up to 30 builds (`BUILDS_MAX`, in Browser.lua and the site). With its consumables, every list its builds are linked to goes along once, with
  its own builds, and `l:` says which build is linked to which.
- A gear list can be linked to a consumable list (`list.link`, its id or `recommended`), and several can share one. Opening it opens that one in
  Consumables, but picking its spec or version again doesn't, since the player may have picked another after. Opening the window does. The modules don't know each other: it goes through the
  core (`ns.FollowLink`). Shared with its consumables, the two texts have a + between them.
- A list can carry a `tier` list, the best one using the tier set. The No tier / Tier set dropdown
  (`TomzopoToolsGearCharDB.tier`) swaps it in; it shows only on lists that have one. In Gear's UI.lua
  `listed` is the list picked and `set` is that or its `tier`. Each saves its own changes.
- A list named `PreBiS (Darkspear)` is a variant of `PreBiS`, kept apart in the data but left out of the list dropdown (`ns.BaseLists`).
  A reputation dropdown (`TomzopoToolsGearCharDB.darkspear`, called Theramore for Alliance) picks it, shown only on lists that have one.
- WowSims' cheap and budget Pre-Raid lists aren't lists here: `cheaper` in build_data.rs makes their items the Pre-Raid list's `alts`. They had a
  dropdown (Max, Cheap), which was dropped; `MoveCheapLists` in Gear.lua moves what was saved on them, before `ns.MoveChanges` makes lists of it.
- WowSims' "P1 Realistic" lists (Retribution's) aren't lists either: a Tier 1 list of their own was disliked. `Source::Realistic` in build_data.rs makes each a preset of
  Tier 1 called Realistic, with its items in the `alts`. A preset has no enchants, so the list's stay on.
- Changes to the provided lists were saved under `class/spec/version/list` names (`ns.SetKey`). Players who haven't logged in since those became
  read-only still have them, so renaming any of those orphans what they saved. The `BiS` and `PreBiS` lists are shown as
  Tier 1 and Pre-Raid by `ns.ListName`; the data keeps the old names.
- Addons can't open a browser or use the clipboard (`LaunchURL` is restricted), so links are
  shown in a box to copy (`core.ShowLink`): the list browser's, for where a list is from and for sharing one.
- Items the player adds to a slot are kept in `TomzopoToolsGearDB.added` for the alternatives and `.situational`, by the same names and in the player's order (shirts and
  tabards only in `TomzopoToolsGearCharDB.added`), apart from the one in use in `custom`. They stay in their section until removed by right-click. Added with
  a section, an item goes there; without one (dropped on the slot, or chosen from its menu) it goes in the slot as its BiS. `.bis` held more
  than one BiS before, and `InitDB` moves those to the front of the alternatives. The first change to a slot's sections copies the list's own items there, in
  their places (`ns.TakeOver`), and marks the slot in `.owned`: from then on it shows only what's saved, so the list's own can be moved and removed too.
  Rings and trinkets are taken over together.
- The two ring slots share their alternatives, and so do the two trinket slots (`ns.PAIRED`): the lists' own and those added, which
  are saved under the slot they were added to, or last moved in, and removed from both. What's in use in the other slot isn't offered.
- Tracked lists: the tooltip of an item on one has a line for each, with the
  icons of the class, the spec and the list (a build's own, or else its list's), the list's name and always its build's (Standard without one) in its class colour, its spec and class (leaving out the character's own class looked like a mistake), and a mark for the part it's in, BiS, Situational or Alternatives, with the word.
  They're after the game's own lines and an empty one, above other addons', each on a band of its class's colour (the part's before, so mostly gold); the word keeps the part's. Without the bands they were too easy to miss there;
  right under the item's name, and a heading over them, were tried and dropped.
  Saved by `ns.SetKey` in `TomzopoToolsGearCharDB.tooltipLists`, for each character: for the account, as it was before (`ns.InitTracked` moves those), alts' lists showed too, which wasn't wanted. By that key the player's own lists stay tracked when renamed; `trackSituational` and `trackAlternatives` are about the progress instead.
  The lines are in the list browser's order, the player's own before the recommended ones, with the character's own class first.
  `ListByKey` in Tooltip.lua finds a list by its key, provided or the player's, and one that's gone is ignored. Lines come from an index by item: whatever changes
  a list, other than the functions hooked there, has to call `ns.ListsChanged`. It's picked in each list's menu in the
  list browser (`lists.Options`), or with the map pin beside the star on each build's row (`row.track`, by `lists.Tracks` and `lists.Track`): grey until it's
  tracked. A speech bubble and a gold magnifying glass by the gear, only there when tracked or under the mouse, were tried and disliked. A folded list has it if any of its builds is tracked. Before it, nothing but the menus said what was tracked. A button of its own in the header was disliked. The marks' style is a setting (`tooltipMarks`): in those menus it was out of place.
- Item tooltips are added to with `TooltipDataProcessor.AddTooltipPostCall`, which covers them all: bags, loot, links in chat and the comparisons. It's registered for `AllTypes`, not `Item`:
  the game calls those first, so our lines are above other addons', whichever loaded first. `AddLinePostCall` is for a place
  among the game's own lines.
- Enchants have no alternatives: picking one replaces it (`TomzopoToolsGearDB.enchants`, 0 for none). A pick that
  doesn't go on the item in use (`EnchantFits`) is left out but not forgotten.
- `ns.Enchants` has every enchant for a slot up to WowSims' `CURRENT_PHASE`, as its own picker shows. Above that is its "Unknown" phase:
  Classic's, not confirmed for Forever. `on` is what one needs (2H, Shield, Off-hand), by the rules of its `enchantAppliesToItem`. Fishing lines are left out.
- Weapons go on the model with their enchant (`TryOn`'s third argument, the same IDs as `ns.Enchants`), so the game shows its glow, if any.
- In the dressing room a slot's enchant is a small icon beside it, on the side of the model and level with its bottom, or centred above a weapon (`CreateSlotEnchant`). It opens the slot's page, and in edit mode the list of enchants, and has a setting
  (`TomzopoToolsGearDB.showEnchants`).
- What's hidden on the model is saved per character for all lists (`TomzopoToolsGearCharDB.hidden`), weapons for each class (`hiddenWeapons`).
- Shirt and tabard (slots 4 and 19) are per character, shared by all lists, shown only in
  the dressing room, and never counted in the progress. Gear's settings page turns them off as a whole;
  the window has no checkbox for it, since right-clicking a slot hides one on the model.
- An enchant is ticked when the listed item itself has it (`ScanEnchants`), and never counted in the
  progress. Its icon is the game's
  own (item or spell), the same for most spells; icons picked by effect were tried and disliked.
- The main lists' rows are compact, each tab with a setting of its own (`TomzopoToolsGearDB.compactGear` and
  `TomzopoToolsConsumablesDB.compactConsumes`, on by default): one line, so a full gear list fits without scrolling. Off, they have
  two lines and scroll. `list:RowHeight()` gives the height. A slot's page always has two lines.
- Gear's list can hide its sources (`TomzopoToolsGearDB.listSources`) and its enchants (`.listEnchants`), both shown by default. What's left gets the room.
  Without the enchants a row is green with the item alone. A slot's page and the tooltips still have both.
- In the full window, rows have a source column (`AddSourceColumn` and `SplitSource` in Widgets.lua): an icon for the kind, and who.
- What a consumable does is the game's own description of its spell (`ns.ItemEffect`), so it's in the player's language and not in
  the data. Until it loads, and where another pick covers some of the stats, it's the stats, the covered ones in grey.
- A row in the item list turns green once the item and its enchant, if it has one, are both ticked, and yellow with the item but
  not its enchant. Status colours, here and in Consumables, are `core.RowStatus`: the fill of the game's stat bars
  (`common-stat-bar-white`), tinted. A gradient fading from the left, and the stripes' band in grey and tinted, were disliked.
- `better` in build_data.rs swaps Boots - Minor Speed for Boots - Speed in every list.
- Consumables: a slot is a set that replaces one another (WowSims' `groupName`, or its one flask, food and so on).
  What's recommended for a version (`consumes`, its number in `ns.ConsumeSets`) is a list called Default, read-only like Gear's: changing anything in
  it asks for a copy. The player's own belong to a class and spec (`TomzopoToolsConsumablesDB.lists`), with the picks and amounts in them
  (`list.picks[slot]`, a list so a slot can have several later). They have no edit mode. Which is open is kept per character and version
  (`TomzopoToolsConsumablesCharDB.list`). Picks and amounts from before become "My Consumables" on login (`ns.MovePicks`). Across slots, a stat elixirs and
  scrolls share counts once, at the larger amount (`ns.Overlap`). Rows are green with enough in the bags, yellow
  if some is in the bank, red if short. Nothing is remembered once used up.
- Ammo is a slot under Weapons for hunters, rogues and warriors. WowSims only picks one for hunters: for the others it starts empty, but in view. It isn't among WowSims' consumables: the kinds and their damage come from its
  `sim/hunter/ammo_auto_gen.go`, and the pick from a build's settings. WowSims takes every weapon to fire arrows, so a hunter with a gun
  has to pick a bullet. A hunter wants 1000 and the others 200 unless the player says otherwise (`ns.DefaultWant`), and one of anything else.
- db.json has sources for gear only. Consumables' come from the files WowSims builds it from (`Sources` in consumables.rs): its
  AllTheThings, Questie and AtlasLoot extracts, and its spells' reagents for recipes. About 17 have none.
- WowSims has phases for gear and enchants but not for consumables, so ones that aren't in the game yet are listed by hand: `UNAVAILABLE` in consumables.rs.
- WowSims' holiday and ungrouped miscellaneous items are left out.
- "Collected" covers equipped, bags and bank, and stays on after an item leaves.
- `mode` is `"float"` (full window) or `"beside"` (next to the character sheet, own class
  only). Each remembers its own selection: `last` and `sheet`, and the same keys in Gear's `list`.
  Each time either is opened it starts on the character's own class and spec (`StartingPlace` in Window.lua), and on the favourite there or the first of the player's own lists
  (the modules' `Select(opening)`), not where it was left. With neither, it keeps the version and recommended list. It used to do so only on login. Going from the sheet to the full window (`Expand`) keeps the list.
- The window title starts with [Dev] when `ns.dev` is set, or like [v0.8.0 Beta] in a beta or alpha
  (`ns.BuildTag`). The `@do-not-package@` block in Core.lua that
  sets it, like the one in Gear.lua with an example preset, is cut from releases by `addon.rs` and the packager; the tests run with and without it. The same goes
  for the dev files' lines in the `.toc`; the files themselves are left out by `finish_release` and `.pkgmeta`.
- Updates: on login and on joining a group the addon sends its version to the guild and group, and only those with a newer one answer.
  The message is just the version tag, so other kinds can be added later: this ignores what it can't read. Everyone is told of
  full releases, players on a beta or alpha of betas, and only those on an alpha of alphas. It's said in the chat once a login, in the full window's title and in the
  minimap button's tooltip, and forgotten after a week without hearing it (`TomzopoToolsDB.update`). The working copy has no version, so it
  neither sends nor hears; to see the notice, `/run TomzopoTools.ShowUpdate("v9.9.9")`.
- The game writes settings straight into the saved tables, then a callback applies them
  (`ns.ApplySheetSettings` in Window.lua, or the function a module gives `Check`). `SetParentInitializer` is avoided
  since it can taint the game's options: a switch under another (`Check`'s `above`) is a row of our own template instead, `Settings.xml`, with its mixin in Settings.lua. The options can't be opened in combat.
- With `besideWindows` on (the default), `Place` in Window.lua puts the window right of the game's rightmost open
  window (`GetUIPanel`). Without enough room the newest window stays, as with the game's own: ours closes when another opens,
  and opening ours closes others (not in combat, where that's protected). It used to shrink instead, which was disliked. It isn't registered as a UI panel
  itself: those can't be opened by addons in combat, and can close one another. Other addons' windows
  and bags aren't followed. With none open it goes where the game's windows open. Like
  those, it can't be dragged; with the setting off it can, and `pos` remembers where.
- The panel beside the sheet has the game's expand button by its cross (`Expand` in Window.lua): the full window, on the same list.
- The panel beside the sheet moves past Class Codex's docked panel, and its tab sits above
  Class Codex's tab.

## The website

- Lists made there go to the addon as the text it already imports, so **a change to either `FORMAT`, or to what goes in a shared list, has to be made in `site/lists.js` too**.
  `cargo addon test` checks it with Node (`tools/site_check.js` and `tools/lua/site.lua`): both have to write the same text for every provided list, and the addon has to read
  lists made on the site without losing anything. Without Node that part is skipped, and says so; the workflow has it.
- A list there is gear and consumables in one. Exported, they're two lists, linked by the + between them. It has no builds: `readAll` makes a list of each, with the consumables it's linked to.
- Lists, what's collected and the side are in the browser's `localStorage`, under `tzt.`. There's no server. A shared link has the whole list in it.
- Names in lists come from other players: everything goes through `esc()` on its way into the page.
- Icons load from Wowhead's server, as on WowSims, so none are in the repo. WowSims has none for many new items: those show a letter.
- Items above WowSims' phase 1 are its "Unknown" ones, left out of the picker unless asked for.
- Talents aren't part of a list: the addon has none.

## Data sources

- Everything comes from github.com/wowsims/forever (MIT). See THIRD_PARTY.md.
- A new list goes wherever we have another of its group on WowSims' page (`new_lists.rs`). New builds, cheaper and realistic lists and
  anything unclear are only reported, to add to `classes` by hand. Lists WowSims has commented out or marked `devOnly` are ignored. In the checks, find a list by name (`listAt`), not by its place.
- Saved data uses our names for lists, so they mustn't change. A list is known by its WowSims file, whatever they call it: `added` in `tools/wowsims_lists.json` has our name and place
  for each one that was added by itself, and `names` is only for saying when WowSims renames one. If a file goes missing, give the list its new one, there or in `classes`, and keep
  the name. Only take a list out if WowSims really dropped it.
- Healer lists (Resto Druid, Holy Paladin, Disc and Holy Priest, Resto Shaman) are blank on
  purpose, for the player to copy and fill.
- WowSims gives one item per slot, so its lists have no alternatives but its cheaper and realistic lists' items and what the player adds. Offering the spec's other lists' items
  was removed: a Tier 1 item isn't an alternative on the Pre-Raid list, nor the other way round.
- `ns.FactionTwins` pairs Horde items with the Alliance's version of them. WowSims doesn't pair them, so `factions.rs` does: only for
  one side each and the same but for the name, or for PvP and reputation gear nearly so. The names beside them are for checking.
  Lists and saved changes keep either ID, and Gear.lua (`ForFaction`) shows the player's side's.
- Sources differ by side too: an item has the Horde's, then the Alliance's if it's another, and `core.SideSource` picks when it's shown.
  Ask `core.Faction` for the side, not the game: the faction symbols in the dev window change it, until a reload.
- Tier 0.5 is told by who sells it (`TIER_HALF` in build_data.rs), and its source says the set first, then the seller.
  `ns.Upgrades` (`upgrades.rs`) has each piece's quest, the dungeon set's piece it takes and where that drops. The quests come from WowSims' AllTheThings extract.
- `ns.Items` has the items in lists, with their twins. `ns.Sources` has the sources of all other gear in db.json, for items players add. "Added by you" is only for what neither knows.

Only WowSims' data goes in this repo. Don't add another site's lists or data without its author's written permission,
which has to allow open source; the tests refuse lists credited to another site. The addon can already show such lists:
`credit` and `url` (kept for the list browser), `alts`, `tier`, and Darkspear variants. No list uses them now, so the tests check them on
made-up lists. Leave that code in.

## Client notes

- Interface 16001. The client has modern Blizzard UI (`WowStyle1DropdownTemplate`,
  `PortraitFrameTemplate`, `LargeSideTabButtonTemplate`, `MenuUtil`, `C_Item`) with classic
  slots, including ranged. Blizzard's code for this client is the `forever` branch of github.com/Gethe/wow-ui-source, with its own
  parts in the `Camelot` folders: look up the names of templates and art there. Before using a new template or API, check that another installed
  addon for this client uses it.
- `/reload` picks up edits. New files or `.toc` changes may need a full restart.
- The game rewrites SavedVariables on logout and `/reload`: only edit them while logged out.

## Design decisions

- The name is Tomzopo Tools wherever players read it, with modules as TZT: Gear, and `TomzopoTools` in code, folders and saved data.
- Look like part of the game's own modern UI, clean and uncluttered.
- Our text is in the game's 2002 font, not its Friz Quadrata: `ns.Font` in Widgets.lua copies one of the game's font objects in
  `ns.FONT`, so use it in place of a `GameFont...` name. The game's own controls keep their font. Chinese clients have no 2002, so keep theirs.
- Tier or no tier is a second dropdown. A checkbox and a hand-drawn left/right toggle were tried
  and disliked; the toggle looked out of place, so use the game's own controls.
- Reputation is a dropdown of its own too, not an entry among the lists.
- The list browser is a window of its own that folds out of the main window's side by default, if there's room, with a button to pop it out or attach it
  (`TomzopoToolsDB.browserAttached`, nil until the player picks). It used to start popped out. The Manage lists button at the header's top right (`f.browse`; just Lists on the sheet) opens and closes it, with a small arrow for the way it folds (`ns.DrawBrowseButton`). It's a red button like Edit: the square arrow that folds out the character sheet's right side, with words beside it, was tried and liked less. "Manage lists" at the end of the list dropdown opens it too. Its class
  and spec are the same dropdown as the main window's (`ns.CreateSpecDropdown`), and picking one there picks it in both. It's a child of the main window, so it closes with it.
  Attached, the tabs move to its outer edge (`core.SetSide`): with the tabs between the two it looked bad. While the name and icon window is open they're
  hidden (`ns.ShowTabs`), since it opens right where they are, and they showed over it whatever its strata. It stays open from tab to tab, with the open one's lists.
  A provided list is there once, with the spec's versions under it as its builds (`ProvidedLists`), and opening one picks its version too (`row.version`). A section for each
  version, with the same lists in each, was disliked. The player's lists look the same, with one build or several: a row for the list, which isn't lit, and a short one for each build, the first too (`row.part`).
  A minus or plus at the left of each list's row, the player's and the recommended alike, folds its builds away (`row.fold`): only that does, and a click on the row still opens the list. The open build's list is lit only while it's folded.
  Its art is the gold plus and minus of the game's quest tracker, which has a sharp double-size version. The reputation list's boxed ones (`campaign_headericon_open`) have none, so looked pixelated, and in grey were disliked. What's folded is in `TomzopoToolsDB.folded`, by tab, then by the list's id, or class, spec and name for a recommended one (`ns.IsFolded` and `ns.SetFolded` in the core's Lists.lua).
  The Recommended heading has one too, which folds the whole section for every spec. Settings, off by default, hide the recommended lists: `hideRecommended` everywhere, and `hideRecommendedBrowser` and `hideRecommendedDropdown` in one place each.
  Gear and Consumables each have their own, in their own saved data and on their own pages (`book.RecommendedSettings` and `book.HidesRecommended` in the core's Lists.lua): one for both on the core's page was disliked. The two are under the first in the options, ticked and grey while it's on. That's only how they look: what was picked in them is kept. The dropdown, also the sheet's, still has them for a spec without lists of the player's own, so there's always something to open and copy. It also kept them while one was open, which looked like the setting didn't work.
  Each version of a spec with several has an `icon` in Specs.lua, from build_data.rs, and a player's build by the same name has it too (`ns.BuildIcon`).
  Every list is under a heading. "My Lists" is only the default one, which can be renamed or deleted too: a fixed section was disliked, and so were
  slim labels for headings. They're large text over a gold line: on the band of a slot page's headings, the grip ran into its ornaments. Deleting a heading deletes its lists, after asking.
- A list's icon is picked in the game's own selector (`IconSelectorPopupFrameTemplate`, as for macros and equipment sets), with our tags at its foot; a
  picker of our own was replaced, as the built-in ones are preferred. Keep its OnShow and OnHide replaced (`Create` in ListEditor.lua): the template's change a
  count that the action buttons' code reads, which would taint them. Tags (`ns.TAGS`) use the group finder's role icons and
  the quest log's raid and PvP icons.
- The provided lists are called Recommended on screen ("Provided" was disliked), and come last, under that heading, in the browser and the dropdowns alike.
  In the browser they have a pane of their own pinned to the bottom (`b.provided`), in view however far the player's own (`b.rows`) scroll. It's as tall as its lists and their builds, but leaves the player's own `OWN_ROWS`. The divider over it (`b.split`) can be dragged, for all tabs and specs at once (`TomzopoToolsDB.recommendedHeight`): never taller than its lists, and either pane keeps `LEAST_ROWS`. Dragged to where it would be by itself, that's nil again.
- Headings are called sections on screen. Each has a plus by its gear for a new blank list under it (it had a menu of lists to start from; now those are duplicated instead), and the guild roster's note icon to import one there (it was an Import button at the top, and a download arrow looked odd). The green plus is first, then the others in the same grey, and New Section, with a plus too, is at the foot of the window:
  large green buttons among the rows for both (`AddButton`) were disliked.
- Lists and headings in the browser are dragged into order, like a slot's items (`RowDrag` in Widgets.lua); Move up and Move down in their menus were replaced.
- Class and spec are one dropdown with icons (`f.specDropdown`), not icon rows or side tabs: each class opens a submenu of its specs, and picking
  one picks both. Closed it says both, in the class's colour. On the sheet it's just your own specs. They were two dropdowns before.
  The full window's header has two columns of dropdowns (`COLUMN_X` and `ns.COLUMN2_X` in Window.lua): this over the version, and the lists over the preset.
  The version is always shown, with only the versions that have the open recommended list (Feral's Tier 1 is just Cat's), and grey when that's only one. Those without a name of their own say Standard.
- The preset dropdown (`f.preset` in Gear's UI.lua) picks a combination of the list's own items, such as for a boss: it changes what's in use, not the list, and has no items
  of its own. `list.presets` is `{ { name, items = { [slot] = id, or 0 for empty } } }` (`ns.PresetItem` in Gear.lua); slots that aren't in one, or whose item isn't in the
  list any more, keep their BiS. The one picked is `TomzopoToolsGearCharDB.presets`, by `ns.SetKey`. On a slot's page the preset's item is under Equipped, and the BiS in its old place (`ns.GetOptions`).
  The progress is the list's, so it's the same with every preset. Editing is always on the BiS, and the sheet has no presets. Without any it's grey.
  Ready-made ones go in `PRESETS` in build_data.rs, picked by hand since WowSims has no data by boss, which adds what the list lacks to its situational items.
  There are none by boss yet, only Realistic, which comes from WowSims' own lists: Valdrus (Subtlety, Hemorrhage, Tier 1) is an example for testing, in a `@do-not-package@` block in Gear.lua, and isn't to be released. Players are to make
  their own only in custom lists, which has no UI yet: a copied or shared list (`Flatten`, `Body` and `ReadPreset` in Gear's Lists.lua) keeps those it has.
  Showing just the situational items or alternatives with this dropdown was a misunderstanding.
  It's always under the lists: moving it left when there was no version was disliked. A longer progress bar in place of the second column was tried and dropped.
- The lists (Tier 1, Pre-Raid) are a dropdown right of class and spec (`f.lists`, the core's; `ns.ListIcon` in Gear's UI.lua picks the icons); bottom tabs and icon side tabs were replaced.
- Don't open the wardrobe inside the character sheet: tried in 0.5.0, disliked, removed.
- Slot icons in the item list were tried and disliked; so was the enchant as text in
  a box of its own beside the row. Each row has its enchant's icon, ticked when the item has it, and in the full window a short text (`ShortEffect`). In the full window a row is one box with
  columns: item, source, enchant, arrow (`FillSource` in Gear's UI.lua). The source has an icon for its kind in place of "Vendor:" and such.
- Settings is a small grey icon under the portrait, in the same place on every tab. At the top right, beside a small grey book for the lists, it took the room and the lists weren't obvious. A gear in the title bar,
  brown and then red like the close cross, was tried and disliked.
- There's no export to WowSims: a module for it, TZT: Export, made links to the site, and was dropped since WowSimsExporter does it better.
- The full window has no footer, and the window doesn't say where its lists are from: the list browser does, with each list's
  `credit` and link (Gear's `Credit()` and `Source()`). A credit link in the header, and a footer for it, were tried and dropped. On the sheet the footer is the progress bar, a strip from edge to edge with the panel's border as its frame. With its
  own frame it looked out of place there, and wasted space. `core.Foot()` is the footer's height for the modules' layouts.
- In its frame the bar's fill and flare sit 1 inside its thin border all round (16 tall, from 6, -4), and are masked to its rounded inside
  (`Professions-skillbar-mask`) as on the game's own bar. Touching the border, as the game's 18 tall fill does unmasked, they showed through it.
- Smaller bars can go under the progress, side by side (`f.parts`, `SetProgress`'s fourth argument), right of the second row's
  dropdowns, so shorter when there are more of them (`PlaceHeader`). Only in the full window: beside the sheet there's just the total, as a strip
  under them was too much there.
  Each has a short text for when it's narrow, and its long one as a tooltip.
- The progress bar is the textured one of the game's profession pages (`ProgressBar` in Window.lua), tinted in six steps, a sixth each, from red
  through orange and yellow to yellow-green, and green only when complete (`ProgressColor`). Four steps were too few.
- Clicking a slot, on the model or in the item list, turns the list's whole side into its alternatives, with an arrow back
  (`DrawFlyout` in Gear's UI.lua); hovering over one previews it on the model. Only the arrow goes back: clicking an item, the BiS too, doesn't. On the sheet with the
  dressing room in view there's no list, so they open beside it, like one of the game's dropdown menus.
  A hand-drawn box with red buttons, and options nested in the list, were disliked. Keep the crosses, grey icons and row colours:
  a list without crosses was tried and disliked.
- Consumables has the same look: the picks on the left, and a slot opens to a page in their place
  (`DrawPage` in its UI.lua), with an arrow back. In the full window the
  shopping list is on the right (`ns.ShoppingList`): what's missing and where to get it, then what to take from the bank. One full-width
  list was too long and messy, and the picks without section headings were missed. Main lists' headings are slim (`line.slim`) to save room. It used to open in the list, with a plus and minus.
- Rows of the list and the alternatives are buttons (`MakeRowButton` in Widgets.lua) with the art of the lists in the game's options:
  they light up under the mouse and give when pressed. Every other row has the band behind every other stat on the character
  sheet (`row.stripe`, the atlas `UI-Character-Info-Line-Bounce`), softer, and over the button art, which hides it if it's under.
  It counts again after each heading, divider or add button.
  An opened slot has its icon (the game's empty slot) and its name large on a dark band over the metal divider (`PageBand`), then two headings, Gear and Enchant. Gear has three
  sections: Equipped (`bis` in the code, and called BiS before presets), which is only ever the one item in use, then (`ns.SECTIONS`) Situational (best against some monsters or in some places) and
  Alternatives (worth considering while gearing). Edit mode (`flyout.editing`) is a button in the header (`f.editButton`), for every slot's page: under
  Manage lists and as wide, and only in the full window: the sheet had it too, but is just for looking at lists now (`EditHint` leaves Edit out of the hints there, and a slot's menu only has
  Show on model). The shirt and tabard can still be changed there. It says Edit with a pencil, or Done with a tick while editing, in the same style as Item list / Dressing room. It was a lock
  icon before, grey or gold: that wasn't intuitive, and a word beside the icon looked out of place. While editing, a gold band, Edit Mode, across the
  top of the item list and of a slot's page, above its name (`flyout.head` moves down under it), says so, with a hint (`EditBar`: `f.editBar`, `flyout.editBar`). Its own Done button was dropped, as the header has one.
  The item list's has Add items instead, a small one of the add buttons (`AddButton`), for any slots and any number at once (`ns.ItemIDs`, `ns.AddAnywhere`). A section's own button takes any number for it too (`AddToSection`), but Equipped's just one.
  The two hands keep lists of their own (sharing them like rings was considered and dropped), so it adds a one-handed weapon to both (equipped in an empty one, it's an alternative in the other), or just the main hand if the class can't dual wield or a
  two-handed weapon, shield or held item is in the way. The rows
  move down under it. Not on the shirt's and tabard's pages, which need no edit mode. A pencil and tickbox, then an
  Edit / Done button, in the page's band were replaced. It's off until clicked, and again once the window closes: only then can items be picked, restored, added, moved, removed or
  cleared, the enchant swapped, added or removed, does each section end in a button to add an item, and do empty sections show. Out of it, hovering still previews an item on the model, and the enchant beside a slot on the model opens its page. The item in use is lit in its place, and like every gold row (`row.selected`, such as the open list in the browser) only brightens a little under the mouse: the grey the other rows get there was disliked on them, and so was no effect: a tickbox for it was tried and disliked. A list can carry
  `situational` by slot, like `alts`; the generator fills it with what the ready-made presets use, and the player adds the rest. In edit mode every item has an up and down arrow as its grip (`Grip`; six dots drawn in code looked bad) and can be dragged within a section or to
  another (`OptionDragStart` in Gear's UI.lua). Dropping one on Equipped swaps it with the BiS, which takes its place (`ns.Promote`), and dragging the BiS out to another section leaves the slot empty. A click on an item
  does the same swap, as does Equip in its right-click menu, but only in edit mode. For a while a click did nothing there, as it had changed the BiS by accident, but dragging alone
  wasn't intuitive. "Choose another item" in a slot's menu opens its page with just the items to click (`flyout.swapping`). "Add new item" asks for a link or ID, and it goes with the alternatives, or in the slot if that's empty. The entries of all menus have icons (`core.MenuText`), a red cross for deleting, but for the sections in Move to, which have none of their own. Shirts and tabards, which no list has, can always be changed (`CanEdit`): a click picks one
  without edit mode.
  Equipped ends in a button to add one only while the slot is empty. Each section's label has how many of its items are collected at its right (`row.count`).
  The progress counts the BiS in each slot. Gear's settings track the situational items (`trackSituational`, on by default, and turned on once for players from before that: `situationalOn`) and the alternatives (`trackAlternatives`, off)
  too: then the progress is all of them, with a smaller bar each under it for the BiS and those tracked, left to right (`TRACKED` in Gear's UI.lua), each
  item once and without what's in use (`ns.SectionTotals`). A tracked section with nothing in it has no bar, and with none left the BiS has none either. A second bar of its own, a thin line inside the bar, and saying it in the bar's text were tried and replaced.
  Enchant has a panel of its own under the gear (`flyout.panel`), so it's in view however far the gear scrolls. Its heading is full height: slim looked squashed. The enchant's row says Swap at its right end (`SwapMark`). In the list of them the one in use isn't marked: lighting it up like the item in use, and saying In use, were disliked. Without an enchant there's a button to add one in its place. Each section is under a small label with a gold line (`AddDivider`), as in the professions' recipe list; a heading of their own was disliked. Both of the enchant's open a list of every one for the slot (`flyout.choosing`), the ones the spec's
  lists use first; keeping added enchants as alternatives was disliked. The main list has none. "Show on model" is an icon and a tickbox at the top,
  left out for items with no look: necks, rings, trinkets and relics (`ns.HasLook`).
- The list's side looks like the right side of the character sheet (`SidePane`, `HeadingArt`), and meets the dressing
  room under the sheet's brown metal divider, which also runs along the top (`PaneEdges`); a thin grey line there was disliked. Standing up it has its flared ends, lying over the lines it meets; lying down it has none (`LyingDivider`), as they never sat right against a border, and adding an item has the plus and green text of its New Set button (`AddButton`),
  in the rows' box: New Set's own art has rounded ends, which were disliked.
  The small yellow menu arrow was disliked; the square arrow button (`ArrowButton`) is used instead.

## Branches and worktrees

- Before the first edit, run `git status` and `git worktree list` to see which checkout and branch this
  is. If it's on `main` or has no branch, make one named for the work, like `settings-page`.
- Delta builds the tools in each new worktree, with `.agents/prepare`. One made another way builds them on its first `cargo addon test`, which takes a little longer.
- A new worktree has only what's committed.
- `cargo addon dev list` and `dev NAME` know this clone's worktrees, not other clones. To switch the game between clones, run
  `cargo addon dev` from the one it should load.
- The game loads one checkout at a time. `cargo addon dev` points it at the checkout it's run from, so
  ask before switching, and check `cargo addon status` before asking for a screenshot.
- Run `cargo addon tag` only on `main`, after merging, so branches don't clash.
- Pull requests follow `.github/pull_request_template.md`: a short title and a few plain bullets on what
  changed. No co-author or "generated with" lines, in commits or pull requests.

## Working here

- The tests can't show how anything looks. Say so, and ask for a screenshot after visual changes.
- When adding a feature, extend the tests to click through it.
- Every release gets a new version, betas too; `-beta` and `-alpha` have no number. The first number is for major releases, and
  only the user decides when. The second is for new features, the third for bug fixes and very minor features. If it's unclear
  which one a release is, ask. The first tags, `v0.1.1-beta1` to `-beta3`, are from before this.
- The version is the Git tag (`v1.2.3`, `v1.2.3-beta`, `v1.2.3-alpha`). Leave `@project-version@` in the
  `.toc`: `addon.rs` and the packager fill it in.
- Releases are done with the `/release` skill, which only the user starts. Pushing a `v*` tag runs `.github/workflows/release.yml`, which publishes to CurseForge
  and GitHub right away, since the repo variable `CURSEFORGE_PROJECT_ID` is set: never push one without the user's yes to that version, commit and notes.
  `.pkgmeta` lists what stays out of the zip, so add new top-level dev files there.

## To do

Planned work is in the repo's GitHub issues, not here: `gh issue list`. The repo is public, so its issues are too.

- Read the issue before starting on one. If it leaves something to settle, ask.
- A pull request that finishes an issue has `Closes #12` in its description, with the issue's number.
- Issues are labelled by the part of the addon they're about. The milestone "First full release" has what's left before that.
