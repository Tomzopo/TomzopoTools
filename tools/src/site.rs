//! The website's data, in site/data.js: what the addons' own data has, as they have it, and what the game would otherwise say about an item,
//! which comes from WowSims: icons, stats, effects and sets. WowSims' talents for each version too.
use crate::{
    build_data::Places,
    consumables,
    test_addon::{self, CONS, CORE, GEAR},
    util::{id, int, join, list, re, read, read_json, text},
};
use anyhow::{Context, Result, anyhow, bail, ensure};
use mlua::{Lua, Table, Value as LuaValue};
use serde_json::{Map, Value, json};
use std::{
    collections::{BTreeMap, HashMap},
    fs,
    io::Write,
    path::Path,
    process::{Command, Stdio},
};

const CHECK: &str = include_str!("../lua/site.lua");

// --------------------------------------------------------------- the addons' data

/// A table as JSON: a list if its keys are 1, 2, 3 and so on, or else by its keys. What has a slot for each key is never a list.
fn to_json(value: &LuaValue, name: &str) -> mlua::Result<Value> {
    Ok(match value {
        LuaValue::Table(t) => {
            let by_slot = ["items", "enchant", "suffix", "alts", "situational", "Enchants"].contains(&name);
            let pairs = t.pairs::<LuaValue, LuaValue>().collect::<mlua::Result<Vec<_>>>()?;
            if !by_slot && pairs.len() == t.raw_len() {
                return Ok(Value::Array(t.sequence_values().map(|v| to_json(&v?, "")).collect::<mlua::Result<_>>()?));
            }
            // in order, so the file only changes when the data does
            let mut sorted = BTreeMap::new();
            for (key, value) in pairs {
                let key = key.to_string()?;
                let value = to_json(&value, if by_slot { "" } else { &key })?;
                sorted.insert((key.parse::<i64>().unwrap_or(i64::MAX), key), value);
            }
            Value::Object(sorted.into_iter().map(|((_, key), value)| (key, value)).collect())
        }
        LuaValue::String(s) => s.to_str()?.to_string().into(),
        LuaValue::Integer(i) => (*i).into(),
        LuaValue::Number(n) if n.fract() == 0.0 => (*n as i64).into(),
        LuaValue::Number(n) => (*n).into(),
        LuaValue::Boolean(b) => (*b).into(),
        _ => Value::Null,
    })
}

struct Data {
    lua: Lua,
    spaces: HashMap<&'static str, Table>,
}

impl Data {
    /// Only the generated files, which need nothing from the game.
    fn load(folder: &Path) -> mlua::Result<Self> {
        let lua = Lua::new();
        let mut spaces = HashMap::new();
        for (addon, file) in [(CORE, "Specs.lua"), (GEAR, "Data.lua"), (CONS, "Data.lua")] {
            let ns = lua.create_table()?;
            let source = read(folder.join(addon).join(file)).map_err(mlua::Error::external)?;
            lua.load(source).set_name(format!("@{addon}/{file}")).call::<()>((addon, &ns))?;
            spaces.insert(addon, ns);
        }
        Ok(Self { lua, spaces })
    }

    fn get(&self, addon: &str, name: &str) -> Result<Value> {
        let value = self.spaces[addon].get::<LuaValue>(name).and_then(|v| to_json(&v, name)).map_err(|e| anyhow!("{addon}'s {name}: {e}"))?;
        ensure!(!value.is_null(), "no {name} in {addon}");
        Ok(value)
    }

    /// The specs with their versions, and each one's lists and consumables.
    fn classes(&self) -> Result<Value> {
        let (mut core, gear, cons) = (self.get(CORE, "Classes")?, self.get(GEAR, "Classes")?, self.get(CONS, "Classes")?);
        for (class, specs) in core.as_object_mut().context("no classes")? {
            for (s, spec) in specs.as_array_mut().context("no specs")?.iter_mut().enumerate() {
                spec["stats"] = cons[class][s]["stats"].as_object().context("no stats")?.keys().cloned().collect();
                for (v, version) in spec["versions"].as_array_mut().context("no versions")?.iter_mut().enumerate() {
                    let (lists, picks) = (&gear[class][s]["versions"][v], &cons[class][s]["versions"][v]);
                    ensure!(lists["name"] == version["name"] && picks["name"] == version["name"], "{class}'s versions don't match");
                    version["sets"] = lists["sets"].clone();
                    version["consumes"] = picks["consumes"].clone();
                    if let Some(credit) = lists.get("credit") {
                        version["credit"] = credit.clone();
                    }
                }
            }
        }
        Ok(core)
    }
}

