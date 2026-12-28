# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

PYTHON_COMPAT=( python3_{12..15} )
VERIFY_SIG_OPENPGP_KEY_PATH=/usr/share/openpgp-keys/openssl.org.asc

inherit eapi9-ver edo flag-o-matic multiprocessing prefix python-any-r1
inherit readme.gentoo-r1 toolchain-funcs verify-sig

DESCRIPTION="TianoCore EDK II UEFI firmware for x86-64 virtual machines"
HOMEPAGE="https://github.com/tianocore/edk2"

# edk2 pins 3.5.7, which lacks the later 3.5.x security fixes.
OPENSSL_P="openssl-3.5.10"
OPENSSL_URI="https://github.com/openssl/openssl/releases/download/${OPENSSL_P}"
# The Secure Boot revocation list. DBXUpdate.bin is frozen, and later hashes are
# only in the list that KEK 2023 signs, which lacks some of the older ones.
DBX_PV="1.7.2"
DBX_URI="https://github.com/microsoft/secureboot_objects/raw/refs/tags"
SRC_URI="
	https://github.com/tianocore/${PN}/archive/${PN}-stable${PV}.tar.gz
		-> ${P}.tar.gz
	${OPENSSL_URI}/${OPENSSL_P}.tar.gz
	verify-sig? ( ${OPENSSL_URI}/${OPENSSL_P}.tar.gz.asc )
	!minimal? (
		${DBX_URI}/v${DBX_PV}/PostSignedObjects/DBX/amd64/DBXUpdate.bin
			-> amd64_DBXUpdate_v${DBX_PV}.bin
		${DBX_URI}/v${DBX_PV}/PostSignedObjects/SignedByKEK2023/dbx_x64.efiauth2
			-> amd64_dbx_KEK2023_v${DBX_PV}.bin
	)
"
S="${WORKDIR}/${PN}-${PN}-stable${PV}"

LICENSE="Apache-2.0 BSD-2-with-patent MIT"
SLOT="0"
KEYWORDS="-* ~amd64"
IUSE="minimal"

RDEPEND="!sys-firmware/edk2-bin"
BDEPEND="
	${PYTHON_DEPS}
	dev-lang/nasm
	sys-apps/util-linux
	!minimal? (
		>=app-emulation/virt-firmware-26.10
		sys-power/iasl
	)
	verify-sig? ( >=sec-keys/openpgp-keys-openssl-20260617-r1 )
"

PATCHES=(
	"${FILESDIR}"/${P}-build-system.patch
	"${FILESDIR}"/${P}-stack-protector.patch
	"${FILESDIR}"/${P}-reproducible.patch
	"${FILESDIR}"/${P}-minimal.patch
	"${FILESDIR}"/${P}-stateless.patch
	"${FILESDIR}"/${PN}-202505-UninstallMemAttrProtocol.patch
)

src_unpack() {
	# edk2 does not sign its releases.
	use verify-sig &&
		verify-sig_verify_detached "${DISTDIR}"/${OPENSSL_P}.tar.gz{,.asc}
	default
}

