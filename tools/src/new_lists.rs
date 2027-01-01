//! Lists WowSims has added since `classes` in build_data.rs was written. Its pages show each list in a group, one for each build, so a
//! new one goes wherever we have another of its group. One that can't be placed is said at the end of `cargo addon data`, to add by hand.
use crate::{
    build_data::{Source, Spec, Version},
    util::{re, read, read_json},
};
use anyhow::{Context, Result, bail};
use serde_json::{Map, Value};
use std::{
    collections::{BTreeMap, BTreeSet},
    fs,
    path::Path,
};

/// A list on one of WowSims' pages.
#[derive(Debug, PartialEq)]
struct Found {
    /// its file, in ui/specs
    path: String,
    /// What it's called there. None if we can't read how the page uses the file.
    name: Option<String>,
    group: Option<String>,
}

impl Found {
    /// What WowSims calls it, with its group.
    fn title(&self) -> String {
        let name = self.name.as_deref().unwrap_or("no name");
        self.group.as_ref().map_or(name.into(), |group| format!("{group}: {name}"))
    }
}

/// The lists a page's presets.ts shows. What's commented out, only for developers or a weapon swap isn't one.
fn on_page(page: &str, presets: &str) -> Vec<Found> {
    let code = re(r"(?m)^\s*//.*$").replace_all(presets, "");
    let calls: Vec<_> = re(r"=>?\s*(?:\w+\.)?(\w*[gG]ear)\(([^;]*)").captures_iter(&code).map(|c| (c[1].to_string(), c[2].to_string())).collect();
    let mut found = vec![];
    for import in re(r#"import (\w+) from ['"]\./(gear_sets/[^'"]+|defaults\.siml)['"]"#).captures_iter(&code) {
        let path = format!("{page}/{}", &import[2]);
        let used = re(&format!(r"\b{}\b", &import[1]));
        let Some((call, args)) = calls.iter().find(|(_, args)| used.is_match(args)) else {
            if &import[2] != "defaults.siml" {
                found.push(Found { path, name: None, group: None }); // most of the defaults aren't for a list
            }
            continue;
        };
        if call.contains("Swap") || re(r"devOnly:\s*true").is_match(args) {
            continue;
        }
        let first = |pattern: &str, text: &str| re(pattern).captures(text).map(|c| c[1].to_string());
        // The group is in the options there, or in ones with a name of their own, or comes second in a page's own short way of writing it.
        let group = first(r#"group:\s*['"]([^'"]+)"#, args)
            .or_else(|| first(r#"^\s*['"][^'"]+['"],\s*['"]([^'"]+)"#, args))
            .or_else(|| first(&format!(r#"const {}\b[^;]*?group:\s*['"]([^'"]+)"#, first(r"\b([A-Z][A-Z0-9_]+)\s*,?\s*\)", args)?), &code));
        found.push(Found { path, name: first(r#"^\s*['"]([^'"]+)"#, args), group });
    }
    found
}

/// Our name for a list: BiS and PreBiS as in the rest of the data, and no brackets, which are for the reputation variants.
fn label(name: &str) -> String {
    let name = name.replace(['(', ')'], "");
    if let Some(pre) = re(r"(?i)^pre-?(?:raid|bis)(?: bis)?\b").find(&name) {
        return format!("PreBiS{}", &name[pre.end()..]);
    }
    let name = re(r"(?i)^(?:p1|phase 1|raid)\b").replace(&name, "Tier 1").into_owned();
    if ["BiS", "Tier 1", "Tier 1 BiS"].contains(&name.as_str()) { "BiS".into() } else { name }
}

fn files(source: &Source) -> Vec<&String> {
    match source {
        Source::File(path) => vec![path],
        Source::Cheaper(path, other) | Source::Realistic(path, other) => vec![path, other],
        Source::Blank | Source::Guide(_) => vec![],
    }
}

/// What the last refresh had, committed in `RECORD`. Players' saved data uses our names for the lists, so one keeps its name and place for as long
/// as its file is there, whatever WowSims calls it.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Record {
    /// The lists added by themselves, in order: class/spec/version/name, as in `ns.SetKey`, and the file.
    added: Vec<(String, String)>,
    /// What WowSims calls each file we use, to notice when that changes.
    names: BTreeMap<String, String>,
}
const RECORD: &str = "tools/wowsims_lists.json";

impl Record {
    pub fn read(repo: &Path) -> Result<Self> {
        let path = repo.join(RECORD);
        if !path.exists() {
            return Ok(Self::default());
        }
        let json = read_json(path)?;
        let pairs = |key: &str| -> Result<Vec<(String, String)>> {
            let all = json[key].as_object().with_context(|| format!("no {key} in {RECORD}"))?;
            all.iter().map(|(k, v)| Ok((k.clone(), v.as_str().with_context(|| format!("{k} in {RECORD} isn't text"))?.into()))).collect()
        };
        Ok(Self { added: pairs("added")?, names: pairs("names")?.into_iter().collect() })
    }

    pub fn write(&self, repo: &Path) -> Result<()> {
        let added: Map<String, Value> = self.added.iter().map(|(k, v)| (k.clone(), v.as_str().into())).collect();
        let json = serde_json::json!({ "added": added, "names": self.names });
        fs::write(repo.join(RECORD), serde_json::to_string_pretty(&json)? + "\n").context(RECORD)
    }
}

/// Every list on WowSims' pages.
fn on_pages(specs: &Path) -> Result<Vec<Found>> {
    let mut pages = vec![];
    for class in fs::read_dir(specs).with_context(|| specs.display().to_string())? {
        let class = class?;
        if class.file_type()?.is_dir() {
            for page in fs::read_dir(class.path())? {
                let page = page?;
                if page.path().join("presets.ts").exists() {
                    pages.push(format!("{}/{}", class.file_name().to_string_lossy(), page.file_name().to_string_lossy()));
                }
            }
        }
    }
    pages.sort(); // folders come in any order
    let mut found = vec![];
    for page in pages {
        found.extend(on_page(&page, &read(specs.join(&page).join("presets.ts"))?));
    }
    Ok(found)
}

/// Puts the lists that aren't in `classes` in their places, and says what changed at WowSims. It fails, before anything is written, if a list
/// we had is gone. `check` is whether a file is a full list.
pub fn add(classes: &mut [(&'static str, Vec<Spec>)], specs: &Path, record: &mut Record, check: impl Fn(&str) -> Result<()>) -> Result<Vec<String>> {
    update(classes, &on_pages(specs)?, record, |path| specs.join(path).exists(), check)
}

fn update(
    classes: &mut [(&'static str, Vec<Spec>)],
    found: &[Found],
    record: &mut Record,
    exists: impl Fn(&str) -> bool,
    check: impl Fn(&str) -> Result<()>,
) -> Result<Vec<String>> {
    let by_hand = used(classes);
    let mut gone: Vec<String> = by_hand.iter().filter(|f| !exists(f)).map(|f| format!("{f}, in classes in build_data.rs")).collect();
    // The ones added before, by what's recorded and not by what WowSims calls them now. One that's been put in `classes` since is there already.
    for (key, path) in record.added.iter().filter(|(_, path)| !by_hand.contains(path)) {
        let version = find(classes, key);
        if version.as_ref().is_some_and(|(v, name)| v.lists.iter().any(|l| l.0 == *name)) {
            continue;
        }
        match version {
            _ if !exists(path) => gone.push(format!("{path}, {key} in {RECORD}")),
            None => gone.push(format!("the place for {key} in {RECORD}")),
            Some((version, name)) => {
                check(path).with_context(|| format!("{key} ({path})"))?;
                insert(version, name, path);
            }
        }
    }
    let here = used(classes);
    if !gone.is_empty() {
        let new: Vec<_> = found.iter().filter(|f| !here.contains(&f.path)).map(|f| format!("  {} ({})", f.path, f.title())).collect();
        bail!(
            "Lists have gone missing, so nothing was changed:\n  {}\nNew on WowSims, in case one was moved:\n  {}\n\
             Give a moved list its new file and keep our name for it. Take a list out only if it's really gone: what players saved for it goes too.",
            gone.join("\n  "),
            if new.is_empty() { "none".into() } else { new.join("\n").trim_start().to_string() }
        );
    }
    record.added.retain(|(_, path)| !by_hand.contains(path)); // it's in `classes` now

    let mut said = vec![];
    for path in &here {
        let now = found.iter().find(|f| f.path == *path).map(Found::title);
        match (record.names.get(path), &now) {
            (Some(was), Some(now)) if was != now => said.push(format!("Renamed on WowSims, but not here: {was} is now {now} ({path})")),
            (Some(was), None) if was != OFF_PAGE => said.push(format!("No longer shown on WowSims, but still here: {was} ({path})")),
            _ => {}
        }
    }
    said.extend(place(classes, found, &mut record.added, check));
    let title = |path: &String| found.iter().find(|f| f.path == *path).map_or(OFF_PAGE.into(), Found::title);
    record.names = used(classes).into_iter().map(|path| (path.clone(), title(&path))).collect();
    Ok(said)
}

/// Recorded in place of a name for a file WowSims has but doesn't show, so that it's only said once.
const OFF_PAGE: &str = "not shown";

fn used(classes: &[(&'static str, Vec<Spec>)]) -> BTreeSet<String> {
    classes.iter().flat_map(|c| &c.1).flat_map(|s| &s.versions).flat_map(|v| &v.lists).flat_map(|l| files(&l.1)).cloned().collect()
}

/// The version a recorded list is for, and the list's name.
fn find<'a, 'k>(classes: &'a mut [(&'static str, Vec<Spec>)], key: &'k str) -> Option<(&'a mut Version, &'k str)> {
    let [class, spec, version, name] = key.splitn(4, '/').collect::<Vec<_>>().try_into().ok()?;
    let specs = &mut classes.iter_mut().find(|c| c.0 == class)?.1;
    Some((specs.iter_mut().find(|s| s.name == spec)?.versions.iter_mut().find(|v| v.name == version)?, name))
}

/// BiS first and Pre-Raid last, with the others between.
fn insert(version: &mut Version, label: &str, path: &str) {
    let before = if label == "BiS" { Some(0) } else { version.lists.iter().position(|l| l.0.starts_with("PreBiS")) };
    let before = before.filter(|_| !label.starts_with("PreBiS")).unwrap_or(version.lists.len());
    version.lists.insert(before, (label.into(), Source::File(path.into())));
}

fn place(
    classes: &mut [(&'static str, Vec<Spec>)],
    found: &[Found],
    added: &mut Vec<(String, String)>,
    check: impl Fn(&str) -> Result<()>,
) -> Vec<String> {
    let used = used(classes);
    let mut said = vec![];
    for new in found.iter().filter(|f| !used.contains(&f.path)) {
        let page = |f: &Found| f.path.split('/').take(2).collect::<Vec<_>>().join("/");
        let mut by_hand = |why: &str| said.push(format!("New list NOT added, {why}: {} ({})", new.title(), new.path));
        let Some(name) = &new.name else {
            by_hand("can't tell what it is");
            continue;
        };
        if re(r"(?i)\b(?:cheap|budget)\b").is_match(name) {
            by_hand("a cheaper list goes in another's alternatives"); // Source::Cheaper
            continue;
        }
        if re(r"(?i)\brealistic\b").is_match(name) {
            by_hand("a realistic list goes in another's presets"); // Source::Realistic
            continue;
        }
        if let Err(e) = check(&new.path) {
            by_hand(&format!("{e:#}"));
            continue;
        }
        let group: Vec<&String> = found.iter().filter(|f| page(f) == page(new) && f.group == new.group).map(|f| &f.path).collect();
        let mut places = vec![];
        let mut unclear = false;
        for (c, (_, specs)) in classes.iter().enumerate() {
            for (s, spec) in specs.iter().enumerate() {
                let has = |v: usize| spec.versions[v].lists.iter().any(|l| files(&l.1).iter().any(|f| group.contains(f) && used.contains(*f)));
                let versions: Vec<_> = (0..spec.versions.len()).filter(|&v| has(v)).collect();
                unclear |= versions.len() > 1;
                places.extend(versions.into_iter().map(|v| (c, s, v)));
            }
        }
        if unclear || places.is_empty() {
            by_hand(if unclear { "it could be for several builds" } else { "we have no list of its group" });
            continue;
        }
        let label = label(name);
        for (c, s, v) in places {
            let (class, specs) = &mut classes[c];
            let spec = &mut specs[s];
            let version = &mut spec.versions[v];
            let key = format!("{class}/{}/{}/{label}", spec.name, version.name);
            if version.lists.iter().any(|l| l.0 == label) {
                said.push(format!("New list NOT added, there's one by that name: {key} ({})", new.path));
                continue;
            }
            insert(version, &label, &new.path);
            said.push(format!("New list added: {key} ({})", new.path));
            added.push((key, new.path.clone()));
        }
    }
    said
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::build_data::{file, spec, version};

    const PRESETS: &str = "
import DefaultsJson from './defaults.siml';
import Old from './gear_sets/old.gear.siml';
import Real from './gear_sets/real.gear.siml';
import Dev from './gear_sets/dev.gear.siml';
import Swap from './gear_sets/swap.gear.siml';
import Lost from './gear_sets/lost.gear.siml';
import Short from './gear_sets/short.gear.json';
import Named from './gear_sets/named.gear.json';
// import Gone from './gear_sets/gone.gear.siml';
const FURY_OPTIONS = {
	group: 'Fury',
	onLoad: () => {},
};
const gear = (name: string, group: string, json: unknown) => PresetUtils.makePresetGear(name, json, { group });
export const A = PresetUtils.makePresetGear('Phase 1 BiS', DefaultsJson.player.equipment);
export const B = PresetUtils.makePresetGear('Pre-BiS', Old, { group: 'One' });
export const C = PresetUtils.makePresetGear('P1 Solid', Real, {
	group: 'One',
	tooltip: 'Gear; nothing above 72.',
});
export const D = PresetUtils.makePresetGear('Default', Dev, { devOnly: true });
export const E = PresetUtils.makePresetItemSwapGear('Swap', Swap);
export const F = gear('P1', 'Demo (Fire)', Short);
export const G = PresetUtils.makePresetGear('BiS', Named, FURY_OPTIONS);
// export const H = PresetUtils.makePresetGear('BiS', Gone);
export const I = build('One', Lost);
";

    fn found(path: &str, name: Option<&str>, group: Option<&str>) -> Found {
        Found { path: format!("a/b/{path}"), name: name.map(Into::into), group: group.map(Into::into) }
    }

    #[test]
    fn reads_a_page() {
        let want = [
            found("defaults.siml", Some("Phase 1 BiS"), None),
            found("gear_sets/old.gear.siml", Some("Pre-BiS"), Some("One")),
            found("gear_sets/real.gear.siml", Some("P1 Solid"), Some("One")),
            found("gear_sets/lost.gear.siml", None, None),
            found("gear_sets/short.gear.json", Some("P1"), Some("Demo (Fire)")),
            found("gear_sets/named.gear.json", Some("BiS"), Some("Fury")),
        ];
        assert_eq!(on_page("a/b", PRESETS), want);
    }

    #[test]
    fn names() {
        let names = [
            ("P1 Solid", "Tier 1 Solid"),
            ("P1", "BiS"),
            ("Raid", "BiS"),
            ("Phase 1 BiS", "BiS"),
            ("Pre-Raid BiS", "PreBiS"),
            ("Preraid", "PreBiS"),
            ("Pre-BiS (Tanky)", "PreBiS Tanky"),
            ("Venom BiS", "Venom BiS"),
            ("P2 BiS", "P2 BiS"),
        ];
        for (theirs, ours) in names {
            assert_eq!(label(theirs), ours);
        }
    }

    #[test]
    fn places_new_lists() {
        let lists = |names: &[(&str, &str)]| names.iter().map(|(label, name)| (label.to_string(), file("a/b", name))).collect::<Vec<_>>();
        let one = |name, lists| -> Version { version(name, lists) };
        let mut classes = vec![(
            "HUNTER",
            vec![
                spec("First", "", vec![one("Standard", lists(&[("BiS", "best"), ("PreBiS", "pre")]))]),
                spec(
                    "Second",
                    "",
                    vec![
                        one("Ranged", lists(&[("PreBiS", "pre")])),
                        one("Bear", lists(&[("Default", "bear")])),
                        one("Cat", lists(&[("Default", "cat")])),
                    ],
                ),
            ],
        )];
        let page = [
            found("best", Some("BiS"), Some("Turret")),
            found("pre", Some("Pre-BiS"), Some("Turret")),
            found("real", Some("P1 Solid"), Some("Turret")),
            found("best2", Some("P1"), Some("Turret")),
            found("cheap", Some("Pre-BiS (Cheap)"), Some("Turret")),
            found("realistic", Some("P1 Realistic"), Some("Turret")),
            found("short", Some("Short"), Some("Turret")),
            found("bear", Some("Bear"), None),
            found("cat", Some("Cat"), None),
            found("other", Some("Other"), None),
            found("build", Some("BiS"), Some("New build")),
            found("lost", None, None),
        ];
        let check = |path: &str| if path.ends_with("short") { bail!("only 3 items") } else { Ok(()) };
        let mut added = vec![];
        let said = place(&mut classes, &page, &mut added, check);
        let want = [
            "New list added: HUNTER/First/Standard/Tier 1 Solid (a/b/real)",
            "New list added: HUNTER/Second/Ranged/Tier 1 Solid (a/b/real)",
            "New list NOT added, there's one by that name: HUNTER/First/Standard/BiS (a/b/best2)",
            "New list added: HUNTER/Second/Ranged/BiS (a/b/best2)",
            "New list NOT added, a cheaper list goes in another's alternatives: Turret: Pre-BiS (Cheap) (a/b/cheap)",
            "New list NOT added, a realistic list goes in another's presets: Turret: P1 Realistic (a/b/realistic)",
            "New list NOT added, only 3 items: Turret: Short (a/b/short)",
            "New list NOT added, it could be for several builds: Other (a/b/other)",
            "New list NOT added, we have no list of its group: New build: BiS (a/b/build)",
            "New list NOT added, can't tell what it is: no name (a/b/lost)",
        ];
        assert_eq!(said, want);
        for spec in &classes[0].1 {
            let labels: Vec<_> = spec.versions[0].lists.iter().map(|l| l.0.as_str()).collect();
            assert_eq!(labels, ["BiS", "Tier 1 Solid", "PreBiS"]);
        }
        assert_eq!(added[0], ("HUNTER/First/Standard/Tier 1 Solid".into(), "a/b/real".into()));
    }

    #[test]
    fn names_last() -> Result<()> {
        let lists = || vec![("BiS".to_string(), file("a/b", "best"))];
        let classes = || vec![("MAGE", vec![spec("Fire", "", vec![version("Standard", lists())])])];
        let labels = |classes: &[(&str, Vec<Spec>)]| classes[0].1[0].versions[0].lists.iter().map(|l| l.0.clone()).collect::<Vec<_>>();
        let all = |_: &str| true;
        let full = |_: &str| Ok(());
        let mut record = Record::default();
        let page = [found("best", Some("BiS"), Some("Fire")), found("real", Some("P1 Solid"), Some("Fire"))];
        let said = update(&mut classes(), &page, &mut record, all, full)?;
        assert_eq!(said, ["New list added: MAGE/Fire/Standard/Tier 1 Solid (a/b/real)"]);

        // the same again has nothing to say, and the same lists
        let (mut again, before) = (classes(), record.clone());
        assert!(update(&mut again, &page, &mut record, all, full)?.is_empty());
        assert_eq!((labels(&again), &record), (vec!["BiS".to_string(), "Tier 1 Solid".into()], &before));

        // other names and groups at WowSims are said, once, and change nothing here
        let renamed = [found("best", Some("Top"), Some("Fire")), found("real", Some("Sensible"), Some("Flames"))];
        let mut after = classes();
        let want = [
            "Renamed on WowSims, but not here: Fire: BiS is now Fire: Top (a/b/best)",
            "Renamed on WowSims, but not here: Fire: P1 Solid is now Flames: Sensible (a/b/real)",
        ];
        assert_eq!(update(&mut after, &renamed, &mut record, all, full)?, want);
        assert_eq!(labels(&after), labels(&again));
        assert!(update(&mut classes(), &renamed, &mut record, all, full)?.is_empty());

        // so is one it has stopped showing
        let hidden = [found("best", Some("Top"), Some("Fire"))];
        let said = update(&mut classes(), &hidden, &mut record, all, full)?;
        assert_eq!(said, ["No longer shown on WowSims, but still here: Flames: Sensible (a/b/real)"]);
        assert!(update(&mut classes(), &hidden, &mut record, all, full)?.is_empty());

        // one that's gone stops it, with where it may have moved
        let moved = [found("best", Some("Top"), Some("Fire")), found("real2", Some("Sensible"), Some("Fire"))];
        let before = record.clone();
        let error = update(&mut classes(), &moved, &mut record, |path| path != "a/b/real", full).unwrap_err().to_string();
        assert!(error.contains("a/b/real, MAGE/Fire/Standard/Tier 1 Solid in") && error.contains("a/b/real2 (Fire: Sensible)"), "{error}");
        assert_eq!(record, before);
        let error = update(&mut classes(), &moved, &mut record, |path| path != "a/b/best", full).unwrap_err().to_string();
        assert!(error.contains("a/b/best, in classes"), "{error}");

        // given its new file, it keeps our name
        record.added[0].1 = "a/b/real2".into();
        let mut fixed = classes();
        update(&mut fixed, &moved, &mut record, |path| path != "a/b/real", full)?;
        assert_eq!(labels(&fixed), labels(&again));

        // made another list's preset by hand, it's no longer a list
        let (mut preset, mut kept) = (classes(), record.clone());
        preset[0].1[0].versions[0].lists[0].1 = Source::Realistic("a/b/best".into(), "a/b/real2".into());
        update(&mut preset, &moved, &mut kept, all, full)?;
        assert!(labels(&preset) == ["BiS"] && kept.added.is_empty());

        // moved to `classes` by hand, it's there once and no longer in the record
        let mut by_hand = classes();
        by_hand[0].1[0].versions[0].lists.push(("Tier 1 Solid".into(), file("a/b", "real2")));
        update(&mut by_hand, &moved, &mut record, all, full)?;
        assert!(labels(&by_hand).len() == 2 && record.added.is_empty());
        Ok(())
    }
}
