//! The addon's tools: its tests, data and icon, its releases, and which version the game loads.
//! Run through `cargo addon`, from the top folder (.cargo/config.toml).
mod addon;
mod build_data;
mod build_icon;
mod consumables;
mod factions;
mod test_addon;
mod upgrades;
mod util;

use anyhow::{Result, bail};
use std::path::Path;

const USAGE: &str = "

These too, mostly for the ones above:
  test <folder the addons are in> [--release] [--links]
  data <wowsims checkout> <folder the addons are in>
  icon <out.tga> [preview.png]";

fn main() -> Result<()> {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let (flags, words): (Vec<&str>, Vec<&str>) = args.iter().map(String::as_str).partition(|a| a.starts_with("--"));
    let repo = addon::repo()?;
    match (words.as_slice(), flags.as_slice()) {
        ([], []) | (["help"], []) | ([], ["--help"]) => addon::say(&format!("{}{USAGE}", addon::HELP)),
        (["setup"], []) => println!("The tools are built."), // which they are, to say so
        (["dev", "list"], []) => addon::dev_list(&repo)?,
        (["dev"], []) => addon::dev(&repo, None)?,
        (["dev", name], []) => addon::dev(&repo, Some(name))?,
        (["release"], []) => addon::release(&repo, None)?,
        (["release", which], []) => addon::release(&repo, Some(which))?,
        (["status"], []) => addon::status(&repo)?,
        (["tag"], []) => addon::tag(&repo, None)?,
        (["tag", which], []) => addon::tag(&repo, Some(which))?,
        (["test"], []) => addon::test(&repo)?,
        (["test", dir], flags) if flags.iter().all(|f| ["--release", "--links"].contains(f)) => {
            test_addon::run(Path::new(dir), flags.contains(&"--release"), flags.contains(&"--links"))?
        }
        (["data"], []) => addon::data(&repo)?,
        (["data", wowsims, out], []) => build_data::run(Path::new(wowsims), Path::new(out))?,
        (["icon", out], []) => build_icon::run(Path::new(out), None)?,
        (["icon", out, preview], []) => build_icon::run(Path::new(out), Some(Path::new(preview)))?,
        _ => bail!("no such command: {}\n\n{}{USAGE}", args.join(" "), addon::HELP),
    }
    Ok(())
}