// --------------------------------------------------------------- spells' texts

/// A number in a spell's text, for a level 60 without gear or talents.
fn number(e: &Value) -> f64 {
    if let Some(n) = e.as_f64() {
        return n;
    }
    if let Some(name) = e["v"].as_str() {
        return if name == "PL" { 60.0 } else { 0.0 };
    }
    if let Some(fx) = e.get("fx") {
        return number(&fx["b"]) + list(fx, "s").iter().map(number).sum::<f64>();
    }
    let Some(op) = e["o"].as_str() else { return 0.0 }; // a talent's points
    let a: Vec<f64> = list(e, "a").iter().map(number).collect();
    let (x, y) = (a.first().copied().unwrap_or(0.0), a.get(1).copied().unwrap_or(0.0));
    let truth = |b: bool| f64::from(u8::from(b));
    match op {
        "+" => x + y,
        "-" => x - y,
        "*" => x * y,
        "/" => x / y,
        "^" => x.powf(y),
        "neg" => -x,
        "max" => x.max(y),
        "min" => x.min(y),
        "abs" => x.abs(),
        "floor" => x.floor(),
        "clamp" => x.max(y).min(a.get(2).copied().unwrap_or(f64::MAX)),
        "round" => (x * 10f64.powf(y)).round() / 10f64.powf(y),
        "cond" => {
            if x > 0.0 {
                y
            } else {
                a.get(2).copied().unwrap_or(0.0)
            }
        }
        ">" => truth(x > y),
        ">=" => truth(x >= y),
        "<" => truth(x < y),
        "=" => truth(x == y),
        "!=" => truth(x != y),
        "and" => truth(x != 0.0 && y != 0.0),
        "or" => truth(x != 0.0 || y != 0.0),
        "not" => truth(x == 0.0),
        _ => 0.0,
    }
}

fn segments(parts: &Value) -> String {
    let part = |p: &Value| {
        if let Some(s) = p.as_str() {
            return s.to_string();
        }
        if let Some(test) = p.get("if") {
            return segments(if number(test) != 0.0 { &p["y"] } else { &p["n"] });
        }
        let n = number(&p["n"]);
        let text = format!("{:.*}", p["p"].as_u64().unwrap_or(0) as usize, if p["abs"] == true { n.abs() } else { n });
        if p["t"] == true && text.contains('.') { text.trim_end_matches('0').trim_end_matches('.').into() } else { text }
    };
    parts.as_array().map_or(String::new(), |all| all.iter().map(part).collect())
}

fn sentence(parts: &Value) -> String {
    join(segments(parts).split_whitespace(), " ")
}

// --------------------------------------------------------------- items

const MOBS: [&str; 9] = ["", "Beasts", "Demons", "Dragonkin", "Elementals", "Giants", "Humanoids", "Mechanical units", "Undead"];
#[rustfmt::skip]
const SKILLS: [&str; 17] = [
    "", "Axes", "Two-Handed Axes", "Maces", "Two-Handed Maces", "Swords", "Two-Handed Swords", "Polearms", "Staves", "Daggers", "Fist Weapons",
    "Bows", "Crossbows", "Guns", "Thrown", "Wands", "Feral Combat",
];

/// The stats that aren't 0, by WowSims' numbers for them, rounded to what the game shows.
fn stats(all: &Value) -> Map<String, Value> {
    let each: Vec<(String, f64)> = match all {
        Value::Array(a) => a.iter().enumerate().map(|(i, n)| (i.to_string(), n.as_f64().unwrap_or(0.0))).collect(),
        Value::Object(o) => o.iter().map(|(k, n)| (k.clone(), n.as_f64().unwrap_or(0.0))).collect(),
        _ => vec![],
    };
    each.into_iter().map(|(k, n)| (k, n.round() as i64)).filter(|(_, n)| *n != 0).map(|(k, n)| (k, n.into())).collect()
}

