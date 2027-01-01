//! Switches the game between the working copy and a release, and builds releases.
use crate::{
    build_data, check_zip, site,
    test_addon::{self, ALL, CORE, GEAR},
    util::{re, read},
};
use anyhow::{Context, Result, bail, ensure};
use chrono::Local;
use std::{
    collections::BTreeMap,
    env, fs,
    io::{Cursor, ErrorKind, Read, Write},
    path::{Path, PathBuf},
    process::Command,
};
use zip::{ZipArchive, ZipWriter, write::SimpleFileOptions};

pub const HELP: &str = "cargo addon dev            the game uses this working copy (a link to it)
cargo addon dev NAME       the same for another worktree, by its name or branch; \"main\" is the main checkout
cargo addon dev list       the worktrees, and which one the game uses
cargo addon release [vX]   the game uses a copy of a release: the latest full one by default, or \"beta\" for the newest
cargo addon screenshots    the newest release without its version in the title, for screenshots
cargo addon status         which one is in use
cargo addon test           run the tests
cargo addon data           refresh the gear lists and consumables from WowSims, here and on the website
cargo addon tag feature    test, tag this commit as the next beta and build a zip: v1.2.3 to v1.3.0-beta
cargo addon tag fix        the same for bug fixes and very minor features: v1.2.3 to v1.2.4-beta
cargo addon tag vX         the same with a version of your own, like v2.0.0 or v2.0.0-beta
cargo addon check-zip FILE check a release's zip, built here or published; its name has to say the version
cargo addon setup          build the tools; needs Rust. The others do it too if needed

On Windows, or anywhere else: cargo addon dev, cargo addon test and so on, from the top folder.
WOW_ADDONS is the game's AddOns folder, if it isn't found by itself.";

/// Files by their path, with / between folders.
pub type Files = BTreeMap<String, Vec<u8>>;

/// The checkout these tools are in. Cargo says where when it runs them, in case it has moved since they were built.
pub fn repo() -> Result<PathBuf> {
    let tools = env::var_os("CARGO_MANIFEST_DIR").map_or_else(|| env!("CARGO_MANIFEST_DIR").into(), PathBuf::from);
    Ok(tools.parent().context("the tools aren't in a checkout")?.into())
}

// --------------------------------------------------------------- Git

fn git(repo: &Path, args: &[&str]) -> Command {
    let mut git = Command::new("git");
    git.arg("-C").arg(repo).args(args);
    git
}

fn git_bytes(repo: &Path, args: &[&str]) -> Result<Vec<u8>> {
    let out = git(repo, args).output().context("can't run git")?;
    ensure!(out.status.success(), "git {}: {}", args.join(" "), String::from_utf8_lossy(&out.stderr).trim());
    Ok(out.stdout)
}

fn git_text(repo: &Path, args: &[&str]) -> Result<String> {
    Ok(String::from_utf8(git_bytes(repo, args)?)?.trim_end().into())
}

/// Prints it all at once. Unlike println, it doesn't mind if the reader has gone, as with `| head`.
pub fn say(text: &str) {
    let _ = writeln!(std::io::stdout(), "{text}");
}

/// Runs something with its output shown.
fn show(command: &mut Command) -> Result<()> {
    let status = command.status().with_context(|| format!("can't run {command:?}"))?;
    ensure!(status.success(), "{command:?} failed");
    Ok(())
}

/// The latest tag, betas too unless only full releases will do.
fn latest(repo: &Path, full: bool) -> Option<String> {
    let mut args = vec!["describe", "--tags", "--abbrev=0", "--match", "v*"];
    if full {
        args.extend(["--exclude", "*-*"]);
    }
    git_text(repo, &args).ok()
}

fn has_tag(repo: &Path, tag: &str) -> Result<bool> {
    Ok(git(repo, &["rev-parse", "-q", "--verify", &format!("refs/tags/{tag}")]).output().context("can't run git")?.status.success())
}

#[derive(Debug, PartialEq)]
struct Worktree {
    name: String,
    branch: Option<String>,
    path: PathBuf,
}

