# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

WEBAPP_MANUAL_SLOT="yes"

inherit perl-module webapp

DESCRIPTION="Graphical netflow analyzer using nfdump tools"
HOMEPAGE="https://github.com/phaag/nfsen"
SRC_URI="https://github.com/phaag/${PN}/archive/refs/tags/v${PV}.tar.gz -> ${P}.tar.gz"

LICENSE="BSD"
SLOT="0"
KEYWORDS="~amd64 ~x86"

RDEPEND="acct-group/nfsen
	acct-user/nfsen
	dev-perl/MailTools
	dev-perl/Socket6
	dev-perl/TimeDate
	>=net-analyzer/nfdump-1.8[nfprofile]
	>=dev-lang/php-4.1-r0[sockets]
	net-analyzer/rrdtool[graph,perl]"

src_prepare() {
	default
	perl_set_version

	# Only install.pl, which is not run here, records nfdump's minor version.
	sed -i 's:return \\\$hints;:$$hints{nfdump} = 8; &:' libexec/NfSen.pm || die

	# Versions that Perl prints without trailing zeros, like 1.9.0's 1.8000, are
	# rejected as unknown. This offset fits every rrdtool since 1.2.
	sed -i 's:my $RRDoffset = 0;:my $RRDoffset = 67;:' \
		libexec/NfSenRRD.pm || die

	# The first semaphore after boot has the valid id 0.
	sed -i 's,|| die,// die,' libexec/Nfsync.pm || die

	local PERL="/usr/bin/perl"
	local LIBEXECDIR="${VENDOR_LIB}/${PN}"
	local CONFDIR="/etc/${PN}"
	local BASEDIR="/var/lib/${PN}"
	local BINDIR="/usr/bin"
	local HTMLDIR="/var/www/localhost/${PN}"
	local DOCDIR="/usr/share/doc/${PF}"
	local PIDDIR="/run/${PN}"
	local PREFIX="/usr/bin"
	local COMMSOCKET="\$PIDDIR/${PN}.sock"
	local USER="${PN}"
	local WWWUSER="${PN}"
	local WWWGROUP="${PN}"

	find . -type f -exec sed -i "s:%%PERL%%:${PERL}:" {} \;
	find . -type f -exec sed -i "s:%%LIBEXECDIR%%:${LIBEXECDIR}:" {} \;
	find . -type f -exec sed -i "s:%%CONFDIR%%:${CONFDIR}:" {} \;

	sed -e "s:^\$BASEDIR.*:\$BASEDIR=\"${BASEDIR}\";:" \
		-e "s:^\$BINDIR.*:\$BINDIR=\"${BINDIR}\";:" \
		-e "s:^\$LIBEXECDIR.*:\$LIBEXECDIR=\"${LIBEXECDIR}\";:" \
		-e "s:^\$CONFDIR.*:\$CONFDIR=\"${CONFDIR}\";:" \
		-e "s:^\$HTMLDIR.*:\$HTMLDIR=\"${HTMLDIR}\";:" \
		-e "s:^\$DOCDIR.*:\$DOCDIR=\"${DOCDIR}\";:" \
		-e "s:^# \$PIDDIR=.*:\$PIDDIR=\"${PIDDIR}\";:" \
		-e "s:^\$PREFIX.*:\$PREFIX=\"${PREFIX}\";:" \
		-e "s:^# \$COMMSOCKET.*:\$COMMSOCKET=\"${COMMSOCKET}\";:" \
		-e "s:^\$USER.*:\$USER=\"${USER}\";:" \
		-e "s:^\$WWWUSER.*:\$WWWUSER=\"${WWWUSER}\";:" \
		-e "s:^\$WWWGROUP.*:\$WWWGROUP=\"${WWWGROUP}\";:" \
		-e "s:^[ \t]*'upstream1'.*:#\t'netflow' => { 'port' => '9995', 'col' => '#0000ff' },:" \
		-e "/^[ \t]*'peer1'/d" \
		-e "/^[ \t]*'peer2'/d" \
		-i etc/nfsen-dist.conf
}

src_install() {
	webapp_src_preinst

	keepdir \
		/etc/${PN} \
		/var/lib/${PN}/plugins \
		/var/lib/${PN}/profiles-data/live \
		/var/lib/${PN}/profiles-stat/live \
		/var/lib/${PN}/var/filters \
		/var/lib/${PN}/var/fmt

	local CURRENT_TIME; CURRENT_TIME=$(date +%s) || die
	sed -e "s:%%CURRENT_TIME%%:${CURRENT_TIME}:" "${FILESDIR}"/profile.dat > "${T}"/profile.dat
	insinto /var/lib/"${PN}"/profiles-stat/live
	doins "${T}"/profile.dat

	insinto "${VENDOR_LIB}"/"${PN}"
	doins -r libexec/*

	insinto /etc/"${PN}"
	newins etc/nfsen-dist.conf "${PN}".conf

	dobin bin/nfsen bin/nfsend

	newinitd "${FILESDIR}"/"${PN}".initd nfsen

	doenvd "${FILESDIR}"/50nfsen

	dodoc ChangeLog README README.plugins

	cp -R html/* "${D}"/"${MY_HTDOCSDIR}"
	cp "${FILESDIR}"/conf.php "${D}"/"${MY_HTDOCSDIR}"
	webapp_postinst_txt en "${FILESDIR}"/postinstall-en.txt
	webapp_src_install

	fowners -R ${PN}:${PN} /var/lib/${PN}
}

pkg_postinst() {
	elog "Define your Netflow sources in /etc/${PN}/nfsen.conf. After that, run"
	elog "/usr/bin/nfsen reconfig"
	webapp_pkg_postinst
}
