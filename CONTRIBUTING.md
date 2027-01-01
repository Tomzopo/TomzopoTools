# Contributing

Bug reports, ideas and pull requests are welcome. For anything big, open an issue first.

## Making a change

1. Install [Rust](https://rustup.rs), which the tests are written in, and run `cargo addon setup` once. It also needs a C compiler,
   for Lua: on a Mac, `xcode-select --install`; on Windows, the C++ build tools Rust's installer offers.
2. Run `cargo addon dev` to point the game at your checkout. It finds the game in the usual place on a Mac, and where
   Battle.net installed it on Windows; set `WOW_ADDONS` to your AddOns folder if yours is elsewhere. Then `/reload` after each change, or restart the game if you added files.
3. Run `cargo addon test` before you open a pull request. The tests can't show how things look, so check that in the game
   and add a screenshot if you changed it.

Run `cargo addon` from the top folder of your checkout.

`CLAUDE.md` describes how the code is laid out, how modules plug into the core, and the design choices so far.
`Specs.lua` and `Data.lua` are generated: change `tools/src/build_data.rs` instead.

## Gear lists and other data

Everything comes from [WowSims](https://github.com/wowsims/forever). Please don't add lists or data from another site or
guide unless its author has agreed in writing to it being shared under an open source licence. Link to that in the pull request.

## Licence

What you contribute is released under the GNU General Public License, version 3 or later, like the rest: see `LICENSE`.
