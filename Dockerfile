# Multi-stage Dockerfile for ESP32 and Raspberry Pi Pico development

FROM ubuntu:22.04 AS base

# Avoid interactive prompts during build
ENV DEBIAN_FRONTEND=noninteractive

# Install common dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    git \
    wget \
    curl \
    flex \
    bison \
    gperf \
    python3 \
    python3-pip \
    python3-venv \
    cmake \
    ninja-build \
    ccache \
    libffi-dev \
    libssl-dev \
    dfu-util \
    libusb-1.0-0 \
    build-essential \
    && rm -rf /var/lib/apt/lists/*

RUN useradd --create-home --uid 1000 --shell /bin/bash --groups dialout developer \
    && install -d -o developer -g developer /workspace /opt/esp-idf /opt/espressif /opt/pico-sdk

# ============================================
# ESP32 Development Stage
# ============================================
FROM base AS esp32-dev

# Install ESP-IDF prerequisites
RUN apt-get update && apt-get install -y --no-install-recommends \
    gcc-arm-none-eabi \
    && rm -rf /var/lib/apt/lists/*

# Set up ESP-IDF
ENV IDF_PATH=/opt/esp-idf
ENV IDF_TOOLS_PATH=/opt/espressif

USER developer

RUN git clone --depth 1 --branch v5.1.2 --recurse-submodules --shallow-submodules \
      https://github.com/espressif/esp-idf.git "${IDF_PATH}" && \
    cd "${IDF_PATH}" && \
    ./install.sh esp32

# Set up environment
RUN echo "source ${IDF_PATH}/export.sh" >> /home/developer/.bashrc

WORKDIR /workspace

CMD ["/bin/bash"]

# ============================================
# Raspberry Pi Pico Development Stage
# ============================================
FROM base AS pico-dev

# Install Pico SDK prerequisites
RUN apt-get update && apt-get install -y --no-install-recommends \
    gcc-arm-none-eabi \
    libnewlib-arm-none-eabi \
    libstdc++-arm-none-eabi-newlib \
    && rm -rf /var/lib/apt/lists/*

# Set up Pico SDK
ENV PICO_SDK_PATH=/opt/pico-sdk

USER developer

RUN git clone --depth 1 --branch 2.2.0 --recurse-submodules --shallow-submodules \
      https://github.com/raspberrypi/pico-sdk.git "${PICO_SDK_PATH}"

# Set up environment
RUN echo "export PICO_SDK_PATH=${PICO_SDK_PATH}" >> /home/developer/.bashrc

WORKDIR /workspace

CMD ["/bin/bash"]

# ============================================
# Combined Development Environment (default)
# ============================================
FROM base AS combined

# Install all prerequisites
RUN apt-get update && apt-get install -y --no-install-recommends \
    gcc-arm-none-eabi \
    libnewlib-arm-none-eabi \
    libstdc++-arm-none-eabi-newlib \
    && rm -rf /var/lib/apt/lists/*

# Set up ESP-IDF
ENV IDF_PATH=/opt/esp-idf
ENV IDF_TOOLS_PATH=/opt/espressif

USER developer

RUN git clone --depth 1 --branch v5.1.2 --recurse-submodules --shallow-submodules \
      https://github.com/espressif/esp-idf.git "${IDF_PATH}" && \
    cd "${IDF_PATH}" && \
    ./install.sh esp32

# Set up Pico SDK
ENV PICO_SDK_PATH=/opt/pico-sdk

RUN git clone --depth 1 --branch 2.2.0 --recurse-submodules --shallow-submodules \
      https://github.com/raspberrypi/pico-sdk.git "${PICO_SDK_PATH}"

# Set up environment
RUN echo "source ${IDF_PATH}/export.sh" >> /home/developer/.bashrc && \
    echo "export PICO_SDK_PATH=${PICO_SDK_PATH}" >> /home/developer/.bashrc

WORKDIR /workspace

CMD ["/bin/bash"]