/// From `git worktree list --porcelain`, which has the main checkout first.
fn parse_worktrees(list: &str) -> Vec<Worktree> {
    let name_of = |path: Option<&Path>| path.and_then(Path::file_name).unwrap_or_default().to_string_lossy().into_owned();
    let mut found: Vec<Worktree> = vec![];
    for line in list.lines() {
        if let Some(path) = line.strip_prefix("worktree ") {
            let path: PathBuf = Path::new(path).components().collect(); // Git has / on Windows too
            let name = match found.first() {
                None => "main".into(),
                // .../topaz-lake/TomzopoTools
                Some(main) if main.path.file_name() == path.file_name() => name_of(path.parent()),
                Some(_) => name_of(Some(&path)),
            };
            found.push(Worktree { name, branch: None, path });
        } else if let (Some(branch), Some(last)) = (line.strip_prefix("branch "), found.last_mut()) {
            last.branch = Some(branch.trim_start_matches("refs/heads/").into());
        }
    }
    found
}

fn worktrees(repo: &Path) -> Result<Vec<Worktree>> {
    Ok(parse_worktrees(&git_text(repo, &["worktree", "list", "--porcelain"])?))
}

/// By name or branch; names win.
fn find_worktree<'a>(all: &'a [Worktree], want: &str) -> Option<&'a Worktree> {
    all.iter().find(|w| w.name == want).or_else(|| all.iter().find(|w| w.branch.as_deref() == Some(want)))
}

// --------------------------------------------------------------- the game's folder

fn addons_folder() -> Result<PathBuf> {
    let folder = match env::var_os("WOW_ADDONS").filter(|f| !f.is_empty()) {
        Some(folder) => folder.into(),
        None => usual_folder(),
    };
    ensure!(folder.is_dir(), "No AddOns folder at {}. Set WOW_ADDONS to where it is", folder.display());
    Ok(folder)
}

#[cfg(not(windows))]
fn usual_folder() -> PathBuf {
    "/Applications/World of Warcraft/_forever_/Interface/AddOns".into()
}

/// Where Battle.net says it installed the game, which can be any drive.
#[cfg(windows)]
fn usual_folder() -> PathBuf {
    use windows_registry::LOCAL_MACHINE;
    let addons = |game: PathBuf| game.join(r"_forever_\Interface\AddOns");
    // All versions of the game share a folder, but which of them are listed varies
    let installed = [r"SOFTWARE\WOW6432Node", "SOFTWARE"].into_iter().flat_map(|software| {
        let Ok(list) = LOCAL_MACHINE.open(format!(r"{software}\Microsoft\Windows\CurrentVersion\Uninstall")) else { return vec![] };
        let names: Vec<String> = list.keys().map(|k| k.filter(|k| k.starts_with("World of Warcraft")).collect()).unwrap_or_default();
        names.iter().filter_map(|name| list.open(name).ok()?.get_string("InstallLocation").ok()).filter(|p| !p.is_empty()).collect()
    });
    installed.map(|p| addons(p.into())).find(|p| p.is_dir()).unwrap_or_else(|| addons(r"C:\Program Files (x86)\World of Warcraft".into()))
}

/// Links a folder. On Windows it's a junction, since symlinks need admin rights or Developer Mode there.
fn link(from: &Path, at: &Path) -> Result<()> {
    #[cfg(windows)]
    let made = junction::create(from, at);
    #[cfg(not(windows))]
    let made = std::os::unix::fs::symlink(from, at);
    made.with_context(|| format!("can't link {} to {}", at.display(), from.display()))
}

/// Takes away a link, never what it's to.
fn unlink(at: &Path) -> Result<()> {
    #[cfg(windows)]
    let gone = fs::remove_dir(at);
    #[cfg(not(windows))]
    let gone = fs::remove_file(at);
    gone.with_context(|| format!("can't remove the link {}", at.display()))
}

/// Whether two paths are the same folder, however they're written.
fn same(a: &Path, b: &Path) -> bool {
    a == b || matches!((fs::canonicalize(a), fs::canonicalize(b)), (Ok(a), Ok(b)) if a == b)
}

