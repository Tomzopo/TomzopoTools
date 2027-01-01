//! Builds the addons' data from a checkout of github.com/wowsims/forever: the specs for the core, and a Data.lua for each module.
use crate::{
    consumables::{self, Consumables},
    factions::{self, ALLIANCE, HORDE},
    new_lists::{self, Record},
    upgrades,
    util::{id, int, join, list, q, re, read, read_json, text},
};
use anyhow::{Context, Result, bail, ensure};
use serde_json::Value;
use std::{
    collections::{BTreeMap, BTreeSet, HashMap},
    fs,
    path::{Path, PathBuf},
    process::Command,
};

/// The JSON files list items in this order.
#[rustfmt::skip]
const SLOTS: [(&str, i64); 17] = [
    ("head", 1), ("neck", 2), ("shoulder", 3), ("back", 15), ("chest", 5), ("wrist", 9), ("hands", 10), ("waist", 6), ("legs", 7), ("feet", 8),
    ("finger1", 11), ("finger2", 12), ("trinket1", 13), ("trinket2", 14), ("main_hand", 16), ("off_hand", 17), ("ranged", 18),
];
const OFF_HAND: i64 = 17;
/// A list with fewer items than this must be a mistake.
const FULL: usize = 15;

/// Who sells the Tier 0.5 sets, one on each side. They sell nothing else.
const TIER_HALF: [&str; 2] = ["Mokvar", "Deliana"];

fn profession(id: i64) -> Option<&'static str> {
    Some(match id {
        1 => "Alchemy",
        2 => "Blacksmithing",
        3 => "Enchanting",
        4 => "Engineering",
        5 => "Herbalism",
        6 => "Inscription",
        8 => "Leatherworking",
        9 => "Mining",
        10 => "Skinning",
        11 => "Tailoring",
        _ => return None,
    })
}

fn reputation(level: i64) -> &'static str {
    match level {
        4 => "Neutral",
        5 => "Friendly",
        6 => "Honored",
        7 => "Revered",
        8 => "Exalted",
        _ => "reputation",
    }
}

/// WowSims' type of item for a slot
fn item_type(slot: i64) -> Option<i64> {
    Some(match slot {
        1 => 1,
        2 => 2,
        3 => 3,
        15 => 4,
        5 => 5,
        9 => 6,
        10 => 7,
        7 => 9,
        8 => 10,
        16 | 17 => 13,
        18 => 14,
        _ => return None,
    })
}

/// Boots - Minor Speed, which many lists still use, to Boots - Speed
fn better(enchant: i64) -> i64 {
    if enchant == 911 { 8737 } else { enchant }
}

#[derive(Clone, Copy)]
struct Item {
    id: i64,
    suffix: Option<i64>,
    enchant: Option<i64>,
}
type Gear = BTreeMap<i64, Item>; // by slot

/// Where a list's gear comes from.
pub enum Source {
    /// for the player to fill
    Blank,
    /// one of WowSims' files, in ui/specs
    File(String),
    /// one of them, with the items of a cheaper one as its alternatives
    Cheaper(String, String),
    /// one of them, with a more realistic one as its preset `REALISTIC`, and that one's items as its alternatives
    Realistic(String, String),
    /// Another site's. No list uses these now: see "Data sources" in CLAUDE.md. The addon can show them, so this stays.
    #[cfg_attr(not(test), allow(dead_code))]
    Guide(Box<Guide>),
}
pub struct Guide {
    gear: Gear,
    alts: BTreeMap<i64, Vec<i64>>,
    url: Option<String>,
    tier: Option<Source>,
}

/// A combination of a list's items to put on together, such as for a boss. Slots that aren't in it keep the list's own item.
#[cfg_attr(not(test), allow(dead_code))]
struct Preset {
    /// the class, spec, version and list it's for
    list: [&'static str; 4],
    name: &'static str,
    /// (slot, item), with item 0 for an empty slot. What the list doesn't have yet is added to its situational items.
    items: &'static [(i64, i64)],
}
/// The ready-made presets, picked by hand, since WowSims has none. Only the slots that differ from the list, and names short enough for the dropdown.
/// There are none yet: the one in the working copy is an example in Gear.lua, cut from releases.
const PRESETS: &[Preset] = &[];

const REALISTIC: &str = "Realistic";

/// The other slot for a ring or trinket, or the same slot.
fn pair(slot: i64) -> i64 {
    match slot {
        11 | 13 => slot + 1,
        12 | 14 => slot - 1,
        _ => slot,
    }
}

/// Each with its name.
type Lists = Vec<(String, Source)>;

pub struct Version {
    pub name: &'static str,
    icon: Option<&'static str>, // where a spec has several, to tell them apart
    pub lists: Lists,
    credit: Option<String>, // if not WowSims
}
pub struct Spec {
    pub name: &'static str,
    /// What it was when it was several specs: what players saved and shared under those names is moved to this one.
    was: &'static [&'static str],
    icon: &'static str,
    pub versions: Vec<Version>,
}

pub fn spec(name: &'static str, icon: &'static str, versions: Vec<Version>) -> Spec {
    Spec { name, was: &[], icon, versions }
}
pub fn version(name: &'static str, lists: Lists) -> Version {
    Version { name, icon: None, lists, credit: None }
}
/// One of a spec's several versions.
fn build(name: &'static str, icon: &'static str, lists: Lists) -> Version {
    Version { icon: Some(icon), ..version(name, lists) }
}
fn one(lists: Lists) -> Vec<Version> {
    vec![version("Standard", lists)]
}
pub fn file(folder: &str, name: &str) -> Source {
    Source::File(format!("{folder}/{name}"))
}
fn two(folder: &str, best: &str, pre: &str) -> Lists {
    vec![("BiS".into(), file(folder, best)), ("PreBiS".into(), file(folder, pre))]
}
fn realistic(folder: &str, best: &str, realistic: &str, pre: &str) -> Lists {
    vec![("BiS".into(), Source::Realistic(format!("{folder}/{best}"), format!("{folder}/{realistic}"))), ("PreBiS".into(), file(folder, pre))]
}
fn only(label: &str, folder: &str, name: &str) -> Lists {
    vec![(label.into(), file(folder, name))]
}
fn healer() -> Vec<Version> {
    one(vec![("BiS".into(), Source::Blank), ("PreBiS".into(), Source::Blank)])
}
fn hunter(kind: &str) -> Lists {
    let folder = "hunter/dps/gear_sets";
    vec![
        ("BiS".into(), file(folder, &format!("bis_{kind}.gear.siml"))),
        ("PreBiS".into(), Source::Cheaper(format!("{folder}/prebis_{kind}.gear.siml"), format!("{folder}/prebis_{kind}_cheap.gear.siml"))),
    ]
}

