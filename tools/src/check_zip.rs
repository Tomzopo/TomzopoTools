//! Checks a release's zip: the one `cargo addon tag` builds, or the published one, which the packager builds separately.
use crate::{
    addon::{Files, LICENCES, read_zip},
    test_addon::{ALL, CORE},
    util::re,
};
use anyhow::{Context, Result, ensure};
use std::{fs, path::Path};

pub fn run(path: &Path) -> Result<()> {
    let name = path.file_name().unwrap_or_default().to_string_lossy();
    let version =
        version_of(&name).with_context(|| format!("{name} doesn't say its version, like {CORE}-v1.2.3.zip or {CORE}-v1.2.3-forever.zip"))?;
    let bytes = fs::read(path).with_context(|| format!("can't read {}", path.display()))?;
    let files = read_zip(bytes).with_context(|| format!("{name} isn't a zip that can be read"))?;
    check(&files, &version).with_context(|| name.clone().into_owned())?;
    println!("{name} is fine: {version}, {} files", files.len());
    Ok(())
}

/// The version in a zip's name. The packager adds the game's.
fn version_of(name: &str) -> Option<String> {
    let found = re(&format!(r"^{CORE}-(v[0-9]+\.[0-9]+\.[0-9]+(-(alpha|beta))?)(-forever)?\.zip$")).captures(name)?;
    Some(found[1].into())
}

/// Fails with everything that's wrong, a line each.
pub fn check(files: &Files, version: &str) -> Result<()> {
    let problems = problems(files, version);
    ensure!(problems.is_empty(), "the zip has problems:\n  {}", problems.join("\n  "));
    Ok(())
}

fn problems(files: &Files, version: &str) -> Vec<String> {
    let mut problems = vec![];
    let tocs = ALL.map(|name| format!("{name}/{name}.toc"));
    for toc in &tocs {
        match files.get(toc) {
            Some(bytes) => check_toc(files, toc, &String::from_utf8_lossy(bytes), version, &mut problems),
            None => problems.push(missing(files, toc)),
        }
    }
    for (path, bytes) in files {
        let name = path.rsplit('/').next().unwrap_or(path).to_lowercase();
        if name.ends_with(".toc") && !tocs.contains(path) {
            problems.push(format!("{path} isn't one of the addons' .toc files"));
        }
        if ["dev.lua", "devinfo.lua"].contains(&name.as_str()) {
            problems.push(format!("{path} is only for the working copy"));
        }
        // Only what the game reads: the packager's CHANGELOG.md has commit messages, which can be about these
        if [".lua", ".xml", ".toc"].iter().any(|end| name.ends_with(end)) {
            let text = String::from_utf8_lossy(bytes);
            for mark in ["@do-not-package@", "@end-do-not-package@", "@project-version@"] {
                if let Some(line) = text.lines().position(|line| line.contains(mark)) {
                    problems.push(format!("{path} still has {mark}, on line {}", line + 1));
                }
            }
        }
    }
    for licence in LICENCES {
        let path = format!("{CORE}/{licence}");
        if !files.contains_key(&path) {
            problems.push(missing(files, &path));
        }
    }
    problems
}

/// Its version, and that what it names is there.
fn check_toc(files: &Files, toc: &str, text: &str, version: &str, problems: &mut Vec<String>) {
    let text = text.trim_start_matches('\u{feff}');
    match text.lines().find_map(|line| line.strip_prefix("## Version:")).map(str::trim) {
        Some(found) if found == version => {}
        Some(found) => problems.push(format!("{toc} has version {found}, not {version}")),
        None => problems.push(format!("{toc} has no version")),
    }
    let folder = toc.rsplit_once('/').map_or("", |(folder, _)| folder);
    for line in text.lines().map(str::trim).filter(|line| !line.is_empty() && !line.starts_with('#')) {
        let path = format!("{folder}/{}", line.replace('\\', "/"));
        if !files.contains_key(&path) {
            problems.push(format!("{}, which {toc} names", missing(files, &path)));
        }
    }
}

