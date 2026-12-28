FROM debian:12-slim
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    clang-16 lld-16 libc6-dev && rm -rf /var/lib/apt/lists/*
ENV PATH="/trial/.lab/compiler:/usr/lib/llvm-16/bin:/usr/bin:/bin" HOME="/tmp/home"
WORKDIR /trial