fn copy_folder(from: &Path, to: &Path) -> Result<()> {
    fs::create_dir_all(to)?;
    for entry in fs::read_dir(from)? {
        let entry = entry?;
        let (kind, to) = (entry.file_type()?, to.join(entry.file_name()));
        ensure!(!kind.is_symlink(), "{} is a link", entry.path().display());
        if kind.is_dir() {
            copy_folder(&entry.path(), &to)?;
        } else {
            fs::copy(entry.path(), &to).with_context(|| format!("can't copy {}", entry.path().display()))?;
        }
    }
    Ok(())
}

/// Moves a folder, to another drive too. There it's copied, and only removed once all of it is.
fn move_folder(from: &Path, to: &Path) -> Result<()> {
    match fs::rename(from, to) {
        Err(e) if e.kind() == ErrorKind::CrossesDevices => {
            copy_folder(from, to)?;
            fs::remove_dir_all(from).with_context(|| format!("{} was copied to {}, but can't all be removed", from.display(), to.display()))
        }
        moved => moved.with_context(|| format!("can't move {} to {}", from.display(), to.display())),
    }
}

/// Modules there used to be. An install from then still has them, so they're taken out with the rest.
const GONE: [&str; 1] = ["TomzopoTools_Export"];

/// Takes the addons out of the game: a link is just unlinked, and a real folder is kept in `kept`.
fn remove_installed(addons: &Path, kept: &Path) -> Result<()> {
    let names = || ALL.iter().chain(&GONE);
    for name in names() {
        // look at all of them before touching any
        let at = addons.join(name);
        let ours = at.is_symlink() || !at.exists() || at.join(format!("{name}.toc")).is_file();
        ensure!(ours, "{} doesn't look like this addon; leaving it alone.", at.display());
    }
    let when = format!("{}-{}", Local::now().format("%Y%m%d-%H%M%S"), std::process::id());
    for name in names() {
        let at = addons.join(name);
        if at.is_symlink() {
            unlink(&at)?;
        } else if at.exists() {
            fs::create_dir_all(kept)?;
            move_folder(&at, &kept.join(format!("{name}-{when}")))?;
        }
    }
    Ok(())
}

fn install_links(from: &Path, addons: &Path, kept: &Path) -> Result<()> {
    remove_installed(addons, kept)?;
    for name in ALL {
        let folder = from.join(name);
        if folder.is_dir() {
            link(&folder, &addons.join(name))?; // its branch may be from before a module
        }
    }
    Ok(())
}

// --------------------------------------------------------------- releases

/// The addons as they are in the working copy.
fn working_files(repo: &Path) -> Result<Files> {
    fn add(files: &mut Files, folder: &Path, name: &str) -> Result<()> {
        for entry in fs::read_dir(folder)? {
            let entry = entry?;
            let name = format!("{name}/{}", entry.file_name().to_string_lossy());
            if entry.file_type()?.is_dir() {
                add(files, &entry.path(), &name)?;
            } else {
                files.insert(name, fs::read(entry.path())?);
            }
        }
        Ok(())
    }
    let mut files = Files::new();
    for name in ALL {
        add(&mut files, &repo.join(name), name)?;
    }
    Ok(files)
}

/// The addons, and anything else asked for, as they were at a tag or commit.
fn tagged_files(repo: &Path, at: &str, more: &[&str]) -> Result<Files> {
    // Git on Windows would otherwise give them Windows line endings
    let mut args = vec!["-c", "core.autocrlf=false", "-c", "core.eol=lf", "archive", "--format=zip", at];
    args.extend(ALL);
    args.extend(more);
    read_zip(git_bytes(repo, &args)?)
}

/// What's in a zip, without its entries for folders.
pub fn read_zip(bytes: Vec<u8>) -> Result<Files> {
    let mut zip = ZipArchive::new(Cursor::new(bytes))?;
    let mut files = Files::new();
    for i in 0..zip.len() {
        let mut file = zip.by_index(i)?;
        if file.is_file() {
            let mut bytes = vec![];
            file.read_to_end(&mut bytes)?;
            files.insert(file.name()?.into_owned(), bytes);
        }
    }
    Ok(files)
}

