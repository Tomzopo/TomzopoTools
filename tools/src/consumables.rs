//! The consumables part of the data: what WowSims recommends for each list, and what else fits each slot.
//! A slot is a set of consumables that replace one another: WowSims' "exclusive groups", and its one pick of
//! flask, food, potions and so on. See docs/consumables.md in its repo. Used by build_data.rs.
use crate::build_data::Places;
use crate::util::{id, int, join, list, number, q, re, read, read_json, text};
use anyhow::{Context, Result, bail, ensure};
use regex::Captures;
use serde_json::Value;
use std::{
    collections::{BTreeMap, BTreeSet, HashMap},
    path::{Path, PathBuf},
};

// WowSims' types of consumable
const POTION: i64 = 1;
const FLASK: i64 = 2;
const FOOD: i64 = 3;
const SCROLL: i64 = 4;
const EXPLOSIVE: i64 = 5;
const IMBUE: i64 = 6;
const ELIXIR: i64 = 11;
const CONJURED: i64 = 12;
const WEAPON_IMBUE: i64 = 13;

const CHILI: i64 = 12217;
const SAPPER: i64 = 10646;
const ELEMENTAL_STONE: i64 = 18262;

/// Not in the game yet, though WowSims has them: it gives gear and enchants a phase, but not consumables.
/// Deadly Poison V is taught by a book from the Ruins of Ahn'Qiraj, a raid that isn't open.
const UNAVAILABLE: [i64; 1] = [20844];

/// The slots in the order shown: (section, [(slot, label)]). The elixir and scroll slots are WowSims' group names.
#[rustfmt::skip]
const SECTIONS: &[(&str, &[(&str, &str)])] = &[
    ("Flask, elixirs and scrolls", &[
        ("flask", "Flask"),
        ("Strength", "Strength"), ("Agility", "Agility"), ("Critical Strike", "Critical Strike"), ("Attack Power", "Attack Power"),
        ("Physical Damage", "Physical Damage"), ("Spell Power", "Spell Power"), ("Fire Spell Power", "Fire Spell Power"),
        ("Frost Spell Power", "Frost Spell Power"), ("Shadow Spell Power", "Shadow Spell Power"), ("Holy Spell Power", "Holy Spell Power"),
        ("Nature Spell Power", "Nature Spell Power"), ("Healing", "Healing"), ("Intellect", "Intellect"), ("Spirit", "Spirit"),
        ("Mana Regeneration", "Mana Regeneration"), ("Health", "Health"), ("Stamina", "Stamina"), ("Armor", "Armor"),
        ("Health Regeneration", "Health Regeneration"), ("Shadow Resistance", "Shadow Resistance"), ("Familiar", "Familiar")]),
    ("Food and drink", &[("food", "Food"), ("chili", "Extra food"), ("Rum", "Rum")]),
    ("Weapons", &[("mh_imbue", "Main hand stone or oil"), ("oh_imbue", "Off hand stone or oil"),
                  ("mh_weapon_imbue", "Main hand imbue"), ("oh_weapon_imbue", "Off hand imbue"), ("ammo", "Ammo")]),
    ("Potions (shared cooldown)", &[("offensive_pot", "Offensive"), ("defensive_pot", "Defensive"), ("resource_pot", "Resource")]),
    ("Other", &[("Zanza", "Blasted Lands"), ("conjured", "Conjured"), ("explosive", "Explosive"), ("sapper", "Sapper charge")]),
];

fn all_slots() -> impl Iterator<Item = &'static str> {
    SECTIONS.iter().flat_map(|(_, slots)| slots.iter().map(|(slot, _)| *slot))
}

fn slot_named(name: &str) -> Option<&'static str> {
    all_slots().find(|s| *s == name)
}

fn class(id: i64) -> Option<&'static str> {
    Some(match id {
        1 => "WARRIOR",
        2 => "PALADIN",
        3 => "HUNTER",
        4 => "ROGUE",
        5 => "PRIEST",
        7 => "SHAMAN",
        8 => "MAGE",
        9 => "WARLOCK",
        11 => "DRUID",
        _ => return None,
    })
}

