# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

ZIG_SLOT="0.16"
ZIG_NEEDS_LLVM=1
ZIG_OPTIONAL=1

inherit go-module optfeature shell-completion toolchain-funcs zig-utils

DESCRIPTION="Markup-aware linter for prose"
HOMEPAGE="https://vale.sh/ https://github.com/vale-cli/vale"

# The tests compile the grammar sources that grammars/tools/go.mod pins.
TS_COMMIT="dd81d9e9be82a8cac96ed1d50c7389c5f1997c02"
TS_JULIA_PV="0.1.0"

# To generate the vendor tarball:
#   tar -xf ${P}.tar.gz
#   cd ${P}
#   go mod vendor
#   cd ..
#   tar --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner \
#       -cf - ${P}/vendor | xz -9e >"${P}-vendor.tar.xz"
SRC_URI="
	https://github.com/vale-cli/${PN}/archive/v${PV}.tar.gz -> ${P}.tar.gz
	https://github.com/vklimovs/portage-overlay/releases/download/${P}-vendor.tar.xz/${P}-vendor.tar.xz
	test? (
		https://github.com/smacker/go-tree-sitter/archive/${TS_COMMIT}.tar.gz
			-> go-tree-sitter-${TS_COMMIT}.tar.gz
		https://github.com/jdkato/go-tree-sitter-julia/archive/v${TS_JULIA_PV}.tar.gz
			-> go-tree-sitter-julia-${TS_JULIA_PV}.tar.gz
	)
"

# vale itself and the code it ports or copies
LICENSE="Apache-2.0 BSD BSD-2 MIT public-domain Unicode-3.0"
# Vendored package licenses
LICENSE+=" Apache-2.0 BSD BSD-2 MIT Unicode-3.0"
# Embedded en_US dictionary (SCOWL en_US-large)
LICENSE+=" Ispell myspell-en_CA-KevinAtkinson Princeton public-domain"
# Training data of prose's embedded English tagger model
LICENSE+=" Apache-2.0 BSD CC-BY-4.0 CC-BY-SA-4.0 MIT"
SLOT="0"
KEYWORDS="~amd64"
IUSE="test"
RESTRICT="!test? ( test )"

BDEPEND="
	>=dev-lang/go-1.27.3
	test? (
		|| (
			dev-lang/zig:${ZIG_SLOT}[llvm(+)]
			dev-lang/zig-bin:${ZIG_SLOT}
		)
		dev-libs/libxslt
	)
"

pkg_setup() {
	[[ ${MERGE_TYPE} != binary ]] && use test && zig-utils_setup
}

src_prepare() {
	default

	# typst.wasm is prebuilt. Without it, .typ needs an installed typst2vast.
	local d=internal/lint/typst
	rm "${d}"/{typst.go,typst.wasm,typst_test.go} || die
	sed -i '\|^//go:build vale_nocode$|d' "${d}"/stub.go || die
}

src_compile() {
	ego build \
		-trimpath \
		-ldflags "-X main.version=${PV}" \
		-o "${PN}" ./cmd/vale

	if ! tc-is-cross-compiler; then
		local sh
		for sh in bash fish zsh; do
			./"${PN}" completion "${sh}" >"${PN}.${sh}" || die
		done
	fi
}

src_test() {
	local mod=grammars/tools/go.mod
	grep -q "/go-tree-sitter v.*-${TS_COMMIT:0:12}$" "${mod}" ||
		die "TS_COMMIT is not the one ${mod} pins"
	grep -q "/go-tree-sitter-julia v${TS_JULIA_PV}$" "${mod}" ||
		die "TS_JULIA_PV is not the one ${mod} pins"

	# build.sh downloads the sources, and wasm-opt is not packaged.
	sed -i \
		-e "/^TS=/,/)$/c TS=../go-tree-sitter-${TS_COMMIT}" \
		-e "/^JULIA=/,/)$/c JULIA=../go-tree-sitter-julia-${TS_JULIA_PV}" \
		-e '/^  wasm-opt /d' \
		grammars/build.sh || die
	# build.sh runs `zig`, so point that at the slot zig-utils found.
	mkdir -p "${T}"/bin || die
	ln -sf "${ZIG_EXE}" "${T}"/bin/zig || die
	# zig draws a progress display whenever stderr is a terminal.
	PATH="${T}/bin:${PATH}" grammars/build.sh 2>&1 | cat
	assert

	# TestSymlinkFixture runs `vale` by name.
	local -x PATH="${S}:${PATH}"
	local skip=(
		# These fetch from GitHub.
		'^TestLibrary$' '^TestNoPkgFound$' '^TestScenarios$/^pkg$'
		# These read Typst.
		'^TestRawParity$' '^TestScenarios$/^lint$/^typst(-scopes)?$'
		'^TestScopeIsolation$/^typ$'
		'^TestScopeIsolationBeyondMarkup$/^frontmatter$/^typ-'
	)
	ego test -skip "$(IFS='|'; echo "${skip[*]}")" ./...
}

src_install() {
	dobin "${PN}"
	einstalldocs

	if ! tc-is-cross-compiler; then
		newbashcomp "${PN}.bash" "${PN}"
		newfishcomp "${PN}.fish" "${PN}.fish"
		newzshcomp "${PN}.zsh" "_${PN}"
	fi
}

pkg_postinst() {
	optfeature "DITA support" app-doc/dita-ot-bin
	optfeature "XML support" dev-libs/libxslt
}
