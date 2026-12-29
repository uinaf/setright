FROM debian:12-slim@sha256:8fc23199a66929a35c183c2592c022cd5a99f07fd512fc0e1b9cee4b7329fe2c AS guest
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    linux-image-amd64 initramfs-tools systemd systemd-sysv dbus dbus-user-session libpam-systemd udev \
    util-linux login passwd dpkg \
    && rm -rf /var/lib/apt/lists/* \
    && printf 'virtio_pci\nvirtio_blk\next4\n' >> /etc/initramfs-tools/modules \
    && update-initramfs -u -k all \
    && ln -sfn "$(basename "$(ls /boot/vmlinuz-* | head -n 1)")" /boot/vmlinuz \
    && ln -sfn "$(basename "$(ls /boot/initrd.img-* | head -n 1)")" /boot/initrd.img \
    && test -s /boot/initrd.img && test -s /boot/vmlinuz
RUN useradd --create-home --uid 1500 --user-group --shell /usr/sbin/nologin srguest \
    && chmod 700 /home/srguest \
    && printf '/dev/vda / ext4 defaults 0 1\n' > /etc/fstab \
    && : > /etc/machine-id \
    && install -d -m 755 -o root -g root /trial
COPY --chown=0:0 --chmod=0644 setright-deploy.service /etc/systemd/system/setright-deploy.service
COPY --chown=0:0 --chmod=0755 deploy-lab deploy-plan deploy-helper /trial/
COPY --chown=0:0 --chmod=0644 sr-demo.service /trial/sr-demo.service
COPY --chown=0:0 --chmod=0755 sr-demo /tmp/sr-demo
RUN install -d -m 755 -o root -g root /pkg/DEBIAN /pkg/usr/bin \
    && install -m 0755 -o root -g root /tmp/sr-demo /pkg/usr/bin/sr-demo \
    && printf '%s\n' \
        'Package: sr-demo' \
        'Version: 1' \
        'Architecture: amd64' \
        'Maintainer: Setright <setright@example.invalid>' \
        'Description: Disposable demo service for Setright deployment checks' \
        > /pkg/DEBIAN/control \
    && chmod 0644 /pkg/DEBIAN/control \
    && dpkg-deb --root-owner-group --build /pkg /trial/demo.deb \
    && chmod 0644 /trial/demo.deb \
    && sha256sum /trial/demo.deb | cut -d' ' -f1 > /trial/demo.sha256 \
    && sha256sum /pkg/usr/bin/sr-demo | cut -d' ' -f1 > /trial/program.sha256 \
    && chmod 0644 /trial/demo.sha256 /trial/program.sha256 \
    && rm -rf /pkg /tmp/sr-demo \
    && test ! -e /usr/bin/sr-demo

FROM ubuntu:24.04@sha256:541f4bc68ba6724c7bbf055e3f8e9fd1be134f690a5521a22e7904249ed82f09 AS disk
RUN apt-get update && apt-get install -y --no-install-recommends e2fsprogs
COPY --from=guest / /guest
RUN cp -L /guest/boot/vmlinuz /kernel && cp -L /guest/boot/initrd.img /initrd \
    && mkfs.ext4 -q -d /guest /root.img 2G

FROM ubuntu:24.04@sha256:541f4bc68ba6724c7bbf055e3f8e9fd1be134f690a5521a22e7904249ed82f09
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    qemu-system-x86 seabios e2fsprogs && rm -rf /var/lib/apt/lists/*
COPY --from=disk --chown=1000:1000 --chmod=0600 /kernel /initrd /root.img /vm/
USER 1000:1000
WORKDIR /vm
