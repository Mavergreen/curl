cmake_minimum_required(VERSION 3.16)
project(MavergreenCurl NONE)
find_package(MavericksShipyard REQUIRED)
include(MavericksMode)
mavericks_build_mode(mode)
message(STATUS "Building curl for Mavericks on ${mode}")
set(CURL_OUT "${CMAKE_BINARY_DIR}/product" CACHE PATH "Product scratch directory")
add_custom_target(product ALL
  COMMAND "${CMAKE_COMMAND}" -E env "SHIPYARD_SCRIPTS=${MavericksShipyard_DIR}/scripts"
          sh build/build.sh "${CURL_OUT}"
  WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}" VERBATIM)