/// Cuts what's only for the working copy. Whole lines go, those with the marks too.
fn cut_dev_parts(text: &str) -> Result<String> {
    let (mut kept, mut cutting) = (String::new(), false);
    for line in text.split_inclusive('\n') {
        if line.contains("@end-do-not-package@") {
            ensure!(cutting, "@end-do-not-package@ without a start");
            cutting = false;
        } else if line.contains("@do-not-package@") {
            cutting = true;
        } else if !cutting {
            kept += line;
        }
    }
    ensure!(!cutting, "@do-not-package@ without an end");
    Ok(kept)
}

/// Makes a release of the addons' files. The packager does the same for CurseForge.
fn finish_release(files: &mut Files, tag: &str) -> Result<()> {
    let mut change = |path: String, change: &dyn Fn(&str) -> Result<String>| -> Result<()> {
        let file = files.get_mut(&path).with_context(|| format!("no {path}"))?;
        *file = change(std::str::from_utf8(file)?).with_context(|| path.clone())?.into_bytes();
        Ok(())
    };
    for file in [format!("{CORE}/Core.lua"), format!("{GEAR}/Gear.lua")] {
        change(file, &cut_dev_parts)?;
    }
    for name in ALL {
        change(format!("{name}/{name}.toc"), &|toc| Ok(cut_dev_parts(toc)?.replace("@project-version@", tag)))?;
    }
    for dev in ["Dev.lua", "DevInfo.lua"] {
        files.remove(&format!("{CORE}/{dev}"));
    }
    Ok(())
}

fn write_files(files: &Files, folder: &Path) -> Result<()> {
    for (name, bytes) in files {
        let path = folder.join(name);
        fs::create_dir_all(path.parent().context("a file without a folder")?)?;
        fs::write(&path, bytes).with_context(|| path.display().to_string())?;
    }
    Ok(())
}

pub fn write_zip(files: &Files, path: &Path) -> Result<()> {
    // Zips have local time, to two seconds
    let now = Local::now().format("%Y %m %d %H %M %S").to_string();
    let now: Vec<u16> = now.split(' ').map(str::parse).collect::<Result<_, _>>()?;
    let [year, month, day, hour, minute, second] = now[..] else { bail!("no time") };
    let time = zip::DateTime::from_date_and_time(year, month as u8, day as u8, hour as u8, minute as u8, second.min(59) as u8)?;
    let options = SimpleFileOptions::default().compression_method(zip::CompressionMethod::Deflated).last_modified_time(time).unix_permissions(0o644);
    let mut zip = ZipWriter::new(Cursor::new(vec![]));
    for (name, bytes) in files {
        zip.start_file(name.as_str(), options)?;
        zip.write_all(bytes)?;
    }
    fs::write(path, zip.finish()?.into_inner()).with_context(|| path.display().to_string())
}

/// A version's three numbers. The packager publishes anything that isn't an alpha or beta as a full release, so no other endings.
fn version(tag: &str) -> Option<[u64; 3]> {
    let found = re(r"^v([0-9]+)\.([0-9]+)\.([0-9]+)(-(alpha|beta))?$").captures(tag)?;
    Some([found[1].parse().ok()?, found[2].parse().ok()?, found[3].parse().ok()?])
}

/// The next beta after the latest tag; the first number is only raised by hand.
fn next_version(from: &str, feature: bool) -> Result<String> {
    let Some([major, minor, patch]) = version(from) else {
        bail!("Can't count on from {from}. Give the whole version this time, like v1.2.3-beta");
    };
    Ok(if feature { format!("v{major}.{}.0-beta", minor + 1) } else { format!("v{major}.{minor}.{}-beta", patch + 1) })
}

// --------------------------------------------------------------- the commands

fn lua_string(s: &str) -> String {
    format!("\"{}\"", s.replace('\\', "\\\\").replace('"', "\\\""))
}

