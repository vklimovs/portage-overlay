# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

DESCRIPTION="The open source AI coding agent"
HOMEPAGE="https://opencode.ai https://github.com/anomalyco/opencode"

GITHUB_BASE="https://github.com/anomalyco/opencode/releases/download/v${PV}"
SRC_URI="
	amd64? (
		cpu_flags_x86_avx2? (
			elibc_glibc? ( ${GITHUB_BASE}/opencode-linux-x64.tar.gz -> ${P}-amd64.tar.gz )
			elibc_musl? ( ${GITHUB_BASE}/opencode-linux-x64-musl.tar.gz -> ${P}-amd64-musl.tar.gz )
		)
		!cpu_flags_x86_avx2? (
			elibc_glibc? ( ${GITHUB_BASE}/opencode-linux-x64-baseline.tar.gz -> ${P}-amd64-baseline.tar.gz )
			elibc_musl? ( ${GITHUB_BASE}/opencode-linux-x64-baseline-musl.tar.gz -> ${P}-amd64-baseline-musl.tar.gz )
		)
	)
	arm64? (
		elibc_glibc? ( ${GITHUB_BASE}/opencode-linux-arm64.tar.gz -> ${P}-arm64.tar.gz )
		elibc_musl? ( ${GITHUB_BASE}/opencode-linux-arm64-musl.tar.gz -> ${P}-arm64-musl.tar.gz )
	)
"

S="${WORKDIR}"
# opencode itself
LICENSE="MIT"
# Bun runtime
LICENSE+=" Apache-2.0 Apache-2.0-with-LLVM-exceptions Artistic-2 BSD BSD-2"
LICENSE+=" Boost-1.0 icu IJG ipadic ISC LGPL-2 LGPL-2+ LGPL-2.1 libgcc libpng2"
LICENSE+=" MPL-2.0 public-domain Unicode-3.0 Unlicense UoI-NCSA ZLIB"
# Bundled npm packages
LICENSE+=" 0BSD Apache-2.0 BlueOak-1.0.0 BSD BSD-2 CC-BY-3.0 CC-BY-4.0"
LICENSE+=" CC0-1.0 ISC"
# Embedded web UI assets
LICENSE+=" Apache-2.0 Apache-2.0-with-LLVM-exceptions BitstreamVera BSD BSD-2"
LICENSE+=" CC-BY-4.0 GPL-3 ISC LGPL-3 MPL-2.0 OFL-1.1 TextMate-bundle"
LICENSE+=" Unlicense ZLIB"
# Native helpers
LICENSE+=" Apache-2.0 Apache-2.0-with-LLVM-exceptions BSD BSD-2 Boost-1.0"
LICENSE+=" CC0-1.0 CDLA-Permissive-2.0 GPL-2-with-linking-exception ISC"
LICENSE+=" LGPL-2.1+ MPL-2.0 OPENLDAP Unicode-3.0 ZLIB || ( MIT-0 Unlicense )"
# The embedded claude-agent-sdk JS reserves all rights, and four Shiki
# grammars state no license; neither is listed.
SLOT="0"
KEYWORDS="~amd64 ~arm64"
IUSE="cpu_flags_x86_avx2"
RESTRICT="mirror strip"

RDEPEND="sys-apps/ripgrep"

QA_PREBUILT="usr/bin/opencode"

src_install() {
	dobin opencode
}
