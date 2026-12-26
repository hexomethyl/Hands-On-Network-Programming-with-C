cmake_minimum_required(VERSION 3.28)
project(HandsOnNetworkProgrammingWithC LANGUAGES C CXX)

option(HOP_BUILD_TLS_SSH_CHAPTERS
  "Build chapters 9-11; downloads (version and SHA-256 pinned) and builds OpenSSL and libssh"
  ON)

# ---- Language standards: defaults for every target in this project ----------
set(CMAKE_C_STANDARD 23)
set(CMAKE_C_STANDARD_REQUIRED ON)
# Keep GNU extensions (-std=gnu23): strict -std=c23 makes glibc hide the POSIX
# socket API used by every example (struct addrinfo, getaddrinfo, NI_NUMERICHOST,
# FD_SETSIZE).
set(CMAKE_C_EXTENSIONS ON)

set(CMAKE_CXX_STANDARD 26)
set(CMAKE_CXX_EXTENSIONS OFF)
if(CMAKE_CXX_COMPILER_ID STREQUAL "MSVC")
  # CMake has no C++26 flag for cl.exe; letting the request decay to C++23 makes
  # CMake pass /std:c++latest, MSVC's C++26 preview mode.
  set(CMAKE_CXX_STANDARD_REQUIRED OFF)
else()
  set(CMAKE_CXX_STANDARD_REQUIRED ON)
endif()

# ---- Platform socket libraries, linked into every example -------------------
# (#pragma comment(lib, ...) in the sources only works with MSVC.)
add_library(hop_net INTERFACE)
if(WIN32)
  target_link_libraries(hop_net INTERFACE ws2_32)
elseif(CMAKE_SYSTEM_NAME STREQUAL "SunOS")
  target_link_libraries(hop_net INTERFACE socket nsl)
elseif(CMAKE_SYSTEM_NAME STREQUAL "Haiku")
  target_link_libraries(hop_net INTERFACE network)
elseif(CMAKE_SYSTEM_NAME STREQUAL "QNX")
  target_link_libraries(hop_net INTERFACE socket)
endif()
# Linux, macOS, the BSDs and Cygwin provide sockets and the resolver in libc.

# hop_add_example(<chapter> <name> [LIBS <library>...])
# Builds <chapter>/<name>.c into the executable <name> in <build>/bin/<chapter>/
# and adds it to the per-chapter target <chapter> (cmake --build <dir> --target chap03).
function(hop_add_example chapter name)
  cmake_parse_arguments(PARSE_ARGV 2 arg "" "" "LIBS")
  add_executable(${name} ${chapter}/${name}.c)
  target_link_libraries(${name} PRIVATE hop_net ${arg_LIBS})
  if(CMAKE_C_COMPILER_ID MATCHES "GNU|Clang" AND NOT MSVC)
    target_compile_options(${name} PRIVATE -Wall -Wextra)  # as in test/build.sh
  endif()
  set_target_properties(${name} PROPERTIES
    RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin/${chapter}")
  if(NOT TARGET ${chapter})
    add_custom_target(${chapter})
  endif()
  add_dependencies(${chapter} ${name})
endfunction()

# ---- Chapter 1: interface listing uses OS-specific APIs ---------------------
if(WIN32)
  hop_add_example(chap01 win_init)
  hop_add_example(chap01 win_list LIBS iphlpapi)
else()
  hop_add_example(chap01 unix_list)
endif()

# ---- Chapters 2-8 -----------------------------------------------------------
foreach(name IN ITEMS sock_init time_console time_server time_server_ipv6 time_server_dual)
  hop_add_example(chap02 ${name})
endforeach()

foreach(name IN ITEMS tcp_client tcp_serve_toupper tcp_serve_chat)
  hop_add_example(chap03 ${name})
endforeach()
if(NOT WIN32)  # uses fork(); the source #errors on _WIN32
  hop_add_example(chap03 tcp_serve_toupper_fork)
endif()

foreach(name IN ITEMS udp_client udp_recvfrom udp_sendto udp_serve_toupper udp_serve_toupper_simple)
  hop_add_example(chap04 ${name})
endforeach()

foreach(name IN ITEMS lookup dns_query)
  hop_add_example(chap05 ${name})
endforeach()

hop_add_example(chap06 web_get)

foreach(name IN ITEMS web_server web_server2)
  hop_add_example(chap07 ${name})
endforeach()

hop_add_example(chap08 smtp_send)

# ---- Chapters 9-11: OpenSSL and libssh --------------------------------------
if(HOP_BUILD_TLS_SSH_CHAPTERS)
  include("${CMAKE_CURRENT_SOURCE_DIR}/cmake/Dependencies.cmake")

  foreach(name IN ITEMS openssl_version https_simple https_get tls_client tls_get_cert)
    hop_add_example(chap09 ${name} LIBS OpenSSL::SSL OpenSSL::Crypto)
  endforeach()

  foreach(name IN ITEMS tls_time_server https_server)
    hop_add_example(chap10 ${name} LIBS OpenSSL::SSL OpenSSL::Crypto)
  endforeach()

  foreach(name IN ITEMS ssh_version ssh_connect ssh_auth ssh_command ssh_download)
    hop_add_example(chap11 ${name} LIBS ssh::ssh)
  endforeach()
endif()

# Chapters 12 and 14 have no example programs.

# ---- Chapter 13 -------------------------------------------------------------
foreach(name IN ITEMS connect_timeout connect_blocking server_reuse server_noreuse
                      server_crash error_text big_send server_ignore setsize)
  hop_add_example(chap13 ${name})
endforeach()