/// What a cheaper list has in place of the main one's items. A ring or trinket the main one has in the other slot isn't another.
fn cheaper(gear: &Gear, cheap: &Gear) -> BTreeMap<i64, Vec<i64>> {
    let listed = |slot: i64, id: i64| [slot, pair(slot)].iter().any(|s| gear.get(s).is_some_and(|i| i.id == id));
    cheap.iter().filter(|(slot, item)| !listed(**slot, item.id)).map(|(slot, item)| (*slot, vec![item.id])).collect()
}

/// What a preset has to change in the main list to wear another: (slot, item), with 0 for a slot the other leaves empty. Two rings or trinkets
/// may be the other way round in it, so what the main list has too stays in its slot.
fn differs(gear: &Gear, other: &Gear) -> Vec<(i64, i64)> {
    let id = |gear: &Gear, slot: i64| gear.get(&slot).map_or(0, |i| i.id);
    let mut slots: Vec<i64> = gear.keys().chain(other.keys()).copied().collect();
    slots.sort();
    slots.dedup();
    let wanted = |slot: i64| {
        let (first, second) = (slot.min(pair(slot)), slot.max(pair(slot)));
        let same = |a: i64, b: i64| id(gear, a) != 0 && id(gear, a) == id(other, b);
        let straight = same(first, first) || same(second, second);
        let crossed = first != second && !straight && (same(first, second) || same(second, first));
        id(other, if crossed { pair(slot) } else { slot })
    };
    slots.into_iter().map(|s| (s, wanted(s))).filter(|&(s, item)| item != id(gear, s)).collect()
}

/// The specs and their lists. What WowSims has added since is put in by new_lists.rs, where it can be.
#[rustfmt::skip]
fn classes() -> Vec<(&'static str, Vec<Spec>)> {
    let (cat, bear) = ("druid/feralcat/gear_sets", "druid/feralbear/gear_sets");
    let (mage, rogue, lock) = ("mage/dps/gear_sets", "rogue/dps/gear_sets", "warlock/dps/gear_sets");
    let (ret, prot) = ("paladin/retribution/gear_sets", "paladin/protection/gear_sets");
    let (warrior, tank) = ("warrior/dps/gear_sets", "warrior/protection/gear_sets");
    let elemental = vec![
        ("BiS".into(), file("shaman/elemental", "defaults.siml")),
        ("PreBiS".into(), Source::Cheaper("shaman/elemental/gear_sets/pre_raid.gear.siml".into(), "shaman/elemental/gear_sets/pre_raid_budget.gear.siml".into())),
    ];
    vec![
        ("DRUID", vec![
            spec("Balance", "Spell_Nature_StarFall", one(two("druid/balance", "defaults.siml", "gear_sets/pre_raid.gear.siml"))),
            Spec { was: &["Feral Cat", "Feral Bear"], ..spec("Feral", "Ability_Druid_CatForm", vec![
                build("Bear", "Ability_Racial_BearForm", only("PreBiS", bear, "bear.gear.siml")),
                build("Cat", "Ability_Druid_CatForm", two(cat, "phase_1.gear.siml", "cat.gear.siml")),
                build("Hybrid", "Ability_Druid_PrimalAgression", only("PreBiS", bear, "hybrid.gear.siml"))]) },
            spec("Restoration", "Spell_Nature_HealingTouch", healer())]),
        ("HUNTER", vec![
            spec("Beast Mastery", "Ability_Druid_FerociousBite", one(hunter("turret"))),
            spec("Marksmanship", "Ability_Marksmanship", one(hunter("turret"))),
            spec("Survival", "Ability_Hunter_SwiftStrike", vec![
                build("Melee weave", "Ability_Hunter_SwiftStrike", hunter("weave")),
                build("Melee", "Ability_MeleeDamage", hunter("melee")),
                build("Ranged", "Ability_Marksmanship", hunter("turret"))])]),
        ("MAGE", vec![
            spec("Arcane", "Spell_Holy_MagicalSentry", one(two(mage, "raidArcane.gear.json", "preraid.gear.json"))),
            spec("Fire", "Spell_Fire_FlameBolt", one(two(mage, "raidFire.gear.json", "preraidFire.gear.json"))),
            spec("Frost", "Spell_Frost_FrostBolt02", one(two(mage, "raidFrost.gear.json", "preraidFrost.gear.json")))]),
        ("PALADIN", vec![
            spec("Holy", "Spell_Holy_HolyBolt", healer()),
            spec("Protection", "Spell_Holy_DevotionAura", vec![
                build("Balanced", "Spell_Holy_DevotionAura", two(prot, "balanced_bis.gear.siml", "balanced_prebis.gear.siml")),
                build("Offensive", "Spell_Holy_SealOfFury", only("PreBiS", prot, "offensive_prebis.gear.siml"))]),
            spec("Retribution", "Spell_Holy_AuraOfLight", vec![
                build("Unsealed Wrath", "Ability_ThunderClap", realistic(ret, "p1_unsealed_wrath.gear.siml", "p1_realistic_unsealed_wrath.gear.siml", "default.gear.siml")),
                build("Holy Shock", "Spell_Holy_SearingLight", realistic(ret, "p1_holy_shock.gear.siml", "p1_realistic_holy_shock.gear.siml", "holy_shock.gear.siml"))])]),
        ("PRIEST", vec![
            spec("Discipline", "Spell_Holy_WordFortitude", healer()),
            spec("Holy", "Spell_Holy_GreaterHeal", healer()),
            spec("Shadow", "Spell_Shadow_ShadowWordPain", one(two("priest/dps", "defaults.siml", "gear_sets/pre_raid.gear.siml")))]),
        ("ROGUE", vec![
            spec("Assassination", "Ability_Rogue_Eviscerate", vec![
                version("Mutilate", two(rogue, "muti/muti.gear.json", "muti/muti_preraid.gear.json"))]),
            spec("Combat", "Ability_BackStab", vec![
                build("Sinister Strike", "Spell_Shadow_RitualOfSacrifice", two(rogue, "sinister/sinister_ar.gear.json", "sinister/sinister_preraid.gear.json")),
                build("Backstab", "Ability_BackStab", two(rogue, "backstab/backstab.gear.json", "backstab/backstab_preraid.gear.json"))]),
            spec("Subtlety", "Ability_Stealth", vec![
                version("Hemorrhage", two(rogue, "hemo/hemo.gear.json", "hemo/hemo_preraid.gear.json"))])]),
        ("SHAMAN", vec![
            spec("Elemental", "Spell_Nature_Lightning", one(elemental)),
            spec("Enhancement", "Spell_Nature_LightningShield", one(two("shaman/enhancement", "defaults.siml", "gear_sets/pre_raid.gear.siml"))),
            spec("Restoration", "Spell_Nature_MagicImmunity", healer())]),
        ("WARLOCK", vec![
            spec("Affliction", "Spell_Shadow_DeathCoil", vec![
                version("Wrack", two(lock, "aff_wrack.gear.json", "aff_wrack_preraid.gear.json"))]),
            spec("Demonology", "Spell_Shadow_Metamorphosis", vec![
                build("Fire Brand", "Spell_Fire_SoulBurn", two(lock, "demo_fire_brand.gear.json", "demo_fire_brand_preraid.gear.json")),
                build("Shadow Brand", "Spell_Shadow_ShadowBolt", two(lock, "demo_shadow_brand.gear.json", "demo_shadow_brand_preraid.gear.json"))]),
            spec("Destruction", "Spell_Shadow_RainOfFire", one(two(lock, "destro.gear.json", "destro_preraid.gear.json")))]),
        ("WARRIOR", vec![
            spec("Arms", "Ability_Warrior_SavageBlow", one(two(warrior, "bis_arms.gear.json", "prebis_arms.gear.json"))),
            spec("Fury", "Ability_Warrior_InnerRage", vec![
                version("Dual wield", two(warrior, "bis_fury.gear.json", "prebis_fury.gear.json"))]),
            spec("Protection", "Ability_Warrior_DefensiveStance", vec![
                build("Balanced", "Ability_Warrior_DefensiveStance", two(tank, "bis_balanced.gear.json", "prebis_balanced.gear.json")),
                build("Offensive", "Ability_Warrior_OffensiveStance", two(tank, "bis_offensive.gear.json", "prebis_offensive.gear.json"))])]),
    ]
}

