#!/bin/bash

set -e

if [ ! -e "src/api/api.h" ]; then
  echo "Please run this script from the root directory of Lite XL."; exit 1
fi

# find file packager to package the data dirs
if ! command -v file_packager >/dev/null 2>&1; then
    if ! command -v emcc >/dev/null 2>&1; then
        if command -v emsdk >/dev/null 2>&1; then
            # this is running under bash, unless someone messes with the shebang
            source <(EMSDK_BASH=1 emsdk construct_env)
        else
            echo "error: cannot find file_packager"
            exit 1
        fi
    fi
    # find file_packager by using emcc
    emcc_abs_path="$(readlink -f "$(command -v emcc)")"
    export PATH="$(readlink -f "$(dirname "${emcc_abs_path}")/tools"):$PATH"
fi

dest_dir="${DEST_DIR:-github-pages}"
builds=("build-wasm32-emscripten:asyncify" "build-wasm32-emscripten-jspi:jspi")

for entry in "${builds[@]}"; do
    build_dir="${entry%%:*}"
    mode="${entry##*:}"
    if [[ ! -d "$build_dir" ]]; then
        args=(
            '--cross-file' 'resources/cross/unknown-wasm32.txt'
            '-Dwasm_preload_files=false'
            '-Dwasm_build_bundle=true'
            "-Dwasm_async=${mode}"
            "-Dwasm_debug=${WASM_DEBUG:-none}"
            "-Dwasm_sourcemap_base=${WASM_SOURCEMAP_BASE}"
            "-Dwasm_install_plugins=meta_languages,meta_colors"
        )
        # JSPI cannot suspend through JS-based setjmp/longjmp, so every object must use wasm sjlj
        [[ "$mode" == jspi ]] && args+=('-Dc_args=-sSUPPORT_LONGJMP=wasm')
        meson setup "$build_dir" "${args[@]}"
    fi
    ninja -C "$build_dir" $1
done

if [[ -z "$1" ]]; then
    rm -rf "$dest_dir"
    for i in "${!builds[@]}"; do
        build_dir="${builds[i]%%:*}"
        mode="${builds[i]##*:}"
        stage="$(mktemp -d)"
        DESTDIR="$stage" meson install --no-rebuild --skip-subprojects --tags shell,bundle,exe,sourcemap -C "${build_dir}"
        mkdir -p "${dest_dir}/${mode}"
        mv "${stage}/main.js" "${stage}/main.js.map" "${dest_dir}/${mode}/"
        for f in src/lite-xl.wasm src/lite-xl.wasm.map lite-xl-files.json; do
            [[ -e "${build_dir}/${f}" ]] && cp "${build_dir}/${f}" "${dest_dir}/${mode}/"
        done
        if (( i == 0 )); then
            cp -r "${stage}"/. "${dest_dir}/";
        fi
        rm -rf "${stage}"
    done
    rm -f "${dest_dir}/lite-xl.js"
fi