#[rustfmt::skip]
fn stat(id: usize) -> Option<&'static str> {
    Some(match id {
        0 => "Strength", 1 => "Agility", 2 => "Stamina", 3 => "Intellect", 4 => "Healing", 5 => "Spell Damage", 6 => "Arcane Damage",
        7 => "Fire Damage", 8 => "Frost Damage", 9 => "Holy Damage", 10 => "Nature Damage", 11 => "Shadow Damage", 13 => "Spirit",
        14 => "Attack Power", 15 => "Ranged Attack Power", 17 => "Hit Rating", 18 => "Crit Rating", 19 => "Haste Rating",
        21 => "Expertise Rating", 22 => "Defense", 27 | 28 | 38 => "Armor", 29 => "Health", 30 => "Mana", 31 => "Mana per 5",
        32 => "Arcane Resistance", 33 => "Fire Resistance", 34 => "Frost Resistance", 35 => "Nature Resistance",
        36 => "Shadow Resistance", 37 => "Physical Damage", 39 => "Health per 5",
        _ => return None,
    })
}

/// The label of a stat as a spec's page names it (Stat.StatStrength is "Strength" here).
#[rustfmt::skip]
fn page_stat(name: &str) -> Option<&'static str> {
    Some(match name {
        "Strength" => "Strength", "Agility" => "Agility", "Stamina" => "Stamina", "Intellect" => "Intellect", "Spirit" => "Spirit",
        "HealingPower" => "Healing", "SpellDamage" => "Spell Damage", "ArcaneDamage" => "Arcane Damage", "FireDamage" => "Fire Damage",
        "FrostDamage" => "Frost Damage", "HolyDamage" => "Holy Damage", "NatureDamage" => "Nature Damage", "ShadowDamage" => "Shadow Damage",
        "AttackPower" => "Attack Power", "RangedAttackPower" => "Ranged Attack Power", "HitRating" => "Hit Rating",
        "CritRating" => "Crit Rating", "HasteRating" => "Haste Rating", "ExpertiseRating" => "Expertise Rating",
        "DefenseRating" => "Defense", "Armor" | "BonusArmor" => "Armor", "Health" => "Health", "Mana" => "Mana",
        "MP5" => "Mana per 5", "HP5" => "Health per 5", "PhysicalDamage" => "Physical Damage",
        _ => return None,
    })
}

fn mob(id: i64) -> Option<&'static str> {
    Some(match id {
        1 => "Beasts",
        2 => "Demons",
        4 => "Elementals",
        _ => return None,
    })
}

/// Weaker ranks are left out, unless a slot has nothing better.
const MIN_LEVEL: i64 = 35;
/// The same for ammo, which has no level in WowSims' data: the damage per second of the vendors' level 40 kind.
const MIN_AMMO: f64 = 13.0;
/// Who can shoot a bow or gun: warriors, hunters and rogues.
const AMMO_CLASSES: [i64; 3] = [1, 3, 4];

/// Every arrow and bullet worth offering, made to look like the consumables in db.json, and its ID by its name in the code.
fn ammo(go: &str) -> Result<(Vec<Value>, HashMap<String, i64>)> {
    let bullets = go.find("var bullets").context("no bullets in WowSims' ammo")?;
    let (mut items, mut ids) = (vec![], HashMap::new());
    for m in re(r#""(\w+)":\s*\{Name: "([^"]+)", ItemID: (\d+), DPS: ([\d.]+)\}"#).captures_iter(go) {
        let (id, dps): (i64, f64) = (m[3].parse()?, m[4].parse()?);
        ids.insert(m[1].to_string(), id);
        if dps < MIN_AMMO {
            continue;
        }
        let kind = if m.get(0).unwrap().start() < bullets { "arrow" } else { "bullet" };
        // the level only sorts them, by damage
        let level = MIN_LEVEL + ((dps - MIN_AMMO) * 2.0) as i64;
        items
            .push(serde_json::json!({ "id": id, "name": &m[2], "lvl": level, "classAllowlist": AMMO_CLASSES, "ammo": { "kind": kind, "dps": dps } }));
    }
    ensure!(!items.is_empty(), "no ammo in WowSims' data");
    Ok((items, ids))
}

