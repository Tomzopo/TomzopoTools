//! Loads the addons in Lua 5.1 against a fake WoW API. Checks logic, not how it looks in game.
//! The checks themselves are in tools/lua.
use crate::util::read;
use anyhow::{Context, Result, anyhow, bail, ensure};
use base64::{Engine, engine::general_purpose::STANDARD as BASE64};
use flate2::{Compress, Compression, FlushCompress, Status, read::ZlibDecoder};
use mlua::{Function, Lua, Table, Value, Variadic};
use std::{
    fs,
    io::Read,
    path::{Path, PathBuf},
};

pub const CORE: &str = "TomzopoTools";
const GEAR: &str = "TomzopoTools_Gear";
const CONS: &str = "TomzopoTools_Consumables";
const EXPORT: &str = "TomzopoTools_Export";
/// The core, then its modules. Each is an addon to the game.
pub const ALL: [&str; 4] = [CORE, GEAR, CONS, EXPORT];

const API: &str = include_str!("../lua/api.lua");
const CHECKS: &str = include_str!("../lua/checks.lua");
const DEV_WINDOW: &str = include_str!("../lua/dev_window.lua");
const BUILD_TAG: &str = include_str!("../lua/build_tag.lua");
const UPDATES: &str = include_str!("../lua/updates.lua");
const MADE_UP: &str = include_str!("../lua/made_up.lua");
const MADE_UP_CONSUMES: &str = include_str!("../lua/made_up_consumes.lua");
const LISTS: &str = include_str!("../lua/lists.lua");
const BROWSER: &str = include_str!("../lua/browser.lua");
const SHEET: &str = include_str!("../lua/sheet.lua");
const ALONE: &str = include_str!("../lua/alone.lua");
const ALONE_GEAR: &str = include_str!("../lua/alone_gear.lua");
const ALONE_CONSUMES: &str = include_str!("../lua/alone_consumes.lua");
const ALONE_EXPORT: &str = include_str!("../lua/alone_export.lua");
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
                let mut files = vec!["Specs.lua", "Core.lua", "Widgets.lua", "Window.lua", "Minimap.lua", "Settings.lua", "Updates.lua"];
                if !self.release {
                    files.extend(["DevInfo.lua", "Dev.lua"]);
                }
                files
            }
            GEAR => vec!["Data.lua", "Gear.lua", "Lists.lua", "UI.lua", "Browser.lua", "ListEditor.lua"],
            CONS => vec!["Data.lua", "Consumables.lua", "UI.lua"],
            _ => vec!["Data.lua", "Export.lua", "UI.lua"],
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
    fn start(&self, modules: &[&str], made_up: Option<&Settings>) -> Result<Lua> {
        let game = Lua::new();
        lua(self.load(&game, modules, made_up))?;
        Ok(game)
    }

    fn load(&self, game: &Lua, modules: &[&str], made_up: Option<&Settings>) -> mlua::Result<()> {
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
                let source = read(self.folder.join(addon).join(file)).map_err(mlua::Error::external)?;
                game.load(source).set_name(format!("@{addon}/{file}")).call::<()>((addon, &ns))?;
                match (made_up, addon, file) {
                    (Some(s), GEAR, "Data.lua") => {
                        let make_up: Function = game.load(MADE_UP).set_name("@made_up.lua").eval()?;
                        make_up.call::<()>((&ns, spaces.get::<Table>(CORE)?, s.stream.as_str(), s.check & 0xffff, s.check >> 16))?;
                    }
                    (Some(_), CONS, "Data.lua") => {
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
            .load("return function(...) local all={...}; return setmetatable({},{__index=function(_,k) for i=1,4 do local v=all[i] and all[i][k]; if v then return v end end end}) end")
            .eval()?;
        let all = [GEAR, CONS, EXPORT, CORE].map(|a| spaces.get::<Option<Table>>(a).map(|t| t.map_or(Value::Boolean(false), Value::Table)));
        g.set("ns", find.call::<Table>(all.into_iter().collect::<mlua::Result<Variadic<_>>>()?)?)?;
        game.load("for _,x in ipairs(frames) do if x.__ev and x.__ev.PLAYER_LOGIN then ev=x end end; function login() ev.__s.OnEvent(ev,'PLAYER_LOGIN') end")
            .exec()
    }

    /// Runs checks with only some modules there.
    fn alone(&self, modules: &[&str], checks: &[(&str, &str)]) -> Result<()> {
        let game = self.start(modules, None)?;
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

/// A guide's own sim settings, as the data stores them: an unfinished zlib stream, and its checksum.
struct Settings {
    stream: String,
    check: u32,
}

fn adler32(data: &[u8]) -> u32 {
    let (a, b) = data.iter().fold((1, 0), |(a, b), &byte| {
        let a = (a + byte as u32) % 65521;
        (a, (b + a) % 65521)
    });
    b << 16 | a
}

/// Lists from a guide can have ranked alternatives, a tier version, a reputation variant and their own sim settings.
/// Which guides are in the data changes, so these are tested on made-up versions, added to three specs.
fn made_up_settings() -> Result<Settings> {
    // fields 1, 2, 4, 8 and 15, then a player with 1, 2, 4, 8, 39 and 44
    let mut settings = b"\x08\x01\x10\x01\x20\x01\x40\x01\x78\x01".to_vec();
    let player = b"\x08\x01\x10\x01\x20\x01\x40\x01\xb8\x02\x01\xe0\x02\x01";
    settings.extend([0x1a, player.len() as u8]);
    settings.extend(player);
    let mut stream = Vec::with_capacity(256);
    let mut zlib = Compress::new(Compression::best(), true);
    let status = zlib.compress_vec(&settings, &mut stream, FlushCompress::Sync)?;
    ensure!(status == Status::Ok && zlib.total_in() == settings.len() as u64 && stream.ends_with(b"\0\0\xff\xff"), "the settings weren't flushed");
    while stream.len() % 3 != 0 {
        stream.extend(b"\0\0\0\xff\xff"); // an empty block
    }
    Ok(Settings { stream: BASE64.encode(stream), check: adler32(&settings) })
}

/// A field's value in a protobuf message: a number, or bytes.
#[derive(Clone, Copy, Debug, PartialEq)]
enum Field<'a> {
    Number(u64),
    Bytes(&'a [u8]),
}

fn varint(b: &mut &[u8]) -> Result<u64> {
    let (mut n, mut shift) = (0, 0);
    loop {
        let (&byte, rest) = b.split_first().context("a number is cut off")?;
        *b = rest;
        ensure!(shift < 64, "a number is too long");
        n |= ((byte & 127) as u64) << shift;
        shift += 7;
        if byte < 128 {
            return Ok(n);
        }
    }
}

fn fields(mut b: &[u8]) -> Result<Vec<(u64, Field<'_>)>> {
    let mut found = vec![];
    while !b.is_empty() {
        let tag = varint(&mut b)?;
        let size = match tag & 7 {
            0 => {
                found.push((tag >> 3, Field::Number(varint(&mut b)?)));
                continue;
            }
            1 => 8,
            2 => varint(&mut b)? as usize,
            5 => 4,
            kind => bail!("unknown wire type {kind}"),
        };
        let (value, rest) = b.split_at_checked(size).context("a field is cut off")?;
        found.push((tag >> 3, Field::Bytes(value)));
        b = rest;
    }
    Ok(found)
}

/// The fields of a message inside another. A repeated message merges.
fn inner<'a>(message: &[(u64, Field<'a>)], number: u64) -> Result<Vec<(u64, Field<'a>)>> {
    let mut found = vec![];
    for (n, value) in message {
        if *n == number {
            let Field::Bytes(value) = value else { bail!("field {n} isn't a message") };
            found.extend(fields(value)?);
        }
    }
    Ok(found)
}