/// A field left out when there's nothing in it, as most are.
fn put(row: &mut Map<String, Value>, key: &str, value: impl Into<Value>) {
    let value = value.into();
    let empty = match &value {
        Value::Null | Value::Bool(false) => true,
        Value::Number(n) => n.as_f64() == Some(0.0),
        Value::String(s) => s.is_empty(),
        Value::Array(a) => a.is_empty(),
        Value::Object(o) => o.is_empty(),
        _ => false,
    };
    if !empty {
        row.insert(key.into(), value);
    }
}

/// The lines under an item's stats: what its spells do, and its bonuses against some monsters or with a kind of weapon.
fn effects(item: &Value, tip: &Value, spells: &Value) -> Result<Vec<String>> {
    let mut lines = vec![];
    for e in list(tip, "e") {
        let text = sentence(&spells[e[1].to_string()]["d"]);
        let start = match e[0].as_i64() {
            Some(0) => "Use",
            Some(1) => "Equip",
            Some(2) => "Chance on hit",
            _ => continue, // what it teaches
        };
        if text.is_empty() {
            continue;
        }
        let wait = e[2].as_i64().unwrap_or(0) / 1000;
        let wait = match wait {
            0 => String::new(),
            s if s >= 3600 && s % 3600 == 0 => format!(" ({} hour cooldown)", s / 3600),
            s if s >= 60 && s % 60 == 0 => format!(" ({} min cooldown)", s / 60),
            s => format!(" ({s} sec cooldown)"),
        };
        lines.push(format!("{start}: {text}{wait}"));
    }
    let scaled = &item["scalingOptions"]["0"];
    for row in list(scaled, "mobTypeStats") {
        for mob in list(row, "mobTypes") {
            let said = &tip["m"][mob.to_string()]; // in a spell's text already
            let left = |stat: usize| {
                (row["unitStats"]["stats"][stat].as_f64().unwrap_or(0.0) - said[stat.to_string()].as_f64().unwrap_or(0.0)).round() as i64
            };
            let mob = MOBS.get(mob.as_u64().unwrap_or(0) as usize).context("unknown kind of monster")?;
            for (stat, name) in [(14, "Attack Power"), (5, "Spell Damage")] {
                if left(stat) > 0 {
                    lines.push(format!("Equip: +{} {name} against {mob}.", left(stat)));
                }
            }
        }
    }
    for row in list(scaled, "weaponSkills") {
        let skill = SKILLS.get(row["skill"].as_u64().unwrap_or(0) as usize).context("unknown weapon skill")?;
        lines.push(format!("Equip: Increased {skill} +{}.", int(row, "value")?));
    }
    Ok(lines)
}

/// What the site shows of an item. Short names, since there are thousands: lists.js says what they are.
fn item(i: &Value, tip: &Value, spells: &Value, places: &Places, suffixes: &mut Vec<Value>) -> Result<Value> {
    let scaled = &i["scalingOptions"]["0"];
    let mut row = Map::new();
    put(&mut row, "n", text(i, "name")?);
    put(&mut row, "q", i["quality"].clone());
    put(&mut row, "i", i["icon"].as_str().unwrap_or("").to_lowercase());
    put(&mut row, "l", scaled["ilvl"].clone());
    put(&mut row, "t", int(i, "type")?);
    for (key, name) in [("a", "armorType"), ("w", "weaponType"), ("h", "handType"), ("r", "rangedWeaponType"), ("v", "reqLvl"), ("g", "setId")] {
        put(&mut row, key, i[name].clone());
    }
    let mut all = stats(&scaled["stats"]);
    put(&mut all, "39", scaled["hp5"].clone());
    put(&mut row, "s", all);
    put(&mut row, "x", stats(&tip["w"]));
    if let (Some(min), Some(max), Some(speed)) = (scaled["weaponDamageMin"].as_f64(), scaled["weaponDamageMax"].as_f64(), i["weaponSpeed"].as_f64()) {
        put(&mut row, "d", json!([min.round() as i64, max.round() as i64, speed]));
    }
    put(&mut row, "e", effects(i, tip, spells)?);
    let (source, alliance) = places.source(i);
    put(&mut row, "o", source);
    put(&mut row, "oa", alliance);
    put(&mut row, "c", i["classAllowlist"].clone());
    put(&mut row, "f", i["factionRestriction"].clone());
    put(&mut row, "u", i["unique"] == true || tip["u"].is_i64());
    if int(i, "phase")? > 1 {
        put(&mut row, "p", int(i, "phase")?);
    }
    if let Some(options) = i["randomSuffixOptions"].as_array().filter(|o| !o.is_empty()) {
        // most items share theirs with others
        let options = Value::from(options.clone());
        let at = suffixes.iter().position(|o| *o == options).unwrap_or_else(|| {
            suffixes.push(options);
            suffixes.len() - 1
        });
        row.insert("z".into(), json!([at, scaled["randPropPoints"]]));
    }
    Ok(row.into())
}