#[derive(Clone)]
struct Row {
    label: &'static str,
    amount: f64,
    percent: bool,
    place: Option<String>, // where it counts, if not everywhere
}

fn stats_of(unit: &Value, place: Option<&str>) -> Result<Vec<Row>> {
    let row = |label, amount, percent| Row { label, amount, percent, place: place.map(String::from) };
    let mut rows: Vec<Row> = vec![];
    for (i, v) in list(unit, "stats").iter().enumerate() {
        let amount = v.as_f64().context("a stat that isn't a number")?;
        if amount == 0.0 {
            continue;
        }
        let label = stat(i).with_context(|| format!("unknown stat {i}"))?;
        match rows.iter_mut().find(|r| r.label == label) {
            Some(r) => r.amount += amount,
            None => rows.push(row(label, amount, false)),
        }
    }
    let amount = |label| rows.iter().find(|r| r.label == label).map(|r| r.amount);
    if amount("Attack Power") == amount("Ranged Attack Power") {
        rows.retain(|r| r.label != "Ranged Attack Power");
    }
    let pseudo = |i: usize| list(unit, "pseudoStats").get(i).and_then(Value::as_f64).filter(|&v| v != 0.0);
    if let Some(v) = pseudo(14) {
        rows.push(row(if pseudo(15).is_some() { "Crit" } else { "Melee Crit" }, v, true));
    }
    if let Some(v) = pseudo(12) {
        rows.push(row("Hit", v, true));
    }
    if let Some(v) = pseudo(20) {
        rows.push(row("Melee Haste", v, true));
    }
    Ok(rows)
}

/// The slots a consumable can go in; none for the ones the addon leaves out.
fn slots(c: &Value) -> Result<Vec<&'static str>> {
    if c["ammo"].is_object() {
        return Ok(vec!["ammo"]);
    }
    match int(c, "id")? {
        // Elixirs not typed as such, in the slot of the stat they share with them, as WowSims' settings show them.
        12451 => return Ok(vec!["Strength"]),
        12460 => return Ok(vec!["Attack Power"]),
        5206 => return Ok(vec!["Physical Damage"]),
        CHILI => return Ok(vec!["chili"]),
        SAPPER => return Ok(vec!["sapper"]),
        _ => {}
    }
    if let Some(group) = c["groupName"].as_str().filter(|g| !g.is_empty()) {
        return Ok(slot_named(group).into_iter().collect()); // not the holiday foods
    }
    Ok(match c["type"].as_i64().unwrap_or(0) {
        POTION => {
            let mut kinds: Vec<_> = list(c, "potionClasses").iter().filter_map(Value::as_i64).collect();
            kinds.sort();
            let slot = |k| match k {
                1 => Ok("resource_pot"),
                2 => Ok("defensive_pot"),
                3 => Ok("offensive_pot"),
                _ => bail!("unknown potion class {k} in {c}"),
            };
            kinds.into_iter().map(slot).collect::<Result<_>>()?
        }
        FLASK => vec!["flask"],
        FOOD => vec!["food"],
        EXPLOSIVE => vec!["explosive"],
        CONJURED => vec!["conjured"],
        IMBUE => vec!["mh_imbue", "oh_imbue"],
        WEAPON_IMBUE => vec!["mh_weapon_imbue", "oh_weapon_imbue"],
        _ => vec![],
    })
}

/// A consumable the addon offers.
struct Kept<'a> {
    c: &'a Value,
    name: &'a str,
    level: i64,
    slots: Vec<&'static str>,
    rows: Vec<Row>,
    same: Vec<i64>,
}

pub struct Consumables {
    specs: PathBuf,
    names: Value,
    db: BTreeMap<i64, Value>,
    ts: HashMap<String, i64>,
    /// [its name in WowSims' code] = itemID
    ammo: HashMap<String, i64>,
    /// Recommended sets, shared by the versions that use the same one.
    sets: Vec<BTreeMap<&'static str, i64>>,
    picked: BTreeSet<i64>,
    sources: Sources,
}

