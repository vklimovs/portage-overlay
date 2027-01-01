# vklimovs' Portage overlay

Personal Gentoo overlay: network monitoring and security tooling, directory
services, backup infrastructure, and the libraries those pull in. Everything
here is missing from ::gentoo or patched locally. EAPI 8 throughout, one
profile, one maintainer.

## Using it

```sh
eselect repository add vklimovs git https://github.com/vklimovs/portage-overlay.git
emaint sync -r vklimovs
```

Packages are `~amd64` (some also `~x86` or `~arm64`), so most need an entry in
`/etc/portage/package.accept_keywords`.

Hosts synced by the ansible procedure deliberately name the repos.conf section
`local` while `profiles/repo_name` says `vklimovs`, so packages show as
`::local` in `emerge` output and the VDB.

## How this overlay differs from ::gentoo

Ebuilds follow the [devmanual](https://devmanual.gentoo.org/) and the
[QA policy guide](https://projects.gentoo.org/qa/policy-guide/). Only departures
are recorded here: rules the overlay tightens, and rules written for a
multi-arch, multi-maintainer tree that a single-profile personal overlay meets
differently.

**Stricter.**

- *Every ebuild change is a new revision.* A pushed ebuild is never edited in
  place, not even for a comment or a typo. A change to it, to its `files/` or to
  its vendor tarball renames it to the next `-r<n>`, or to a new version.
  Portage rebuilds for a new revision, not for an edit, so hosts would keep the
  old build. Unpushed commits share one revision. Live (`-9999`) ebuilds are
  edited in place, since they are rebuilt on request.
- *Unbundling is policy,* not per-package judgment:
  [UNBUNDLING.md](UNBUNDLING.md), with `net-analyzer/zeek` as the reference
  implementation.

**Adapted to local conditions.**

- *Keywords, not stabilization.* Packages stay `~arch`, with no arch team or
  stabilization workflow, so `PotentialStable` is off. Only `acct-*` packages
  are stable, through the keywords their eclasses set.
- *One profile is the QA target.* Only `amd64/23.0/desktop/plasma/hardened` is
  configured and built against, so other profiles' findings belong upstream.
  `NonsolvableDepsInDev` is off: the zeek/nodejs failure it reports is in the
  `amd64/23.0/x32` dev profile, and the fix belongs in Gentoo's x32
  `package.use.mask`.
- *`package.mask` blocks carry rationale, not attribution:* the reason and the
  atom. With one maintainer, git holds the rest.
- *Thin manifests.* `Manifest` files list only distfiles (no `EBUILD`, `AUX` or
  `MISC`), refreshed with `ebuild <cat>/<pn>/<pn>-<ver>.ebuild manifest`
  whenever distfiles change.

## Maintenance standard

- **Evidence, not assertion.** `<dev-libs/reproc-14.2.5` exists because 14.2.5
  broke Spicy (see reproc below), not because a bundled copy was older. Patch
  naming came from counting the live tree: 13,876 patches, 86.8% versioned.
- **Mechanism, not intention.** `src_prepare` deletes every vendored tree not on
  an explicit allowlist, as zeek's `keep_bundled` does under `auxil/` and
  `3rdparty/`, and fails the build on anything new or stale (UNBUNDLING.md
  §5.2).
- **Diagnose, don't dismiss.** pkgcheck findings are traced to a cause.
  `UnusedInherits: bash-completion-r1` was real: that eclass is now a shim whose
  entire body is `inherit shell-completion`, so ebuilds here inherit
  `shell-completion` directly.
- **Verify, don't reason.** Build tests run under real `FEATURES="sandbox
  network-sandbox"`: an unsandboxed `ebuild` run once passed llama-cpp that
  `emerge` failed on a build-time npm/HuggingFace fetch. Edited patches are
  re-dry-run against the pinned tarball, however cosmetic the edit.
- **Write it where it's enforced.** Exceptions are `keep_bundled` entries in the
  ebuild, not a document that can drift from the build (UNBUNDLING.md §8).
- **Terse artifacts.** Subject-only commits, docs linking upstream rules instead
  of restating them, and ebuild comments carrying only what the code cannot say
  for itself, next to the line responsible rather than in a document nobody
  opens.
- **Precedent before patches.** A quirk of Gentoo's layout gets the fix ::gentoo
  already uses. Patching upstream is the last resort, and remaining gaps are
  reported upstream, not carried here.
- **Unused blobs go.** A prebuilt binary that cannot be rebuilt from source is
  removed when nothing needs it: vale drops its Typst reader rather than ship
  the prebuilt `typst.wasm`.
- **Correct over conventional.** CAF is packaged as the fork zeek actually uses,
  pinned (see zeek-caf below).

## Conventions

| | |
| --- | --- |
| Copyright header, ebuilds | Exact copy of the live `header.txt` (`# Copyright <current year> Gentoo Authors`), not `skel.ebuild`'s `1999-YYYY`. |
| Init and conf.d files | `files/<service>.initd` and `files/<service>.confd`, named for the installed service, never for a revision. An init script opens with the shebang, the copyright and licence lines and a blank line. Its years run from the file's creation to its last change, as pkgdev writes them, and a copy keeps ::gentoo's first year. A conf.d file takes no header. The init script is installed first, with the name written out: `newinitd "${FILESDIR}"/<service>.initd <service>`. |
| Comments | Ultra-terse, two kinds only. A *why*: the reasoning behind a constraint a reader could not infer (a pin, a CVE ID, an upstream issue gating a workaround, a gated automagic dependency). A *gotcha*: behavior neither upstream's docs nor the failure would reveal, like a cmake variable that is silently a no-op. Never a restatement of what the line does, never the obvious. Vendor-tarball recipes are instructional, neither kind. Ordinary sentences, not fragments joined by semicolons. |
| `LICENSE` | The main software's licence only, departing from [PG0704](https://projects.gentoo.org/qa/policy-guide/other-metadata.html): vendored code, bundled assets and embedded data are not listed, except a library compiled in because the system's cannot be linked (edk2's OpenSSL). Ebuilds older than this rule still list them. |
| `SLOT` | Literal (`SLOT="0/0.18.5"`, never `0/$(ver_cut 1-3)`): package-manager metadata is written out, not computed. |
| Version bounds | Verified requirements only, as UNBUNDLING.md §5.3 defines them. |
| Patches | `${P}-description.patch`, with the version the patch was written against. A bump keeps the old name unless the patch was actually regenerated. |
| Keywords | `~amd64` by default. `KEYWORDS=""` for live and pinned-commit VCS ebuilds, which also avoids `VisibleVcsPkg`. |
| Snapshots | Real PVs: `_p<YYYYMMDD>` at a pinned commit, `_pre<n>` for upstream build numbers, never `-9999`. A newer same-day commit is a new revision of the same PV, without a time suffix. |
| Admin state | Ebuilds don't guard against admin choices, like an eselected PHP or a leftover old slot. Those are fixed on the host. |
| `metadata.xml` | vklimovs as sole maintainer, plus `<upstream><remote-id>` wherever there is an upstream release axis (all but `acct-*` and `sec-keys/*`). |
| Build-time network | Never. Disable the feature first (`-DLLAMA_BUILD_UI=OFF`), and use a vendor tarball only if it is load-bearing. |
| Line length | 80 columns in ebuilds, support files, docs and commit messages (subjects within 72), except an unsplittable URL, dependency atom or crontab entry. |

### Vendor tarballs

Source material upstream's release tarball lacks comes from this overlay's
GitHub releases, one sidecar per version: Go module trees for the `go-module`
eclass (zrepl, filebeat), composer trees (composer, librenms, phpldapadmin), and
zeek's unbundling patch series.

```
https://github.com/vklimovs/portage-overlay/releases/download/${P}-vendor.tar.xz/${P}-vendor.tar.xz
```

Each tarball's commands sit in a comment block above `SRC_URI`, under a header
line ending in `generate the vendor tarball:`, by which
`scripts/upload_vendor_tarballs.sh` finds them, re-runs them in a throwaway
directory and uploads the result. Upload before pushing the ebuild and confirm
with `--published`, since a pushed ebuild with a missing asset cannot be
fetched.

## Working on it

The first line below is a gate and must print nothing, but it sees only ebuilds,
not a changed `files/` entry or vendor tarball. The rest is the ideal: a typo
fix needs no build test. Take the steps a change earns, and know which you
skipped.

```sh
git diff --diff-filter=M --name-only @{u} -- '*.ebuild' ':!*-9999.ebuild'
ebuild <pkg>.ebuild manifest       # refresh distfile digests
ebuild <pkg>.ebuild clean install  # phase loop; proves nothing about sandboxing
emerge -1 <pkg>                    # real FEATURES="sandbox network-sandbox"
eoldnew <pkg>                      # bumps: file-list and SONAME regressions
qa-vdb <pkg-version>               # RDEPEND vs DT_NEEDED; blind to dlopen deps
pkgcheck scan <cat/pkg> ...        # only this form sees uncommitted work
pkgcheck scan --commits            # after committing, before pushing
pkgdev commit -s && pkgdev push --pull
```

`eoldnew`, `qa-cmp` and `qa-vdb` (`app-portage/iwdevtools`) read the VDB and
compare built images, so they run where the merge runs, not beside the checkout.
Regenerating the composer, librenms and phpldapadmin vendor tarballs needs a PHP
toolchain, and phpldapadmin's needs npm too.

Full merges and runtime checks happen in the `gentoo-jail` sandbox, whose README
covers the mechanics. Its seccomp policy kills any process making an unlisted
syscall, so when a service dies silently there, first check the host's `dmesg`
(root needed) for the only trace, an `audit: type=1326 ... syscall=N` line.

`metadata/pkgcheck.conf` enables URL checks (`net`, `timeout = 30`) and the two
disables above, so `pkgcheck scan` needs no flags. It exits 0 regardless: gate
scripts on `--exit error`, which leaves out warnings such as `DeadUrl`. With
`net` on, those depend on remote hosts answering, and a long `CRATES` list
reliably draws read timeouts from a throttling mirror.

## Package notes

- **zeek** — most small C and C++ library packages here exist only as its
  unbundling targets, maintained rather than warehoused (UNBUNDLING.md's
  appendix maps each to the tree it replaces). Feature lines (x.1, x.2) lose
  support the moment the next appears, so only the two LTS lines are carried:
  the current 9.0.x, and the outgoing 8.0.x, which upstream maintains for one
  more feature release after a new LTS. `git replay` moves the branch it
  replays, so when rebasing the unbundle series (UNBUNDLING.md §5.1), copy
  `unbundle-<old>` to `unbundle-<new>` and replay the copy. The WebSocket btests
  need `dev-python/websockets`, which the test dependencies omit, and are
  silently skipped without it. Zeek runs as `zeek`, which the OpenRC service and
  the cron job reach through `capsh`. On 9.0.x, upstream's systemd generator
  writes its logs and spool under `/usr/var`, not `/var`. Broker, and with it
  `dev-libs/zeek-caf`, is built unconditionally through 9.0.x. Upstream plans,
  in 9.0.0's NEWS, to make it a build-time opt-in during the 9.x cycle, so 10.0
  should be the first LTS line that can drop it.
- **zeek-caf is not caf.** `dev-libs/zeek-caf` is zeek's own CAF fork at 0.18.5,
  pinned to the commit Broker expects. `dev-libs/caf` is upstream CAF 1.2.0.
  They share a SONAME line and install paths, so zeek-caf carries
  `RDEPEND="!dev-libs/caf"` and the two cannot coexist. Not consolidation
  candidates. Each zeek line pins a different CAF commit, hence one zeek-caf
  version per line, each zeek ebuild depending on its own with `~`.
- **reproc** — `>=dev-libs/reproc-14.2.5` is masked: that release made
  `reproc::event::source::process` by-value and broke zeek's Spicy, which pins
  `<14.2.5`.
- **librenms** — the prebuilt composer vendor tarball is a decision, not
  laziness: ~125 production packages (Laravel 12, ~32 Symfony 7 components,
  against the three Symfony 3.4 components ::gentoo ships), and upstream is
  composer-coupled. `LibreNMS/Validations/Dependencies.php` runs `composer
  install --dry-run` and reports drift as failure, and Laravel auto-discovery
  reads `vendor/composer/installed.json`. Debian has no package, and the one
  Fedora COPR bundles the same prebuilt vendor dir. Code stays at
  `/opt/librenms` because upstream hard-codes that path in its cron, systemd and
  logrotate files. Writable state moves to `/var/{lib,cache,log}/librenms` and
  `/etc/librenms` via relative in-tree symlinks.
- **Elastic stack** — `elasticsearch`, `kibana-bin` and `filebeat` move in
  lockstep, since Kibana requires the matching Elasticsearch. Kibana's launcher
  exits unless `process.version` exactly matches `engines.node` in its
  `package.json`, a version ::gentoo often lacks. Every launcher script exports
  upstream's bypass, `UNSAFE_DISABLE_NODE_VERSION_VALIDATION`, so the
  `~net-libs/nodejs` pin tracks what ::gentoo carries. Elasticsearch bundles
  Intel MKL, so it needs `ISSL` accepted alongside `Elastic-2.0`.
  `/etc/elasticsearch` is root:elasticsearch 2750 with 0660 files, and the
  root-run keystore step relies on the setgid bit to leave a keystore the
  service can read. `emerge --config` runs upstream's security
  auto-configuration for TLS. The elastic user's password is set after the first
  start with `elasticsearch-reset-password`, so it never reaches Portage's logs.
  `LICENSE` lists are derived, not copied: kibana's from every
  `node_modules/*/package.json` plus www-client/chromium's set for the bundled
  headless_shell, elasticsearch's from the licence files in every jar and what
  each native binary links in (its NOTICE.txt misses some), filebeat's from `go
  version -m` on the built binary mapped to the vendored licence files.
  Filebeat's tests skip the udp input, whose `TestInput` fails about one run in
  ten, and the journald input, whose tests need journalctl.
- **grafana-bin** — a copy of ::gentoo's ebuild in which 13's bundled plugins,
  which hold the core datasources, load: they are executable, unmodified and
  linked where the wrapper looks. It also installs `/etc/grafana/provisioning`
  and lists the plugins' open licences. Its init and conf.d files follow
  Conventions. It otherwise keeps ::gentoo's text to stay diffable, and goes
  once the plugins load with ::gentoo's.
- **edk2** — a hardened OVMF for x86-64 alone, built from upstream's release
  tarball and OpenSSL's. It replaces `::gentoo`'s package and leaves out part of
  it: the other architectures, the 2 MiB, qcow2 and `qemuvars` images, and
  `Shell.efi`. The images are 4 MiB and raw, as libvirt refuses a raw variable
  store with a qcow2 template. The stack protector covers the DXE phase and all
  after it. `OVMF.stateless.fd` serves SEV guests, and builds to the same bytes
  with the same toolchain, as their launch measurement covers it. `USE=minimal`
  supports only virtio-blk disks, virtio-gpu video, PS/2 input and a serial
  console. At each bump, read the diff of `OvmfPkgX64.dsc` and `.fdf`, since a
  release adds drivers unannounced, and sort new ones into `minimal.patch`.
  Compare stateless builds of both USE settings from two directories whose paths
  differ in length, at two job counts. Emulation never reaches the SEV code, so
  boot that image under SEV-ES, and under SEV-SNP with a TPM. edk2 also ships
  headers and file lists generated from the OpenSSL it pins: at an OpenSSL bump,
  run `CryptoPkg/Library/OpensslLib/configure.py` and read what changes. At a
  bump of the revocation lists, read the README of their folders, since a new
  tag can carry a list that is frozen.
- **nsjail** — built against `dev-libs/kafel` (packaged here) instead of its
  bundled copy.
- **llama-cpp** — `-DLLAMA_BUILD_UI=OFF` skips the web UI's npm build and
  `-DLLAMA_USE_PREBUILT_UI=OFF` the HuggingFace download of prebuilt assets that
  silently replaces it, so llama-server ships without the UI instead of fetching
  at build time. Vulkan is off for the same reason: since 1.2.0 its backend
  builds shaderc, glslang and SPIRV-Tools fetched from GitHub. Its four
  `UncheckableDep` results are a pkgcore limit, not a defect: `ROCM_USEDEP`
  expands to 21 conditional `amdgpu_targets_*(-)?` deps, and pkgcheck bails on
  transitive-USE atoms past 16, gated on its own
  `_TRANSITIVE_USE_ATOM_BUG_IS_FIXED`. The atom is rocm.eclass's documented
  form, so this clears upstream or not at all.

## Scripts

### `scripts/check_versions.py`

Lists every carried version and compares it with the latest upstream release
from each `metadata.xml`'s `<remote-id>`. A package counts as current when any
carried version has caught up, so an older line kept beside the newest does not
read as outdated. Versions masked in `profiles/package.mask` are marked as
masked. A release bundled from another GitHub repository gets its own row, held
to its own release line unless it is a raw file. Only GitHub, PyPI and Codeberg
are probed, packages without a remote-id are skipped, and snapshot ebuilds diff
their pinned commit against upstream HEAD instead of comparing versions.

```sh
python scripts/check_versions.py
python scripts/check_versions.py --no-pass   # skip pass(1) token lookup
```

The GitHub token comes from `$GITHUB_TOKEN`, then `pass show
Github/portage-overlay-releases`, else requests are unauthenticated (60 req/hr).

### `scripts/upload_vendor_tarballs.sh`

Builds and uploads the vendor tarballs described above, refusing any that
mismatch the Manifest.

```sh
scripts/upload_vendor_tarballs.sh                # all packages
scripts/upload_vendor_tarballs.sh sys-fs/zrepl   # one package
scripts/upload_vendor_tarballs.sh --dry-run      # rehearse only
scripts/upload_vendor_tarballs.sh --force        # re-upload existing
scripts/upload_vendor_tarballs.sh --verify       # rebuild and compare only
scripts/upload_vendor_tarballs.sh --published    # check the released assets
scripts/upload_vendor_tarballs.sh --from DIR     # upload builds made elsewhere
scripts/upload_vendor_tarballs.sh --yes          # skip the recipe confirmation
```

The token comes from `--token`, then both sources above (`--no-pass` skips
pass). Only uploading needs one.

## Maintainer

Vjaceslavs Klimovs &lt;vklimovs@gmail.com&gt;
