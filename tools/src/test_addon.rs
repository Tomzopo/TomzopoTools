//! Loads the addons in Lua 5.1 against a fake WoW API. Checks logic, not how it looks in game.
//! The checks themselves are in tools/lua.
use crate::util::read;
use anyhow::{Result, anyhow, ensure};
use mlua::{Function, Lua, Table, Value, Variadic};
use std::{
    fs,
    path::{Path, PathBuf},
};

pub const CORE: &str = "TomzopoTools";
pub const GEAR: &str = "TomzopoTools_Gear";
pub const CONS: &str = "TomzopoTools_Consumables";
/// The core, then its modules. Each is an addon to the game.
pub const ALL: [&str; 3] = [CORE, GEAR, CONS];

const API: &str = include_str!("../lua/api.lua");
const CHECKS: &str = include_str!("../lua/checks.lua");
const DEV_WINDOW: &str = include_str!("../lua/dev_window.lua");
const BUILD_TAG: &str = include_str!("../lua/build_tag.lua");
const UPDATES: &str = include_str!("../lua/updates.lua");
const TOOLTIP: &str = include_str!("../lua/tooltip.lua");
const MADE_UP: &str = include_str!("../lua/made_up.lua");
const MADE_UP_CONSUMES: &str = include_str!("../lua/made_up_consumes.lua");
const LISTS: &str = include_str!("../lua/lists.lua");
const BROWSER: &str = include_str!("../lua/browser.lua");
const CONSUME_LISTS: &str = include_str!("../lua/consume_lists.lua");
const OLD_SPECS: &str = include_str!("../lua/old_specs.lua");
const SHEET: &str = include_str!("../lua/sheet.lua");
const ALONE: &str = include_str!("../lua/alone.lua");
const ALONE_GEAR: &str = include_str!("../lua/alone_gear.lua");
const ALONE_CONSUMES: &str = include_str!("../lua/alone_consumes.lua");
const ALONE_CORE: &str = include_str!("../lua/alone_core.lua");

/// mlua's errors can't cross threads, which anyhow's have to.
fn lua<T>(result: mlua::Result<T>) -> Result<T> {
    result.map_err(|e| anyhow!("{e}"))
}

struct Addons {
    folder: PathBuf,
    release: bool,
}

impl Addons {
    /// What an addon's .toc should load, in order.
    fn files(&self, addon: &str) -> Vec<&'static str> {
        match addon {
            CORE => {
                let mut files = vec![
                    "Specs.lua",
                    "Core.lua",
                    "Lists.lua",
                    "Widgets.lua",
                    "Window.lua",
                    "Browser.lua",
                    "ListEditor.lua",
                    "Minimap.lua",
                    "Settings.lua",
                    "Settings.xml",
                    "Updates.lua",
                ];
                if !self.release {
                    files.extend(["DevInfo.lua", "Dev.lua"]);
                }
                files
            }
            GEAR => vec!["Data.lua", "Gear.lua", "Lists.lua", "UI.lua", "Tooltip.lua"],
            _ => vec!["Data.lua", "Consumables.lua", "Lists.lua", "UI.lua"],
        }
    }

    fn check_files(&self) -> Result<()> {
        for addon in ALL {
            let toc = read(self.folder.join(addon).join(format!("{addon}.toc")))?;
            let files: Vec<&str> = toc.lines().filter(|l| !l.is_empty() && !l.starts_with('#')).collect();
            ensure!(files == self.files(addon), "{addon}.toc loads {files:?}");
            let version = if self.release { "v0.0.0" } else { "@project-version@" };
            ensure!(toc.contains(&format!("## Version: {version}\n")), "{addon}.toc's version isn't {version}:\n{toc}");
            ensure!(toc.contains("## Dependencies: TomzopoTools\n") == (addon != CORE), "{addon}.toc's dependencies are wrong:\n{toc}");
            if self.release {
                for file in fs::read_dir(self.folder.join(addon))? {
                    let name = file?.file_name();
                    ensure!(!name.to_string_lossy().starts_with("Dev"), "{addon} has {name:?} in a release");
                }
            }
        }
        // Only WowSims' lists may ship without another author's permission: see "Data sources" in CLAUDE.md.
        let data = read(self.folder.join(GEAR).join("Data.lua"))?;
        ensure!(!data.contains("credit = ") && !data.contains("url = "), "lists from another site in Data.lua");
        Ok(())
    }

    /// A game with the core and these modules, not logged in yet.
    fn start(&self, modules: &[&str], made_up: bool) -> Result<Lua> {
        let game = Lua::new();
        lua(self.load(&game, modules, made_up))?;
        Ok(game)
    }

    fn load(&self, game: &Lua, modules: &[&str], made_up: bool) -> mlua::Result<()> {
        let g = game.globals();
        // Lua's own print has a buffer of its own, so its lines would come out of order
        let print = |_: &Lua, words: Variadic<Value>| {
            println!("{}", words.iter().map(|w| w.to_string()).collect::<mlua::Result<Vec<_>>>()?.join("\t"));
            Ok(())
        };
        g.set("print", game.create_function(print)?)?;
        game.load(API).set_name("@api.lua").exec()?;
        let spaces = game.create_table()?;
        for &addon in [CORE].iter().chain(modules) {
            let ns = game.create_table()?;
            spaces.set(addon, &ns)?;
            if addon == CORE {
                let info = [("version", "v1.2.3-4-gabc"), ("worktree", "topaz-lake"), ("branch", "dev-window"), ("date", "2026-12-27 19:00")];
                ns.set("devInfo", game.create_table_from(info)?)?;
            }
            for file in self.files(addon) {
                if file == "DevInfo.lua" {
                    continue; // only there after cargo addon dev
                }
                if file.ends_with(".xml") {
                    continue; // templates: api.lua has its own of them
                }
                let source = read(self.folder.join(addon).join(file)).map_err(mlua::Error::external)?;
                game.load(source).set_name(format!("@{addon}/{file}")).call::<()>((addon, &ns))?;
                match (made_up, addon, file) {
                    (true, GEAR, "Data.lua") => {
                        let make_up: Function = game.load(MADE_UP).set_name("@made_up.lua").eval()?;
                        make_up.call::<()>((&ns, spaces.get::<Table>(CORE)?))?;
                    }
                    (true, CONS, "Data.lua") => {
                        let make_up: Function = game.load(MADE_UP_CONSUMES).set_name("@made_up_consumes.lua").eval()?;
                        make_up.call::<()>(&ns)?;
                    }
                    _ => {}
                }
            }
        }
        g.set("core", spaces.get::<Table>(CORE)?)?;
        g.set("gear", spaces.get::<Value>(GEAR)?)?;
        g.set("con", spaces.get::<Value>(CONS)?)?;
        // ns finds what's in any of them, the gear's first
        let find: Function = game
            .load("return function(...) local all={...}; return setmetatable({},{__index=function(_,k) for i=1,3 do local v=all[i] and all[i][k]; if v then return v end end end}) end")
            .eval()?;
        let all = [GEAR, CONS, CORE].map(|a| spaces.get::<Option<Table>>(a).map(|t| t.map_or(Value::Boolean(false), Value::Table)));
        g.set("ns", find.call::<Table>(all.into_iter().collect::<mlua::Result<Variadic<_>>>()?)?)?;
        game.load("for _,x in ipairs(frames) do if x.__ev and x.__ev.PLAYER_LOGIN then ev=x end end; function login() ev.__s.OnEvent(ev,'PLAYER_LOGIN') end")
            .exec()
    }

    /// Runs checks with only some modules there.
    fn alone(&self, modules: &[&str], checks: &[(&str, &str)]) -> Result<()> {
        let game = self.start(modules, false)?;
        // one chunk, since the later parts use the earlier ones' locals
        let source: String = checks.iter().map(|(_, source)| *source).collect();
        let name = join_names(checks);
        run_checks(&game, &name, &source)
    }
}

