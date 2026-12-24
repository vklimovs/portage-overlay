# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

DISTUTILS_USE_PEP517=setuptools
PYTHON_COMPAT=( python3_{12..15} python3_{14,15}t )

inherit distutils-r1 pypi

DESCRIPTION="Typing stubs for PyYAML"
HOMEPAGE="
	https://pypi.org/project/types-PyYAML/
	https://github.com/python/typeshed/
"

LICENSE="Apache-2.0"
SLOT="0"
KEYWORDS="~amd64"

BDEPEND="
	>=dev-python/setuptools-82.0.1[${PYTHON_USEDEP}]
"