type Names = HashMap<i64, String>;

fn by_id(db: &Value, key: &str) -> Result<Names> {
    list(db, key).iter().map(|v| Ok((int(v, "id")?, text(v, "name")?.to_string()))).collect()
}

/// The names of who and where items come from.
pub struct Places {
    npcs: Names,
    zones: Names,
    factions: Names,
}

impl Places {
    pub fn new(db: &Value) -> Result<Self> {
        Ok(Self { npcs: by_id(db, "npcs")?, zones: by_id(db, "zones")?, factions: by_id(db, "factions")? })
    }

    /// Adds the names it doesn't have yet. Some there have none.
    pub fn add(&mut self, db: &Value) -> Result<()> {
        for (names, key) in [(&mut self.npcs, "npcs"), (&mut self.zones, "zones"), (&mut self.factions, "factions")] {
            for v in list(db, key) {
                if let Some(name) = v["name"].as_str().filter(|n| !n.is_empty()) {
                    names.entry(int(v, "id")?).or_insert(name.into());
                }
            }
        }
        Ok(())
    }

    /// Where the Horde gets an item, and the Alliance if that's elsewhere. What only one side can get shows its source to both.
    pub fn source(&self, item: &Value) -> (String, Option<String>) {
        let all: Vec<&Value> = list(item, "sources").iter().collect();
        let side = |other: i64| {
            let own: Vec<&Value> = all.iter().filter(|s| factions::of_source(s) != Some(other)).copied().collect();
            self.describe(if own.is_empty() { &all } else { &own })
        };
        let (horde, alliance) = (side(ALLIANCE), side(HORDE));
        let other = (alliance != horde).then_some(alliance);
        (horde, other)
    }

