# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit autotools linux-info systemd

DESCRIPTION="Static multicast routing for UNIX"
HOMEPAGE="https://troglobit.com/projects/smcroute/"
SRC_URI="https://github.com/troglobit/smcroute/archive/${PV}.tar.gz ->
	${P}.tar.gz"
LICENSE="GPL-2+"
SLOT="0"
KEYWORDS="~amd64 ~x86"
IUSE="+caps mrdisc systemd"

DEPEND="
	caps? ( sys-libs/libcap )
	systemd? ( sys-apps/systemd:= )
"
RDEPEND="${DEPEND}
	acct-group/smcroute
	acct-user/smcroute
"
BDEPEND="virtual/pkgconfig"

CONFIG_CHECK="~IP_MULTICAST ~IP_MROUTE ~IP_PIMSM_V1 ~IP_PIMSM_V2
	~IP_MROUTE_MULTIPLE_TABLES ~IPV6_MROUTE_MULTIPLE_TABLES"

src_prepare() {
	default
	eautoreconf
}

src_configure() {
	econf \
		--runstatedir="${EPREFIX}"/run \
		$(use_enable mrdisc) \
		$(use_with systemd) \
		$(use_with caps libcap)
}

src_install() {
	default

	insinto /etc
	newins smcroute.conf smcroute.conf.example
	newinitd "${FILESDIR}"/smcrouted.initd smcrouted
	systemd_dounit smcroute.service
}