/// What the dev window shows, since addons can't run Git.
fn write_dev_info(from: &Path, all: &[Worktree]) -> Result<()> {
    let core = from.join(CORE);
    if !core.join("Dev.lua").is_file() {
        return Ok(()); // its branch is from before the dev window
    }
    let name = all
        .iter()
        .find(|w| same(&w.path, from))
        .map_or_else(|| from.file_name().unwrap_or_default().to_string_lossy().into_owned(), |w| w.name.clone());
    let info = format!(
        "-- Written by cargo addon dev. Not in Git.\nlocal _, ns = ...\nns.devInfo = {{\n  version = {},\n  worktree = {},\n  branch = {},\n  date = {},\n}}\n",
        lua_string(&git_text(from, &["describe", "--tags", "--always", "--match", "v*"])?),
        lua_string(&name),
        lua_string(&git_text(from, &["branch", "--show-current"])?),
        lua_string(&Local::now().format("%Y-%m-%d %H:%M").to_string()),
    );
    fs::write(core.join("DevInfo.lua"), info).context("can't write DevInfo.lua")
}

fn kept(repo: &Path) -> PathBuf {
    repo.join(".cache").join("replaced")
}

pub fn dev(repo: &Path, name: Option<&str>) -> Result<()> {
    let addons = addons_folder()?;
    let all = worktrees(repo)?;
    let from = match name {
        None => repo,
        Some(name) => &find_worktree(&all, name).with_context(|| format!("No worktree or branch called {name}. See cargo addon dev list"))?.path,
    };
    ensure!(from.join(CORE).join(format!("{CORE}.toc")).is_file(), "No addon in {}", from.display());
    write_dev_info(from, &all)?;
    install_links(from, &addons, &kept(repo))?;
    println!("Game now uses {}. /reload after each change; restart the game if files were added.", from.display());
    Ok(())
}

pub fn dev_list(repo: &Path) -> Result<()> {
    let mut lines = String::new();
    let used = addons_folder().ok().and_then(|a| fs::read_link(a.join(CORE)).ok());
    for w in worktrees(repo)? {
        let mark = if used.as_ref().is_some_and(|used| same(used, &w.path.join(CORE))) { '*' } else { ' ' };
        lines += &format!("{mark} {:<20} {:<20} {}\n", w.name, w.branch.as_deref().unwrap_or("(no branch)"), w.path.display());
    }
    say(&(lines + "* is the one the game uses"));
    Ok(())
}

pub fn release(repo: &Path, which: Option<&str>) -> Result<()> {
    let addons = addons_folder()?;
    let tag = match which {
        None => latest(repo, true).context("There's no full release yet. Try cargo addon release beta")?,
        Some("beta") => latest(repo, false).context("There are no releases yet")?,
        Some(tag) => tag.into(),
    };
    ensure!(has_tag(repo, &tag)?, "No such release: {tag}");
    install_release(repo, &tag, &tag, &addons)?;
    println!("Game now uses {tag}.");
    Ok(())
}

fn install_release(repo: &Path, tag: &str, version: &str, addons: &Path) -> Result<()> {
    let mut files = tagged_files(repo, tag, &[])?;
    finish_release(&mut files, version)?;
    remove_installed(addons, &kept(repo))?;
    write_files(&files, addons)
}

/// The newest release as a full one looks. Its version is one the addon can't read, so the title doesn't say it, and no other player
/// is told there's an update, as they would be by a made-up number.
pub fn screenshots(repo: &Path) -> Result<()> {
    let addons = addons_folder()?;
    let tag = latest(repo, false).context("There are no releases yet")?;
    install_release(repo, &tag, "screenshots", &addons)?;
    println!("Game now uses {tag} without its version, for screenshots. Restart the game if it was on the working copy.");
    println!("Afterwards: cargo addon dev, or cargo addon release beta");
    Ok(())
}

pub fn status(repo: &Path) -> Result<()> {
    let game = match addons_folder() {
        Ok(addons) => installed(&addons)?,
        Err(e) => format!("Game: not found. {e}\n"),
    };
    let or_none = |tag: Option<String>| tag.unwrap_or_else(|| "none".into());
    let at = git_text(repo, &["describe", "--tags", "--always", "--match", "v*"])?;
    let branch = git_text(repo, &["branch", "--show-current"])?;
    let (full, any) = (or_none(latest(repo, true)), or_none(latest(repo, false)));
    say(&format!("{game}Repo: {at} on {branch}\nLatest release: {full}, latest including betas: {any}"));
    Ok(())
}

