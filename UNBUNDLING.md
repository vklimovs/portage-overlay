# Unbundling policy

This normative policy for vendored third-party code exists because the zeek
unbundling work kept raising the same judgment calls, and calls not written down
get re-litigated at every bump. MUST, MUST NOT, SHOULD and MAY are as in RFC
2119.

## 1. Position relative to Gentoo policy

Gentoo's case against bundling is
[Why not bundle dependencies](https://wiki.gentoo.org/wiki/Why_not_bundle_dependencies),
not restated here. ::gentoo tempers it with per-package judgment and `system-*`
/ `bundled-libs` USE flags, as the tree serves every arch, profile and
maintainer-bandwidth reality. None of those constraints exist here: one profile
(`amd64/23.0/desktop/plasma/hardened`), one maintainer, no stabilization
workflow. That shapes this policy twice. Obligations the tree carries for
reasons that do not apply here (staging through stabilization, arch-team
coordination, keeping a bundled path alive for profiles nothing here targets)
are dropped, and what these conditions make cheap is taken further:

- Bundling is never the default: every retained vendored tree is an allowlist
  exception (§5.2).
- No conditional bundling (`system-*` / `bundled-libs` flags), which doubles the
  test matrix and quietly makes the bundled path the real default.

Binding upstream rules:

- [PG0011](https://projects.gentoo.org/qa/policy-guide/dependencies.html):
  dependencies matching a range spanning (sub)slots carry explicit slot
  operators.
- [devmanual, Patches](https://devmanual.gentoo.org/ebuild-writing/misc-files/patches/index.html):
  small patches in `files/`, large or numerous series as a distfile.

## 2. Principles

- **P1. One copy per system.** Each third-party component exists exactly once,
  so a security fix lands once and reaches consumers by subslot rebuild, not by
  a vendored-copy audit.
- **P2. Policy is mechanism.** Review-enforced rules die at the first bump and
  build-enforced ones cannot drift, so verdicts live where the build reads them
  (§5.2).
- **P3. The library test.** Judge a vendored tree by what it is, not where it
  sits. One with its own identity, releases and a replaceable interface boundary
  is a library, to unbundle or package. Snippets and internal runtimes existing
  only within the consumer are its own source and stay, enumerated.
- **P4. Unbundled means exercised.** Done is the consumer's own test suite
  passing against system copies, not linking.

## 3. Scope

In scope, recursively: every child of a vendored-code container (`3rdparty/`,
`auxil/`, `vendor/`, `third_party/`, `external/`), every submodule and copied
snippet, and nested bundles (Spicy's `3rdparty/` inside zeek's `auxil/`).

Out of scope:

- **First-party subprojects** released with the consumer by the same upstream
  (zeek's broker, spicy, zeekctl, ...) are the package: exempt from unbundling
  but enumerated (§5.2), with their own vendored trees in scope.
- **Language-ecosystem lockfile vendoring** (Go modules, cargo, composer)
  follows the README's vendor-tarball convention. Those ecosystems pin and link
  statically by design, and Gentoo packages them accordingly.
- **Prebuilt binary packages** (`*-bin`) have no build to transform: upstream's
  bundling is inherited as shipped.

## 4. Classification

Evidence required per tree, measured and never assumed, before any verdict:

- **E1 Provenance.** Upstream identity and exact vendored commit (`.gitmodules`,
  submodule pin or imported-from header).
- **E2 Divergence.** Fork distance from the nearest upstream release (compare
  `ahead_by`/`behind_by`), measured, never taken on claim. A vendor fork at
  `ahead_by == 0` is a vanilla snapshot, not a fork, so class A or B.
- **E3 Consumption.** Whether, when and under which USE flags a tree is built:
  linked into installed artifacts, build-tool only, test only, dead or
  foreign-platform.
- **E4 Availability.** In ::gentoo at a satisfying version, packaged here, or
  unpackaged.

| Class | Definition | Verdict |
|-------|------------|---------|
| A | Pristine upstream copy, packaged in ::gentoo | MUST unbundle; depend per §5.3 |
| B | Pristine upstream copy, packaged nowhere | MUST unbundle and package here: a release if upstream releases, else a `_p` snapshot at the vendored commit or a verified same-line descendant (0 behind) |
| C-lib | Genuine fork (E2 > 0, changes consumed) passing the library test | MUST NOT stay silently bundled; package the fork itself as `${consumer}-${lib}`, a pinned snapshot of the vendored commit |
| C-src | Genuine fork failing the library test (internal runtime, churns with the consumer) | Keep bundled, enumerated with reason |
| D | Source snippets: single files or headers with no release process | Keep bundled, enumerated with reason |
| E | Not consumed on this profile: unbuilt tests/benchmarks, docs, foreign-platform code, disabled features | Delete in `src_prepare`; MUST NOT back a dependency |

Rulings:

- An upstream statement that external copies are unsupported doesn't justify
  C-src: the supported configuration is that exact code, better honored by
  packaging the fork at that exact pin (`dev-libs/zeek-caf`) than by bundling.
- Class B and C-lib packages are first-class (proper category, literal `SLOT`,
  `~amd64`, own `metadata.xml`), maintained, not warehoused.
- A freestanding target, such as firmware, cannot link a system library, which
  is compiled for a hosted ABI. A pristine library compiled into the image stays
  bundled even in class A or B, at the newest release of the line upstream pins
  rather than at the pin, and signature-checked where upstream signs. No subslot
  rebuild reaches it, so `scripts/check_versions.py` reports it when it falls
  behind (`sys-firmware/edk2`). The build's own host tools are not exempt.
- Test-only trees under a test USE flag (btest suites, doctest) are class A,
  consumed test-conditionally, not E.

## 5. Mechanism

### 5.1 The unbundle series

A rebasable git branch pair in a scratch clone of upstream turns the pristine
release into the unbundled tree: tag `<pkg>-<version>-pristine`, branch
`unbundle-<version>`. It ships as a `format-patch` series in the
`${P}-vendor.tar.xz` release asset, packed reproducibly (`tar --sort=name
--mtime=@0 --owner=0 --group=0 --numeric-owner`) and applied by `eapply` before
`PATCHES`, recipe in the ebuild header. Unlike `sed` surgery in `src_prepare`, a
series is reviewable and rebasable.

### 5.2 Fail-closed enforcement

`src_prepare` holds the single source of truth: a `keep_bundled` allowlist of
first-party subprojects and class C-src/D exceptions, each exception carrying
its reason on the entry. Every other tree in an in-scope container is deleted,
and the sweep dies on entries matching nothing, so stale exceptions cannot rot.
Deliberately:

- A bump vendoring something new fails the build until the tree is classified,
  forcing re-adjudication instead of memory.
- Nothing outside the allowlist can compile silently. Whether a bundled copy is
  "really unused" stops mattering: it is gone.
- The allowlist is the package's bundled-code inventory, its SBOM, so CVE triage
  for retained third-party code greps one place.

### 5.3 Dependency encoding

- Linked deps on (sub)slotted packages carry `:=` (PG0011): ABI rebuild
  propagation replaces the version consistency bundling provided.
- Version bounds encode only verified requirements: a demonstrated build or test
  failure against the excluded versions, or an upstream-documented minimum. The
  vendored version shows where to look, never what to write, as an unverified
  floor overstates knowledge like an unverified bundling claim. The bound is the
  record (`<dev-libs/reproc-14.2.5`, `>=dev-libs/rapidjson-1.1.0_p20250205`).
- DEPEND/BDEPEND/RDEPEND placement follows measured consumption (E3).
  Compile-time-only deps (cppzmq, pybind11, doctest) stay out of RDEPEND, while
  header-only deps that Spicy's runtime JIT needs are genuine runtime
  dependencies and stay in.

## 6. Verification

Ordered gates. An unbundle failing one is not done.

- **V1.** `emerge` under real `FEATURES="sandbox network-sandbox"`, across the
  relevant USE combinations. An unsandboxed `ebuild` run proves nothing about
  network access or bundled fallbacks.
- **V2.** Structural absence (§5.2): deleted code cannot link, so an omission
  fails at compile time and is classified, not restored ad hoc.
- **V3.** The consumer's own test suite runs against the system copies, with
  every baseline delta classified: a test-data artifact becomes a baseline patch
  in `files/`, a genuine behavioral difference means finding and patching the
  buggy side (zeek's from-json precision bug, exposed by system rapidjson), and
  a true incompatibility reverts the dependency to class C, recording the
  finding.
- **V4.** Linkage audit: `qa-vdb` after install (RDEPEND against `DT_NEEDED`),
  `qa-cmp` across bumps for file-list and SONAME regressions.
- **V5.** Feature probes beyond the suite: telemetry scrape, cluster backends,
  per-USE functionality.

Upstream never tested an unbundled build, and its bug tracker must not pay for
that choice: reports are first reproduced against the pristine bundled build and
disclose the unbundled configuration either way. Fixes that aren't
overlay-specific go upstream, not into hoarded patches.

## 7. Lifecycle

- Every bump re-tags pristine and rebases the unbundle series. A rebase conflict
  means upstream touched vendored code, so §4 is re-run for that tree before
  resolving. New trees surface as §5.2 build failures and removed ones as dead
  allowlist entries, both dealt with, not worked around.
- Fork drift: E2 is re-measured for every C-class tree at each bump. A fork
  merged or released upstream promotes to A or B, and `_p` snapshot packages
  move to real versions once upstream releases.
- Bounds are re-checked against newly vendored versions at each bump and removed
  once their motivating incompatibility is verified fixed.
- A stale unbundle series fails `eapply` loudly.

## 8. Exceptions and amendment

An exception exists if and only if it is a `keep_bundled` entry with a reason,
in the ebuild enforcing it. Policy changes go into this file in the same commit
series as the ebuild change motivating them.

## Appendix: zeek class assignments (8.0.11 / 9.0.1)

| Class | Trees |
|-------|-------|
| A | c-ares, expected-lite, rapidjson†, libkqueue†, sqlite, prometheus-cpp (+ civetweb), cppzmq, pybind11, nlohmann_json, libb64, utfcpp, utf8proc, doctest (btest-conditional) |
| B | highwayhash, IXWebSocket, out_ptr, reproc, LightPcapNg (9.0 only) |
| C-lib | CAF → `dev-libs/zeek-caf` |
| C-src | spicy fiber, justrx |
| D | patricia, ConvertUTF, in_cksum, bsd-getopt-long, modp_numtoa, setsignal, strsep, zeek_inet_ntop, jthread/stop_token, SafeInt, tinyformat, ArticleEnumClass-v2, pathfind (8.0 only), libaca (9.0 only) |
| E | google-benchmark (8.0 only), libunistd, vcpkg glue |

† vendor forks at `ahead_by == 0` (E2).
