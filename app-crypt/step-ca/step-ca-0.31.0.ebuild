# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit go-module systemd

DESCRIPTION="Private certificate authority and ACME server"
HOMEPAGE="https://github.com/smallstep/certificates"

# To generate the vendor tarball:
#   mkdir ${P}
#   tar -xf ${P}.tar.gz -C ${P}
#   cd ${P}
#   go mod vendor
#   tar --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner \
#       -cf - vendor | xz -9e >"../${P}-vendor.tar.xz"
SRC_URI="
	https://github.com/smallstep/certificates/releases/download/v${PV}/step-ca_${PV}.tar.gz
		-> ${P}.tar.gz
	https://github.com/vklimovs/portage-overlay/releases/download/${P}-vendor.tar.xz/${P}-vendor.tar.xz
"
S="${WORKDIR}"

# step-ca itself
LICENSE="Apache-2.0"
# Vendored package licenses
LICENSE+=" BSD BSD-1 BSD-2 CC0-1.0 MIT MPL-2.0 Unicode-3.0 Unicode-DFS-2016"
LICENSE+=" pkcs11? ( OASIS-Open )"
SLOT="0"
KEYWORDS="~amd64"
IUSE="pcsc-lite pkcs11"

DEPEND="pcsc-lite? ( sys-apps/pcsc-lite )"
RDEPEND="
	${DEPEND}
	acct-group/step
	acct-user/step
"
BDEPEND="
	>=dev-lang/go-1.26.0
	pcsc-lite? ( virtual/pkgconfig )
"

src_configure() {
	GOFLAGS+=" -tags=$(usev !pcsc-lite noyubikey),$(usev !pkcs11 nopkcs11)"
}

src_compile() {
	# Unset, BuildTime makes `step-ca version` print the current time. Every
	# file in the release tarball carries the release commit's time.
	local date
	date=$(date -u -r go.mod +%Y%m%d) || die
	ego build -trimpath \
		-ldflags "-X main.Version=${PV} -X main.BuildTime=${date}" \
		./cmd/step-ca
}

src_test() {
	# Upstream's -tags tpmsimulator tests need C sources go mod vendor omits.
	# The skipped test fetches https://smallstep.com.
	ego test -skip 'Test_newHTTPClient/SystemCertPool' ./...
}

src_install() {
	dobin step-ca
	einstalldocs
	newinitd "${FILESDIR}"/step-ca.initd step-ca
	newconfd "${FILESDIR}"/step-ca.confd step-ca
	systemd_dounit systemd/step-ca.service
}
