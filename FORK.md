# sesameos/nixpkgs fork

This repository is the SesameOS fork of [NixOS/nixpkgs](https://github.com/NixOS/nixpkgs). It
carries a small stack of commits on top of upstream and publishes three rolling branches from which
downstream flakes (braincraftio/konductor, the usrbinkat home-manager flake) build. This file is
the operating manual for the fork. It is a carried commit on every `sesameos/*` branch.

## Rules

1. **Build only from `github:sesameos/nixpkgs`.** No downstream flake references
   `github:usrbinkat/nixpkgs` or any other personal fork. `usrbinkat/nixpkgs` is a contributor
   fork used for upstream pull requests only.
2. **The carry is a superset, minus what upstream supersedes.** Every capability the fork carries
   is kept until upstream provides it. When upstream provides part of it, the carried commit is
   reduced to the remaining delta over upstream's code: upstream's structure, attributes and fixes
   stay, and the fork's additions are layered on. A commit is dropped only when upstream provides
   all of its capability. Never resolve a conflict by picking one side.
3. **Upstream is the base, never the subject of edits.** No commit on a `sesameos/*` branch
   modifies upstream history; the carry is always a linear stack on top of an upstream channel
   revision.
4. **Every published revision is tagged.** Rebasing rewrites branch heads; tags keep every
   revision a downstream `flake.lock` may pin reachable on GitHub.
5. **Upstream contribution is deferred.** No pull requests to NixOS/nixpkgs are opened for the carry
   during the bootstrap phase. The carry shrinks as upstream independently provides what it
   carries. Commits stay in upstream form (one package per commit, nixpkgs conventions) so they can
   be submitted later.
6. **Upstream fixes ahead of the channel are carried, not waited for.** When the base breaks a
   package the fork or a consumer needs and upstream `master` already fixes it, carry that commit
   with `git cherry-pick -x` (the trailer names the upstream commit). The rebase onto a channel
   revision that contains it empties the cherry-pick; drop it then and record it in the superseded
   log.

## Upstream branch layout (NixOS/nixpkgs)

| Pattern | Purpose |
|---|---|
| `master` | development; `lib.version` is the next release |
| `staging`, `staging-next`, `staging-nixos` | mass-rebuild integration feeding `master` |
| `release-YY.MM` | stable release branch |
| `staging-YY.MM`, `staging-next-YY.MM`, `staging-nixos-YY.MM` | mass-rebuild integration per release |
| `nixos-unstable`, `nixos-unstable-small`, `nixpkgs-unstable` | channels: advanced by Hydra after its tests pass and the binary cache is populated |
| `nixos-YY.MM`, `nixos-YY.MM-small`, `nixpkgs-YY.MM-darwin` | stable channels, advanced by Hydra |
| `backport-<PR>-to-<branch>`, `revert-<PR>-*` | bot-created |
| `gh-readonly-queue/<branch>/pr-*`, `dependabot/*` | GitHub merge queue, Dependabot |
| other unprefixed names | ad-hoc topic branches |

Upstream uses no `sesameos/` prefix. All fork branches and tags live under `sesameos/`. Never
create a branch named exactly `sesameos`: a ref `sesameos` and refs `sesameos/*` cannot coexist.

## Fork branches

### Bootstrap phase (current)

All three branches track upstream `nixos-unstable` and point at the same published nightly
revision: every publication moves `sesameos/nightly`, `sesameos/stable` and `sesameos/lts`
together, each with its own dated tag. `stable` and `lts` leave the bootstrap phase individually
when they meet their stable and lts criteria. The criteria and the decision to leave the bootstrap
phase are recorded in this file before either branch moves to the target model below.

### Target model

| Branch | Base | Advances | Consumers |
|---|---|---|---|
| `sesameos/nightly` | upstream `nixos-unstable` | operator-run rebase of the carry; never automated, since conflicts, supersession and test failures need judgment | konductor `main` (and through it the usrbinkat home-manager hosts), early breakage detection |
| `sesameos/stable` | a `sesameos/nightly` revision | promotion after the verification gate passes | consumers that want promoted revisions only |
| `sesameos/lts` | upstream `nixos-YY.MM` (newest stable release) | rebase of the backported carry; moves to the next release after it has shipped and the carry passes the gate on it | hosts that need the stable release |

Base on the channel branches, never on `master` or `release-YY.MM`: channel revisions have passed
Hydra and are in `cache.nixos.org`, so only carried packages and their dependents build locally.

`lib.version` follows the base. `nightly` and `stable` carry the unstable version (27.05 at the
time of writing); `lts` carries its release version (26.11). Downstream flakes pair them with
home-manager, nix-darwin and system-manager on the matching branch: their default branches for
unstable, `release-YY.MM` / `nix-darwin-YY.MM` / `release-YY.MM` for `lts`. Each of those asserts
the nixpkgs release and fails evaluation on a mismatch.

`master` on the fork mirrors upstream `master` and carries nothing.

### Release flow (target model)

What the fork ships once the bootstrap phase is over. During bootstrap, `stable` and `lts` sit on
the published nightly revision instead of their own paths.

```text
                         NixOS/nixpkgs (upstream)
                 ┌───────────────┴────────────────┐
                 │                                │
        nixos-unstable                     nixos-YY.MM
     (Hydra-tested, cached)          (newest stable channel)
                 │                                │
   operator rebases carry (superset         rebase backported carry
   minus superseded; drop or                (adapted or excluded per
   reduce what upstream absorbed)            carry inventory)
                 │                                │
                 ▼                                ▼
       ┌──── gate ────┐                  ┌──── gate ────┐
       │ nixpkgs-review                  │ nixpkgs-review
       │ (carried pkgs + dependents      │ against nixos-YY.MM
       │  + passthru.tests, verified     │
       │  against the store)             │
       └──────┬───────┘                  └──────┬───────┘
              ▼                                 ▼
   sesameos/nightly ──tag──▶ sesameos/nightly/YYYY-MM-DD
        │     │                                 │
        │     │ promote: move branch to an      ▼
        │     │ already-tagged nightly    sesameos/lts ──tag──▶ sesameos/lts/YY.MM/YYYY-MM-DD
        │     │ revision (no rebase)            │
        │     ▼                                 │
        │   sesameos/stable ──tag──▶ sesameos/stable/YYYY-MM-DD
        │     │                                 │
════════╪═════╪═════════════ fork boundary ═════╪═══════════════════════
        │     │  consumers lock on their own    │
        │     │  schedule, validate in their    │
        │     ▼  own repo                       ▼
        │   promoted-only consumers       hosts needing a stable release
        │                                 (paired with home-manager /
        ▼                                  nix-darwin / system-manager
   braincraftio/konductor                  release-YY.MM branches)
   (nixpkgs.url = sesameos/nightly;
    home-manager default branch)
              │
              ▼
   home-manager flake (usrbinkat)
   nixpkgs.follows = konductor/nixpkgs,
   home-manager.follows = konductor/home-manager
   rtk engine opt-in in mkKonductorModules
              │
     ┌────────┼─────────┬──────────────┐
     ▼        ▼         ▼              ▼
   quartz   sting   katmorg-csl   cisco (nix-darwin)

        side channel, upstream contribution (deferred):
        carried commit ─▶ usrbinkat/nixpkgs branch ─▶ PR to NixOS/nixpkgs
                 └── merged upstream ─▶ next rebase drops or reduces it
                                        ─▶ superseded log in FORK.md
```

`YYYY-MM-DD` is the publication date in UTC (`date -u +%F`); a second publication on the same day
appends `.N`.

## Tags

| Tag | Points at |
|---|---|
| `sesameos/nightly/YYYY-MM-DD` | each published `sesameos/nightly` head |
| `sesameos/stable/YYYY-MM-DD` | each promoted `sesameos/stable` head |
| `sesameos/lts/YY.MM/YYYY-MM-DD` | each published `sesameos/lts` head |

A second publication on the same day appends `.N` (`sesameos/nightly/2026-12-26.1`). Tags are never
moved or deleted. A `flake.lock` pins `rev` and `narHash`; after a force-push the previous head is
reachable only through its tag. Without the tag, GitHub may garbage-collect the commit and a fresh
machine cannot fetch the locked revision.

## Remotes

```text
origin    https://github.com/sesameos/nixpkgs.git
upstream  https://github.com/nixos/nixpkgs
usrbinkat https://github.com/usrbinkat/nixpkgs.git   # upstream pull requests only
```

## Procedures

All commands use `git -C <checkout>`; `$R` below is the checkout path.

### Refresh the carry (nightly)

```sh
git -C "$R" fetch upstream
git -C "$R" fetch origin --tags
git -C "$R" switch sesameos/nightly
git -C "$R" rebase -i upstream/nixos-unstable
```

`rebase upstream/nixos-unstable` replays only the carry when the current base is an ancestor of
the new channel revision, which holds in steady state. When the carry sits on any other upstream
revision (first move onto the channel, or a base on `master`), name the old base explicitly so no
upstream commits are replayed:
`git -C "$R" rebase -i --onto upstream/nixos-unstable <old-base>`.

For each conflict, apply rule 2: read upstream's current file and the carried commit, write the
file as upstream's version plus the carried capability, keep upstream's improvements. Record the
reduction in the commit message. When a carried commit becomes empty, upstream contains all of it:
`git -C "$R" rebase --skip` and record it in the superseded log below.

Before publishing, check every carried commit for supersession even when it applied cleanly:
upstream may have added the same capability in a different file or under a different name.

```sh
git -C "$R" log --format='%h %s' upstream/nixos-unstable..HEAD
```

For each package a commit touches, compare `version`, options and outputs against
`upstream/nixos-unstable`. For each NixOS module or test, check `nixos/modules/module-list.nix` and
`nixos/tests/all-tests.nix` upstream.

Then run the verification gate, publish and tag:

```sh
git -C "$R" tag "sesameos/nightly/$(date -u +%F)"
git -C "$R" push --force-with-lease origin sesameos/nightly "sesameos/nightly/$(date -u +%F)"
```

### Promote to stable

Promotion moves `sesameos/stable` to an already-published, already-tagged nightly revision. It
never rebases.

```sh
git -C "$R" fetch origin --tags
git -C "$R" push --force-with-lease origin "sesameos/nightly/YYYY-MM-DD^{commit}:refs/heads/sesameos/stable"
git -C "$R" tag "sesameos/stable/$(date -u +%F)" "sesameos/nightly/YYYY-MM-DD^{commit}"
git -C "$R" push origin "sesameos/stable/$(date -u +%F)"
```

Downstream flakes are not part of the fork's process. Each consumer adopts a new revision on its
own schedule by updating its `nixpkgs` lock, and validates that update in its own repository; a
downstream failure is fixed downstream, or, when it exposes a defect in a carried commit, by a new
nightly through the normal refresh and gate.

### Refresh lts

```sh
git -C "$R" fetch upstream
git -C "$R" switch sesameos/lts
git -C "$R" rebase -i upstream/nixos-YY.MM
```

A carried commit that depends on unstable-only changes is adapted for the release or excluded from
`lts`, and the exclusion is listed in the carry inventory. Gate, tag
`sesameos/lts/YY.MM/YYYY-MM-DD`, push with `--force-with-lease`.

Moving `lts` to a new release: rebase the `lts` carry onto `upstream/nixos-<new>`, pass the gate,
publish. Consumers of `lts` move to it on their own schedule, together with their home-manager /
nix-darwin / system-manager release branches.

### Verification gate

A revision is published only when nixpkgs-review passes on its committed head. The gate covers
what the fork carries, every package whose output the carry changes (the carried packages and
their dependents) and their `passthru.tests`, and nothing downstream:

```sh
cd "$R"
nix run nixpkgs#nixpkgs-review -- rev HEAD -r upstream -b nixos-unstable \
  --no-shell --tests --print-result --build-graph nix > nixpkgs-review.log 2>&1
```

`rev` reviews committed state only: commit every change before running it. It checks out the
`upstream/nixos-unstable` revision and merges `HEAD` onto it; the merge summary at the top of the
log lists every carried file and must match the carry inventory. `--tests` builds
`nixosTests.nfs4.gssproxy` through gssproxy's `passthru.tests.nfs4-gssproxy`; a carried NixOS
module or test that no changed package lists in `passthru.tests` needs that entry added.

Judge the result against the store, not the report's labels: the report has listed packages under
"failed to build" whose outputs built, and it exits 0 when builds fail. Ask Nix what is still
unbuilt:

```sh
xargs -a ~/.cache/nixpkgs-review/rev-<sha>/derivations nix build --dry-run --no-link
```

Every target listed under "will be built" failed; `nix log <drv>` shows why. A failed carried
package blocks publication. A failed dependent blocks it unless the failure is upstream's: the
failing derivation is identical on the unmodified base, or the same package fails there too.

rtk and fastmcp_4 build with `doCheck = false`: on konductor's runners every failure of their
upstream suites came from timing or the build sandbox, none from packaging. The builds keep rtk's
version check, fastmcp's import check and mcp-nixos' own suite. The full suites are
`rtk.tests.withCheck` and `mcp-nixos.tests.fastmcp`, which `--tests` builds here. A failure there is
investigated; one that is only timing or sandbox does not block publication. The cost: consumers no
longer run these suites, and on aarch64-linux and aarch64-darwin nothing does.

The gate builds x86_64-linux only. aarch64-darwin, which cisco runs, is first built by konductor's
CI after it locks a new nightly, so a published revision can still fail there.

On a channel base, everything but the carried packages, their dependents and test VM configuration
comes from `cache.nixos.org`. Builds of the full package set do not run on workstations.

## Carry inventory

The carried areas on `sesameos/nightly`. Update this table in the same rebase that
changes the carry.

| Area | Commits | Upstream state | Upstream PR |
|---|---|---|---|
| maintainers | add usrbinkat; sort after usovalx | absent | — |
| gssproxy package | daemon readiness and Kerberos NFS integration | upstream has `gssproxy` 0.9.2 (`05c56af`, `--with-initscript=none`, no systemd unit). The carry layers on Linux: systemd unit with `RuntimeDirectory=gssproxy` and PID `/run/gssproxy/gssproxy.pid`, krb5 built with standalone libverto (`withVerto = true`), keyutils, example configs in `share/gssproxy`, `passthru.tests.nfs4-gssproxy`, usrbinkat maintainer. Upstream's versionCheckHook, nix-update-script, `VERTO_*` make flags, empty-directory cleanup and `platforms.all` are kept | — |
| nixos/gssproxy | NixOS module and S4U2Proxy integration test (`nixosTests.nfs4.gssproxy`) | absent | — |
| lesscpy | 0.15.1 -> 0.15.2; CLI version from package metadata | upstream at 0.15.1 | — |
| freeipa | pkg_resources removal and patchShebangs ordering; drop dead sed and shebang patching; cite makeapi/makeaci rule | absent | — |
| rtk | `withEngine`, Apache-2.0 build by default with engine opt-in; skip scheduling-dependent curl test; run `test_filter_curl_multibyte_boundary`; 1.3.0 -> 1.4.0; skip six tests that pass outside the build sandbox and fail inside it (the four ctest `caps_` ones on some runs only); license texts in `share/licenses/rtk`, `LICENSE-ENGINE` with the engine, required for redistribution through a public cache | upstream at 1.3.0 without `withEngine` | — |
| poetry | `cherry-pick -x` of upstream `10707b0` (relax findpython; poetry 2.5.3 fails `pythonRuntimeDepsCheck` against findpython 0.9.0 on the base) | on upstream `master`, not yet in `nixos-unstable` | upstream |
| anthropic | `cherry-pick -x` of upstream `71854ae` and `ffe3230` (aarch64-darwin: skip a refused-connection test that times out, allow local networking in the sandbox); fastmcp_4 pulls it into mcp-nixos' build, and Linux derivations are unchanged | on upstream `master`, not yet in `nixos-unstable` | upstream |
| lldb | `darwin.sigtool` in nativeBuildInputs on darwin for LLVM 23 and later: linking `bin/lldb` runs `xcrun codesign`, which the build lacks; lldb 21 and 22 and all Linux derivations stay identical to upstream and cached. Unverified: no darwin build of lldb 23 has run with it, and konductor uses `llvmPackages_22.lldb` on darwin, so its CI does not test it | absent; lldb 23.1.7 fails on Hydra for aarch64-darwin (build 358255468) | — |
| fastmcp 4 stack | py-key-value-aio 0.4.5 -> 0.5.0 (0.5.0 extras); uncalled-for 0.6.2 -> 0.7.0; pydocket 0.31.0 -> 0.36.3 (v<version> tags, watchfiles); fastmcp_4 4.1.8 -> 4.2.11 (dev-group test inputs, git preCheck, sandbox stdio skips, longer stdio test timeouts and two time-limited tests skipped for loaded builders); fastmcp-slim_4 code-mode on pydantic-monty_1; mcp-nixos 3.0.2 -> 3.2.2 on fastmcp_4 | mcp-nixos 3.0.2 uses fastmcp 3.4.7 on `mcp_1`, which fails `test_storage_data_structure` on the base; fastmcp_4 at 4.1.8, whose code-mode extra needs `pydantic-monty_1` and takes the default 0.0.17 unless the consumer's scope overrides it | not submitted; open PR #563493 takes the opposite layout (fastmcp 4 as default) |
| FORK.md | this file | fork-only | not for upstream |

## Superseded log

Carried work that upstream replaced. Entries are never removed.

| Date | Carried commit | Superseded by |
|---|---|---|
| 2026-12-26 | `gssproxy: init at 0.9.2, package GSSAPI credential proxy` | upstream `05c56af` `gssproxy: init at 0.9.2` (package base; the carried delta moved into the gssproxy package commit) |
| 2026-12-26 | `fix(gssproxy): remove duplicate structuredAttrs/strictDeps lines` | empty after the gssproxy package reduction |
| 2026-12-26 | `gssproxy: keep upstream changelog and empty-directory cleanup` | empty after the gssproxy package reduction |
| 2026-12-26 | `opencode, opencode-desktop: 2.5.0 -> 2.6.6` | upstream `opencode` 2.6.7 |

## History

The carry originated on `usrbinkat/nixpkgs` branch `gssproxy-package-and-module` (last head
`7236a4b`, base `f12452b`). That branch is frozen and stays, because older flakes still lock it. The
stale copy on `sesameos/nixpkgs` (`47ec31de`) is deleted; `usrbinkat/nixpkgs` keeps that revision as
`backup/gssproxy-package-and-module-47ec31de`.
