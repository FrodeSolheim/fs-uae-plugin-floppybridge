# What build.sh builds the FloppyBridge plugin from, and how; build.sh sources this file. The other
# plugin repositories (fs-uae-plugin-qemu-uae, fs-uae-plugin-capsimg) have their own, with the same
# functions.
# shellcheck shell=bash
# The variables are build.sh's: it sets those used here, and uses those set here.
# shellcheck disable=SC2034,SC2154

# What --source-dir is a checkout of (build.sh's help).
PLUGIN_SOURCE="Amiberry, whose external/floppybridge has FloppyBridge's sources"
# Where build.sh's arguments after -- go (its help).
PLUGIN_ARGUMENTS="the compiler, after the plugin's own flags"

# More of build.sh's help, for the variables only this plugin uses.
plugin_usage_environment() {
    cat <<USAGE
  CXX                The C++ compiler. Default: c++
USAGE
}

# The sources of the library, in external/floppybridge/src. Not floppybridge_lib.cpp, which is the
# emulator's side (FS-UAE has its own copy).
FLOPPYBRIDGE_SOURCES=(
    ArduinoFloppyBridge.cpp
    ArduinoInterface.cpp
    CommonBridgeTemplate.cpp
    FloppyBridge.cpp
    ftdi.cpp
    GreaseWeazleBridge.cpp
    GreaseWeazleInterface.cpp
    pll.cpp
    RotationExtractor.cpp
    SerialIO.cpp
    SuperCardProBridge.cpp
    SuperCardProInterface.cpp
)

# Builds the plugin into built_plugin from FloppyBridge's sources in Amiberry (FLOPPYBRIDGE_URL at
# FLOPPYBRIDGE_COMMIT, only external/floppybridge; or the checkout --source-dir names), compiling
# them as Amiberry's external/floppybridge/CMakeLists.txt does; its arguments go to the compiler.
# Sets upstream_version and licence_file.
plugin_build() {
    for var in FLOPPYBRIDGE_URL FLOPPYBRIDGE_COMMIT; do
        [[ -n "${!var:-}" ]] || die "${var} is not set in plugin.env"
    done
    local amiberry_dir="${source_dir}"
    if [[ -z "${amiberry_dir}" ]]; then
        amiberry_dir="${work_dir}/amiberry"
        fetch_source "${FLOPPYBRIDGE_URL}" "${FLOPPYBRIDGE_COMMIT}" "${amiberry_dir}" \
            /external/floppybridge/
    fi
    local floppybridge_dir="${amiberry_dir}/external/floppybridge"
    [[ -f "${floppybridge_dir}/CMakeLists.txt" ]] ||
        die "no external/floppybridge/CMakeLists.txt in ${amiberry_dir}"

    # The version (1.6.4) is the project's in CMakeLists.txt.
    upstream_version="$(sed -nE 's/^project *\(floppybridge VERSION ([0-9][.0-9]*)\).*/\1/p' \
        "${floppybridge_dir}/CMakeLists.txt")"
    [[ -n "${upstream_version}" ]] ||
        die "could not read the version from external/floppybridge/CMakeLists.txt"
    # The sources' licences, put together with their texts in this repository.
    licence_file="${root}/Licence.txt"

    # <cstdlib> included first in every file: FloppyBridge.cpp uses atoi, malloc and free without
    # including it, and gets it through other headers with libstdc++ and on Linux, but not with
    # libc++ on Windows (MSYS2's CLANG64 and CLANGARM64). REVIEW: send the include to Amiberry.
    local -a cxx_flags=(-std=c++17 -O2 -include cstdlib -I"${floppybridge_dir}/src")
    local -a link_flags=() libs=()
    case "${os}" in
        Windows)
            # The C++ runtime and the rest linked statically, so that the DLL needs only Windows'
            # own (check.sh). It exports what FloppyBridge.h marks with __declspec(dllexport).
            link_flags=(-shared -static)
            libs=(-lsetupapi -lws2_32 -luuid)
            ;;
        macOS)
            link_flags=(-dynamiclib "-Wl,-install_name,${plugin_file}")
            libs=(-pthread)
            ;;
        *)
            cxx_flags+=(-fPIC)
            link_flags=(-shared)
            libs=(-pthread -ldl)
            ;;
    esac

    # Each file compiled in a job of its own, up to --jobs at a time (in batches: macOS's bash 3.2
    # has no wait -n), then linked.
    local make_jobs="${jobs}"
    if [[ -z "${make_jobs}" ]]; then
        make_jobs="$(getconf _NPROCESSORS_ONLN 2> /dev/null || sysctl -n hw.ncpu 2> /dev/null ||
            echo 4)"
    fi
    local objects_dir="${work_dir}/floppybridge-objects"
    rm -rf "${objects_dir}"
    mkdir -p "${objects_dir}"
    echo "Compiling ${#FLOPPYBRIDGE_SOURCES[@]} files"
    local -a objects=() pids=()
    local source object pid failed=0
    for source in "${FLOPPYBRIDGE_SOURCES[@]}"; do
        object="${objects_dir}/${source%.cpp}.o"
        objects+=("${object}")
        "${CXX:-c++}" "${cxx_flags[@]}" "$@" -c "${floppybridge_dir}/src/${source}" \
            -o "${object}" &
        pids+=("$!")
        if [[ "${#pids[@]}" -ge "${make_jobs}" ]]; then
            for pid in "${pids[@]}"; do
                wait "${pid}" || failed=1
            done
            pids=()
        fi
    done
    for pid in ${pids[@]+"${pids[@]}"}; do
        wait "${pid}" || failed=1
    done
    [[ "${failed}" == 0 ]] || die "compiling FloppyBridge failed"
    "${CXX:-c++}" "${cxx_flags[@]}" "${link_flags[@]}" "$@" -o "${built_plugin}" "${objects[@]}" \
        "${libs[@]}"
}

# The rest of the plugin folder's ReadMe.txt, after its first line (the name and version).
plugin_readme() {
    cat <<README
The FloppyBridge plugin lets FS-UAE use real floppy drives, through a DrawBridge (Arduino),
Greaseweazle or SuperCard Pro. Extract this folder into FS-UAE's Plugins folder.

It is FloppyBridge ${upstream_version} by Robert Smith (RobSmithDev,
https://github.com/RobSmithDev/FloppyDriveBridge), built by
https://github.com/FrodeSolheim/fs-uae-plugin-floppybridge from the copy of its sources in
Amiberry (external/floppybridge):

- ${FLOPPYBRIDGE_URL%.git} at commit ${FLOPPYBRIDGE_COMMIT}

FloppyBridge is licensed under the Mozilla Public License 2.0 or the GNU General Public License,
version 2 or later, with its DrawBridge interface under the GNU Lesser General Public License,
version 3 or later, and its interface files in the public domain (Licences/FloppyBridge.txt).
README
}