    /// The first two of these sources, and how many more there are.
    pub fn describe(&self, sources: &[&Value]) -> String {
        let name = |names: &Names, v: &Value| v.as_i64().and_then(|i| names.get(&i)).filter(|n| !n.is_empty()).cloned();
        let own = |v: &Value| v.as_str().filter(|n| !n.is_empty()).map(String::from);
        let mut parts: Vec<String> = vec![];
        for s in sources {
            let part = if let Some(d) = s.get("drop") {
                let who = name(&self.npcs, &d["npcId"]).or(own(&d["otherName"]));
                let at = join(who.into_iter().chain(name(&self.zones, &d["zoneId"])), ", ");
                if at.is_empty() { "Drop".into() } else { at }
            } else if let Some(c) = s.get("crafted") {
                format!("Crafted: {}", c["profession"].as_i64().and_then(profession).unwrap_or("profession"))
            } else if let Some(quest) = s.get("quest") {
                format!("Quest: {}", quest["name"].as_str().unwrap_or("unknown"))
            } else if let Some(v) = s.get("soldBy") {
                let who = own(&v["npcName"]).or(name(&self.npcs, &v["npcId"]));
                let kind = if who.as_deref().is_some_and(|n| TIER_HALF.contains(&n)) { "Tier 0.5" } else { "Vendor" };
                format!("{kind}: {}", join(who.into_iter().chain(name(&self.zones, &v["zoneId"])), ", "))
            } else if let Some(r) = s.get("rep") {
                let who = name(&self.factions, &r["repFactionId"]).unwrap_or("Reputation".into());
                format!("{who} ({})", reputation(r["repLevel"].as_i64().unwrap_or(0)))
            } else if s.get("pvp").is_some() {
                "PvP reward".into()
            } else {
                continue;
            };
            if !parts.contains(&part) {
                parts.push(part);
            }
        }
        let more = if parts.len() > 2 { format!(" (+{} more)", parts.len() - 2) } else { String::new() };
        parts.truncate(2);
        parts.join("; ") + &more
    }
}

struct Builder {
    specs: PathBuf,
    names: Value,
    items: HashMap<i64, Value>,
    places: Places,
    suffixes: Names,
    /// { slot: the enchants the lists use }
    enchants: BTreeMap<i64, BTreeSet<i64>>,
    used: BTreeSet<i64>,
    files: BTreeSet<String>,
    lists: usize,
    blank: usize,
}

impl Builder {
    fn new(repo: &Path, db: &Value, names: Value) -> Result<Self> {
        Ok(Self {
            specs: repo.join("ui/specs"),
            names,
            items: list(db, "items").iter().map(|i| Ok((int(i, "id")?, i.clone()))).collect::<Result<_>>()?,
            places: Places::new(db)?,
            suffixes: by_id(db, "randomSuffixes")?,
            enchants: BTreeMap::new(),
            used: BTreeSet::new(),
            files: BTreeSet::new(),
            lists: 0,
            blank: 0,
        })
    }

    fn load(&self, path: &str) -> Result<Gear> {
        let at = self.specs.join(path);
        let mut gear = Gear::new();
        if path.ends_with(".json") {
            for ((_, slot), item) in SLOTS.iter().zip(list(&read_json(at)?, "items")) {
                if let Some(i) = id(item, "id") {
                    gear.insert(*slot, Item { id: i, suffix: id(item, "randomSuffix"), enchant: id(item, "enchant") });
                }
            }
            return Ok(gear);
        }
        let mut siml = read(at)?;
        if path.ends_with("defaults.siml") {
            siml = re(r"(?m)^gear:\n((?:[ \t]+.*\n)+)").captures(&siml).with_context(|| format!("no gear in {path}"))?[1].to_string();
        }
        for line in siml.lines() {
            let line = line.split("//").next().unwrap_or_default();
            let (item, enchant) = line.split_once('+').unwrap_or((line, ""));
            let words: Vec<&str> = item.split_whitespace().collect();
            let Some((_, slot)) = SLOTS.iter().find(|(name, _)| words.first() == Some(name)) else { continue };
            let find = |v: &Value| v.as_i64().with_context(|| format!("{path}: unknown name in {line:?}"));
            let name = words.get(1).with_context(|| format!("{path}: no item in {line:?}"))?;
            let item = Item {
                id: find(&self.names["items"][name])?,
                suffix: words.get(2).map(|s| find(&self.names["suffixes"][s])).transpose()?,
                enchant: Some(enchant.trim()).filter(|e| !e.is_empty()).map(|e| find(&self.names["enchants"][e]["effectId"])).transpose()?,
            };
            gear.insert(*slot, item);
        }
        Ok(gear)
    }

    /// The sim's page for a version of a spec: the spec's own where there is one, otherwise the class's. Cats and bears have one each.
    fn sim_page(&self, class: &str, spec: &str, version: &str) -> Result<String> {
        let spec = match (spec, version) {
            ("Feral", "Cat") => "Feral Cat",
            ("Feral", _) => "Feral Bear",
            _ => spec,
        };
        let shared = if class == "PRIEST" && spec != "Shadow" { "healer" } else { "dps" };
        let pages = [&spec.to_lowercase().replace(' ', ""), shared].map(|page| format!("{}/{page}", class.to_lowercase()));
        pages.into_iter().find(|p| self.specs.join(p).join("spec.ts").exists()).with_context(|| format!("no sim page for {class} {spec}"))
    }

