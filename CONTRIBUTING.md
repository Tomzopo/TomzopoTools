# Contributing

Bug reports, ideas and pull requests are welcome. For anything big, open an issue first.

## Making a change

1. Run `./addon.sh setup` once, for what the tests need.
2. Run `./addon.sh dev` to point the game at your checkout. It expects the game in the usual place on a Mac; set `WOW_ADDONS`
   to your AddOns folder if yours is elsewhere. Then `/reload` after each change, or restart the game if you added files.
3. Run `./addon.sh test` before you open a pull request. The tests can't show how things look, so check that in the game
   and add a screenshot if you changed it.

`CLAUDE.md` describes how the code is laid out, how modules plug into the core, and the design choices so far.
`Specs.lua` and `Data.lua` are generated: change `tools/build_data.py` instead.

## Gear lists and other data

Everything comes from [WowSims](https://github.com/wowsims/forever). Please don't add lists or data from another site or
guide unless its author has agreed in writing to it being shared under an open source licence. Link to that in the pull request.

## Licence

What you contribute is released under the GNU General Public License, version 3 or later, like the rest: see `LICENSE`.