// --------------------------------------------------------------- talents

/// WowSims' talents for a version of a spec: (name, points). The healers' and the druid's healing spec may have none.
fn talents(specs: &Path, class: &str, spec: &str, version: &str) -> Result<Vec<(String, String)>> {
    let named: &[&str] = match (class, spec, version) {
        ("DRUID", "Feral Cat", _) => &["CatTalents"],
        ("DRUID", "Feral Bear", "Bear") => &["BearTalents"],
        ("DRUID", "Feral Bear", _) => &["HybridTalents"],
        ("DRUID", "Restoration", _) => return Ok(vec![]), // none yet
        ("MAGE", "Arcane", _) => &["ArcaneTalents", "ArcaneFireTalents"],
        ("MAGE", "Fire", _) => &["FireTalents", "FFBTalents"],
        ("MAGE", "Frost", _) => &["FrostIncinTalents", "FrostMedTalents"],
        ("PALADIN", "Holy", _) | ("PRIEST", "Holy", _) => &["HolyTalents"],
        ("PRIEST", "Discipline", _) => &["DiscTalents"],
        ("ROGUE", "Assassination", _) => &["TALENTS_MUTILATE_ASN"],
        ("ROGUE", "Combat", "Backstab") => &["TALENTS_COMBAT_BS"],
        ("ROGUE", "Combat", _) => &["TALENTS_COMBAT_SS", "TALENTS_COMBAT_VENOM"],
        ("ROGUE", "Subtlety", _) => &["TALENTS_HEMO_SF", "TALENTS_SUB_NO_SLICE", "TALENTS_SUB_WITH_SLICE"],
        ("SHAMAN", "Restoration", _) => &["RestorationTalents"],
        ("WARRIOR", "Arms", _) => &["ArmsTalents"],
        ("WARRIOR", "Fury", _) => &["FuryTalents"],
        ("WARRIOR", "Protection", "Offensive") => &["OffensiveTalents"],
        ("WARRIOR", "Protection", _) => &["BalancedTalents"],
        _ => &[],
    };
    let path = consumables::preset(class, spec, version)?;
    let path = path.split('#').next().unwrap_or_default();
    let file = read(specs.join(path))?;
    if named.is_empty() {
        let found = re(r#"(?m)^\s*(?:"talentsString":|talents) "([0-9-]+)""#).captures(&file).with_context(|| format!("no talents in {path}"))?;
        return Ok(vec![(version.into(), found[1].into())]);
    }
    let find = |name: &&str| {
        let found = re(&format!(r"(?m)^export const {name} = PresetUtils\.makePresetTalents\('([^']+)', '([0-9-]+)'\)")).captures(&file);
        found.map(|f| (f[1].to_string(), f[2].to_string())).with_context(|| format!("no {name} in {path}"))
    };
    named.iter().map(find).collect()
}

/// A class's talent trees, with what each talent does at each rank.
fn trees(file: &Value, spells: &Value) -> Result<Value> {
    let talent = |t: &Value| -> Result<Value> {
        let spell = &spells[int(t, "spellId")?.to_string()];
        let ranks: Vec<String> = list(spell, "x").iter().map(sentence).collect();
        let mut row = json!({
            "n": text(t, "fancyName")?, "i": spell["i"].as_str().unwrap_or("").to_lowercase(), "m": int(t, "maxPoints")?,
            "r": t["location"]["rowIdx"], "c": t["location"]["colIdx"], "d": if ranks.is_empty() { vec![sentence(&spell["d"])] } else { ranks },
        });
        if let Some(before) = t.get("prereqLocation").filter(|p| !p.is_null()) {
            row["b"] = json!([before["rowIdx"], before["colIdx"]]);
        }
        Ok(row)
    };
    let tree = |t: &Value| -> Result<Value> {
        Ok(json!({ "name": text(t, "name")?, "talents": list(t, "talents").iter().map(talent).collect::<Result<Vec<_>>>()? }))
    };
    file.as_array().context("no trees")?.iter().map(tree).collect()
}

/// Whether the trees have room for the points.
fn talents_fit(trees: &Value, points: &str) -> bool {
    let all: Vec<&str> = points.split('-').collect();
    let fits = |(tree, points): (usize, &&str)| {
        let talents = list(&trees[tree], "talents");
        points.len() <= talents.len() && points.bytes().zip(talents).all(|(p, t)| i64::from(p - b'0') <= t["m"].as_i64().unwrap_or(0))
    };
    all.iter().enumerate().all(fits) && points.bytes().filter(u8::is_ascii_digit).map(|p| u32::from(p - b'0')).sum::<u32>() <= 51
}

// --------------------------------------------------------------- the file

/// What a consumable does, in the game's words without how to eat, as the addon has it.
fn consumable_text(tip: &Value, spells: &Value) -> String {
    let Some(spell) = list(tip, "e").iter().find(|e| e[0] == 0) else { return String::new() };
    let said = sentence(&spells[spell[1].to_string()]["d"]);
    let said = re(r"^Restores .*?Must remain seated[^.]*\. ").replace(&said, "").into_owned();
    let said = re(r"^If you spend .*?well fed and ").replace(&said, "").into_owned();
    let mut letters = said.chars();
    letters.next().map_or(String::new(), |first| first.to_uppercase().chain(letters).collect())
}

/// Writes site/data.js from the addons' data and the WowSims checkout that was made from.
pub fn build(wowsims: &Path, repo: &Path) -> Result<()> {
    let data = Data::load(repo).map_err(|e| anyhow!("{e}"))?;
    let db = read_json(wowsims.join("assets/database/db.json"))?;
    let tips = read_json(wowsims.join("assets/database/tooltips.json"))?;
    let (spells, places) = (&tips["spells"], Places::new(&db)?);

    let mut classes = data.classes()?;
    let mut all_trees = Map::new();
    for (class, specs) in classes.as_object_mut().context("no classes")? {
        let trees = trees(&read_json(wowsims.join(format!("ui/sim/talents/trees/{}.json", class.to_lowercase())))?, spells)?;
        for spec in specs.as_array_mut().context("no specs")? {
            let name = text(spec, "name")?.to_string();
            for version in spec["versions"].as_array_mut().context("no versions")? {
                let found = talents(&wowsims.join("ui/specs"), class, &name, text(version, "name")?)?;
                if let Some((_, wrong)) = found.iter().find(|(_, points)| !talents_fit(&trees, points)) {
                    bail!("{class} {name}'s talents don't fit: {wrong}");
                }
                version["talents"] = found.iter().map(|(name, points)| json!([name, points])).collect();
            }
        }
        all_trees.insert(class.clone(), trees);
    }

    let (mut items, mut options) = (BTreeMap::new(), vec![]);
    for i in list(&db, "items") {
        if id(i, "type").is_some() {
            let n = int(i, "id")?;
            items.insert(n, item(i, &tips["items"][n.to_string()], spells, &places, &mut options)?);
        }
    }
    for n in data.get(GEAR, "Items")?.as_object().context("no items")?.keys() {
        ensure!(items.contains_key(&n.parse()?), "a list has item {n}, which the site doesn't");
    }

    let mut suffixes = BTreeMap::new();
    for s in list(&db, "randomSuffixes") {
        suffixes.insert(int(s, "id")?, json!([text(s, "name")?, stats(&s["unitStats"]["stats"])]));
    }
    let mut sets = BTreeMap::new();
    for (n, set) in tips["sets"].as_object().context("no sets")? {
        let bonuses = list(set, "b").iter().map(|b| json!([b[0], sentence(&spells[b[1].to_string()]["d"])]));
        sets.insert(n.parse::<i64>()?, json!({ "n": set["n"], "p": set["p"], "b": bonuses.collect::<Vec<_>>() }));
    }

    let mut enchants = data.get(GEAR, "Enchants")?;
    for slot in enchants.as_object_mut().context("no enchants")?.values_mut() {
        for (effect, enchant) in slot.as_object_mut().context("no enchants for a slot")? {
            let is = |e: &&Value| e["effectId"].to_string() == *effect && e["name"] == enchant["2"];
            let found = list(&db, "enchants").iter().find(is).with_context(|| format!("no enchant {effect}"))?;
            let mut row = Map::new();
            put(&mut row, "n", enchant["1"].clone());
            put(&mut row, "by", enchant["2"].clone());
            put(&mut row, "i", found["icon"].as_str().unwrap_or("").to_lowercase());
            put(&mut row, "on", enchant["on"].clone());
            put(&mut row, "class", enchant["class"].clone());
            put(&mut row, "s", stats(&found["unitStats"]["stats"]));
            *enchant = row.into();
        }
    }

    let icons: HashMap<i64, &str> =
        list(&db, "itemIcons").iter().chain(list(&db, "consumables")).filter_map(|i| Some((id(i, "id")?, i["icon"].as_str()?))).collect();
    let mut consumables = data.get(CONS, "Consumables")?;
    for (n, c) in consumables.as_object_mut().context("no consumables")? {
        let tip = &tips["items"][n];
        let row = if let Value::Array(a) = c { json!({ "1": a[0], "2": a.get(1) }) } else { c.take() };
        let mut row = row.as_object().cloned().context("no consumable")?;
        for (from, to) in [("1", "n"), ("2", "o"), ("alliance", "oa")] {
            if let Some(value) = row.remove(from) {
                put(&mut row, to, value);
            }
        }
        put(&mut row, "q", tip["q"].clone());
        put(&mut row, "i", icons.get(&n.parse()?).copied().or(tip["i"].as_str()).unwrap_or("").to_lowercase());
        put(&mut row, "e", consumable_text(tip, spells));
        *c = row.into();
    }

    // one thing to a line, so a diff can be read
    let lines = |rows: &mut dyn Iterator<Item = (String, Value)>| format!("{{\n{}\n}}", join(rows.map(|(k, v)| format!("{}:{v}", json!(k))), ",\n"));
    let object = |v: Value| -> Vec<(String, Value)> { v.as_object().cloned().unwrap_or_default().into_iter().collect() };
    let mut out = String::from(
        "// Generated by cargo addon data from github.com/wowsims/forever (MIT, (c) wowsims team: see THIRD_PARTY.md). Do not edit.\nvar DATA = {\n",
    );
    out += &format!("version: {},\n", data.get(CORE, "DataVersion")?);
    out += &format!("classes: {},\n", lines(&mut object(classes).into_iter()));
    out += &format!("trees: {},\n", lines(&mut object(all_trees.into()).into_iter()));
    out += &format!("items: {},\n", lines(&mut items.into_iter().map(|(k, v)| (k.to_string(), v))));
    out += &format!("suffixes: {},\n", lines(&mut suffixes.into_iter().map(|(k, v)| (k.to_string(), v))));
    out += &format!("suffixOptions: [\n{}\n],\n", join(options, ",\n"));
    out += &format!("sets: {},\n", lines(&mut sets.into_iter().map(|(k, v)| (k.to_string(), v))));
    out += &format!("enchants: {},\n", lines(&mut object(enchants).into_iter()));
    out += &format!("twins: {},\n", data.get(GEAR, "FactionTwins")?);
    out += &format!("upgrades: {},\n", lines(&mut object(data.get(GEAR, "Upgrades")?).into_iter()));
    out += &format!("consumeSections: {},\n", data.get(CONS, "ConsumeSections")?);
    out += &format!("consumeSets: {},\n", data.get(CONS, "ConsumeSets")?);
    out += &format!("consumeOptions: {},\n", data.get(CONS, "ConsumeOptions")?);
    out += &format!("consumables: {},\n", lines(&mut object(consumables).into_iter()));
    out += "};\nif (typeof module !== \"undefined\") module.exports = DATA;\n";
    let path = repo.join("site/data.js");
    fs::write(&path, out).with_context(|| path.display().to_string())?;
    drop(data.lua);
    Ok(())
}

// --------------------------------------------------------------- its tests

/// The site's lists are the addon's, and each can read what the other shares. folder: the addons as released.
/// The second part runs the site's own code, so it needs Node, and is left out where there's none.
pub fn check(repo: &Path, folder: &Path) -> Result<()> {
    let data = Data::load(repo).map_err(|e| anyhow!("{e}"))?;
    let site = read(repo.join("site/data.js"))?;
    let line = |start: &str| {
        site.lines().find_map(|l| l.strip_prefix(start)).map(|l| l.trim_end_matches(',')).with_context(|| format!("no {start} in site/data.js"))
    };
    ensure!(
        serde_json::from_str::<Value>(line("version: ")?)? == data.get(CORE, "DataVersion")?,
        "site/data.js is from another version of the data: run cargo addon data"
    );
    for (class, specs) in data.classes()?.as_object().context("no classes")? {
        let mut there: Value = serde_json::from_str(line(&format!("\"{class}\":"))?)?;
        for spec in there.as_array_mut().context("no specs")? {
            for version in spec["versions"].as_array_mut().context("no versions")? {
                version.as_object_mut().context("no version")?.remove("talents");
            }
        }
        ensure!(there == *specs, "site/data.js has other lists for {class}: run cargo addon data");
    }

    let node = Command::new("node").arg(repo.join("tools/site_check.js")).stdin(Stdio::piped()).stdout(Stdio::piped()).spawn();
    let Ok(mut node) = node else {
        println!("the website's sharing wasn't checked, since that needs Node");
        return Ok(());
    };
    let game = test_addon::game(folder)?;
    let checks: Table = game.load(CHECK).set_name("@site.lua").eval().map_err(|e| anyhow!("{e}"))?;
    let shared: String = checks.get::<mlua::Function>("share").and_then(|f| f.call(())).map_err(|e| anyhow!("{e}"))?;
    node.stdin.take().context("no way to talk to Node")?.write_all(shared.as_bytes())?;
    let out = node.wait_with_output()?;
    ensure!(out.status.success(), "the website's code failed its checks");
    let made = String::from_utf8(out.stdout)?;
    checks.get::<mlua::Function>("read").and_then(|f| f.call::<()>(made)).map_err(|e| anyhow!("{e}"))?;
    println!("the website and the addon read each other's lists");
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn spell_texts() {
        let parts = json!(["Deals ", { "abs": true, "n": { "a": [{ "fx": { "b": -31, "k": "dot" } }, 5], "o": "*" }, "p": 0 }, "  damage over ", { "n": 1.50, "p": 2, "t": true }, " sec.",
            { "if": { "o": ">", "a": [{ "v": "PL" }, 59] }, "y": [" At 60."], "n": null }]);
        assert_eq!(sentence(&parts), "Deals 155 damage over 1.5 sec. At 60.");
    }

    #[test]
    fn talents_have_room() {
        let trees = json!([{ "talents": [{ "m": 2 }, { "m": 5 }] }, { "talents": [{ "m": 1 }] }]);
        assert!(talents_fit(&trees, "25-1") && talents_fit(&trees, "-1"));
        assert!(!talents_fit(&trees, "3") && !talents_fit(&trees, "111") && !talents_fit(&trees, "1-1-1"));
    }

    #[test]
    fn slots_are_never_a_list() {
        let lua = Lua::new();
        let table: LuaValue = lua.load("return { items = { 5, 6 }, other = { 5, 6 }, mixed = { 1, a = 2 } }").eval().unwrap();
        assert_eq!(to_json(&table, "").unwrap(), json!({ "items": { "1": 5, "2": 6 }, "mixed": { "1": 1, "a": 2 }, "other": [5, 6] }));
    }
}