/// Where consumables come from. db.json only has that for gear, so this reads what WowSims builds it from.
struct Sources {
    places: Places,
    /// [itemID] = its sources in each of the files
    items: HashMap<i64, Vec<Value>>,
    /// { item's name: the profession that makes it }, from the recipes' spells, which are named after what they make
    recipes: HashMap<String, String>,
}

impl Sources {
    fn new(repo: &Path, db: &Value) -> Result<Self> {
        let mut places = Places::new(db)?;
        let mut items: HashMap<i64, Vec<Value>> = HashMap::new();
        for file in ["allthethings_db", "questie_db", "atlasloot_db"] {
            let input = read_json(repo.join(format!("assets/db_inputs/{file}.json")))?;
            places.add(&input)?;
            for item in list(&input, "items") {
                items.entry(int(item, "id")?).or_default().extend(list(item, "sources").iter().cloned());
            }
        }
        let mut recipes = HashMap::new();
        for file in ["tooltips", "tooltips_extra"] {
            let tooltips = read_json(repo.join(format!("assets/database/{file}.json")))?;
            for spell in tooltips["spells"].as_object().context("no spells in the tooltips")?.values() {
                let reagents = list(spell, "h").iter().any(|line| line[0] == "Reagents:");
                if let (true, Some(name), Some(profession)) = (reagents, spell["n"].as_str(), spell["k"]["n"].as_str()) {
                    recipes.insert(name.into(), profession.into());
                }
            }
        }
        Ok(Self { places, items, recipes })
    }

    /// Who makes it, if it's made: drops and quest rewards of those aren't worth naming. Otherwise as for gear.
    fn of(&self, id: i64, name: &str, profession: impl Fn(i64) -> Option<&'static str>) -> (String, Option<String>) {
        if re(r"^Mana (Jade|Citrine|Ruby)$").is_match(name) {
            return ("Conjured: Mage".into(), None);
        }
        if re(r"(Health|Spell|Fire)stone$").is_match(name) {
            return ("Conjured: Warlock".into(), None);
        }
        const INSCRIPTION: i64 = 6; // not in this game, though AtlasLoot's data has it
        let (made, found): (Vec<Value>, Vec<Value>) = self.items.get(&id).into_iter().flatten().cloned().partition(|s| s.get("crafted").is_some());
        let made = made.iter().filter_map(|s| s["crafted"]["profession"].as_i64()).find(|&p| p != INSCRIPTION).and_then(profession);
        match made.or(self.recipes.get(name).map(String::as_str)) {
            Some(profession) => (format!("Crafted: {profession}"), None),
            None => self.places.source(&serde_json::json!({ "sources": found })),
        }
    }
}

type Picks = HashMap<String, Vec<i64>>;

impl Consumables {
    pub fn new(repo: &Path, db: &Value, names: &Value) -> Result<Self> {
        let ts = read(repo.join("ui/features/settings/model/consumables_auto_gen.ts"))?;
        let constant = re(r"export const (\w+) = \{ id: (\d+) \}");
        let ts = constant.captures_iter(&ts).map(|m| Ok((m[1].to_string(), m[2].parse()?)));
        let (arrows, ammo) = ammo(&read(repo.join("sim/hunter/ammo_auto_gen.go"))?)?;
        Ok(Self {
            specs: repo.join("ui/specs"),
            names: names["items"].clone(),
            db: list(db, "consumables").iter().chain(&arrows).map(|c| Ok((int(c, "id")?, c.clone()))).collect::<Result<_>>()?,
            ts: ts.collect::<Result<_>>()?,
            ammo,
            sets: vec![],
            picked: BTreeSet::new(),
            sources: Sources::new(repo, db)?,
        })
    }

    fn get(&self, id: i64) -> Result<&Value> {
        self.db.get(&id).with_context(|| format!("no consumable {id}"))
    }

