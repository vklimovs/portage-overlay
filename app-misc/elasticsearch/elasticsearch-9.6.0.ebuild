# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

VERIFY_SIG_OPENPGP_KEY_PATH=/usr/share/openpgp-keys/elastic.asc

inherit systemd tmpfiles verify-sig

DESCRIPTION="Distributed, RESTful search and analytics engine"
HOMEPAGE="https://www.elastic.co/elasticsearch/"
MY_URI="https://artifacts.elastic.co/downloads/${PN}"
SRC_URI="
	${MY_URI}/${P}-linux-x86_64.tar.gz
	verify-sig? ( ${MY_URI}/${P}-linux-x86_64.tar.gz.asc )
"

# Elasticsearch itself
LICENSE="Elastic-2.0 || ( AGPL-3 Elastic-2.0 SSPL-1 )"
# Java libraries
LICENSE+=" 0BSD Apache-2.0 Boost-1.0 BSD BSD-2 CC-BY-2.5 icu ISC MIT MIT-0"
LICENSE+=" minpack MPL-1.1 PSF-2 PSF-2.4 public-domain SunSoft unicode"
LICENSE+=" Unicode-3.0 || ( Apache-2.0 GPL-2 LGPL-2.1 )"
LICENSE+=" || ( Apache-2.0 LGPL-2.1+ ) || ( Apache-2.0 LGPL-3 )"
LICENSE+=" || ( BSD EPL-2.0 ) || ( BSD-2 CC0-1.0 )"
LICENSE+=" || ( CDDL GPL-2-with-classpath-exception )"
LICENSE+=" || ( EPL-2.0 GPL-2-with-classpath-exception )"
# Bundled data
LICENSE+=" Apache-2.0 BSD BSD-2 CC-BY-3.0 CC-BY-4.0 CC0-1.0 ipadic Ispell MIT"
LICENSE+=" MPL-2.0 myspell-en_CA-KevinAtkinson OFL-1.1 Princeton public-domain"
LICENSE+=" Unicode-3.0 W3C || ( AFL-3.0 BSD )"
# The native launcher, a GraalVM image
LICENSE+=" GPL-2-with-classpath-exception icu public-domain UPL-1.0 Unicode-3.0"
# Other native libraries
LICENSE+=" Apache-2.0 Apache-2.0-with-LLVM-exceptions Boost-1.0 BSD BSD-2"
LICENSE+=" gcc-runtime-library-exception-3.1 GPL-3+ ISSL MIT MPL-2.0 ZLIB"
SLOT="0"
KEYWORDS="-* ~amd64"

# The entitlement agent needs jdk.attach, which a JRE lacks (bug #950962).
RDEPEND="
	acct-group/elasticsearch
	acct-user/elasticsearch
	dev-java/java-config:2
	virtual/jdk:25
	virtual/zlib
"
BDEPEND="
	acct-group/elasticsearch
	acct-user/elasticsearch
	verify-sig? ( sec-keys/openpgp-keys-elastic )
"

QA_PREBUILT="
	usr/share/${PN}/lib/platform/linux-x64/*
	usr/share/${PN}/lib/tools/server-launcher/server-launcher
	usr/share/${PN}/modules/x-pack-ml/platform/linux-x86_64/*
"

PATCHES=( "${FILESDIR}"/${PN}-9.6.0-java-home.patch )

src_prepare() {
	default

	rm -r jdk logs plugins || die

	sed -i \
		-e "s|^#path.data: .*|path.data: ${EPREFIX}/var/lib/${PN}|" \
		-e "s|^#path.logs: .*|path.logs: ${EPREFIX}/var/log/${PN}|" \
		config/elasticsearch.yml || die
	sed -i \
		"s|ES_PATH_CONF=\"\$ES_HOME\"/config|ES_PATH_CONF=\"${EPREFIX}/etc/${PN}\"|" \
		bin/elasticsearch-env || die
}

src_install() {
	diropts -g ${PN} -m 2750
	insopts -g ${PN} -m 0660
	insinto /etc/${PN}
	doins -r config/.
	keepdir /etc/${PN}/jvm.options.d
	rm -r config || die
	diropts -m 0755
	insopts -m 0644

	insinto /usr/share/${PN}
	doins -r .

	exeinto /usr/share/${PN}/bin
	doexe "${FILESDIR}"/{elasticsearch-keystore-prepare,systemd-entrypoint}

	fperms -R +x \
		/usr/share/${PN}/bin \
		/usr/share/${PN}/modules/x-pack-ml/platform/linux-x86_64/bin
	fperms +x /usr/share/${PN}/lib/tools/server-launcher/server-launcher

	insinto /usr/lib/sysctl.d
	# The admin's 99-* files sort after it, so a higher value of theirs stays.
	newins "${FILESDIR}"/${PN}.sysctl 90-${PN}.conf

	newinitd "${FILESDIR}"/elasticsearch.initd elasticsearch
	newconfd "${FILESDIR}"/elasticsearch.confd elasticsearch

	systemd_dounit "${FILESDIR}"/${PN}.service
	# Not keepdir, as a placeholder in path.data reads as a node that has run.
	newtmpfiles "${FILESDIR}"/${PN}.tmpfiles ${PN}.conf
}

pkg_postinst() {
	# The plugin manager needs it, and a keepdir placeholder stops the server.
	mkdir -p "${EROOT}"/usr/share/${PN}/plugins || die
	# It was the service user's home, and merging keeps an existing dir's owner.
	chown root:root "${EROOT}"/usr/share/${PN} || die

	tmpfiles_process ${PN}.conf

	if [[ -e ${EROOT}/etc/systemd/system/${PN}.service.d/00gentoo.conf ]]; then
		ewarn "${PN}.service no longer reads DATA_DIR or LOG_DIR. Move them to"
		ewarn "path.data and path.logs in ${EPREFIX}/etc/${PN}/elasticsearch.yml."
	fi

	if [[ -z ${REPLACING_VERSIONS} ]]; then
		elog "Security is enabled by default. To set up TLS as upstream's packages"
		elog "do, run this before the first start:"
		elog "  emerge --config ${CATEGORY}/${PN}"
		elog
		elog "systemd: apply vm.max_map_count with 'sysctl --system' or a reboot."
		elog
		elog "OpenRC: further instances are created by symlinking the init script,"
		elog "e.g. ${EPREFIX}/etc/init.d/${PN}.foo, configured from"
		elog "${EPREFIX}/etc/${PN}/foo."
	fi
}

pkg_config() {
	local -x ES_PATH_CONF="${EROOT}/etc/${PN}"
	local -x CLI_LIBS="modules/x-pack-core,modules/x-pack-security"
	CLI_LIBS+=",lib/tools/security-cli"
	local bin="${EROOT}/usr/share/${PN}/bin" ret

	# Upstream gives its reason for skipping, exit code 80, only with -v.
	CLI_NAME=auto-configure-node "${bin}"/elasticsearch-cli -v <<< ""
	ret=$?
	[[ ${ret} -eq 80 ]] && return
	[[ ${ret} -eq 0 ]] || die "Security auto-configuration failed"

	chown root:${PN} \
		"${ES_PATH_CONF}"/certs/{http.p12,http_ca.crt,transport.p12} || die

	einfo "TLS is enabled for HTTP and transport, and HTTP now listens on all"
	einfo "interfaces. See ${ES_PATH_CONF}/elasticsearch.yml. After the first"
	einfo "start, set the elastic user's password with:"
	einfo "  ${bin}/elasticsearch-reset-password -i -u elastic"
}