/// What the game has, a line each.
fn installed(addons: &Path) -> Result<String> {
    let core = addons.join(CORE);
    let mut lines = if core.is_symlink() {
        format!("Game: dev, linked to {}\n", fs::read_link(&core)?.display())
    } else if core.is_dir() {
        let toc = read(core.join(format!("{CORE}.toc")))?;
        let version = toc.lines().find_map(|l| l.strip_prefix("## Version:")).unwrap_or_default().trim().trim_start_matches('v');
        format!("Game: release copy, v{version}\n")
    } else {
        return Ok("Game: not installed\n".into());
    };
    for name in ALL {
        if core.exists() && !addons.join(name).exists() {
            lines += &format!("Not in the game yet: {name}. Run cargo addon dev, then restart the game\n");
        }
    }
    Ok(lines)
}

pub fn test(repo: &Path) -> Result<()> {
    let cargo = env::var_os("CARGO").unwrap_or_else(|| "cargo".into());
    show(Command::new(cargo).args(["test", "-q", "--locked", "--manifest-path"]).arg(repo.join("tools").join("Cargo.toml")))?; // the tools' own
    test_addon::run(repo, false)?;
    let mut files = working_files(repo)?; // again as a release has it
    for name in LICENCES {
        files.insert(name.into(), fs::read(repo.join(name)).with_context(|| format!("no {name}"))?);
    }
    pack(&mut files, "v0.0.0")?;
    check_zip::check(&files, "v0.0.0")?;
    let folder = tempfile::tempdir()?;
    write_files(&files, folder.path())?;
    test_addon::run(folder.path(), true)?;
    site::check(repo, folder.path())
}

pub fn data(repo: &Path) -> Result<()> {
    let cache = repo.join(".cache");
    let wowsims = cache.join("forever");
    if wowsims.is_dir() {
        show(&mut git(&wowsims, &["pull", "-q", "--ff-only"]))?;
    } else {
        fs::create_dir_all(&cache)?;
        show(git(&cache, &["clone", "-q", "--depth", "1", "https://github.com/wowsims/forever.git"]).arg("forever"))?;
    }
    let news = build_data::run(&wowsims, repo)?;
    site::build(&wowsims, repo)?;
    let tested = test(repo);
    show(&mut git(repo, &["--no-pager", "diff", "--stat"]))?;
    news.iter().for_each(|line| println!("{line}")); // last, and if a test fails too, since a new list may be why
    tested
}

pub fn tag(repo: &Path, which: Option<&str>) -> Result<()> {
    let last = latest(repo, false).unwrap_or_else(|| "none".into());
    let tag = match which {
        Some(kind @ ("feature" | "fix")) => next_version(&last, kind == "feature")?,
        Some(tag) if version(tag).is_some() => tag.into(),
        _ => bail!("Usage: cargo addon tag feature, fix, or a version like v1.2.3 or v1.2.3-beta (latest is {last})"),
    };
    ensure!(!has_tag(repo, &tag)?, "{tag} already exists.");
    ensure!(git_text(repo, &["status", "--porcelain"])?.is_empty(), "Commit your changes first.");
    test(repo)?;
    // Tagged last, so there's no tag if the zip is wrong
    let files = package(repo, "HEAD", &tag)?;
    check_zip::check(&files, &tag)?;
    let zip = format!("{CORE}-{tag}.zip");
    fs::create_dir_all(repo.join("dist"))?;
    write_zip(&files, &repo.join("dist").join(&zip))?;
    show(&mut git(repo, &["tag", "-a", &tag, "-m", &tag]))?;
    println!("Tagged {tag} and built dist/{zip}");
    println!("Pushing it publishes it right away, on CurseForge and GitHub: git push origin {tag}");
    Ok(())
}

/// What goes in a release's zip, from a commit.
fn package(repo: &Path, at: &str, tag: &str) -> Result<Files> {
    let mut files = tagged_files(repo, at, &LICENCES)?;
    pack(&mut files, tag)?;
    Ok(files)
}

