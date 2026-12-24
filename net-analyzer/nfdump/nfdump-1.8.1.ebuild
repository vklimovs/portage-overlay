# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8
inherit autotools flag-o-matic toolchain-funcs

DESCRIPTION="A set of tools to collect and process netflow data"
HOMEPAGE="https://github.com/phaag/nfdump"
SRC_URI="https://github.com/phaag/nfdump/archive/v${PV}.tar.gz -> ${P}.tar.gz"

LICENSE="BSD"
SLOT="0/1.8.1"
KEYWORDS="~amd64 ~x86"
IUSE="ftconv nfpcapd nfprofile readpcap test"
RESTRICT="!test? ( test )"

# Configure only warns about a missing library, then drops its codec, payload
# regex or encryption, or builds the bundled lz4. All of them are unconditional
# here so the result does not depend on what happens to be installed. Only
# ftconv and nfpcapd use zlib.
COMMON_DEPEND="app-arch/bzip2:=
	app-arch/lz4:=
	app-arch/zstd:=
	dev-libs/libpcre2:=
	dev-libs/libsodium:=
	elibc_musl? ( sys-libs/fts-standalone )
	ftconv? (
		net-analyzer/flow-tools:=
		virtual/zlib:=
	)
	nfpcapd? (
		net-libs/libpcap:=
		virtual/zlib:=
	)
	nfprofile? ( net-analyzer/rrdtool:= )
	readpcap? ( net-libs/libpcap:= )
"

DEPEND="${COMMON_DEPEND}
	dev-libs/xxhash
"

BDEPEND="sys-devel/bison
	sys-devel/flex
	virtual/pkgconfig
"

RDEPEND="${COMMON_DEPEND}
	acct-group/nfcapd
	acct-user/nfcapd
"

DOCS=( AUTHORS ChangeLog README.md )

src_prepare() {
	default

	# Without the bundled copies, a failed lz4 detection breaks the build
	# instead of going unnoticed, and xxhash.h comes from the system.
	rm src/libnffile/compress/lz4*.[ch] src/libnffile/nffileV3/xxhash.h || die

	eautoreconf
}

src_configure() {
	tc-export CC

	# bug #853763
	use elibc_musl && append-libs "-lfts"

	local myeconfargs=(
		# On by default, whatever CFLAGS say.
		--disable-lto
		$(usex ftconv --enable-ftconv '')
		$(usex nfpcapd --enable-nfpcapd '')
		$(usex nfprofile --enable-nfprofile '')
		$(usex readpcap --enable-readpcap '')
	)

	econf "${myeconfargs[@]}"
}

src_test() {
	# test_prepare.sh writes the dummy_flows.nf that most other cases read, with
	# no ordering between them.
	emake -j1 check
}

src_install() {
	default

	find "${ED}" -name '*.la' -delete || die

	newinitd "${FILESDIR}"/nfcapd.initd nfcapd
	newconfd "${FILESDIR}"/nfcapd.confd nfcapd
}
