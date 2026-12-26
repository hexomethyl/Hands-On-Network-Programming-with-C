# Third-party libraries for chapters 9-11, pinned by version and SHA-256.
# Included from the top-level CMakeLists.txt when HOP_BUILD_TLS_SSH_CHAPTERS is ON.
include(FetchContent)

# ---- OpenSSL 3.5.10 (LTS): chapters 9-10 and libssh's crypto backend --------
# OpenSSL has no CMake build, so FetchContent only downloads and verifies it.
# It is built and installed at configure time because libssh's configure checks
# link test programs against OpenSSL::Crypto. This runs once per build tree; the
# version is part of every path, so changing the pin rebuilds from scratch.
# The content is named openssl_src, not openssl, so FetchContent's find_package()
# redirection can never generate an openssl-config.cmake that shadows FindOpenSSL.
set(HOP_OPENSSL_VERSION 3.5.10)
FetchContent_Declare(openssl_src
  URL      "https://github.com/openssl/openssl/releases/download/openssl-${HOP_OPENSSL_VERSION}/openssl-${HOP_OPENSSL_VERSION}.tar.gz"
  URL_HASH SHA256=809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03)
FetchContent_MakeAvailable(openssl_src)

set(_hop_openssl_build  "${CMAKE_BINARY_DIR}/_deps/openssl-${HOP_OPENSSL_VERSION}-build")
set(_hop_openssl_prefix "${CMAKE_BINARY_DIR}/_deps/openssl-${HOP_OPENSSL_VERSION}-install")
set(_hop_openssl_stamp  "${_hop_openssl_prefix}/hop-openssl.stamp")

if(NOT EXISTS "${_hop_openssl_stamp}")
  find_package(Perl REQUIRED)
  set(_hop_openssl_target "")
  set(_hop_openssl_prefix_arg "${_hop_openssl_prefix}")
  if(MSVC)
    cmake_path(NATIVE_PATH _hop_openssl_prefix _hop_openssl_prefix_arg)
    if(CMAKE_C_COMPILER_ARCHITECTURE_ID STREQUAL "x64")
      set(_hop_openssl_target VC-WIN64A)
    elseif(CMAKE_C_COMPILER_ARCHITECTURE_ID STREQUAL "X86")
      set(_hop_openssl_target VC-WIN32)
    elseif(CMAKE_C_COMPILER_ARCHITECTURE_ID STREQUAL "ARM64")
      set(_hop_openssl_target VC-WIN64-ARM)
    else()
      message(FATAL_ERROR "No OpenSSL Configure target for MSVC architecture "
                          "'${CMAKE_C_COMPILER_ARCHITECTURE_ID}'.")
    endif()
    set(_hop_openssl_extra no-asm)  # avoids requiring NASM
    set(_hop_openssl_jobs "")       # nmake cannot build in parallel
    find_program(HOP_OPENSSL_MAKE nmake)
  else()
    if(MINGW)  # elsewhere Configure detects the platform itself
      if(CMAKE_SIZEOF_VOID_P EQUAL 8)
        set(_hop_openssl_target mingw64)
      else()
        set(_hop_openssl_target mingw)
      endif()
    endif()
    set(_hop_openssl_extra "CC=${CMAKE_C_COMPILER}")
    cmake_host_system_information(RESULT _hop_cores QUERY NUMBER_OF_LOGICAL_CORES)
    set(_hop_openssl_jobs "-j${_hop_cores}")
    find_program(HOP_OPENSSL_MAKE NAMES gmake make)
  endif()
  if(NOT HOP_OPENSSL_MAKE)
    message(FATAL_ERROR
      "Building OpenSSL needs make (MSVC: nmake, so configure from a Visual Studio "
      "Developer Command Prompt; MinGW: make from an MSYS2 shell). Alternatively "
      "configure with -DHOP_BUILD_TLS_SSH_CHAPTERS=OFF.")
  endif()

  message(STATUS "Building OpenSSL ${HOP_OPENSSL_VERSION} in ${_hop_openssl_build} (one-time, takes a few minutes)")
  file(MAKE_DIRECTORY "${_hop_openssl_build}")
  execute_process(
    COMMAND "${PERL_EXECUTABLE}" "${openssl_src_SOURCE_DIR}/Configure" ${_hop_openssl_target}
            no-shared no-apps no-docs no-tests
            "--prefix=${_hop_openssl_prefix_arg}" --libdir=lib ${_hop_openssl_extra}
    WORKING_DIRECTORY "${_hop_openssl_build}"
    COMMAND_ERROR_IS_FATAL ANY)
  execute_process(
    COMMAND "${HOP_OPENSSL_MAKE}" ${_hop_openssl_jobs} build_sw
    WORKING_DIRECTORY "${_hop_openssl_build}"
    COMMAND_ERROR_IS_FATAL ANY)
  execute_process(
    COMMAND "${HOP_OPENSSL_MAKE}" install_sw
    WORKING_DIRECTORY "${_hop_openssl_build}"
    COMMAND_ERROR_IS_FATAL ANY)
  file(TOUCH "${_hop_openssl_stamp}")
endif()

# OPENSSL_ROOT_DIR restricts FindOpenSSL to this prefix (NO_DEFAULT_PATH) and
# EXACT rejects any other copy, e.g. a system OpenSSL cached by an older run.
# The static libraries need no runtime DLL/.so. FindOpenSSL takes their link
# dependencies from pkg-config (Unix) and fixes them when it first creates the
# imported targets, so for this first call pkg-config must see the pinned
# openssl.pc, not the system one (which may list -lz -lzstd).
set(OPENSSL_ROOT_DIR "${_hop_openssl_prefix}")
set(OPENSSL_USE_STATIC_LIBS TRUE)
set(_hop_saved_pkg_config_path "$ENV{PKG_CONFIG_PATH}")
set(ENV{PKG_CONFIG_PATH} "${_hop_openssl_prefix}/lib/pkgconfig")
find_package(OpenSSL ${HOP_OPENSSL_VERSION} EXACT REQUIRED)
set(ENV{PKG_CONFIG_PATH} "${_hop_saved_pkg_config_path}")

# ---- libssh 0.12.2: chapter 11 ----------------------------------------------
FetchContent_Declare(libssh
  URL      https://www.libssh.org/files/0.12/libssh-0.12.2.tar.xz
  URL_HASH SHA256=49560f677d96e3706a904ac2de1116e25f3680937d51e5c92198fcba4a1c1e9f
  EXCLUDE_FROM_ALL
  SYSTEM)
block()
  # The chapter 11 programs never call ssh_init(), and ssh_connect() fails with
  # "Library not initialized." unless libssh initialised itself: via DllMain on
  # Windows (DLL builds only), via __attribute__((constructor)) elsewhere (works
  # from a static archive). Hence a DLL on Windows and a static library elsewhere.
  if(WIN32)
    set(BUILD_SHARED_LIBS ON)
  else()
    set(BUILD_SHARED_LIBS OFF)
  endif()
  set(WITH_ZLIB OFF)               # default ON hard-requires a zlib package
  set(WITH_GSSAPI OFF)             # would link an optional system Kerberos
  set(WITH_NACL OFF)               # would link an optional system libnacl
  set(WITH_EXAMPLES OFF)
  set(WITH_SYMBOL_VERSIONING OFF)  # its ABI update step writes into ${CMAKE_SOURCE_DIR}/src
  FetchContent_MakeAvailable(libssh)
endblock()
if(WIN32)
  # Windows loads DLLs from the executable's directory.
  set_target_properties(ssh PROPERTIES RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin/chap11")
endif()
