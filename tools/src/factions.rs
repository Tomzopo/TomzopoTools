//! Which side can get an item, and the other side's version of it. WowSims' data doesn't pair them, so they're told by being the
//! same but for their name.
use crate::util::{id, int, join, list, q, re, text};
use anyhow::{Context, Result};
use serde_json::Value;
use std::collections::{BTreeMap, BTreeSet, HashMap};

/// As in WowSims' data
pub const ALLIANCE: i64 = 1;
pub const HORDE: i64 = 2;

/// Pairs that can't be told from the data, Horde first: these bracers are for one class more on one side.
const PAIRS: [(i64, i64); 4] = [(16532, 18448), (18429, 18445), (18430, 18447), (18432, 18449)];

/// The side a source is for, if it's only for one.
pub fn of_source(source: &Value) -> Option<i64> {
    let from = source.as_object()?.values().next()?;
    id(from, "faction").or(id(from, "factionId")) // reputations have the second
}

fn has(item: &Value, kinds: &[&str]) -> bool {
    list(item, "sources").iter().any(|s| kinds.iter().any(|k| s.get(k).is_some()))
}

/// The side that can get an item, if it's only one. Not all PvP gear says so, but its rank or set does.
fn side(item: &Value) -> Option<i64> {
    if let Some(side) = id(item, "factionRestriction") {
        return Some(side);
    }
    let from: BTreeSet<Option<i64>> = list(item, "sources").iter().map(of_source).collect();
    if let (1, Some(Some(side))) = (from.len(), from.first()) {
        return Some(*side);
    }
    if !has(item, &["pvp"]) {
        return None;
    }
    let horde =
        re("^(Premier )?(High Warlord|Warlord|General|Champion|Legionnaire|Centurion|Blood Guard|Stone Guard|(First |Senior )?Sergeant|Scout|Grunt|\
                    Frostwolf|Outrider|Defiler|Insignia of the Horde)\\b");
    let alliance = re("^(Premier )?((Grand |Field )?Marshal|Lieutenant Commander|Knight|(Sergeant|Master) (Major|Sergeant)|Corporal|Private|\
                       Stormpike|Sentinel|Highlander|Insignia of the Alliance)\\b");
    [&item["name"], &item["setName"]]
        .into_iter()
        .filter_map(Value::as_str)
        .find_map(|name| if alliance.is_match(name) { Some(ALLIANCE) } else { horde.is_match(name).then_some(HORDE) })
}

/// { Horde item: the Alliance's version of it }
pub fn twins(items: &HashMap<i64, Value>) -> Result<BTreeMap<i64, i64>> {
    let mut left: BTreeMap<i64, (&Value, i64)> = items.iter().filter_map(|(&i, item)| Some((i, (item, side(item)?)))).collect();
    let mut twins = BTreeMap::new();
    for (horde, alliance) in PAIRS {
        if left.contains_key(&horde) && left.contains_key(&alliance) {
            twins.insert(horde, alliance);
            left.retain(|i, _| ![horde, alliance].contains(i));
        }
    }
    let part = |item: &Value, keys: &[&str]| join(keys.iter().map(|k| &item[*k]), " ");
    let kind = |item: &Value| {
        part(item, &["type", "armorType", "weaponType", "handType", "rangedWeaponType", "quality", "reqLvl", "phase", "classAllowlist"])
    };
    // First the ones with the same stats. Then PvP and reputation gear whose stats are a little off, if there's only one it can be.
    let same = |item: &Value| kind(item) + &part(item, &["scalingOptions", "weaponSpeed", "unique"]);
    let close = |item: &Value| kind(item) + &part(&item["scalingOptions"]["0"], &["ilvl"]);
    for exact in [true, false] {
        let mut groups: BTreeMap<String, [Vec<i64>; 2]> = BTreeMap::new();
        for (&i, &(item, side)) in &left {
            if exact || has(item, &["pvp", "rep"]) {
                groups.entry(if exact { same(item) } else { close(item) }).or_default()[usize::from(side == ALLIANCE)].push(i);
            }
        }
        for [horde, alliance] in groups.into_values() {
            // several alike, such as chain and mail, are in the same order on both sides
            if horde.len() == alliance.len() && (exact || horde.len() == 1) {
                left.retain(|i, _| !horde.contains(i) && !alliance.contains(i));
                twins.extend(horde.into_iter().zip(alliance));
            }
        }
    }
    Ok(twins)
}

/// The pairs as Lua, with their names to check them by.
pub fn lua(twins: &BTreeMap<i64, i64>, items: &HashMap<i64, Value>) -> Result<Vec<String>> {
    let name = |i: &i64| text(items.get(i).with_context(|| format!("no item {i}"))?, "name");
    twins.iter().map(|(horde, alliance)| Ok(format!("  [{horde}] = {alliance}, -- {}: {}", name(horde)?, name(alliance)?))).collect()
}

/// Where items come from, for the ones the lists don't use but players may add: a line for each source, with its items.
pub fn sources(items: &HashMap<i64, Value>, source: impl Fn(&Value) -> (String, Option<String>), skip: &BTreeSet<i64>) -> Result<Vec<String>> {
    let mut by_source: BTreeMap<(String, Option<String>), BTreeSet<i64>> = BTreeMap::new();
    for item in items.values() {
        let (i, from) = (int(item, "id")?, source(item));
        if !skip.contains(&i) && !from.0.is_empty() {
            by_source.entry(from).or_default().insert(i);
        }
    }
    Ok(by_source.into_iter().map(|(from, ids)| format!("  {{ {}, {} }},", q(&join(ids, " ")), pair(&from))).collect())
}

/// A source as Lua, and the Alliance's after it if it's another.
pub fn pair((source, alliance): &(String, Option<String>)) -> String {
    join([Some(source), alliance.as_ref()].into_iter().flatten().map(|s| q(s)), ", ")
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    fn item(id: i64, name: &str, kind: i64, stat: i64, source: Value) -> (i64, Value) {
        (id, json!({ "id": id, "name": name, "type": kind, "scalingOptions": { "0": { "ilvl": 60, "stats": { "0": stat } } }, "sources": [source] }))
    }

    #[test]
    fn pairs() -> Result<()> {
        let pvp = |side: i64| json!({ "pvp": { "faction": side } });
        let quest = |side: i64| json!({ "quest": { "name": "Q", "faction": side } });
        let items = HashMap::from([
            // the same stats, the side by its rank or the source
            item(1, "Warlord's Helm", 1, 5, json!({ "pvp": {} })),
            item(2, "Field Marshal's Helm", 1, 5, json!({ "pvp": {} })),
            // PvP gear a little off
            item(3, "Premier Boots", 2, 5, pvp(HORDE)),
            item(4, "Premier Treads", 2, 6, pvp(ALLIANCE)),
            // quests have to be the same
            item(5, "Ring", 3, 5, quest(HORDE)),
            item(6, "Band", 3, 6, quest(ALLIANCE)),
            item(7, "Orb", 4, 5, quest(HORDE)),
            item(8, "Globe", 4, 5, quest(ALLIANCE)),
            // for both sides, or two it could be
            item(9, "Cape", 5, 5, quest(HORDE)),
            item(10, "Cloak", 5, 5, json!({ "drop": {} })),
            item(11, "Gloves", 6, 5, pvp(HORDE)),
            item(12, "Grips", 6, 6, pvp(ALLIANCE)),
            item(13, "Mitts", 6, 7, pvp(ALLIANCE)),
        ]);
        assert_eq!(twins(&items)?, BTreeMap::from([(1, 2), (3, 4), (7, 8)]));
        Ok(())
    }
}