/// Both have to go with every release.
pub const LICENCES: [&str; 2] = ["LICENSE", "THIRD_PARTY.md"];

/// Makes a release of the files, with the licences in the core's folder.
fn pack(files: &mut Files, tag: &str) -> Result<()> {
    finish_release(files, tag)?;
    for name in LICENCES {
        let licence = files.remove(name).with_context(|| format!("no {name}"))?;
        files.insert(format!("{CORE}/{name}"), licence);
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    struct Folders {
        _temp: tempfile::TempDir,
        checkout: PathBuf,
        addons: PathBuf,
        kept: PathBuf,
    }

    /// A checkout and a game, with a space in the path as the game's usually has.
    fn folders() -> Folders {
        let temp = tempfile::tempdir().unwrap();
        let at = |name: &str| temp.path().join("World of Warcraft (test)").join(name);
        let (checkout, addons, kept) = (at("checkout"), at("AddOns"), at("replaced"));
        fs::create_dir_all(&addons).unwrap();
        write_files(&made_up("@project-version@"), &checkout).unwrap();
        Folders { _temp: temp, checkout, addons, kept }
    }

    fn made_up(version: &str) -> Files {
        let mut files = Files::new();
        for name in ALL {
            files.insert(format!("{name}/{name}.toc"), format!("## Version: {version}\n\nUI.lua\n").into());
            files.insert(format!("{name}/Media/Icon.tga"), vec![0, 159, 146, 150]);
        }
        files
    }

    #[test]
    fn dev_links_to_the_checkout() {
        let f = folders();
        install_links(&f.checkout, &f.addons, &f.kept).unwrap();
        for name in ALL {
            assert!(f.addons.join(name).is_symlink(), "{name} isn't a link");
            assert!(same(&fs::read_link(f.addons.join(name)).unwrap(), &f.checkout.join(name)));
        }
        fs::write(f.checkout.join(CORE).join("New.lua"), "new").unwrap();
        assert_eq!(fs::read_to_string(f.addons.join(CORE).join("New.lua")).unwrap(), "new");
        assert!(installed(&f.addons).unwrap().starts_with("Game: dev, linked to "));

        // Switching away, or again, leaves the checkout as it was
        install_links(&f.checkout, &f.addons, &f.kept).unwrap();
        remove_installed(&f.addons, &f.kept).unwrap();
        assert_eq!(installed(&f.addons).unwrap(), "Game: not installed\n");
        assert_eq!(fs::read_to_string(f.checkout.join(CORE).join("New.lua")).unwrap(), "new");
        assert!(f.checkout.join(CORE).join("Media/Icon.tga").is_file());
        assert!(!f.kept.exists(), "a link was kept as if it was a release");
    }

    #[test]
    fn a_release_is_kept_when_replaced() {
        let f = folders();
        write_files(&made_up("v0.3.0-beta"), &f.addons).unwrap();
        assert_eq!(installed(&f.addons).unwrap(), "Game: release copy, v0.3.0-beta\n");
        install_links(&f.checkout, &f.addons, &f.kept).unwrap();
        let kept: Vec<PathBuf> = fs::read_dir(&f.kept).unwrap().map(|e| e.unwrap().path()).collect();
        assert_eq!(kept.len(), ALL.len());
        let core = kept.iter().find(|p| p.join(format!("{CORE}.toc")).is_file()).unwrap();
        assert!(fs::read_to_string(core.join(format!("{CORE}.toc"))).unwrap().contains("v0.3.0-beta"));
        assert!(core.join("Media/Icon.tga").is_file());
    }

    #[test]
    fn other_folders_are_left_alone() {
        let f = folders();
        write_files(&made_up("v0.3.0-beta"), &f.addons).unwrap();
        let last = ALL[ALL.len() - 1];
        fs::remove_file(f.addons.join(last).join(format!("{last}.toc"))).unwrap();
        assert!(install_links(&f.checkout, &f.addons, &f.kept).is_err());
        for name in ALL {
            assert!(f.addons.join(name).join("Media/Icon.tga").is_file(), "{name} was touched");
        }
        assert!(!f.kept.exists());
    }

    #[test]
    fn links_to_a_removed_worktree() {
        let f = folders();
        install_links(&f.checkout, &f.addons, &f.kept).unwrap();
        fs::remove_dir_all(&f.checkout).unwrap();
        assert!(installed(&f.addons).unwrap().starts_with("Game: dev, linked to "));
        remove_installed(&f.addons, &f.kept).unwrap();
        assert!(!f.addons.join(CORE).is_symlink());
    }

    #[test]
    fn a_dropped_module_is_taken_out() {
        let f = folders();
        let old = f.checkout.join(GONE[0]);
        fs::create_dir_all(&old).unwrap();
        link(&old, &f.addons.join(GONE[0])).unwrap();
        install_links(&f.checkout, &f.addons, &f.kept).unwrap();
        assert!(!f.addons.join(GONE[0]).is_symlink() && old.is_dir());
    }

    #[test]
    fn a_missing_module_is_said() {
        let f = folders();
        fs::remove_dir_all(f.checkout.join("TomzopoTools_Consumables")).unwrap();
        install_links(&f.checkout, &f.addons, &f.kept).unwrap();
        assert!(installed(&f.addons).unwrap().contains("Not in the game yet: TomzopoTools_Consumables."));
    }

    #[test]
    fn folders_are_copied_whole() {
        let f = folders();
        let to = f.kept.join("copy");
        copy_folder(&f.checkout, &to).unwrap();
        for (name, bytes) in made_up("@project-version@") {
            assert_eq!(fs::read(to.join(name)).unwrap(), bytes);
        }
        // a link inside isn't followed: moving would then delete what it's to
        link(&f.checkout, &to.join("link")).unwrap();
        assert!(copy_folder(&to, &f.kept.join("again")).is_err());
    }

    #[test]
    fn dev_parts_are_cut() {
        let toc = "Core.lua\n#@do-not-package@\nDev.lua\n#@end-do-not-package@\nLast.lua\n";
        assert_eq!(cut_dev_parts(toc).unwrap(), "Core.lua\nLast.lua\n");
        assert_eq!(cut_dev_parts(&toc.replace('\n', "\r\n")).unwrap(), "Core.lua\r\nLast.lua\r\n");
        assert!(cut_dev_parts("#@do-not-package@\nDev.lua\n").is_err());
        assert!(cut_dev_parts("#@end-do-not-package@\n").is_err());
    }

    #[test]
    fn zips_open_again() {
        let f = folders();
        let path = f.kept.with_extension("zip");
        write_zip(&made_up("v1.2.3"), &path).unwrap();
        assert_eq!(read_zip(fs::read(path).unwrap()).unwrap(), made_up("v1.2.3"));
    }

    #[test]
    fn versions_count_on() {
        assert_eq!(next_version("v0.7.2-beta", true).unwrap(), "v0.8.0-beta");
        assert_eq!(next_version("v0.8.0", false).unwrap(), "v0.8.1-beta");
        for wrong in ["none", "v0.1.1-beta1", "1.2.3", "v1.2", "v1.2.3-rc", "v1.2.3\n"] {
            assert!(next_version(wrong, true).is_err(), "{wrong:?}");
        }
    }

    #[test]
    fn worktrees_have_names() {
        let list = "worktree /dev/TomzopoTools\nHEAD abc\nbranch refs/heads/main\n\nworktree /trees/topaz-lake/TomzopoTools\nHEAD abc\nbranch refs/heads/fix/rings\n\nworktree /trees/main-menu\nHEAD abc\ndetached\n";
        let all = parse_worktrees(list);
        let names: Vec<_> = all.iter().map(|w| (w.name.as_str(), w.branch.as_deref())).collect();
        assert_eq!(names, [("main", Some("main")), ("topaz-lake", Some("fix/rings")), ("main-menu", None)]);
        assert_eq!(find_worktree(&all, "fix/rings"), Some(&all[1]));
        assert_eq!(find_worktree(&all, "nothing"), None);
    }

    #[test]
    fn strings_are_quoted_for_lua() {
        assert_eq!(lua_string(r#"a "b" \c"#), r#""a \"b\" \\c""#);
    }
}
