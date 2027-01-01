# Copyright 2027 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

ROCM_VERSION="6.3"

inherit cmake cuda rocm linux-info toolchain-funcs

DESCRIPTION="Port of Facebook's LLaMA model in C/C++"
HOMEPAGE="https://github.com/ggml-org/llama.cpp"

if [[ ${PV} == *9999* ]]; then
	inherit git-r3
	EGIT_REPO_URI="https://github.com/ggml-org/llama.cpp.git"
else
	# Releases are the vX.Y.Z tags, not the per-commit bNNNN nightlies.
	SRC_URI="
		https://github.com/ggml-org/llama.cpp/archive/refs/tags/v${PV}.tar.gz
			-> ${P}.tar.gz
	"
	S="${WORKDIR}/llama.cpp-${PV}"
	KEYWORDS="~amd64"
fi

LICENSE="MIT"
SLOT="0"
IUSE="blis cpu_flags_x86_avx cpu_flags_x86_avx2 cpu_flags_x86_bmi2
	cpu_flags_x86_f16c cpu_flags_x86_fma3 cpu_flags_x86_sse4_2 cuda flexiblas
	openblas opencl +openmp openssl rocm rpc"

REQUIRED_USE="
	?? ( blis flexiblas openblas )
	cpu_flags_x86_avx? ( cpu_flags_x86_sse4_2 )
	cpu_flags_x86_avx2? ( cpu_flags_x86_avx )
	cpu_flags_x86_f16c? ( cpu_flags_x86_avx )
	cpu_flags_x86_fma3? ( cpu_flags_x86_avx )
	rocm? ( ${ROCM_REQUIRED_USE} )
"

# The tokenizer tests git-clone vocab models from HuggingFace.
RESTRICT="test"

# hipcc is a clang, so USE=rocm links LLVM's OpenMP runtime, not GCC's.
CDEPEND="
	blis? ( sci-libs/blis:= )
	cuda? ( dev-util/nvidia-cuda-toolkit:= )
	flexiblas? ( sci-libs/flexiblas:= )
	openblas? ( sci-libs/openblas:= )
	openssl? ( dev-libs/openssl:= )
	rocm? (
		>=dev-util/hip-${ROCM_VERSION}:=
		>=sci-libs/hipBLAS-${ROCM_VERSION}:=[${ROCM_USEDEP}]
		openmp? ( llvm-runtimes/openmp:= )
	)
"
DEPEND="${CDEPEND}
	opencl? ( dev-util/opencl-headers )
"
RDEPEND="${CDEPEND}
	opencl? ( dev-libs/opencl-icd-loader )
"

PATCHES=(
	"${FILESDIR}/${PN}-0_pre9012-blas-ld.patch"
)

pkg_pretend() {
	[[ ${MERGE_TYPE} != binary ]] && use openmp && tc-check-openmp
}

pkg_setup() {
	[[ ${MERGE_TYPE} != binary ]] && use openmp && tc-check-openmp

	if use rocm; then
		linux-info_pkg_setup
		if linux-info_get_any_version && linux_config_exists; then
			if ! linux_chkconfig_present HSA_AMD_SVM; then
				ewarn "To use ROCm/HIP, enable HSA_AMD_SVM in your kernel."
			fi
		fi
	fi
}

src_prepare() {
	use cuda && cuda_src_prepare
	cmake_src_prepare
}

src_configure() {
	local mycmakeargs=(
		# N of the bN tag on the release commit, otherwise 0 without git.
		-DLLAMA_BUILD_NUMBER=13865
		# Otherwise the version, llama.pc and CMake config get a -dev suffix.
		-DLLAMA_BUILD_IS_DEV=OFF
		-DCMAKE_INSTALL_LIBDIR="${EPREFIX}/usr/$(get_libdir)/llama.cpp"
		-DCMAKE_INSTALL_RPATH="${EPREFIX}/usr/$(get_libdir)/llama.cpp"
		-DCMAKE_SKIP_BUILD_RPATH=ON
		-DGGML_AVX=$(usex cpu_flags_x86_avx ON OFF)
		-DGGML_AVX2=$(usex cpu_flags_x86_avx2 ON OFF)
		-DGGML_BMI2=$(usex cpu_flags_x86_bmi2 ON OFF)
		-DGGML_CUDA=$(usex cuda ON OFF)
		-DGGML_F16C=$(usex cpu_flags_x86_f16c ON OFF)
		-DGGML_FMA=$(usex cpu_flags_x86_fma3 ON OFF)
		# OFF alone enables SSE4.2 to AVX2, BMI2, FMA and F16C (none under
		# SOURCE_DATE_EPOCH), so each is mapped from CPU_FLAGS_X86.
		-DGGML_NATIVE=OFF
		-DGGML_OPENCL=$(usex opencl ON OFF)
		# ON dlopens Qualcomm's prebuilt Adreno kernel library.
		-DGGML_OPENCL_USE_ADRENO_BIN_KERNELS=OFF
		-DGGML_OPENMP=$(usex openmp ON OFF)
		-DGGML_RPC=$(usex rpc ON OFF)
		# Otherwise ON whenever libibverbs is installed.
		$(usev rpc -DGGML_RPC_RDMA=OFF)
		-DGGML_SSE42=$(usex cpu_flags_x86_sse4_2 ON OFF)
		-DLLAMA_BUILD_EXAMPLES=OFF
		-DLLAMA_BUILD_SERVER=ON
		-DLLAMA_BUILD_TESTS=OFF
		-DLLAMA_BUILD_UI=OFF
		-DLLAMA_USE_PREBUILT_UI=OFF
		-DLLAMA_OPENSSL=$(usex openssl ON OFF)
	)

	if use blis; then
		mycmakeargs+=( -DGGML_BLAS=ON -DGGML_BLAS_VENDOR=FLAME )
	elif use flexiblas; then
		mycmakeargs+=( -DGGML_BLAS=ON -DGGML_BLAS_VENDOR=FlexiBLAS )
	elif use openblas; then
		mycmakeargs+=( -DGGML_BLAS=ON -DGGML_BLAS_VENDOR=OpenBLAS )
	fi

	if use cuda; then
		local -x CUDAHOSTCXX="$(cuda_gccdir)"
		cuda_add_sandbox
		addpredict "/dev/char/"
	fi

	if use rocm; then
		rocm_use_hipcc
		mycmakeargs+=(
			-DAMDGPU_TARGETS="$(get_amdgpu_flags)"
			-DGGML_HIP=ON
		)
	fi

	cmake_src_configure
}
