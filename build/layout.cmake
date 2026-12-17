# spec: tests/macho-test.sh
set_target_properties(curl PROPERTIES INSTALL_RPATH "@executable_path/../lib")
set_target_properties(libcurl_shared PROPERTIES INSTALL_RPATH "@loader_path/../deps/openssl35/lib")
set_target_properties(curl libcurl_shared PROPERTIES BUILD_WITH_INSTALL_RPATH ON)
target_link_options(curl PRIVATE -Wl,-dead_strip_dylibs)