    fn list(&mut self, label: &str, source: &Source, presets: &[&Preset]) -> Result<String> {
        self.lists += 1;
        let mut alts = BTreeMap::new();
        let mut presets: Vec<(&str, Vec<(i64, i64)>)> = presets.iter().map(|p| (p.name, p.items.to_vec())).collect();
        let (gear, guide) = match source {
            Source::Blank => {
                self.blank += 1;
                (Gear::new(), None)
            }
            Source::File(path) => {
                self.files.insert(path.clone());
                (self.load(path)?, None)
            }
            Source::Cheaper(path, cheap) => {
                self.files.extend([path.clone(), cheap.clone()]);
                let gear = self.load(path)?;
                alts = cheaper(&gear, &self.load(cheap)?);
                (gear, None)
            }
            Source::Realistic(path, realistic) => {
                self.files.extend([path.clone(), realistic.clone()]);
                let (gear, other) = (self.load(path)?, self.load(realistic)?);
                ensure!(other.len() >= FULL, "only {} items in {realistic}", other.len());
                alts = cheaper(&gear, &other);
                presets.insert(0, (REALISTIC, differs(&gear, &other)));
                (gear, None)
            }
            Source::Guide(guide) => {
                alts = guide.alts.clone();
                (guide.gear.clone(), Some(guide))
            }
        };
        ensure!(matches!(source, Source::Blank) || gear.len() >= FULL, "only {} items in {label}: {:?}", gear.len(), self.files.last());
        self.used.extend(gear.values().map(|i| i.id));
        let mut enchants = BTreeMap::new();
        for (&slot, item) in &gear {
            if let Some(e) = item.enchant.map(better) {
                enchants.insert(slot, e);
                self.enchants.entry(slot).or_default().insert(e);
            }
        }

        let mut lua = format!("{{ name = {}, ", q(label));
        if let Some(url) = guide.and_then(|g| g.url.as_ref()) {
            lua += &format!("url = {}, ", q(url));
        }
        lua += &format!("items = {{ {} }}", join(gear.iter().map(|(s, i)| format!("[{s}] = {}", i.id)), ", "));
        let suffixes: Vec<_> = gear.iter().filter_map(|(s, i)| Some((s, i.suffix?))).collect();
        if !enchants.is_empty() {
            lua += &format!(", enchant = {{ {} }}", join(enchants.iter().map(|(s, e)| format!("[{s}] = {e}")), ", "));
        }
        if !suffixes.is_empty() {
            let name = |i| self.suffixes.get(i).map_or("random suffix", String::as_str);
            lua += &format!(", suffix = {{ {} }}", join(suffixes.iter().map(|(s, i)| format!("[{s}] = {}", q(name(i)))), ", "));
        }
        self.used.extend(alts.values().flatten());
        if !alts.is_empty() {
            let alts = alts.iter().filter(|(_, ids)| !ids.is_empty()).map(|(s, ids)| format!("[{s}] = {{ {} }}", join(ids, ", ")));
            lua += &format!(", alts = {{ {} }}", join(alts, ", "));
        }
        let mut situational: BTreeMap<i64, Vec<i64>> = BTreeMap::new();
        for (name, items) in &presets {
            for &(slot, id) in items {
                ensure!(SLOTS.iter().any(|s| s.1 == slot), "no slot {slot} in the preset {name}");
                let has = |ids: &BTreeMap<i64, Vec<i64>>| [slot, pair(slot)].iter().any(|s| ids.get(s).is_some_and(|ids| ids.contains(&id)));
                let listed = [slot, pair(slot)].iter().any(|s| gear.get(s).is_some_and(|i| i.id == id));
                if id != 0 && !listed && !has(&alts) && !has(&situational) {
                    situational.entry(slot).or_default().push(id);
                }
            }
        }
        self.used.extend(situational.values().flatten());
        if !situational.is_empty() {
            lua += &format!(", situational = {{ {} }}", join(situational.iter().map(|(s, ids)| format!("[{s}] = {{ {} }}", join(ids, ", "))), ", "));
        }
        if !presets.is_empty() {
            let items = |items: &[(i64, i64)]| join(items.iter().map(|(s, id)| format!("[{s}] = {id}")), ", ");
            let each = presets.iter().map(|(name, i)| format!("{{ name = {}, items = {{ {} }} }}", q(name), items(i)));
            lua += &format!(", presets = {{ {} }}", join(each, ", "));
        }
        if let Some(tier) = guide.and_then(|g| g.tier.as_ref()) {
            lua += &format!(",\n        tier = {}", self.list(&format!("{label} (tier)"), tier, &[])?);
        }
        Ok(lua + " }")
    }
}

/// WowSims' phase. What it isn't sure is in Forever, such as enchants from Classic's later raids, has a higher one, "Unknown".
fn current_phase(repo: &Path) -> Result<i64> {
    let file = read(repo.join("ui/sim/constants/other.ts"))?;
    Ok(re(r"CURRENT_PHASE = Phase\.Phase(\d+)").captures(&file).context("no current phase")?[1].parse()?)
}

/// What an enchant needs, if it doesn't go on everything its slot takes. None: it never goes there.
fn goes_on(row: &Value, slot: i64) -> Option<Option<&'static str>> {
    let name = row["name"].as_str().unwrap_or_default();
    if name.contains("Fishing Line") {
        return None; // for fishing poles
    }
    match (row["enchantType"].as_i64().unwrap_or(0), slot) {
        (0, 16) if name.contains("2H Weapon") => Some(Some("2H")),
        (1, 16) => Some(Some("2H")),
        (2, 17) => Some(Some("Shield")),
        (5, 17) => Some(Some("Off-hand")),
        (0, _) => Some(None),
        _ => None,
    }
}

/// An effect always written "+7 Agility".
fn effect_text(effect: &str) -> String {
    let effect = match effect {
        "Counterweight +3% Attack Speed" => "+3% Attack Speed",
        "Weapon Chain -Immune Disarm" => "Immune to Disarm",
        _ => effect.trim_start_matches("Enchant: "),
    };
    if effect.starts_with('+') { effect.into() } else { re(r"([A-Z][A-Za-z ]*?) (\+\d+%?)").replace_all(effect, "$2 $1").into() }
}

