# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit go-module shell-completion systemd toolchain-funcs

DESCRIPTION="Zero trust swiss army knife for X.509, OAuth, JWT and OATH OTP"
HOMEPAGE="https://github.com/smallstep/cli"

# To generate the vendor tarball:
#   mkdir ${P}
#   tar -xf ${P}.tar.gz -C ${P}
#   cd ${P}
#   go mod vendor
#   tar --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner \
#       -cf - vendor | xz -9e >"../${P}-vendor.tar.xz"
SRC_URI="
	https://github.com/smallstep/cli/releases/download/v${PV}/step_${PV}.tar.gz
		-> ${P}.tar.gz
	https://github.com/vklimovs/portage-overlay/releases/download/${P}-vendor.tar.xz/${P}-vendor.tar.xz
"
S="${WORKDIR}"

# step-cli itself
LICENSE="Apache-2.0"
# Vendored package licenses
LICENSE+=" BSD BSD-1 BSD-2 CC0-1.0 ISC MIT MPL-2.0 Unicode-3.0 Unicode-DFS-2016"
SLOT="0"
KEYWORDS="~amd64"

# Both install /usr/bin/step.
RDEPEND="!kde-apps/step"
BDEPEND=">=dev-lang/go-1.26.0"

src_compile() {
	# Unset, BuildTime makes `step version` print the current time. Every
	# file in the release tarball carries the release commit's time.
	local date
	date=$(date -u -r go.mod +%Y%m%d) || die
	ego build -trimpath \
		-ldflags "-X main.Version=${PV} -X main.BuildTime=${date}" \
		./cmd/step

	if ! tc-is-cross-compiler; then
		local sh
		for sh in bash fish zsh; do
			./step completion "${sh}" >"step.${sh}" || die
		done
	fi
}

src_test() {
	# The skipped test dials smallstep.com.
	ego test -skip TestGetPeerCertificateServerName ./...
}

src_install() {
	dobin step
	einstalldocs
	systemd_dounit systemd/cert-renewer{.target,@.service,@.timer} \
		systemd/ssh-cert-renewer.{service,timer}

	if ! tc-is-cross-compiler; then
		newbashcomp step.bash step
		newfishcomp step.fish step.fish
		newzshcomp step.zsh _step
	fi
}
