---
name: release
description: >-
  Release a new version of Tomzopo Tools: check main, draft the version and the notes, ask, then tag, publish to CurseForge and
  GitHub, and check what was published. Only for Tomzopo/TomzopoTools.
disable-model-invocation: true
---

# Release Tomzopo Tools

**Pushing a `v*` tag publishes it to CurseForge and GitHub right away**, and taking it back on CurseForge is by hand. Running this skill isn't
permission to tag or push: that is the yes in step 3, and nothing before it.

Read `CLAUDE.md` ("Working here" has the rules for versions) and the Releasing part of `README.md` first. Where they differ from this, they win.
Commands run from the repository's top folder. Keep temporary files, such as the notes, outside the repository.

## 1. Check

1. `git remote get-url origin` has to be `Tomzopo/TomzopoTools` on GitHub, and `git status --porcelain` empty. If not, stop and say so.
2. `git fetch --prune --tags origin`, switch to `main`, and `git merge --ff-only origin/main`. `HEAD` then has to be the same commit as `origin/main`. If
   `main` is checked out in another worktree, or has commits of its own, stop and ask.
3. Look for work that isn't in: `gh pr list`, and `git branch -a --no-merged origin/main`.
4. `gh workflow list` has to show Release as active, `gh variable list` has to have `CURSEFORGE_PROJECT_ID`, and `gh secret list` `CF_API_TOKEN`. Without the variable,
   the tag publishes nothing.
5. `cargo addon test` has to pass.

Say briefly where things stand, with anything from 3 that may belong in this release.

## 2. Draft

**The version:** the last one is `git describe --tags --abbrev=0 --match "v*"`. Suggest the next by the rules in `CLAUDE.md`, and ask if it's unclear, or whether
it's a beta or a full release. Only the user decides to raise the first number.

**The notes:** read every pull request merged since the last release that the new one's players have: for a full release, the last full one, so its betas' changes count too.

- They're for players: a few headings with short bullets. Leave out what players can't see. `gh release view` shows how the last ones looked.
- They're about the end result: a later pull request can undo or replace an earlier one. Check in the code that each thing is still there, and the
  names of buttons, settings and lists.
- Say if the game has to be restarted, for new files or changes to a `.toc`, and if older versions can't read something, such as shared lists.

**Not tried in game:** list, apart from the notes, what the pull requests say wasn't checked there, if it's still in. What moves players' saved data matters most.

## 3. Ask

Show the version, the full commit, the final notes and what wasn't tried in game. Say that the tag will be pushed once its checks pass, that this publishes on
CurseForge and GitHub right away, and that taking it back on CurseForge is by hand. Then wait for a clear yes to all of it.

Ask again if the version, commit or notes change after that. Fetch just before tagging: if `origin/main` has moved, go back to step 1.

## 4. Tag

1. Check `git config user.name`, `user.email`, `tag.gpgsign` and `user.signingkey` against the person's own instructions. If those say nothing about it, ask. Don't
   change the global config.
2. `cargo addon tag vX`. It runs the tests, builds `dist/TomzopoTools-vX.zip`, checks it and makes the tag.
3. `git rev-parse "vX^{commit}"` has to be the approved commit.
4. `git tag -v vX` has to say the signature is good. With an SSH key that needs a list of allowed signers, which can be a temporary file:

   ```
   echo "$(git config user.email) $(cat "$(git config user.signingkey)")" > FILE
   git -c gpg.ssh.allowedSignersFile=FILE tag -v vX
   ```

5. `cargo addon check-zip dist/TomzopoTools-vX.zip` has to pass.

If anything is wrong, stop and say what, and that nothing is published. Don't push, and ask before deleting the tag.

## 5. Publish

1. `git push origin vX`: only the tag. Never force it.
2. Find the run with `gh run list --workflow release.yml --branch vX`, which can take a moment to appear, and wait with `gh run watch ID --exit-status`. It takes about a minute.
3. Its log (`gh run view ID --log`) has to have `Uploading TomzopoTools-vX-forever.zip` to `wow.curseforge.com`, and `Success!` on the line after.

If it fails, show why, and say whether CurseForge or GitHub already has the release. Don't run it again, or move or delete the tag, without asking: it
could be published twice.

## 6. Finish

1. `gh release view vX --json isDraft,isPrerelease,assets,url`: not a draft, a pre-release only for a beta or alpha, and with `TomzopoTools-vX-forever.zip`.
2. Download that into an empty temporary folder, `gh release download vX --pattern "*.zip" --dir FOLDER`, and run `cargo addon check-zip` on it: the packager
   builds it separately from ours. If it fails, say so at once, since players can already get it.
3. Put the approved notes in place of the workflow's list of commits: `gh release edit vX --notes-file FILE`.
4. `cargo addon status` says what the person's game loads. Mention it, and don't switch it unasked.

Then report: what was published, with the link and the results of the checks, and anything left to do. End with the notes in a code block to paste into
CurseForge, which the user does by hand.