/// Every enchant for a slot up to a phase, and the ones the lists use whatever their phase: its effect, its name, the item or
/// spell that puts it on, and what it needs. One ID can be several enchants, told apart by the type of item they go on.
fn slot_enchants(db: &Value, effects: &Value, slot: i64, phase: i64, used: &BTreeSet<i64>) -> Result<Vec<String>> {
    let kind = item_type(slot).with_context(|| format!("no type of item for slot {slot}"))?;
    // one for any weapon before one for two-handers only, then the best, then the first
    let rank = |e: &Value| (goes_on(e, slot) == Some(None), e["quality"].as_i64().unwrap_or(0));
    let mut best: BTreeMap<i64, &Value> = BTreeMap::new();
    for row in list(db, "enchants") {
        let enchant = int(row, "effectId")?;
        let fits = row["type"] == kind || list(row, "extraTypes").iter().any(|t| *t == kind);
        let out = row["phase"].as_i64().unwrap_or(1) <= phase || used.contains(&enchant);
        if fits && out && goes_on(row, slot).is_some() && best.get(&enchant).is_none_or(|b| rank(row) > rank(b)) {
            best.insert(enchant, row);
        }
    }
    if let Some(missing) = used.iter().find(|e| !best.contains_key(e)) {
        bail!("no enchant {missing} for slot {slot}");
    }
    let lua = |(enchant, row): (&i64, &&Value)| {
        let mut by = match id(row, "itemId") {
            Some(item) => format!("item = {item}"),
            None => format!("spell = {}", row["applySpellIds"][0].as_i64().with_context(|| format!("nothing puts on enchant {enchant}"))?),
        };
        if let Some(on) = goes_on(row, slot).flatten() {
            by += &format!(", on = {}", q(on));
        }
        if let Some(class) = row["classAllowlist"][0].as_i64() {
            by += &format!(", class = {}", q(class_name(class).with_context(|| format!("unknown class {class}"))?));
        }
        let effect = effect_text(text(effects, &enchant.to_string())?);
        Ok(format!("[{enchant}] = {{ {}, {}, {by} }}", q(&effect), q(text(row, "name")?)))
    };
    best.iter().map(lua).collect()
}

/// WowSims' and the game's number for a class
fn class_name(id: i64) -> Option<&'static str> {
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

/// What was checked out: its commit and date.
fn revision(repo: &Path) -> Result<String> {
    let git = Command::new("git").arg("-C").arg(repo).args(["log", "-1", "--format=%h %cs"]).output().context("can't run git")?;
    ensure!(git.status.success(), "git: {}", String::from_utf8_lossy(&git.stderr));
    Ok(String::from_utf8(git.stdout)?.trim().into())
}

