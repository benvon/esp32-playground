FROM cgr.dev/chainguard/wolfi-base@sha256:0832f44406b8c9adac5783a829e2cae1daa7a7f32f56e61135f13151995385fc AS base

RUN apk add --no-cache --upgrade \
      bash bison build-base ca-certificates ccache cmake curl flex git gperf \
      libffi-dev libudev libusb-dev ncurses ninja-build openssl-dev pkgconf \
      python3-as-3.13 py3.13-pip shadow wget xz

# Wolfi does not package dfu-util. Build the same upstream release used by the old image.
RUN curl --fail --silent --show-error --location \
      https://dfu-util.sourceforge.net/releases/dfu-util-0.11.tar.gz \
      --output /tmp/dfu-util.tar.gz \
    && echo 'b4b53ba21a82ef7e3d4c47df2952adf5fa494f499b6b0b57c58c5d04ae8ff19e  /tmp/dfu-util.tar.gz' | sha256sum -c \
    && tar -xzf /tmp/dfu-util.tar.gz -C /tmp \
    && cd /tmp/dfu-util-0.11 \
    && ./configure --prefix=/usr/local \
    && make -j2 \
    && make install \
    && cd / \
    && rm -rf /tmp/dfu-util-0.11 /tmp/dfu-util.tar.gz

RUN useradd --create-home --uid 1000 --shell /bin/bash --groups dialout developer \
    && install -d -o developer -g developer /workspace /opt/esp-idf /opt/espressif /opt/pico-sdk /opt/arm-gnu

ENV PATH=/usr/lib/ninja-build/bin:$PATH
WORKDIR /workspace
USER developer
CMD ["/bin/bash"]

FROM base AS esp32-dev
ENV IDF_PATH=/opt/esp-idf
ENV IDF_TOOLS_PATH=/opt/espressif

# The image installs tools for the original ESP32, which does not use OpenThread.
# Keep the upstream Mbed TLS library and omit its standalone test fixtures.
RUN git clone --depth 1 --branch v6.1.1 https://github.com/espressif/esp-idf.git "$IDF_PATH" \
    && cd "$IDF_PATH" \
    && git config submodule.components/openthread/openthread.update none \
    && git config submodule.components/openthread/lib.update none \
    && git submodule update --init --recursive --depth 1 --jobs 4 \
    && rm -rf components/mbedtls/mbedtls/tf-psa-crypto/framework/data_files \
    && python3 tools/idf_tools.py install --targets=esp32

# Use the patched cryptography release from Espressif's 6.2 constraints.
# Retain the other 6.1 constraints. Keep Wolfi's packaged pip for development.
# The installer wheel vendors an affected setuptools component.
RUN constraints="$IDF_TOOLS_PATH/espidf.constraints.v6.1.txt" \
    && curl --fail --silent --show-error --location \
      https://dl.espressif.com/dl/esp-idf/espidf.constraints.v6.1.txt --output "$constraints" \
    && grep -Eq '^cryptography[[:space:]<=>]' "$constraints" \
    && sed -i '/^cryptography[[:space:]<=>]/d' "$constraints" \
    && printf '\ncryptography==50.0.2\n' >> "$constraints" \
    && python3 "$IDF_PATH/tools/idf_tools.py" install-python-env --features=core \
    && "$IDF_TOOLS_PATH/python_env/idf6.1_py3.13_env/bin/python" -m pip uninstall --yes pip \
    && rm -rf "$IDF_TOOLS_PATH/dist" \
    && printf '\nsource %s/export.sh\n' "$IDF_PATH" >> /home/developer/.bashrc

FROM base AS pico-dev
ARG TARGETARCH
ENV PICO_SDK_PATH=/opt/pico-sdk
ENV PATH=/opt/arm-gnu/bin:$PATH

# The official Arm bare-metal toolchain includes GCC and its target libraries.
RUN case "$TARGETARCH" in \
      amd64) toolchain_arch=x86_64; digest=8f6903f8ceb084d9227b9ef991490413014d991874a1e34074443c2a72b14dbd ;; \
      arm64) toolchain_arch=aarch64; digest=2d465847eb1d05f876270494f51034de9ace9abe87a4222d079f3360240184d3 ;; \
      *) echo "Unsupported architecture: $TARGETARCH" >&2; exit 1 ;; \
    esac \
    && curl --fail --silent --show-error --location \
      "https://armkeil.blob.core.windows.net/developer/Files/downloads/gnu/14.3.rel1/binrel/arm-gnu-toolchain-14.3.rel1-${toolchain_arch}-arm-none-eabi.tar.xz" \
      --output /tmp/arm-gnu.tar.xz \
    && printf '%s  /tmp/arm-gnu.tar.xz\n' "$digest" | sha256sum -c \
    && tar -xJf /tmp/arm-gnu.tar.xz --strip-components=1 -C /opt/arm-gnu \
    && rm /tmp/arm-gnu.tar.xz

# The Mbed TLS test-key data is only needed to run its upstream test suite.
RUN git clone --depth 1 --branch 2.2.0 --recurse-submodules --shallow-submodules --jobs 4 \
      https://github.com/raspberrypi/pico-sdk.git "$PICO_SDK_PATH" \
    && rm -rf "$PICO_SDK_PATH/lib/mbedtls/framework/data_files"

FROM pico-dev AS combined
ENV IDF_PATH=/opt/esp-idf
ENV IDF_TOOLS_PATH=/opt/espressif

COPY --from=esp32-dev --chown=developer:developer /opt/esp-idf /opt/esp-idf
COPY --from=esp32-dev --chown=developer:developer /opt/espressif /opt/espressif
COPY --from=esp32-dev --chown=developer:developer /home/developer/.bashrc /home/developer/.bashrc

QA_ENFORCEMENT_PROBE intentional Dockerfile parse failure