fn join_names(checks: &[(&str, &str)]) -> String {
    checks.iter().map(|(name, _)| *name).filter(|n| !n.is_empty()).collect::<Vec<_>>().join("+")
}

fn run_checks(game: &Lua, name: &str, source: &str) -> Result<()> {
    lua(game.load(source).set_name(format!("@{name}")).exec())
}

/// A game with the released addons, for the website's checks. Logged in.
pub fn game(folder: &Path) -> Result<Lua> {
    let game = Addons { folder: folder.into(), release: true }.start(&[GEAR, CONS], false)?;
    lua(game.load("login()").exec())?;
    Ok(game)
}

pub fn run(folder: &Path, release: bool) -> Result<()> {
    let addons = Addons { folder: folder.into(), release };
    addons.check_files()?;

    let game = addons.start(&[GEAR, CONS], true)?;
    run_checks(&game, "checks.lua", CHECKS)?;

    let title: String = lua(game.load("return TomzopoToolsFrame.__title").eval())?;
    let start = if release { "Tomzopo Tools: " } else { "|cffff8000[Dev]|r Tomzopo Tools: " };
    ensure!(title.starts_with(start), "the window is called {title}");
    if release {
        let gone: bool = lua(game.load("return TomzopoToolsFrame.dev == nil and core.CreateDevWindow == nil").eval())?;
        ensure!(gone, "dev window in a release");
    } else {
        run_checks(&game, "dev_window.lua", DEV_WINDOW)?;
    }

    run_checks(&game, "build_tag.lua", BUILD_TAG)?;
    run_checks(&game, "updates.lua", UPDATES)?;
    run_checks(&game, "tooltip.lua", TOOLTIP)?;

    addons.alone(&[GEAR], &[("lists.lua", LISTS)])?;
    addons.alone(&[GEAR], &[("browser.lua", BROWSER)])?;
    addons.alone(&[GEAR, CONS], &[("consume_lists.lua", CONSUME_LISTS)])?;
    addons.alone(&[GEAR, CONS], &[("old_specs.lua", OLD_SPECS)])?;

    // Each module on its own. With only one there are no tabs, and a tab saved for one that's off is ignored.
    let (gear, consumes) = (("", "ID,OTHER=\"gear\",\"consumes\" "), ("", "ID,OTHER=\"consumes\",\"gear\" "));
    let (sheet, alone) = (("sheet.lua", SHEET), ("alone.lua", ALONE));
    addons.alone(&[GEAR], &[gear, sheet, alone, ("alone_gear.lua", ALONE_GEAR)])?;
    addons.alone(&[CONS], &[consumes, sheet, alone, ("alone_consumes.lua", ALONE_CONSUMES)])?;
    addons.alone(&[], &[sheet, ("alone_core.lua", ALONE_CORE)])?;
    println!("each module works alone");
    Ok(())
}
