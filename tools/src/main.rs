//! The addon's tools: its tests, its data and its icon. Run through addon.sh, which has the usual ones.
mod build_data;
mod build_icon;
mod consumables;
mod factions;
mod test_addon;
mod upgrades;
mod util;

use anyhow::{Result, bail};
use std::path::Path;

const USAGE: &str = "usage: tomzopo-tools test <folder the addons are in> [--release] [--links]
       tomzopo-tools data <wowsims checkout> <folder the addons are in>
       tomzopo-tools icon <out.tga> [preview.png]";

fn main() -> Result<()> {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let (flags, words): (Vec<&str>, Vec<&str>) = args.iter().map(String::as_str).partition(|a| a.starts_with("--"));
    match (words.as_slice(), flags.as_slice()) {
        (["test", dir], flags) if flags.iter().all(|f| ["--release", "--links"].contains(f)) => {
            test_addon::run(Path::new(dir), flags.contains(&"--release"), flags.contains(&"--links"))
        }
        (["data", repo, out], []) => build_data::run(Path::new(repo), Path::new(out)),
        (["icon", out], []) => build_icon::run(Path::new(out), None),
        (["icon", out, preview], []) => build_icon::run(Path::new(out), Some(Path::new(preview))),
        _ => bail!("{USAGE}"),
    }
}