    /// A preset's consumables: { field: [itemIDs] }. preset is a .siml or .json file, or a presets.ts and one of its names.
    fn read(&self, preset: &str) -> Result<Picks> {
        let (path, name) = preset.split_once('#').unwrap_or((preset, ""));
        let mut picks = Picks::new();
        if path.ends_with(".json") {
            let build = read_json(self.specs.join(path))?;
            let fields = build["player"]["consumables"].as_object().with_context(|| format!("no consumables in {path}"))?;
            for (field, v) in fields {
                let field = field.strip_suffix("Ids").or(field.strip_suffix("Id")).unwrap_or(field);
                let ids = v.as_array().map_or(std::slice::from_ref(v), Vec::as_slice);
                let ids = ids.iter().map(|i| i.as_i64().with_context(|| format!("{path}: {field} is {v}")));
                picks.insert(field.into(), ids.collect::<Result<_>>()?);
            }
            return Ok(picks);
        }
        let text = read(self.specs.join(path))?;
        if !name.is_empty() {
            let body = re(&format!(r"(?s)export const {name} = ConsumesSpec\.create\(\{{\n(.*?)\n\}}\);")).captures(&text);
            let body = body.with_context(|| format!("no {preset}"))?.get(1).unwrap().as_str();
            for base in re(r"\.\.\.(\w+)").captures_iter(body) {
                picks.extend(self.read(&format!("{path}#{}", &base[1]))?);
            }
            let item = re(r"Consumables\.(\w+)\.id");
            for m in re(r"(?s)(\w+?)Ids?: (\[.*?\]|[^,]+),").captures_iter(body) {
                let ids = item.captures_iter(&m[2]).map(|n| self.ts.get(&n[1]).copied().with_context(|| format!("{preset}: no {}", &n[1])));
                picks.insert(m[1].into(), ids.collect::<Result<_>>()?);
            }
            return Ok(picks);
        }
        let body = re(r"(?m)^consumables:\n((?:[ \t]+.*\n?)+)").captures(&text);
        let body = body.with_context(|| format!("no consumables in {path}"))?.get(1).unwrap().as_str();
        let (split, camel) = (re(r"[,\s]+"), re(r"_(\w)"));
        for m in re(r"(?m)^  (\w+) (.*(?:\n {3,}.*)*)").captures_iter(body) {
            let field = camel.replace_all(&m[1], |m: &Captures| m[1].to_uppercase());
            let ids = split.split(m[2].trim()).map(|n| self.names[n].as_i64().with_context(|| format!("{path}: no item {n:?}")));
            picks.insert(field.into(), ids.collect::<Result<_>>()?);
        }
        // a hunter's ammo is among the settings
        if let Some(m) = re(r"(?m)^  ammo (\w+)").captures(&text) {
            let name = re(r"(?:^|_)(\w)").replace_all(&m[1], |m: &Captures| m[1].to_uppercase());
            picks.insert("ammo".into(), vec![*self.ammo.get(&*name).with_context(|| format!("{path}: no ammo {name}"))?]);
        }
        Ok(picks)
    }

    /// The number of a preset's set in ns.ConsumeSets. A slot named twice keeps the first, as the sim does.
    pub fn recommended(&mut self, preset: &str, off_hand: bool) -> Result<usize> {
        let picks = self.read(preset)?;
        let mut set = BTreeMap::new();
        for (field, named) in [
            ("flask", "flask"),
            ("food", "food"),
            ("conjured", "conjured"),
            ("explosive", "explosive"),
            ("mhImbue", "mh_imbue"),
            ("ohImbue", "oh_imbue"),
            ("mhWeaponImbue", "mh_weapon_imbue"),
            ("ohWeaponImbue", "oh_weapon_imbue"),
            ("offensivePot", "offensive_pot"),
            ("defensivePot", "defensive_pot"),
            ("resourcePot", "resource_pot"),
            ("ammo", "ammo"),
            ("elixir", "elixir"),
            ("extra", "extra"),
        ] {
            if named.starts_with("oh_") && !off_hand {
                continue;
            }
            for &i in picks.get(field).into_iter().flatten() {
                let fits = slots(self.get(i)?)?;
                let slot = slot_named(named).or(fits.first().copied());
                let slot = slot.filter(|s| fits.contains(s)).with_context(|| format!("{preset}: {i} doesn't fit {field}, only {fits:?}"))?;
                set.entry(slot).or_insert(i);
            }
        }
        self.picked.extend(set.values());
        let at = self.sets.iter().position(|s| *s == set).unwrap_or_else(|| {
            self.sets.push(set);
            self.sets.len() - 1
        });
        Ok(at + 1)
    }