fn unpack(link: &str) -> Result<Vec<u8>> {
    let hash = link.split('#').nth(1).with_context(|| format!("no hash in {link}"))?;
    let mut settings = vec![];
    ZlibDecoder::new(BASE64.decode(hash)?.as_slice()).read_to_end(&mut settings)?;
    Ok(settings)
}

type SimItem = (u64, u64, u64); // item, suffix, enchant

/// The gear in a sim link, read independently of the addon's own code.
fn decode(link: &str) -> Result<Vec<SimItem>> {
    let settings = unpack(link)?;
    let top = fields(&settings)?;
    let player = inner(&top, 3)?;
    if link.contains("?i=g") {
        ensure!(top.len() == 1 && player.len() == 1, "more than gear in a link that's gear only");
    } else {
        let has = |message: &[(u64, Field)], need: &[u64]| need.iter().all(|n| message.iter().any(|(m, _)| m == n));
        // the guide's own links have no party buffs or version; the site doesn't mind
        let need: &[u64] = if link.contains("/hunter/") { &[1, 4, 8] } else { &[1, 2, 4, 8, 15] };
        ensure!(has(&top, need), "buffs, debuffs, boss or version missing");
        ensure!(has(&player, &[1, 2, 4, 8, 39, 44]), "race, class, consumables, buffs, talents or rotation missing");
    }
    ensure!(player.iter().filter(|(n, _)| *n == 3).count() == 1, "not one set of gear");
    let mut items = vec![];
    for (_, item) in inner(&player, 3)? {
        let Field::Bytes(item) = item else { bail!("an item isn't a message") };
        let item = fields(item)?;
        let get = |number| match item.iter().rev().find(|(n, _)| *n == number) {
            Some((_, Field::Number(v))) => Ok(*v),
            Some(_) => bail!("field {number} of an item isn't a number"),
            None => Ok(0),
        };
        items.push((get(1)?, get(2)?, get(3)?));
    }
    Ok(items)
}

