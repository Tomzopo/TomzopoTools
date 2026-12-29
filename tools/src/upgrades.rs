//! The Tier 0.5 sets: each piece is a quest's reward for the same piece of the dungeon set.
use crate::{
    build_data::Places,
    util::{int, list, q, text},
};
use anyhow::{Context, Result, ensure};
use serde_json::Value;
use std::collections::{BTreeMap, BTreeSet, HashMap};

/// (Tier 0.5, the dungeon set it's made from)
const SETS: [(&str, &str); 9] = [
    ("Battlegear of Heroism", "Battlegear of Valor"),
    ("Beastmaster Armor", "Beaststalker Armor"),
    ("Darkmantle Armor", "Shadowcraft Armor"),
    ("Deathmist Raiment", "Dreadmist Raiment"),
    ("Feralheart Raiment", "Wildheart Raiment"),
    ("Sorcerer's Regalia", "Magister's Regalia"),
    ("Soulforge Armor", "Lightforge Armor"),
    ("The Five Thunders", "The Elements"),
    ("Vestments of the Virtuous", "Vestments of the Devout"),
];

/// { type of item: the quest that gives it }. AllTheThings names it for only some classes, but it's the same one for them all.
fn quests(items: &HashMap<i64, Value>, att: &Value) -> Result<BTreeMap<i64, String>> {
    let mut found: BTreeMap<i64, BTreeSet<&str>> = BTreeMap::new();
    for row in list(att, "items") {
        let Some(item) = items.get(&int(row, "id")?) else { continue };
        if SETS.iter().any(|(set, _)| item["setName"] == *set) {
            let names = list(row, "sources").iter().filter_map(|s| s["quest"]["name"].as_str());
            found.entry(int(item, "type")?).or_default().extend(names);
        }
    }
    found.retain(|_, names| !names.is_empty());
    let one = |(kind, names): (i64, BTreeSet<&str>)| {
        ensure!(names.len() == 1, "several quests for Tier 0.5 items of type {kind}: {names:?}");
        Ok((kind, names.into_iter().collect()))
    };
    found.into_iter().map(one).collect()
}

/// A line of Lua for each piece. Where the dungeon piece drops has bosses before trash.
pub fn lua(items: &HashMap<i64, Value>, att: &Value, places: &Places) -> Result<Vec<String>> {
    let quests = quests(items, att)?;
    let mut lines = BTreeMap::new();
    for (&i, item) in items {
        let Some((_, from)) = SETS.iter().find(|(set, _)| item["setName"] == *set) else { continue };
        let name = text(item, "name")?;
        let quest = quests.get(&int(item, "type")?).with_context(|| format!("no quest for {name}"))?;
        let mut pieces = items.values().filter(|p| p["setName"] == *from && p["type"] == item["type"]);
        let piece = pieces.next().with_context(|| format!("nothing in {from} for {name}"))?;
        ensure!(pieces.next().is_none(), "several pieces of {from} for {name}");
        let mut drops: Vec<&Value> = list(piece, "sources").iter().collect();
        drops.sort_by_key(|s| s["drop"]["otherName"] == "Trash");
        let drops = places.describe(&drops);
        ensure!(!drops.is_empty(), "no source for {}", piece["name"]);
        lines.insert(i, format!("  [{i}] = {{ {}, {}, {} }},", q(quest), q(text(piece, "name")?), q(&drops)));
    }
    Ok(lines.into_values().collect())
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn pieces() -> Result<()> {
        let item =
            |id: i64, name: &str, set: &str, sources: Value| (id, json!({ "id": id, "name": name, "setName": set, "type": 8, "sources": sources }));
        let items = HashMap::from([
            item(1, "Soulforge Belt", "Soulforge Armor", json!([])),
            item(2, "Feralheart Sash", "Feralheart Raiment", json!([])),
            item(3, "Lightforge Belt", "Lightforge Armor", json!([{ "drop": { "otherName": "Trash" } }])),
            item(4, "Wildheart Belt", "Wildheart Raiment", json!([{ "drop": { "otherName": "Trash" } }, { "drop": { "otherName": "Boss" } }])),
        ]);
        let att = |names: &[&str]| json!({ "items": [{ "id": 1, "sources": names.iter().map(|n| json!({ "quest": { "name": n } })).collect::<Vec<_>>() }] });
        let places = Places::new(&json!({}))?;
        let want = [r#"  [1] = { "Q", "Lightforge Belt", "Trash" },"#, r#"  [2] = { "Q", "Wildheart Belt", "Boss; Trash" },"#];
        assert_eq!(lua(&items, &att(&["Q", "Q"]), &places)?, want);
        assert!(lua(&items, &att(&["Q", "R"]), &places).is_err() && lua(&items, &att(&[]), &places).is_err());
        Ok(())
    }
}