/// Says so if it's only the upper and lower case that's wrong: Windows doesn't mind, but others do.
fn missing(files: &Files, path: &str) -> String {
    match files.keys().find(|other| other.to_lowercase() == path.to_lowercase()) {
        Some(other) => format!("{path} is there as {other}"),
        None => format!("no {path}"),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::addon::write_zip;

    fn good() -> Files {
        let mut files = Files::new();
        for name in ALL {
            files.insert(
                format!("{name}/{name}.toc"),
                "## Title: Test\r\n## Version: v1.2.3\r\n\r\n# a comment\r\nUI.lua\r\nParts\\Row.xml\r\n".into(),
            );
            files.insert(format!("{name}/UI.lua"), "-- Dev.lua isn't here, nor Valdrus Blackthorne".into());
            files.insert(format!("{name}/Parts/Row.xml"), "<Ui/>".into());
        }
        for name in LICENCES {
            files.insert(format!("{CORE}/{name}"), "text".into());
        }
        files.insert(format!("{CORE}/CHANGELOG.md"), "- Cut the @do-not-package@ blocks".into());
        files.insert(format!("{CORE}/Media/Icon.tga"), vec![0, 159, 146, 150]);
        files
    }

    /// What's wrong after a change to a good one.
    fn after(change: impl Fn(&mut Files)) -> Vec<String> {
        let mut files = good();
        change(&mut files);
        problems(&files, "v1.2.3")
    }

    #[test]
    fn a_good_one_passes() {
        assert_eq!(after(|_| {}), [""; 0]);
    }

    #[test]
    fn versions_come_from_the_name() {
        for (name, version) in [
            ("TomzopoTools-v1.2.3.zip", Some("v1.2.3")),
            ("TomzopoTools-v1.2.3-forever.zip", Some("v1.2.3")),
            ("TomzopoTools-v1.2.3-beta.zip", Some("v1.2.3-beta")),
            ("TomzopoTools-v1.2.3-beta-forever.zip", Some("v1.2.3-beta")),
            ("TomzopoTools.zip", None),
            ("TomzopoTools-v1.2.3-rc.zip", None),
            ("TomzopoTools-v1.2.3.zip.part", None),
        ] {
            assert_eq!(version_of(name).as_deref(), version, "{name}");
        }
    }

    #[test]
    fn versions_have_to_match() {
        let wrong = problems(&good(), "v1.2.4");
        assert_eq!(wrong.len(), ALL.len());
        assert_eq!(wrong[0], format!("{0}/{0}.toc has version v1.2.3, not v1.2.4", ALL[0]));
        let toc = format!("{CORE}/{CORE}.toc");
        assert_eq!(after(|f| drop(f.insert(toc.clone(), "UI.lua\n".into()))), [format!("{toc} has no version")]);
    }

    #[test]
    fn tocs_are_the_three() {
        let toc = format!("{CORE}/{CORE}.toc");
        assert_eq!(after(|f| drop(f.remove(&toc))), [format!("no {toc}")]);
        let other = after(|f| drop(f.insert("Old/Old.toc".into(), "## Version: v1.2.3\n".into())));
        assert_eq!(other, ["Old/Old.toc isn't one of the addons' .toc files"]);
    }

    #[test]
    fn files_in_tocs_are_there() {
        let (path, toc) = (format!("{CORE}/Parts/Row.xml"), format!("{CORE}/{CORE}.toc"));
        assert_eq!(after(|f| drop(f.remove(&path))), [format!("no {path}, which {toc} names")]);
        let lower = format!("{CORE}/parts/row.xml");
        let renamed = after(|f| {
            let bytes = f.remove(&path).unwrap();
            f.insert(lower.clone(), bytes);
        });
        assert_eq!(renamed, [format!("{path} is there as {lower}, which {toc} names")]);
    }

    #[test]
    fn nothing_from_the_working_copy_is_left() {
        for name in ["Dev.lua", "DevInfo.lua"] {
            let path = format!("{CORE}/{name}");
            assert_eq!(after(|f| drop(f.insert(path.clone(), vec![]))), [format!("{path} is only for the working copy")]);
        }
        let path = format!("{CORE}/UI.lua");
        for mark in ["@do-not-package@", "@end-do-not-package@", "@project-version@"] {
            let left = after(|f| drop(f.insert(path.clone(), format!("local a\n--{mark}\n").into())));
            assert_eq!(left, [format!("{path} still has {mark}, on line 2")]);
        }
    }

    #[test]
    fn licences_are_there() {
        for name in LICENCES {
            let path = format!("{CORE}/{name}");
            assert_eq!(after(|f| drop(f.remove(&path))), [format!("no {path}")]);
        }
    }

    #[test]
    fn zips_are_read_from_disk() {
        let folder = tempfile::tempdir().unwrap();
        let at = |name: &str| folder.path().join(name);
        write_zip(&good(), &at("TomzopoTools-v1.2.3.zip")).unwrap();
        run(&at("TomzopoTools-v1.2.3.zip")).unwrap();
        fs::copy(at("TomzopoTools-v1.2.3.zip"), at("TomzopoTools-v1.2.4-forever.zip")).unwrap();
        let wrong = format!("{:#}", run(&at("TomzopoTools-v1.2.4-forever.zip")).unwrap_err());
        assert!(wrong.contains("has version v1.2.3, not v1.2.4"), "{wrong}");
        fs::write(at("TomzopoTools-v1.2.5.zip"), "not a zip").unwrap();
        assert!(run(&at("TomzopoTools-v1.2.5.zip")).is_err());
        assert!(run(&at("TomzopoTools-v1.2.6.zip")).is_err());
    }
}
