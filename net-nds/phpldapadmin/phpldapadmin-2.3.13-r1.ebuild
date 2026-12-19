# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit tmpfiles

MY_PN="phpLDAPadmin"

# To generate the vendor tarball:
#   tar -xf phpldapadmin-${PV}.tar.gz
#   cd phpLDAPadmin-${PV}
#   composer install --no-dev --optimize-autoloader --ignore-platform-reqs \
#       --no-scripts
#   npm install && npm run production
#   cd ..
#   tar --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner -cf - \
#       phpLDAPadmin-${PV}/vendor/ \
#       phpLDAPadmin-${PV}/public/js/ \
#       phpLDAPadmin-${PV}/public/css/ \
#       phpLDAPadmin-${PV}/public/fonts/ \
#       | xz -9e >"phpldapadmin-${PV}-vendor.tar.xz"

DESCRIPTION="A web-based tool for managing LDAP servers"
HOMEPAGE="https://phpldapadmin.org https://github.com/leenooks/phpLDAPadmin"
SRC_URI="https://github.com/leenooks/${MY_PN}/archive/${PV}.tar.gz
		-> ${P}.tar.gz
	https://github.com/vklimovs/portage-overlay/releases/download/${P}-vendor.tar.xz/${P}-vendor.tar.xz"

S="${WORKDIR}/${MY_PN}-${PV}"

# phpLDAPadmin itself
LICENSE="GPL-2"
# Vendored package licenses
LICENSE+=" Apache-2.0 BSD CC-BY-4.0 MIT OFL-1.1"
SLOT="0"
KEYWORDS="~amd64"

BDEPEND="
	acct-group/phpldapadmin
	acct-user/phpldapadmin
"
# composer.lock's ext- requirements, cli for artisan, fpm to serve it
RDEPEND="${BDEPEND}
	>=dev-lang/php-8.4:*[cli,ctype,fileinfo,filter,fpm,iconv,ldap,session,ssl,tokenizer,unicode,xml]
"

PLA_HOME="/usr/share/${PN}"
PLA_ETC="/etc/${PN}"
PLA_LIB="/var/lib/${PN}"
PLA_CACHE="/var/cache/${PN}"
PLA_LOG="/var/log/${PN}"

src_install() {
	# Windows-only prebuilt helper, and dirs that would install empty.
	rm vendor/symfony/console/Resources/bin/hiddeninput.exe || die
	rmdir vendor/symfony/console/Resources/bin \
		vendor/symfony/mime/Resources/bin \
		vendor/symfony/mime/Resources \
		vendor/symfony/string/Resources/bin || die

	rm -r bootstrap/cache || die

	insinto "${PLA_HOME}"
	doins -r app bootstrap config public resources routes templates vendor
	doins VERSION artisan composer.json .env.example
	fperms 0755 "${PLA_HOME}/artisan"

	keepdir "${PLA_ETC}" "${PLA_LOG}" "${PLA_LIB}"/storage/framework/sessions
	dotmpfiles "${FILESDIR}"/${PN}.conf

	dosym -r "${PLA_ETC}/.env" "${PLA_HOME}/.env"
	dosym -r "${PLA_LIB}/storage" "${PLA_HOME}/storage"
	dosym -r "${PLA_CACHE}/bootstrap" "${PLA_HOME}/bootstrap/cache"
	dosym -r "${PLA_CACHE}/data" "${PLA_LIB}/storage/framework/cache/data"
	dosym -r "${PLA_CACHE}/views" "${PLA_LIB}/storage/framework/views"
	dosym -r "${PLA_LOG}" "${PLA_LIB}/storage/logs"

	fowners root:${PN} "${PLA_ETC}"
	fowners -R ${PN}:${PN} "${PLA_LIB}" "${PLA_LOG}"
	fperms 0750 "${PLA_ETC}" "${PLA_LIB}" "${PLA_LOG}"
}

pkg_postinst() {
	tmpfiles_process ${PN}.conf

	if [[ -z ${REPLACING_VERSIONS} ]]; then
		elog "Run 'emerge --config =${CATEGORY}/${PF}' to create"
		elog "${PLA_ETC}/.env with an APP_KEY, then name the LDAP server in it."
		elog "Serve ${PLA_HOME}/public with index.php as the front controller,"
		elog "through a php-fpm pool that runs as ${PN}."
	fi
}

pkg_config() {
	local env="${EROOT}${PLA_ETC}/.env" key
	[[ -e ${env} ]] && return

	einfo "Creating ${PLA_ETC}/.env with a new APP_KEY"
	key=$(php -r 'echo base64_encode(random_bytes(32));') || die
	install -m 0640 -g ${PN} "${EROOT}${PLA_HOME}/.env.example" "${env}" || die
	sed -i "s|^APP_KEY=$|APP_KEY=base64:${key}|" "${env}" || die
}
