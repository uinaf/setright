FROM debian:12-slim@sha256:8fc23199a66929a35c183c2592c022cd5a99f07fd512fc0e1b9cee4b7329fe2c AS guest
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    linux-image-cloud-amd64 initramfs-tools systemd systemd-sysv dbus dbus-user-session libpam-systemd udev \
    util-linux login passwd dpkg \
    && rm -rf /var/lib/apt/lists/* \
    && printf 'virtio_pci\nvirtio_blk\next4\n' >> /etc/initramfs-tools/modules \
    && update-initramfs -u -k all \
    && ln -sfn "$(basename "$(ls /boot/vmlinuz-* | head -n 1)")" /boot/vmlinuz \
    && ln -sfn "$(basename "$(ls /boot/initrd.img-* | head -n 1)")" /boot/initrd.img \
    && test -s /boot/initrd.img && test -s /boot/vmlinuz
RUN useradd --create-home --uid 1500 --user-group --shell /usr/sbin/nologin srguest \
    && useradd --create-home --uid 1501 --user-group --shell /usr/sbin/nologin srqueue \
    && useradd --create-home --uid 1502 --user-group --shell /usr/sbin/nologin srstatus \
    && useradd --create-home --uid 1503 --user-group --shell /usr/sbin/nologin srparcel \
    && chmod 700 /home/srguest /home/srqueue /home/srstatus /home/srparcel \
    && printf '/dev/vda / ext4 defaults 0 1\n' > /etc/fstab \
    && : > /etc/machine-id \
    && install -d -m 755 -o root -g root /trial /trial/demo /trial/queue /trial/status /trial/parcel /etc/sr-status /etc/sr-parcel
COPY --chown=0:0 --chmod=0644 setright-deploy.service /etc/systemd/system/setright-deploy.service
COPY --chown=0:0 --chmod=0755 deploy-lab deploy-plan deploy-helper deploy-probe deploy-repair-cut /trial/
COPY --chown=0:0 --chmod=0644 sr-demo.service /trial/demo/unit.service
COPY --chown=0:0 --chmod=0644 sr-queue.service /trial/queue/unit.service
COPY --chown=0:0 --chmod=0644 sr-status.service /trial/status/unit.service
COPY --chown=0:0 --chmod=0644 sr-parcel.service /trial/parcel/unit.service
COPY --chown=0:0 --chmod=0644 demo.json /trial/demo/grant.json
COPY --chown=0:0 --chmod=0644 queue.json /trial/queue/grant.json
COPY --chown=0:0 --chmod=0644 status.json /trial/status/grant.json
COPY --chown=0:0 --chmod=0644 parcel.json /trial/parcel/grant.json
COPY --chown=0:0 --chmod=0755 sr-demo sr-queue sr-status sr-parcel /tmp/
RUN set -eu \
    && for name in demo queue status parcel; do \
        install -d -m 755 -o root -g root "/pkg/$name/DEBIAN" "/pkg/$name/usr/bin"; \
        install -m 0755 -o root -g root "/tmp/sr-$name" "/pkg/$name/usr/bin/sr-$name"; \
        printf '%s\n' \
            "Package: sr-$name" \
            'Version: 1' \
            'Architecture: amd64' \
            'Maintainer: Setright <setright@example.invalid>' \
            "Description: Disposable $name service for Setright deployment checks" \
            > "/pkg/$name/DEBIAN/control"; \
        chmod 0644 "/pkg/$name/DEBIAN/control"; \
        dpkg-deb --root-owner-group --build "/pkg/$name" "/trial/$name/package.deb"; \
        chmod 0644 "/trial/$name/package.deb"; \
        sha256sum "/trial/$name/package.deb" | cut -d' ' -f1 > "/trial/$name/package.sha256"; \
        sha256sum "/pkg/$name/usr/bin/sr-$name" | cut -d' ' -f1 > "/trial/$name/program.sha256"; \
        chmod 0644 "/trial/$name/package.sha256" "/trial/$name/program.sha256"; \
    done \
    && rm -rf /pkg /tmp/sr-demo /tmp/sr-queue /tmp/sr-status /tmp/sr-parcel \
    && test ! -e /usr/bin/sr-demo \
    && test ! -e /usr/bin/sr-queue \
    && test ! -e /usr/bin/sr-status \
    && test ! -e /usr/bin/sr-parcel

FROM ubuntu:24.04@sha256:541f4bc68ba6724c7bbf055e3f8e9fd1be134f690a5521a22e7904249ed82f09 AS disk
RUN apt-get update && apt-get install -y --no-install-recommends e2fsprogs
COPY --from=guest / /guest
RUN cp -L /guest/boot/vmlinuz /kernel && cp -L /guest/boot/initrd.img /initrd \
    && mkfs.ext4 -q -d /guest /root.img 2G

FROM guest AS pair-guest
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends openssh-server sudo \
    && rm -rf /var/lib/apt/lists/* && rm -f /etc/ssh/ssh_host_* \
    && for unit in ssh.service ssh.socket serial-getty@ttyS0.service; do \
        ln -sfn /dev/null "/etc/systemd/system/$unit"; \
    done \
    && getent passwd sshd systemd-network \
    && useradd --create-home --uid 1504 --user-group --shell /bin/sh --password '*' sroperator \
    && chmod 700 /home/sroperator \
    && : > /etc/machine-id
COPY --chown=0:0 --chmod=0644 pair-sshd_config /etc/ssh/setright-pair.conf
COPY --chown=0:0 --chmod=0440 pair-sudoers /etc/sudoers.d/setright-pair
COPY --chown=0:0 --chmod=0644 pair.network /etc/systemd/network/10-setright-pair.network
COPY --chown=0:0 --chmod=0644 setright-pair.service /etc/systemd/system/setright-pair.service
COPY --chown=0:0 --chmod=0755 pair-agent /trial/
RUN visudo -c

FROM ubuntu:24.04@sha256:541f4bc68ba6724c7bbf055e3f8e9fd1be134f690a5521a22e7904249ed82f09 AS pair-disk
RUN apt-get update && apt-get install -y --no-install-recommends e2fsprogs
COPY --from=pair-guest / /guest
# Docker mounts its own hostname and hosts files during RUN, so set the guest's copies here.
RUN printf 'setright-pair\n' > /guest/etc/hostname \
    && printf '127.0.0.1 localhost setright-pair\n::1 localhost setright-pair\n' > /guest/etc/hosts \
    && test -u /guest/usr/bin/sudo \
    && test -z "$(find /guest/etc/ssh /guest/trial -name '*host*key*' -o -name authorized_keys)" \
    && cp -L /guest/boot/vmlinuz /kernel && cp -L /guest/boot/initrd.img /initrd \
    && mkfs.ext4 -q -d /guest /root.img 2G

FROM ubuntu:24.04@sha256:541f4bc68ba6724c7bbf055e3f8e9fd1be134f690a5521a22e7904249ed82f09 AS pair-base
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    qemu-system-x86 seabios e2fsprogs openssh-client && rm -rf /var/lib/apt/lists/* \
    && getent passwd 1000 && install -d -m 0700 -o 1000 -g 1000 /vm

FROM pair-base AS pair
COPY --from=pair-disk --chown=1000:1000 --chmod=0600 /kernel /initrd /root.img /vm/
COPY --chown=1000:1000 --chmod=0700 pair-lab /vm/
USER 1000:1000
WORKDIR /vm

FROM pair-guest AS comparison-guest
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    python3 python3-apt xz-utils \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --create-home --uid 1505 --user-group --shell /bin/sh --password '*' srbench \
    && chmod 700 /home/srbench \
    && printf '\nInclude /etc/ssh/setright-comparison.conf\n' >> /etc/ssh/setright-pair.conf \
    && : > /var/log/dpkg.log \
    && : > /etc/machine-id
COPY --chown=0:0 --chmod=0644 comparison-sshd_config /etc/ssh/setright-comparison.conf
COPY --chown=0:0 --chmod=0440 comparison-sudoers /etc/sudoers.d/setright-comparison
RUN visudo -c

FROM ubuntu:24.04@sha256:541f4bc68ba6724c7bbf055e3f8e9fd1be134f690a5521a22e7904249ed82f09 AS comparison-disk
RUN apt-get update && apt-get install -y --no-install-recommends e2fsprogs
COPY --from=comparison-guest / /guest
# Docker mounts its own hostname and hosts files during RUN, so set the guest's copies here.
RUN printf 'setright-pair\n' > /guest/etc/hostname \
    && printf '127.0.0.1 localhost setright-pair\n::1 localhost setright-pair\n' > /guest/etc/hosts \
    && test -u /guest/usr/bin/sudo && test ! -s /guest/etc/machine-id \
    && test -z "$(find /guest/etc/ssh /guest/trial /guest/home /guest/root -name '*host*key*' -o -name authorized_keys -o -name bench.pub)" \
    && cp -L /guest/boot/vmlinuz /kernel && cp -L /guest/boot/initrd.img /initrd \
    && mkfs.ext4 -q -d /guest /root.img 2G

# Start from pair-base so this image carries one guest disk, not two.
FROM pair-base AS comparison
COPY requirements.txt /opt/
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    python3-venv ca-certificates && rm -rf /var/lib/apt/lists/* \
    && python3 -m venv /opt/tools \
    && /opt/tools/bin/pip install --disable-pip-version-check --no-cache-dir --only-binary=:all: -r /opt/requirements.txt
COPY --from=comparison-disk --chown=1000:1000 --chmod=0600 /kernel /initrd /root.img /vm/
COPY --chown=1000:1000 --chmod=0700 parcel-study parcel-phase /vm/
COPY --chown=1000:1000 --chmod=0600 parcel.yml parcel.ini parcel.cfg deploy-plan deploy-helper pair-agent sr-parcel sr-parcel.service /vm/
USER 1000:1000
WORKDIR /vm

FROM ubuntu:24.04@sha256:541f4bc68ba6724c7bbf055e3f8e9fd1be134f690a5521a22e7904249ed82f09
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    qemu-system-x86 seabios e2fsprogs && rm -rf /var/lib/apt/lists/*
COPY --from=disk --chown=1000:1000 --chmod=0600 /kernel /initrd /root.img /vm/
USER 1000:1000
WORKDIR /vm
