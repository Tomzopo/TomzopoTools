//! The addon's tools: its tests and data, its releases, and which version the game loads.
//! Run through `cargo addon`, from the top folder (.cargo/config.toml).
mod addon;
mod build_data;
mod check_zip;
mod consumables;
mod factions;
mod new_lists;
mod site;
mod test_addon;
mod upgrades;
mod util;

use anyhow::{Result, bail};
use std::path::Path;

const USAGE: &str = "

These too, mostly for the ones above:
  test <folder the addons are in> [--release]
  data <wowsims checkout> <folder the addons are in>
  site <wowsims checkout>, for the website's data alone";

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
        (["screenshots"], []) => addon::screenshots(&repo)?,
        (["status"], []) => addon::status(&repo)?,
        (["tag"], []) => addon::tag(&repo, None)?,
        (["tag", which], []) => addon::tag(&repo, Some(which))?,
        (["check-zip", file], []) => check_zip::run(Path::new(file))?,
        (["test"], []) => addon::test(&repo)?,
        (["test", dir], []) => test_addon::run(Path::new(dir), false)?,
        (["test", dir], ["--release"]) => test_addon::run(Path::new(dir), true)?,
        (["data"], []) => addon::data(&repo)?,
        (["site", wowsims], []) => site::build(Path::new(wowsims), &repo)?,
        (["data", wowsims, out], []) => build_data::run(Path::new(wowsims), Path::new(out))?.iter().for_each(|line| println!("{line}")),
        _ => bail!("no such command: {}\n\n{}{USAGE}", args.join(" "), addon::HELP),
    }
    Ok(())
}
