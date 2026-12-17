# platform: host-agnostic
# spec: Mavergreen/shipyard/mavericks-presets.json uses the checkout directory name
MAVERICKS_BUILD_ROOT=${MAVERICKS_BUILD_ROOT:-${TMPDIR:-/tmp}/mm-build}
export MAVERICKS_BUILD_ROOT
CURL_OUT=$MAVERICKS_BUILD_ROOT/${PWD##*/}-x86_64/product
