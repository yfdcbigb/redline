# Redline demo video: narration script (draft)

Duration 208.1 s (3:28.1). Voice: Piper TTS, en_US-ljspeech-high (offline, length-scale 0.84). 1920x1080, 30 fps.
Live pages captured from https://onyx.testnets.gno.land on 2026-12-06 (UTC+8). Terminal segments: the timelock/signature part replays
docs/onyx-demo-log.md (no new transactions); the CLI part shows real output of read-only `redline pkgdiff` / `redline push` dry run against onyx-1, lightly abbreviated.

## 00:00–00:12  Title

_Visual: card cards/title.png_

- [00:00.9] This is Redline: version control, review and signatures for DAO charters, inside a gno.land contract.
- [00:07.9] It's an independent hackathon project, not an official Gno.land product.

## 00:12–00:31  The problem

_Visual: card cards/problem.png_

- [00:12.5] A DAO's charter or bylaws is usually an opaque blob: a PDF on a website, or a hash of one stored on chain.
- [00:20.3] Nobody can see on chain what changed, who wrote which clause, who approved it, or which exact text a member agreed to.
- [00:27.3] Redline turns that document into a live repository on gno.land.

## 00:31–00:59  Why Gno

_Visual: card cards/whygno.png_

- [00:31.4] Why Gno? The contract source is on chain, so members can audit the rules they sign under.
- [00:37.2] Realms render Markdown, so every diff, blame and merge request is a web page served by the contract itself.
- [00:44.1] Crossing calls give every commit, review and signature an authenticated author and a block height.
- [00:50.3] And gas is cheap enough to run diff, merge and blame on chain: a one-line amendment costs about 0.02 GNOT in fees.

## 00:59–01:07  Live: Redline home

_Visual: pan shots/home.png — LIVE on onyx-1 · redline/v0 home_

- [00:59.7] Everything here is live on the onyx-1 testnet: the Redline realm's home page, rendered by gnoweb, with a form for every action.

## 01:07–01:19  Live: demo charter repo

_Visual: pan shots/repo.png — LIVE · demo repo …/charter_

- [01:07.9] The demo repo holds a community charter: four branches, eight commits, and three signatures.
- [01:13.8] Each signature records the exact version a member signed, and turns stale as soon as main moves on.

## 01:19–01:25  Live: commit graph

_Visual: pan shots/graph.png — LIVE · /-/graph_

- [01:20.2] The commit graph is an SVG drawn by the contract, including both merges.

## 01:25–01:32  Live: word-level redline

_Visual: pan shots/diff.png — LIVE · /-/diff/0c6066b1..main_

- [01:25.8] This is the redline from version one to main: line hunks, plus a word-level view of what was deleted and inserted.

## 01:32–01:36  Live: blame

_Visual: pan shots/blame.png — LIVE · /-/blame/main/CHARTER.md_

- [01:32.7] Blame shows which commit and which author wrote every line.

## 01:36–01:41  Live: merge requests

_Visual: pan shots/mrs.png — LIVE · /-/mrs_

- [01:36.7] Changes arrive as merge requests, with the three-way merge computed on chain.

## 01:41–01:48  Live: merge request !1

_Visual: pan shots/mr1.png — LIVE · /-/mr/1_

- [01:41.7] Merge request one lowered the annual contribution. Two stewards approved it, and it was merged as a two-parent commit.

## 01:48–02:01  Timelock policy and merge checks

_Visual: pan shots/mr3.png — LIVE · /-/mr/3 (open)_

- [01:49.2] Merging is governed by a policy. The demo repo requires a 40-block timelock after the last change, and approvals from two of three reviewers.
- [01:57.3] The merge request page shows each rule and its current state.

## 02:01–02:36  Timelock and signature enforcement (log replay)

_Visual: states cards/tl__

- [02:01.4] Here's what happened on onyx. With both approvals in, the merge was refused: timelock, 33 more blocks.
- [02:08.5] 114 seconds later the lock opened, and the same merge succeeded.
- [02:13.6] A signature pins one exact commit. The charterdao realm lets only members who signed the current charter vote, by calling HasSignedHead across realms.
- [02:21.7] So after the merge, Carol's vote was rejected: she had signed version one, but the head was version four. She signed again, and could vote.
- [02:29.8] The full onyx demo ran 48 steps: 39 succeeded, and 9 were rejected by design.

## 02:36–02:47  Live: charterdao

_Visual: pan shots/dao.png — LIVE · r/…/charterdao_

- [02:36.4] charterdao's page shows who signed which version, and who may vote right now.
- [02:41.4] It even embeds the latest amendment as a redline, rendered by the Redline realm through a cross-realm call.

## 02:47–03:06  The CLI: pkgdiff and push

_Visual: states cards/cli__

- [02:48.0] Redline also ships an off-chain CLI written in plain Go.
- [02:52.2] pkgdiff compares two published package versions with read-only queries, addressing gno issue 6455.
- [02:59.2] push diffs a local file against the branch head, plans the smallest Patch or Commit transaction, and prints the gnokey command.

## 03:06–03:28  Closing

_Visual: card cards/closing.png_

- [03:07.1] Redline comes with 69 Gno tests and 23 Go tests, all passing.
- [03:12.5] Building it also produced two upstream pull requests to gnolang/gno: 6581 and 6582.
- [03:20.3] The code, the onyx logs and a step-by-step try-it guide are on GitHub. Thanks for watching.