    /// The stats a spec's page weighs consumables by, as labels.
    pub fn relevant(&self, page: &str) -> Result<BTreeSet<&'static str>> {
        let text = read(self.specs.join(page).join("spec.ts"))?;
        let name = re(r"Stat\.Stat(\w+)");
        let mut found = BTreeSet::new();
        for block in re(r"(?ms)^\t(?:epStats|consumableStats): \[(.*?)\]").captures_iter(&text) {
            found.extend(name.captures_iter(&block[1]).filter_map(|s| page_stat(&s[1])));
        }
        ensure!(!found.is_empty(), "no stats for {page}");
        if found.contains("Stamina") {
            found.insert("Health");
        }
        if found.contains("Crit Rating") {
            found.insert("Crit");
        }
        if found.contains("Attack Power") || found.contains("Physical Damage") {
            found.extend(["Physical Damage", "Melee Haste"]);
            if found.contains("Crit Rating") {
                found.insert("Melee Crit");
            }
            if found.contains("Hit Rating") {
                found.insert("Hit");
            }
        }
        Ok(found)
    }

    /// What the addon offers, by item ID.
    fn kept(&self) -> Result<BTreeMap<i64, Kept<'_>>> {
        let mut kept: BTreeMap<i64, Kept> = BTreeMap::new();
        let mut by_name: HashMap<&str, i64> = HashMap::new();
        for (&i, c) in &self.db {
            let slots = slots(c)?;
            if slots.is_empty() || UNAVAILABLE.contains(&i) {
                continue;
            }
            let name = text(c, "name")?;
            let mut rows = stats_of(&c["unitStats"], None)?;
            rows.extend(stats_of(&c["temporaryEnchant"]["unitStats"], None)?);
            for z in list(c, "zoneStats") {
                rows.extend(stats_of(&z["unitStats"], Some("in Hyjal"))?);
            }
            let mut versus: Vec<Row> = vec![]; // a later one replaces an earlier one of the same stat
            for m in list(c, "mobTypeStats") {
                let mobs = list(m, "mobTypes").iter().map(|k| k.as_i64().and_then(mob).with_context(|| format!("unknown mob type {k}")));
                let place = format!("vs {}", mobs.collect::<Result<Vec<_>>>()?.join(", "));
                for row in stats_of(&m["unitStats"], Some(&place))? {
                    match versus.iter_mut().find(|r| r.label == row.label) {
                        Some(r) => *r = row,
                        None => versus.push(row),
                    }
                }
            }
            if versus.iter().any(|r| r.label == "Attack Power") {
                versus.retain(|r| r.label != "Ranged Attack Power");
            }
            rows.extend(versus);
            if i == ELEMENTAL_STONE {
                // its enchant's stats aren't in db.json; docs/consumables.md has them
                rows = vec![Row { label: "Melee Crit", amount: 2.0, percent: true, place: None }];
            }
            let picked = self.picked.contains(&i);
            if slots == ["food"] && rows.is_empty() && !picked {
                continue; // only restores health or mana
            }
            if !picked && let Some(first) = by_name.get(name) {
                kept.get_mut(first).unwrap().same.push(i); // the talented healthstones
                continue;
            }
            kept.insert(i, Kept { c, name, level: int(c, "lvl")?, slots, rows, same: vec![] });
            by_name.insert(name, i);
        }
        for i in &self.picked {
            ensure!(!UNAVAILABLE.contains(i), "WowSims recommends {i} now, so take it out of UNAVAILABLE");
            // a recommended one takes over from its twins
            let name = kept[i].name;
            let twins: Vec<i64> = kept.iter().filter(|(k, c)| !self.picked.contains(k) && c.name == name).map(|(k, _)| *k).collect();
            for twin in twins {
                let gone = kept.remove(&twin).unwrap();
                let same = &mut kept.get_mut(i).unwrap().same;
                same.push(twin);
                same.extend(gone.same);
            }
        }
        Ok(kept)
    }

    pub fn lua(&self, profession: impl Fn(i64) -> Option<&'static str>) -> Result<Vec<String>> {
        let kept = self.kept()?;
        let mut options: Vec<(&str, Vec<i64>)> = vec![];
        for slot in all_slots() {
            let mut here: Vec<(&i64, &Kept)> = kept.iter().filter(|(_, c)| c.slots.contains(&slot)).collect();
            let best = here.iter().map(|(_, c)| c.level).max().with_context(|| format!("nothing fits {slot}"))?;
            here.retain(|(i, c)| c.level >= best.min(MIN_LEVEL) || self.picked.contains(i));
            here.sort_by_key(|(_, c)| (-c.level, c.name));
            options.push((slot, here.into_iter().map(|(i, _)| *i).collect()));
        }
        let used: BTreeSet<i64> = options.iter().flat_map(|(_, ids)| ids).copied().collect();

        let mut lua = vec!["-- { section, { slot, label }... }: a slot holds one consumable at a time".to_string(), "ns.ConsumeSections = {".into()];
        for (section, slots) in SECTIONS {
            let slots = slots.iter().map(|(slot, label)| format!("{{ {}, {} }}", q(slot), q(label)));
            lua.push(format!("  {{ {}, {} }},", q(section), join(slots, ", ")));
        }
        lua.extend(["}", "-- what WowSims uses, by the number on a version: [slot] = itemID", "ns.ConsumeSets = {"].map(String::from));
        for set in &self.sets {
            let picks = all_slots().filter_map(|s| set.get(s).map(|i| format!("[{}] = {i}", q(s))));
            lua.push(format!("  {{ {} }},", join(picks, ", ")));
        }
        lua.extend(["}", "-- [slot] = everything that fits it, the highest level first", "ns.ConsumeOptions = {"].map(String::from));
        for (slot, ids) in &options {
            lua.push(format!("  [{}] = {{ {} }},", q(slot), join(ids, ", ")));
        }
        lua.extend(
            [
                "}",
                "-- [itemID] = { name, source, alliance = the Alliance's source if it's another, stats = { { stat, amount, percent, where } }, classes, prof, mana = restores mana, melee, ammo = { kind, damage per second },",
                "-- elixir = its stats don't add to other elixirs', same = the same item under other IDs }",
                "ns.Consumables = {",
            ]
            .map(String::from),
        );
        let mana = re(r"\bMana\b|(Demonic|Dark) Rune$");
        let mut unsourced = vec![];
        for i in &used {
            let Kept { c, name, rows, same, .. } = &kept[i];
            let source = self.sources.of(*i, name, &profession);
            if source.0.is_empty() {
                unsourced.push(*name);
            }
            let mut line = format!("  [{i}] = {{ {}, {}", q(name), q(&source.0));
            if let Some(alliance) = &source.1 {
                line += &format!(", alliance = {}", q(alliance));
            }
            if !rows.is_empty() {
                let rows = rows.iter().map(|r| {
                    let mut parts = vec![q(r.label), number(r.amount)];
                    if r.percent || r.place.is_some() {
                        parts.push(r.percent.to_string());
                    }
                    parts.extend(r.place.as_deref().map(q));
                    format!("{{ {} }}", parts.join(", "))
                });
                line += &format!(", stats = {{ {} }}", join(rows, ", "));
            }
            let classes = list(c, "classAllowlist");
            if !classes.is_empty() {
                let classes =
                    classes.iter().map(|k| k.as_i64().and_then(class).map(|k| format!("{k} = true")).with_context(|| format!("unknown class {k}")));
                line += &format!(", classes = {{ {} }}", classes.collect::<Result<Vec<_>>>()?.join(", "));
            }
            if let Some(p) = id(c, "requiredProfession") {
                line += &format!(", prof = {}", q(profession(p).with_context(|| format!("unknown profession {p}"))?));
            }
            if let Some(dps) = c["ammo"]["dps"].as_f64() {
                line += &format!(", ammo = {{ {}, {} }}", q(text(&c["ammo"], "kind")?), number(dps));
            }
            // and the plain stones, which only add weapon damage
            if [CHILI, 12404, 12643].contains(i) {
                line += ", melee = true";
            }
            if mana.is_match(name) {
                line += ", mana = true";
            }
            let yes = |key: &str| c[key].as_bool().unwrap_or(false);
            if ([ELIXIR, SCROLL].contains(&c["type"].as_i64().unwrap_or(0)) && !yes("stacksWithElixirs")) || yes("countsWithElixirs") {
                line += ", elixir = true";
            }
            if !same.is_empty() {
                line += &format!(", same = {{ {} }}", join(same, ", "));
            }
            lua.push(line + " },");
        }
        lua.push("}".into());
        println!("consumables without source: {}", unsourced.join(", "));
        println!("consumables {} recommended sets {}", used.len(), self.sets.len());
        Ok(lua)
    }
}