/// "item,suffix,enchant item,suffix,enchant ..." as checks.lua writes it
fn wanted(text: &str) -> Result<Vec<SimItem>> {
    let item = |word: &str| {
        let n = word.split(',').map(str::parse).collect::<Result<Vec<u64>, _>>()?;
        ensure!(n.len() == 3, "not an item: {word}");
        Ok((n[0], n[1], n[2]))
    };
    text.split_whitespace().map(item).collect()
}

pub fn run(folder: &Path, release: bool, show_links: bool) -> Result<()> {
    let addons = Addons { folder: folder.into(), release };
    addons.check_files()?;

    let game = addons.start(&[EXPORT, GEAR, CONS], Some(&made_up_settings()?))?;
    run_checks(&game, "checks.lua", CHECKS)?;
    let g = game.globals();
    let global = |name: &str| lua(g.get::<String>(name));

    let title: String = lua(game.load("return TomzopoToolsFrame.__title").eval())?;
    let start = if release { "Tomzopo Tools: " } else { "|cffff8000[Dev]|r Tomzopo Tools: " };
    ensure!(title.starts_with(start), "the window is called {title}");
    if release {
        let gone: bool = lua(game.load("return TomzopoToolsFrame.dev == nil and core.CreateDevWindow == nil").eval())?;
        ensure!(gone, "dev window in a release");
    } else {
        run_checks(&game, "dev_window.lua", DEV_WINDOW)?;
    }

    // Every sim link has to decode to the gear it was made from.
    let links: Vec<Vec<String>> = lua(g.get("links"))?;
    let mut longest = 0;
    for link in &links {
        let [link, want] = link.as_slice() else { bail!("checks.lua gave {link:?} as a link") };
        let (mut got, mut want) = (decode(link).with_context(|| link.clone())?, wanted(want)?);
        got.sort();
        want.sort();
        ensure!(got == want, "{link}\nhas {got:?}\nnot {want:?}");
        longest = longest.max(link.len());
    }
    let worn = decode(&global("wornLink")?)?;
    ensure!(worn == [(12640, 0, 2543), (10256, 12734, 7665)], "worn gear exported as {worn:?}");
    run_checks(&game, "build_tag.lua", BUILD_TAG)?;
    run_checks(&game, "updates.lua", UPDATES)?;

    addons.alone(&[GEAR], &[("lists.lua", LISTS)])?;
    addons.alone(&[GEAR], &[("browser.lua", BROWSER)])?;

    // Each module on its own. With only one there are no tabs, and a tab saved for one that's off is ignored.
    let (gear, consumes) = (("", "ID,OTHER=\"gear\",\"consumes\" "), ("", "ID,OTHER=\"consumes\",\"gear\" "));
    let (sheet, alone) = (("sheet.lua", SHEET), ("alone.lua", ALONE));
    addons.alone(&[GEAR], &[gear, sheet, alone, ("alone_gear.lua", ALONE_GEAR)])?;
    addons.alone(&[CONS], &[consumes, sheet, alone, ("alone_consumes.lua", ALONE_CONSUMES)])?;
    addons.alone(&[CONS, EXPORT], &[consumes, sheet, alone, ("", "assert(not f.export and ns.wornButton)")])?;
    addons.alone(&[EXPORT], &[sheet, ("alone_export.lua", ALONE_EXPORT)])?;
    addons.alone(&[], &[sheet, ("alone_core.lua", ALONE_CORE)])?;
    println!("each module works alone");

    let settings = unpack(&global("talentLink")?)?;
    let top = fields(&settings)?;
    let player = inner(&top, 3)?;
    let numbers = |message: &[(u64, Field)]| message.iter().map(|(n, _)| *n).collect::<Vec<_>>();
    ensure!(numbers(&top) == [3] && numbers(&player) == [3, 39] && player[1].1 == Field::Bytes(b"502--01"), "talents exported as {player:?}");
    println!("sim links decoded: {} | longest: {longest}", links.len());
    if show_links {
        println!("{}\n{}", global("retLink")?, global("wornLink")?);
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn broken_links_are_refused() {
        use std::io::Write;
        let mut zlib = flate2::write::ZlibEncoder::new(vec![], Compression::best());
        zlib.write_all(b"\x1a\x04\x1a\x02\x0a\x00").unwrap();
        let good = zlib.finish().unwrap();
        let link = |b: &[u8]| format!("https://example.com/?i=g#{}", BASE64.encode(b));
        assert_eq!(decode(&link(&good)).unwrap(), [(0, 0, 0)]);
        let mut wrong = good.clone();
        *wrong.last_mut().unwrap() ^= 1;
        assert!(decode(&link(&wrong)).is_err(), "wrong checksum");
        assert!(decode(&link(&good[..good.len() - 4])).is_err(), "no checksum");
        assert!(decode(&link(&good[..5])).is_err(), "cut off");
    }

    #[test]
    fn checksum() {
        assert_eq!(adler32(b"Wikipedia"), 0x11e60398);
    }
}
