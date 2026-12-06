ARG EMSDK_VERSION=7.0.3

FROM scratch AS src

ARG ESBUILD_VERSION=0.28.2
ARG ESBUILD_ARCH=x64
ARG LPM_VERSION=1.5.1
ARG LPM_ARCH=x86_64

ADD https://registry.npmjs.org/@esbuild/linux-x64/-/linux-${ESBUILD_ARCH}-${ESBUILD_VERSION}.tgz \
    /esbuild.tgz

ADD https://github.com/lite-xl/lite-xl-plugin-manager/releases/download/v${LPM_VERSION}/lpm.${LPM_ARCH}-linux \
    /lpm

FROM emscripten/emsdk:${EMSDK_VERSION} AS build

ARG WASM_DEBUG=sourcemap
ARG WASM_SOURCEMAP_BASE

RUN --mount=from=src,target=/src <<EOF
mkdir -p /esbuild
tar -oxzf /src/esbuild.tgz -C /esbuild
cp /src/lpm /bin/lpm
chmod +x /bin/lpm
EOF

ENV PATH="$PATH:/home/emscripten/.local/bin:/esbuild/package/bin"

RUN pip install --no-cache --no-compile --break-system-packages meson ninja

RUN embuilder build sdl3

WORKDIR /build

COPY . .

RUN WASM_DEBUG="${WASM_DEBUG}" WASM_SOURCEMAP_BASE="${WASM_SOURCEMAP_BASE}" bash scripts/gh-pages-deploy.sh

FROM p3terx/darkhttpd:latest

COPY --from=build /build/github-pages /www

CMD ["/www", "--port", "80", "--chroot", "--no-listing"]

EXPOSE 80