/// The preset that goes with a version of a spec.
pub fn preset(class: &str, spec: &str, version: &str) -> Result<String> {
    let path = match (class, spec) {
        ("WARLOCK", _) => match version {
            "Wrack" => "warlock/dps/builds/aff_wrack.build.json",
            "Fire Brand" => "warlock/dps/builds/demo_fire_brand.build.json",
            "Shadow Brand" => "warlock/dps/builds/demo_shadow_brand.build.json",
            _ => "warlock/dps/builds/destro.build.json",
        },
        ("HUNTER", "Survival") => match version {
            "Ranged" => "hunter/dps/builds/sv.siml",
            "Melee" | "Melee (Lone Wolf)" => "hunter/dps/builds/sv_melee.siml",
            _ => "hunter/dps/defaults.siml",
        },
        ("HUNTER", _) if version.contains("weave") => "hunter/dps/defaults.siml",
        ("HUNTER", "Beast Mastery") => "hunter/dps/builds/bm.siml",
        ("HUNTER", "Marksmanship") => "hunter/dps/builds/mm.siml",
        ("PALADIN", "Retribution") => return Ok(format!("paladin/retribution/builds/{}.siml", version.to_lowercase().replace(' ', "_"))),
        ("WARRIOR", "Protection") => return Ok("warrior/protection/presets.ts#BiSConsumables".into()),
        ("DRUID", "Balance") => "druid/balance/defaults.siml",
        ("DRUID", "Feral") if version == "Cat" => "druid/feralcat/presets.ts",
        ("DRUID", "Feral") => "druid/feralbear/presets.ts",
        ("DRUID", "Restoration") => "druid/restoration/presets.ts",
        ("PALADIN", "Holy") => "paladin/holy/presets.ts",
        ("PALADIN", "Protection") => "paladin/protection/defaults.siml",
        ("PRIEST", "Shadow") => "priest/dps/defaults.siml",
        ("SHAMAN", "Elemental") => "shaman/elemental/defaults.siml",
        ("SHAMAN", "Enhancement") => "shaman/enhancement/defaults.siml",
        ("SHAMAN", "Restoration") => "shaman/restoration/presets.ts",
        ("PRIEST", _) => "priest/healer/presets.ts",
        ("MAGE", _) => "mage/dps/presets.ts",
        ("ROGUE", _) => "rogue/dps/presets.ts",
        ("WARRIOR", _) => "warrior/dps/presets.ts",
        _ => bail!("no consumables for {class} {spec}"),
    };
    Ok(if path.ends_with("presets.ts") { format!("{path}#DefaultConsumables") } else { path.into() })
}
