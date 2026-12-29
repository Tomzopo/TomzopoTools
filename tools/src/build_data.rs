//! Builds the addons' data from a checkout of github.com/wowsims/forever: the specs for the core, and a Data.lua for each module.
use crate::{
    consumables::{self, Consumables},
    factions::{self, ALLIANCE, HORDE},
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
enum Source {
    /// for the player to fill
    Blank,
    /// one of WowSims' files, in ui/specs
    File(String),
    /// Another site's. No list uses these now: see "Data sources" in CLAUDE.md. The addon can show them, so this stays.
    #[cfg_attr(not(test), allow(dead_code))]
    Guide(Box<Guide>),
}
struct Guide {
    gear: Gear,
    alts: BTreeMap<i64, Vec<i64>>,
    url: Option<String>,
    tier: Option<Source>,
    settings: Option<Settings>,
}
/// The start of a sim link and its checksum's two halves
type Settings = (String, i64, i64);

struct Version {
    name: &'static str,
    lists: Vec<(&'static str, Source)>,
    credit: Option<String>, // if not WowSims
}
struct Spec {
    name: &'static str,
    icon: &'static str,
    versions: Vec<Version>,
}

fn spec(name: &'static str, icon: &'static str, versions: Vec<Version>) -> Spec {
    Spec { name, icon, versions }
}
fn version(name: &'static str, lists: Vec<(&'static str, Source)>) -> Version {
    Version { name, lists, credit: None }
}
fn one(lists: Vec<(&'static str, Source)>) -> Vec<Version> {
    vec![version("Standard", lists)]
}
fn file(folder: &str, name: &str) -> Source {
    Source::File(format!("{folder}/{name}"))
}
fn two(folder: &str, best: &str, pre: &str) -> Vec<(&'static str, Source)> {
    vec![("BiS", file(folder, best)), ("PreBiS", file(folder, pre))]
}
fn only(label: &'static str, folder: &str, name: &str) -> Vec<(&'static str, Source)> {
    vec![(label, file(folder, name))]
}
fn healer() -> Vec<Version> {
    one(vec![("BiS", Source::Blank), ("PreBiS", Source::Blank)])
}
fn hunter(kind: &str) -> Vec<(&'static str, Source)> {
    let folder = "hunter/dps/gear_sets";
    let mut lists = two(folder, &format!("bis_{kind}.gear.siml"), &format!("prebis_{kind}.gear.siml"));
    lists.push(("PreBiS (Cheap)", file(folder, &format!("prebis_{kind}_cheap.gear.siml"))));
    lists
}

#[rustfmt::skip]
fn classes() -> Vec<(&'static str, Vec<Spec>)> {
    let (cat, bear) = ("druid/feralcat/gear_sets", "druid/feralbear/gear_sets");
    let (mage, rogue, lock) = ("mage/dps/gear_sets", "rogue/dps/gear_sets", "warlock/dps/gear_sets");
    let (ret, prot) = ("paladin/retribution/gear_sets", "paladin/protection/gear_sets");
    let (warrior, tank) = ("warrior/dps/gear_sets", "warrior/protection/gear_sets");
    let mut elemental = two("shaman/elemental", "defaults.siml", "gear_sets/pre_raid.gear.siml");
    elemental.push(("PreBiS (Budget)", file("shaman/elemental", "gear_sets/pre_raid_budget.gear.siml")));
    vec![
        ("DRUID", vec![
            spec("Balance", "Spell_Nature_StarFall", one(two("druid/balance", "defaults.siml", "gear_sets/pre_raid.gear.siml"))),
            spec("Feral Cat", "Ability_Druid_CatForm", vec![
                version("Cat", only("Default", cat, "cat.gear.siml")),
                version("Hybrid", only("Default", cat, "hybrid.gear.siml"))]),
            spec("Feral Bear", "Ability_Racial_BearForm", vec![
                version("Bear", only("Default", bear, "bear.gear.siml")),
                version("Hybrid", only("Default", bear, "hybrid.gear.siml"))]),
            spec("Restoration", "Spell_Nature_HealingTouch", healer())]),
        ("HUNTER", vec![
            spec("Beast Mastery", "Ability_Druid_FerociousBite", one(hunter("turret"))),
            spec("Marksmanship", "Ability_Marksmanship", one(hunter("turret"))),
            spec("Survival", "Ability_Hunter_SwiftStrike", vec![
                version("Melee weave", hunter("weave")),
                version("Melee", hunter("melee")),
                version("Ranged", hunter("turret"))])]),
        ("MAGE", vec![
            spec("Arcane", "Spell_Holy_MagicalSentry", one(two(mage, "raidArcane.gear.json", "preraid.gear.json"))),
            spec("Fire", "Spell_Fire_FlameBolt", one(two(mage, "raidFire.gear.json", "preraidFire.gear.json"))),
            spec("Frost", "Spell_Frost_FrostBolt02", one(two(mage, "raidFrost.gear.json", "preraidFrost.gear.json")))]),
        ("PALADIN", vec![
            spec("Holy", "Spell_Holy_HolyBolt", healer()),
            spec("Protection", "Spell_Holy_DevotionAura", vec![
                version("Balanced", only("BiS", prot, "balanced_bis.gear.siml")),
                version("Offensive", only("BiS", prot, "offensive_bis.gear.siml"))]),
            spec("Retribution", "Spell_Holy_AuraOfLight", vec![
                version("Unsealed Wrath", two(ret, "p1_unsealed_wrath.gear.siml", "default.gear.siml")),
                version("Holy Shock", two(ret, "p1_holy_shock.gear.siml", "holy_shock.gear.siml"))])]),
        ("PRIEST", vec![
            spec("Discipline", "Spell_Holy_WordFortitude", healer()),
            spec("Holy", "Spell_Holy_GreaterHeal", healer()),
            spec("Shadow", "Spell_Shadow_ShadowWordPain", one(two("priest/dps", "defaults.siml", "gear_sets/pre_raid.gear.siml")))]),
        ("ROGUE", vec![
            spec("Assassination", "Ability_Rogue_Eviscerate", vec![
                version("Mutilate", two(rogue, "muti/muti.gear.json", "muti/muti_preraid.gear.json"))]),
            spec("Combat", "Ability_BackStab", vec![
                version("Sinister Strike", two(rogue, "sinister/sinister_ar.gear.json", "sinister/sinister_preraid.gear.json")),
                version("Backstab", two(rogue, "backstab/backstab.gear.json", "backstab/backstab_preraid.gear.json"))]),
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
                version("Fire Brand", two(lock, "demo_fire_brand.gear.json", "demo_fire_brand_preraid.gear.json")),
                version("Shadow Brand", two(lock, "demo_shadow_brand.gear.json", "demo_shadow_brand_preraid.gear.json"))]),
            spec("Destruction", "Spell_Shadow_RainOfFire", one(two(lock, "destro.gear.json", "destro_preraid.gear.json")))]),
        ("WARRIOR", vec![
            spec("Arms", "Ability_Warrior_SavageBlow", one(two(warrior, "bis_arms.gear.json", "prebis_arms.gear.json"))),
            spec("Fury", "Ability_Warrior_InnerRage", vec![
                version("Dual wield", two(warrior, "bis_fury.gear.json", "prebis_fury.gear.json")),
                version("Two-handed", two(warrior, "bis_fury_2h.gear.json", "prebis_fury_2h.gear.json"))]),
            spec("Protection", "Ability_Warrior_DefensiveStance", vec![
                version("Balanced", two(tank, "bis_balanced.gear.json", "prebis_balanced.gear.json")),
                version("Offensive", two(tank, "bis_offensive.gear.json", "prebis_offensive.gear.json"))])]),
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
    /// sim settings, shared by the lists that use the same ones
    settings: Vec<Settings>,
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
            settings: vec![],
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

    /// The sim's page for a spec: its own where there is one, otherwise the class's.
    fn sim_page(&self, class: &str, spec: &str) -> Result<String> {
        let shared = if class == "PRIEST" && spec != "Shadow" { "healer" } else { "dps" };
        let pages = [&spec.to_lowercase().replace(' ', ""), shared].map(|page| format!("{}/{page}", class.to_lowercase()));
        pages.into_iter().find(|p| self.specs.join(p).join("spec.ts").exists()).with_context(|| format!("no sim page for {class} {spec}"))
    }

    fn list(&mut self, label: &str, source: &Source) -> Result<String> {
        self.lists += 1;
        let (gear, guide) = match source {
            Source::Blank => {
                self.blank += 1;
                (Gear::new(), None)
            }
            Source::File(path) => {
                self.files.insert(path.clone());
                (self.load(path)?, None)
            }
            Source::Guide(guide) => (guide.gear.clone(), Some(guide)),
        };
        ensure!(matches!(source, Source::Blank) || gear.len() >= 15, "only {} items in {label}: {:?}", gear.len(), self.files.last());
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
        if let Some(settings) = guide.and_then(|g| g.settings.as_ref()) {
            let at = self.settings.iter().position(|s| s == settings).unwrap_or_else(|| {
                self.settings.push(settings.clone());
                self.settings.len() - 1
            });
            lua += &format!("settings = {}, ", at + 1);
        }
        lua += &format!("items = {{ {} }}", join(gear.iter().map(|(s, i)| format!("[{s}] = {}", i.id)), ", "));
        let suffixes: Vec<_> = gear.iter().filter_map(|(s, i)| Some((s, i.suffix?))).collect();
        if !suffixes.is_empty() {
            lua += &format!(", suffixID = {{ {} }}", join(suffixes.iter().map(|(s, i)| format!("[{s}] = {i}")), ", "));
        }
        if !enchants.is_empty() {
            lua += &format!(", enchant = {{ {} }}", join(enchants.iter().map(|(s, e)| format!("[{s}] = {e}")), ", "));
        }
        if !suffixes.is_empty() {
            let name = |i| self.suffixes.get(i).map_or("random suffix", String::as_str);
            lua += &format!(", suffix = {{ {} }}", join(suffixes.iter().map(|(s, i)| format!("[{s}] = {}", q(name(i)))), ", "));
        }
        if let Some(guide) = guide {
            self.used.extend(guide.alts.values().flatten());
            if !guide.alts.is_empty() {
                let alts = guide.alts.iter().filter(|(_, ids)| !ids.is_empty()).map(|(s, ids)| format!("[{s}] = {{ {} }}", join(ids, ", ")));
                lua += &format!(", alts = {{ {} }}", join(alts, ", "));
            }
            if let Some(tier) = &guide.tier {
                lua += &format!(",\n        tier = {}", self.list(&format!("{label} (tier)"), tier)?);
            }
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

pub fn run(repo: &Path, out: &Path) -> Result<()> {
    let db = read_json(repo.join("assets/database/db.json"))?;
    let names = read_json(repo.join("sim/siml/names.json"))?;
    let mut consumes = Consumables::new(repo, &db, &names)?;
    let mut b = Builder::new(repo, &db, names)?;
    let classes = classes();

    // The core has the specs and their versions; each module has its own part of them, by the same names.
    let head = |more: &[&str]| -> Vec<String> {
        let top = ["-- Generated by ./addon.sh data from github.com/wowsims/forever (MIT, (c) wowsims team). Do not edit.", "local _, ns = ..."];
        top.iter().chain(more).map(|s| s.to_string()).collect()
    };
    let mut core = head(&[&format!("ns.DataVersion = {}", q(&revision(repo)?)), "ns.Classes = {"]);
    let mut gear = head(&["ns.Classes = {"]);
    let mut cons = head(&["ns.Classes = {"]);
    for (class, specs) in &classes {
        for part in [&mut core, &mut gear, &mut cons] {
            part.push(format!("  {class} = {{"));
        }
        for spec in specs {
            let page = b.sim_page(class, spec.name)?;
            let versions = join(spec.versions.iter().map(|v| format!("{{ name = {} }}", q(v.name))), ", ");
            core.push(format!("    {{ name = {}, icon = {}, sim = {}, versions = {{ {versions} }} }},", q(spec.name), q(spec.icon), q(&page)));
            gear.push(format!("    {{ name = {}, versions = {{", q(spec.name)));
            let mut picks = vec![];
            for v in &spec.versions {
                // the same consumables for all its lists; no off hand if the lists have none
                let off_hand = match &v.lists[0].1 {
                    Source::Blank => true,
                    Source::File(path) => b.load(path)?.contains_key(&OFF_HAND),
                    Source::Guide(guide) => guide.gear.contains_key(&OFF_HAND),
                };
                let set = consumes.recommended(&consumables::preset(class, spec.name, v.name)?, off_hand)?;
                picks.push(format!("{{ name = {}, consumes = {set} }}", q(v.name)));
                let credit = v.credit.as_ref().map_or(String::new(), |c| format!("credit = {}, ", q(c)));
                gear.push(format!("     {{ name = {}, {credit}sets = {{", q(v.name)));
                for (label, source) in &v.lists {
                    gear.push(format!("      {},", b.list(label, source)?));
                }
                gear.push("     } },".into());
            }
            gear.push("    } },".into());
            let stats = join(consumes.relevant(&page)?.into_iter().map(|s| format!("[{}] = true", q(s))), ", ");
            cons.push(format!("    {{ name = {}, stats = {{ {stats} }}, versions = {{ {} }} }},", q(spec.name), picks.join(", ")));
        }
        for part in [&mut core, &mut gear, &mut cons] {
            part.push("  },".into());
        }
    }
    core.push("}".into());
    cons.push("}".into());
    cons.extend(consumes.lua(profession)?);

    gear.extend(["}", "-- [Horde item] = the Alliance's version of it", "ns.FactionTwins = {"].map(String::from));
    let twins = factions::twins(&b.items)?;
    b.used.extend(
        twins.iter().filter(|(horde, alliance)| b.used.contains(horde) || b.used.contains(alliance)).flat_map(|(h, a)| [*h, *a]).collect::<Vec<_>>(),
    );
    gear.extend(factions::lua(&twins, &b.items)?);
    gear.extend(["}", "-- { start of a sim link, its checksum }: see TomzopoTools_Export/Export.lua", "ns.SimSettings = {"].map(String::from));
    gear.extend(b.settings.iter().map(|(start, low, high)| format!("  {{ {}, {low}, {high} }},", q(start))));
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

    // The sim writes talents as a digit each, in the order of its own trees. definitionId is the game's ID for a talent.
    let mut talents = head(&["-- class = { its three trees, each the game's IDs of its talents in the sim's order }", "ns.Talents = {"]);
    for (class, _) in &classes {
        let trees = read_json(repo.join(format!("ui/sim/talents/trees/{}.json", class.to_lowercase())))?;
        let trees = trees.as_array().filter(|t| t.len() == 3).with_context(|| format!("{class} hasn't three talent trees"))?;
        talents.push(format!("  {class} = {{"));
        for tree in trees {
            let mut ids = vec![];
            for t in list(tree, "talents") {
                ensure!(int(t, "maxPoints")? < 10, "more than a digit of points in {class}: {t}");
                ids.push(int(t, "definitionId")?);
            }
            talents.push(format!("    {{ {} }}, -- {}", join(ids, ", "), text(tree, "name")?));
        }
        talents.push("  },".into());
    }
    talents.push("}".into());

    for (path, part) in [
        ("TomzopoTools/Specs.lua", core),
        ("TomzopoTools_Gear/Data.lua", gear),
        ("TomzopoTools_Export/Data.lua", talents),
        ("TomzopoTools_Consumables/Data.lua", cons),
    ] {
        fs::write(out.join(path), part.join("\n") + "\n").with_context(|| path.to_string())?;
    }
    println!(
        "sets {} gear files {} blank {} items {} without source {unsourced} faction pairs {}",
        b.lists,
        b.files.len(),
        b.blank,
        b.used.len(),
        twins.len()
    );
    Ok(())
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

    /// No list in the data is from a guide now, so what they can carry is checked on a made-up one.
    #[test]
    fn guide_lists() -> Result<()> {
        let db = serde_json::json!({ "randomSuffixes": [{ "id": 7, "name": "of the Bear" }] });
        let mut b = Builder::new(Path::new(""), &db, Value::Null)?;
        let gear = |first| -> Gear { (1..=15).map(|s| (s, Item { id: first + s, suffix: None, enchant: None })).collect() };
        let settings = Some(("abc".to_string(), 1, 2));
        let tier = Source::Guide(Box::new(Guide { gear: gear(200), alts: BTreeMap::new(), url: None, tier: None, settings: settings.clone() }));
        let mut best = gear(100);
        best.insert(8, Item { id: 108, suffix: Some(7), enchant: Some(911) });
        let alts = BTreeMap::from([(1, vec![301, 302]), (2, vec![])]);
        let guide = Guide { gear: best, alts, url: Some("https://example.com".into()), tier: Some(tier), settings };
        let items = |first: i64| join((1..=15).map(|s| format!("[{s}] = {}", first + s)), ", ");
        let want = format!(
            "{{ name = \"BiS\", url = \"https://example.com\", settings = 1, items = {{ {} }}, suffixID = {{ [8] = 7 }}, enchant = {{ [8] = 8737 }}, \
             suffix = {{ [8] = \"of the Bear\" }}, alts = {{ [1] = {{ 301, 302 }} }},\n        tier = {{ name = \"BiS (tier)\", settings = 1, items = {{ {} }} }} }}",
            items(100),
            items(200)
        );
        assert_eq!(b.list("BiS", &Source::Guide(Box::new(guide)))?, want);
        assert!(b.settings.len() == 1 && b.used.contains(&302) && b.used.contains(&215) && b.enchants[&8].contains(&8737));
        Ok(())
    }
}
