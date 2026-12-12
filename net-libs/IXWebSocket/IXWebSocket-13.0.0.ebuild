# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit cmake

DESCRIPTION="Lightweight C++ WebSocket and HTTP client and server library"
HOMEPAGE="https://github.com/machinezone/IXWebSocket"
SRC_URI="https://github.com/machinezone/IXWebSocket/archive/v${PV}.tar.gz
	-> ${P}.tar.gz"
S="${WORKDIR}/IXWebSocket-${PV}"

LICENSE="BSD"
# Upstream has broken ABI without a SONAME bump (12.1.0 made
# Socket::isReadyToWrite() virtual under libixwebsocket.so.12), so the subslot
# is ${PV} and every bump rebuilds consumers.
SLOT="0/13.0.0"
KEYWORDS="~amd64"

RDEPEND="
	dev-libs/openssl:=
	virtual/zlib:=
"
DEPEND="${RDEPEND}"

src_prepare() {
	# CLI11 and Catch2, consumed only by ws and the tests.
	rm -r third_party || die
	cmake_src_prepare
}

src_configure() {
	local mycmakeargs=(
		-DUSE_TLS=ON
		-DUSE_OPEN_SSL=ON
		-DUSE_ZLIB=ON
		# The ws CLI has no consumer here. The unit suite runs offline since
		# upstream #619, but needs its vendored Catch2 unbundled first.
		-DUSE_WS=OFF
		-DUSE_TEST=OFF
	)
	cmake_src_configure
}