/// Writes the data, and says which of WowSims' lists are new or renamed. It writes nothing if one is missing.
pub fn run(repo: &Path, out: &Path) -> Result<Vec<String>> {
    let db = read_json(repo.join("assets/database/db.json"))?;
    let names = read_json(repo.join("sim/siml/names.json"))?;
    let mut consumes = Consumables::new(repo, &db, &names)?;
    let mut b = Builder::new(repo, &db, names)?;
    let mut classes = classes();
    let mut record = Record::read(out)?;
    let news = new_lists::add(&mut classes, &b.specs, &mut record, |path| {
        let items = b.load(path)?.len();
        ensure!(items >= FULL, "only {items} items");
        Ok(())
    })?;

    // The core has the specs and their versions; each module has its own part of them, by the same names.
    let head = |more: &[&str]| -> Vec<String> {
        let top = ["-- Generated by cargo addon data from github.com/wowsims/forever (MIT, (c) wowsims team). Do not edit.", "local _, ns = ..."];
        top.iter().chain(more).map(|s| s.to_string()).collect()
    };
    let mut core = head(&[&format!("ns.DataVersion = {}", q(&revision(repo)?)), "ns.Classes = {"]);
    let mut gear = head(&["ns.Classes = {"]);
    let mut cons = head(&["ns.Classes = {"]);
    let mut placed = 0;
    for (class, specs) in &classes {
        for part in [&mut core, &mut gear, &mut cons] {
            part.push(format!("  {class} = {{"));
        }
        for spec in specs {
            let pages = spec.versions.iter().map(|v| b.sim_page(class, spec.name, v.name)).collect::<Result<Vec<_>>>()?;
            let versions = spec.versions.iter().zip(&pages).map(|(v, page)| {
                let icon = v.icon.map_or(String::new(), |i| format!(", icon = {}", q(i)));
                let sim = if *page == pages[0] { String::new() } else { format!(", sim = {}", q(page)) }; // where it isn't the spec's
                format!("{{ name = {}{icon}{sim} }}", q(v.name))
            });
            let was = if spec.was.is_empty() { String::new() } else { format!("was = {{ {} }}, ", join(spec.was.iter().map(|n| q(n)), ", ")) };
            core.push(format!(
                "    {{ name = {}, {was}icon = {}, sim = {}, versions = {{ {} }} }},",
                q(spec.name),
                q(spec.icon),
                q(&pages[0]),
                join(versions, ", ")
            ));
            gear.push(format!("    {{ name = {}, versions = {{", q(spec.name)));
            let mut picks = vec![];
            for v in &spec.versions {
                // the same consumables for all its lists; no off hand if the lists have none
                let off_hand = match &v.lists[0].1 {
                    Source::Blank => true,
                    Source::File(path) | Source::Cheaper(path, _) | Source::Realistic(path, _) => b.load(path)?.contains_key(&OFF_HAND),
                    Source::Guide(guide) => guide.gear.contains_key(&OFF_HAND),
                };
                let set = consumes.recommended(&consumables::preset(class, spec.name, v.name)?, off_hand)?;
                picks.push(format!("{{ name = {}, consumes = {set} }}", q(v.name)));
                let credit = v.credit.as_ref().map_or(String::new(), |c| format!("credit = {}, ", q(c)));
                gear.push(format!("     {{ name = {}, {credit}sets = {{", q(v.name)));
                for (label, source) in &v.lists {
                    let presets: Vec<_> = PRESETS.iter().filter(|p| p.list == [*class, spec.name, v.name, label.as_str()]).collect();
                    placed += presets.len();
                    gear.push(format!("      {},", b.list(label, source, &presets)?));
                }
                gear.push("     } },".into());
            }
            gear.push("    } },".into());
            // for all its versions, since the player's own lists aren't for one of them
            let wanted = pages.iter().map(|page| consumes.relevant(page)).collect::<Result<Vec<_>>>()?;
            let wanted: BTreeSet<_> = wanted.into_iter().flatten().collect();
            let stats = join(wanted.into_iter().map(|s| format!("[{}] = true", q(s))), ", ");
            cons.push(format!("    {{ name = {}, stats = {{ {stats} }}, versions = {{ {} }} }},", q(spec.name), picks.join(", ")));
        }
        for part in [&mut core, &mut gear, &mut cons] {
            part.push("  },".into());
        }
    }
    ensure!(placed == PRESETS.len(), "a preset is for a list that doesn't exist");
    core.push("}".into());
    cons.push("}".into());
    cons.extend(consumes.lua(profession)?);

    gear.extend(["}", "-- [Horde item] = the Alliance's version of it", "ns.FactionTwins = {"].map(String::from));
    let twins = factions::twins(&b.items)?;
    b.used.extend(
        twins.iter().filter(|(horde, alliance)| b.used.contains(horde) || b.used.contains(alliance)).flat_map(|(h, a)| [*h, *a]).collect::<Vec<_>>(),
    );
    gear.extend(factions::lua(&twins, &b.items)?);
    gear.extend(["}", "-- [itemID] = { name, quality, source, the Alliance's source if it's another }", "ns.Items = {"].map(String::from));
    let missing: Vec<_> = b.used.iter().filter(|i| !b.items.contains_key(i)).collect();
    if !missing.is_empty() {
        bail!("items missing from db.json: {missing:?}");
    }
    let mut unsourced = 0;
    for i in &b.used {
        let item = &b.items[i];
        let (name, source) = (text(item, "name")?, b.places.source(item));
        if source.0.is_empty() {
            println!("no source: {i} {name}");
            unsourced += 1;
        }
        gear.push(format!("  [{i}] = {{ {}, {}, {} }},", q(name), item["quality"].as_i64().unwrap_or(1), factions::pair(&source)));
    }
    gear.extend(["}", "-- every other item: { itemIDs, source, the Alliance's source if it's another }", "ns.Sources = {"].map(String::from));
    gear.extend(factions::sources(&b.items, |item| b.places.source(item), &b.used)?);
    gear.extend(["}", "-- Tier 0.5: [itemID] = { quest, the dungeon set's piece it takes, where that drops }", "ns.Upgrades = {"].map(String::from));
    gear.extend(upgrades::lua(&b.items, &read_json(repo.join("assets/db_inputs/allthethings_db.json"))?, &b.places)?);
    let effects = read_json(repo.join("assets/enchants/descriptions.json"))?;
    let phase = current_phase(repo)?;
    gear.extend(
        [
            "}",
            "-- [slotID] = { [enchantID] = { effect, name, item or spell that puts it on, on = what it needs, class = the only one it's for } }",
            "ns.Enchants = {",
        ]
        .map(String::from),
    );
    for (_, slot) in SLOTS {
        if item_type(slot).is_none() {
            continue;
        }
        let used = b.enchants.remove(&slot).unwrap_or_default();
        gear.push(format!("  [{slot}] = {{"));
        gear.extend(slot_enchants(&db, &effects, slot, phase, &used)?.into_iter().map(|e| format!("    {e},")));
        gear.push("  },".into());
    }
    ensure!(b.enchants.is_empty(), "enchants on slots that take none: {:?}", b.enchants);

    // Anything called a shirt or tabard; the addon asks the game which slot each really fits.
    let left = read_json(repo.join("assets/database/leftover_db.json"))?;
    let worn = re("(?i)shirt|tabard");
    let mut cosmetic = BTreeMap::new();
    for item in list(&left, "items").iter().chain(list(&db, "items")) {
        let name = text(item, "name")?;
        if worn.is_match(name) {
            cosmetic.insert(int(item, "id")?, name);
        }
    }
    gear.extend(["}", "ns.CosmeticNames = {"].map(String::from));
    gear.extend(cosmetic.iter().map(|(i, name)| format!("  [{i}] = {},", q(name))));
    gear.push("}".into());
    println!("shirt and tabard candidates {}", cosmetic.len());

    for (path, part) in [("TomzopoTools/Specs.lua", core), ("TomzopoTools_Gear/Data.lua", gear), ("TomzopoTools_Consumables/Data.lua", cons)] {
        fs::write(out.join(path), part.join("\n") + "\n").with_context(|| path.to_string())?;
    }
    record.write(out)?;
    println!(
        "sets {} gear files {} blank {} items {} without source {unsourced} faction pairs {}",
        b.lists,
        b.files.len(),
        b.blank,
        b.used.len(),
        twins.len()
    );
    Ok(news)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn enchants_by_slot() -> Result<()> {
        let row = |id: i64, name: &str, kind: i64, on: i64, phase: i64| serde_json::json!({ "effectId": id, "name": name, "type": 13, "enchantType": on, "phase": phase, "quality": kind, "applySpellIds": [id * 10] });
        let db = serde_json::json!({ "enchants": [
            row(1, "2H Weapon - Same", 3, 1, 1), row(1, "Weapon - Same", 1, 0, 1), row(2, "Shield - Block", 1, 2, 1), row(3, "Weapon - Later", 1, 0, 2),
            row(4, "2H Weapon - Big", 1, 1, 1), row(5, "Eternium Fishing Line", 1, 0, 1),
        ] });
        let effects = serde_json::json!({ "1": "Strength +5", "2": "Blocking +2%", "3": "Later", "4": "+9 Strength", "5": "Line" });
        let get = |slot, phase, used: &[i64]| slot_enchants(&db, &effects, slot, phase, &used.iter().copied().collect());
        let same = r#"[1] = { "+5 Strength", "Weapon - Same", spell = 10 }"#;
        let later = r#"[3] = { "Later", "Weapon - Later", spell = 30 }"#;
        let big = r#"[4] = { "+9 Strength", "2H Weapon - Big", spell = 40, on = "2H" }"#;
        assert_eq!(get(16, 1, &[])?, [same, big]);
        assert_eq!(get(16, 1, &[3])?, [same, later, big]);
        assert_eq!(get(17, 2, &[])?, [same, r#"[2] = { "+2% Blocking", "Shield - Block", spell = 20, on = "Shield" }"#, later]);
        assert!(get(17, 1, &[4]).is_err());
        Ok(())
    }

    #[test]
    fn sources_by_side() -> Result<()> {
        let places = Places::new(&serde_json::json!({}))?;
        let quest = |name: &str, side: i64| serde_json::json!({ "quest": { "name": name, "faction": side } });
        let source = |sources: &[Value]| places.source(&serde_json::json!({ "sources": sources }));
        assert_eq!(source(&[quest("H", HORDE), quest("A", ALLIANCE)]), ("Quest: H".into(), Some("Quest: A".into())));
        assert_eq!(source(&[quest("H", HORDE), quest("B", 0)]), ("Quest: H; Quest: B".into(), Some("Quest: B".into())));
        assert_eq!(source(&[quest("A", ALLIANCE)]), ("Quest: A".into(), None));
        assert_eq!(source(&[]), (String::new(), None));
        let sold = |name: &str, side: i64| serde_json::json!({ "soldBy": { "npcName": name, "faction": side } });
        assert_eq!(source(&[sold("Mokvar", HORDE), sold("Deliana", ALLIANCE)]), ("Tier 0.5: Mokvar".into(), Some("Tier 0.5: Deliana".into())));
        assert_eq!(source(&[sold("Someone", 0)]), ("Vendor: Someone".into(), None));
        Ok(())
    }

    #[test]
    fn cheaper_items_are_alternatives() {
        let gear = |items: &[(i64, i64)]| -> Gear { items.iter().map(|&(s, id)| (s, Item { id, suffix: None, enchant: None })).collect() };
        let main = gear(&[(1, 10), (2, 20), (11, 30), (12, 31), (16, 40)]);
        // another head, the same neck, one of the rings in the other slot and a new one, and an off hand the main list has none of
        let cheap = gear(&[(1, 11), (2, 20), (11, 31), (12, 32), (16, 40), (17, 50)]);
        assert_eq!(cheaper(&main, &cheap), BTreeMap::from([(1, vec![11]), (12, vec![32]), (17, vec![50])]));
    }

    #[test]
    fn realistic_lists_are_presets() {
        let gear = |items: &[(i64, i64)]| -> Gear { items.iter().map(|&(s, id)| (s, Item { id, suffix: None, enchant: None })).collect() };
        let main = gear(&[(1, 10), (2, 20), (11, 30), (12, 31), (13, 50), (14, 51), (16, 40), (17, 41)]);
        // another head, the same neck, one of the rings in the other slot, both trinkets the other way round, and a two-handed weapon
        let other = gear(&[(1, 11), (2, 20), (11, 31), (12, 32), (13, 51), (14, 50), (16, 42)]);
        assert_eq!(differs(&main, &other), [(1, 11), (11, 32), (16, 42), (17, 0)]);
    }

    #[test]
    fn presets_use_the_lists_items() -> Result<()> {
        let mut b = Builder::new(Path::new(""), &serde_json::json!({}), Value::Null)?;
        let gear: Gear = (1..=15).map(|s| (s, Item { id: 100 + s, suffix: None, enchant: None })).collect();
        let source = Source::Guide(Box::new(Guide { gear, alts: BTreeMap::from([(1, vec![301])]), url: None, tier: None }));
        // an alternative, the ring from the other slot, an item the list doesn't have, and an empty slot
        let boss = Preset { list: [""; 4], name: "Boss", items: &[(1, 301), (11, 112), (13, 400), (15, 0)] };
        let other = Preset { list: [""; 4], name: "Other", items: &[(14, 400)] }; // the same one, in the other slot
        let lua = b.list("BiS", &source, &[&boss, &other])?;
        let want = "alts = { [1] = { 301 } }, situational = { [13] = { 400 } }, presets = { { name = \"Boss\", \
                    items = { [1] = 301, [11] = 112, [13] = 400, [15] = 0 } }, { name = \"Other\", items = { [14] = 400 } } } }";
        assert!(lua.ends_with(want), "{lua}");
        assert!(b.used.contains(&400) && !b.used.contains(&0));
        let wrong = Preset { list: [""; 4], name: "Wrong", items: &[(4, 1)] };
        assert!(b.list("BiS", &source, &[&wrong]).is_err());
        Ok(())
    }

    /// No list in the data is from a guide now, so what they can carry is checked on a made-up one.
    #[test]
    fn guide_lists() -> Result<()> {
        let db = serde_json::json!({ "randomSuffixes": [{ "id": 7, "name": "of the Bear" }] });
        let mut b = Builder::new(Path::new(""), &db, Value::Null)?;
        let gear = |first| -> Gear { (1..=15).map(|s| (s, Item { id: first + s, suffix: None, enchant: None })).collect() };
        let tier = Source::Guide(Box::new(Guide { gear: gear(200), alts: BTreeMap::new(), url: None, tier: None }));
        let mut best = gear(100);
        best.insert(8, Item { id: 108, suffix: Some(7), enchant: Some(911) });
        let alts = BTreeMap::from([(1, vec![301, 302]), (2, vec![])]);
        let guide = Guide { gear: best, alts, url: Some("https://example.com".into()), tier: Some(tier) };
        let items = |first: i64| join((1..=15).map(|s| format!("[{s}] = {}", first + s)), ", ");
        let want = format!(
            "{{ name = \"BiS\", url = \"https://example.com\", items = {{ {} }}, enchant = {{ [8] = 8737 }}, \
             suffix = {{ [8] = \"of the Bear\" }}, alts = {{ [1] = {{ 301, 302 }} }},\n        tier = {{ name = \"BiS (tier)\", items = {{ {} }} }} }}",
            items(100),
            items(200)
        );
        assert_eq!(b.list("BiS", &Source::Guide(Box::new(guide)), &[])?, want);
        assert!(b.used.contains(&302) && b.used.contains(&215) && b.enchants[&8].contains(&8737));
        Ok(())
    }
}
