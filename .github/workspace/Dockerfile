FROM debian:12-slim AS staged
WORKDIR /trial
RUN apt-get update && apt-get --download-only --no-install-recommends --no-remove -y install \
    clang-16 lld-16 libc6-dev && test -n "$(find /var/cache/apt/archives -name '*.deb' -print -quit)" \
    && printf 'debian-12-offline\n' > /trial/prerequisites && chmod 600 /trial/prerequisites

FROM staged AS builder
RUN --network=none DEBIAN_FRONTEND=noninteractive apt-get --no-download --no-install-recommends --no-remove -y install \
    clang-16 lld-16 libc6-dev && rm -rf /var/lib/apt/lists/* /trial/prerequisites
ENV PATH="/trial/.lab/compiler:/usr/lib/llvm-16/bin:/usr/bin:/bin" HOME="/tmp/home"