src_prepare() {
	default

	# Generated ANTLR parsers and prebuilt binaries, which ReadMe.rst does not
	# list.
	rm -r BaseTools/Bin BaseTools/Source/Python/{Ecc,Eot} || die

	# Unbundling is fail-closed. Each third-party tree in ReadMe.rst that is not
	# listed here is deleted.
	local -A keep_bundled=(
		# Compiled for UEFI, where the system's libcrypto cannot link. TLS also
		# uses ISC's inet_pton in CryptoPkg/Library/TlsLib/SysCall, which
		# ReadMe.rst lists at its old path.
		[CryptoPkg/Library/OpensslLib/openssl]=1
		# edk2's modified copies of LZMA SDK 19.00: the decoder in the
		# firmware, and the matching encoder for the build.
		[MdeModulePkg/Library/LzmaCustomDecompressLib]=1
		[BaseTools/Source/C/LzmaCompress]=1
		# edk2's fork of PCCTS 1.33MR33, which generates the VFR compiler.
		[BaseTools/Source/C/VfrCompile/Pccts]=1
	)
	local -A keep_seen=()
	local tree
	while read -r tree; do
		if [[ -n ${keep_bundled[${tree}]} ]]; then
			keep_seen[${tree}]=1
		else
			rm -rf "${tree}" || die
		fi
	done < <(sed -nE 's:^-  `([^ ]+/[^ ]+) <.*:\1:p' ReadMe.rst)
	for tree in "${!keep_bundled[@]}"; do
		[[ -n ${keep_seen[${tree}]} && -d ${tree} ]] ||
			die "stale keep_bundled entry: ${tree}"
	done

	mv -T "${WORKDIR}"/${OPENSSL_P} CryptoPkg/Library/OpensslLib/openssl || die
	# The build stops if an include directory named in a .dec file is missing.
	mkdir -p CryptoPkg/Library/MbedTlsLib/mbedtls/{include/mbedtls,library} \
		MdeModulePkg/Library/BrotliCustomDecompressLib/brotli/c/include \
		MdePkg/Library/MipiSysTLib/mipisyst/library/include \
		SecurityPkg/DeviceSecurity/SpdmLib/libspdm/include || die

	cp "${FILESDIR}"/*.json "${T}" || die
	hprefixify "${T}"/*.json
}

# Build one image, and move it out of the way of the next.
build_image() {
	edo build "${args[@]}" "${@:2}"
	mv -T Build/OvmfX64 Build/"$1" || die
}

src_compile() {
	# ODR violations and type mismatches.
	filter-lto
	tc-export_build_env
	emake -C BaseTools/Source/C \
		CC="$(tc-getBUILD_CC)" \
		CXX="$(tc-getBUILD_CXX)" \
		EXTRA_OPTFLAGS="${BUILD_CFLAGS}" \
		EXTRA_LDFLAGS="${BUILD_LDFLAGS}"

	# The firmware builds with gcc alone.
	local -x CC=${CHOST}-gcc GCC_BIN=${CHOST}-
	# SEV-ES and SNP guests decode each access to device memory, and know only
	# moves. GCC 16 folds such a load into a compare.
	# https://github.com/tianocore/edk2/issues/13823
	local -x EXTRA_CC_FLAGS=$(test-flags-CC -fno-fuse-ops-with-volatile-access)
	. ./edksetup.sh || die

	local args=(
		-a X64 -b RELEASE -t GCC -n "$(get_makeopts_jobs)"
		-p OvmfPkg/OvmfPkgX64.dsc
		-D CUSTOM_STACK_CHECK_LIB=DYNAMIC
		-D FIRMWARE_VER=${PN}-stable${PV}
		-D TPM2_ENABLE=TRUE
	)
	if use minimal; then
		args+=(
			-D BUILD_SHELL=FALSE
			-D MINIMAL_ENABLE=TRUE
			-D NETWORK_ENABLE=FALSE
			-D SDCARD_ENABLE=FALSE
			-D TPM1_ENABLE=FALSE
		)
	else
		args+=(
			-D NETWORK_HTTP_BOOT_ENABLE=TRUE
			-D NETWORK_IP6_ENABLE=TRUE
			-D NETWORK_TLS_ENABLE=TRUE
		)
	fi
	# The shell and unsigned option ROMs would bypass Secure Boot.
	local secure_boot=(
		-D BUILD_SHELL=FALSE
		-D SECURE_BOOT_ENABLE=TRUE
		--pcd PcdOptionRomImageVerificationPolicy=0x04
		--pcd PcdCpuStackGuard=TRUE
		--pcd PcdDxeNxMemoryProtectionPolicy=0xC000000000007FD5
		--pcd PcdImageProtectionPolicy=0x03
		--pcd PcdNullPointerDetectionPropertyMask=0x03
		--pcd PcdSetNxForStack=TRUE
	)

	# The strict memory policy can stop an old boot loader, and shim 15.6 and
	# 15.7 crash one through the memory attribute protocol. Both add little
	# here, as this image runs anything on the disk.
	build_image plain --pcd PcdUninstallMemAttrProtocol=TRUE
	build_image secboot "${secure_boot[@]}" -D SMM_REQUIRE=TRUE

	# The launch measurement covers the stateless image, so one toolchain must
	# always give the same bytes. The build otherwise draws the initial cookies
	# at random. No string copy writes the NUL, LF, 0xff and CR in this one.
	mkdir -p Build/OvmfX64/RELEASE_GCC || die
	echo "[$((0x000aff0d000aff0d))]" \
		> Build/OvmfX64/RELEASE_GCC/StackCookieValues64.json || die
	build_image stateless "${secure_boot[@]}" -D STATELESS_ENABLE=TRUE

	if ! use minimal; then
		local keys=(
			--enroll-redhat --secure-boot
			--set-dbx "${DISTDIR}"/amd64_DBXUpdate_v${DBX_PV}.bin
			--add-dbx "${DISTDIR}"/amd64_dbx_KEK2023_v${DBX_PV}.bin
		)
		edo virt-fw-vars "${keys[@]}" \
			--input Build/secboot/RELEASE_GCC/FV/OVMF_VARS.fd \
			--output Build/OVMF_VARS_4M.secboot.fd
		# shim's fallback otherwise reboots into a boot entry that is gone.
		edo virt-fw-vars "${keys[@]}" --set-fallback-no-reboot \
			--input Build/stateless/RELEASE_GCC/FV/OVMF.fd \
			--output Build/OVMF.stateless.secboot.fd
	fi
}

src_test() {
	emake -C BaseTools/Tests
}

src_install() {
	insinto /usr/share/edk2/OvmfX64
	newins Build/plain/RELEASE_GCC/FV/OVMF_CODE.fd OVMF_CODE_4M.fd
	newins Build/secboot/RELEASE_GCC/FV/OVMF_CODE.fd OVMF_CODE_4M.secboot.fd
	newins Build/secboot/RELEASE_GCC/FV/OVMF_VARS.fd OVMF_VARS_4M.fd
	newins Build/stateless/RELEASE_GCC/FV/OVMF.fd OVMF.stateless.fd
	use minimal || doins Build/OVMF{_VARS_4M,.stateless}.secboot.fd
	# incus and lxd look here.
	dosym edk2/OvmfX64 /usr/share/edk2-ovmf

	insinto /usr/share/qemu/firmware
	doins "${T}"/*-{sb,nosb}.json
	use minimal || doins "${T}"/*-enrolled.json

	readme.gentoo_create_doc
}

pkg_postinst() {
	# ::gentoo's package, which this one replaces, installs other files.
	ver_replacing -lt 202611 && local FORCE_PRINT_ELOG=1
	readme.gentoo_print_elog
}
