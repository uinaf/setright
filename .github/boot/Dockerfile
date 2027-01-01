FROM ubuntu:24.04@sha256:541f4bc68ba6724c7bbf055e3f8e9fd1be134f690a5521a22e7904249ed82f09 AS guest
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    linux-image-virtual initramfs-tools systemd-sysv dbus-user-session libpam-systemd udev \
    && rm -rf /var/lib/apt/lists/* \
    && printf 'virtio_pci\nvirtio_blk\next4\n' >> /etc/initramfs-tools/modules \
    && update-initramfs -u -k all \
    && test -s /boot/initrd.img && test -s /boot/vmlinuz
RUN useradd --create-home --uid 1500 --user-group --shell /usr/sbin/nologin srguest \
    && chmod 700 /home/srguest \
    && install -d -m 700 -o srguest -g srguest /home/srguest/.lab /home/srguest/data \
    && install -d /var/lib/systemd/linger && touch /var/lib/systemd/linger/srguest \
    && printf '/dev/vda / ext4 defaults 0 1\n' > /etc/fstab \
    && truncate -s 0 /etc/machine-id
COPY setright-boot@.service setright-power@.service setright-undo-trial@.service setright-undo-demo.service home-srguest-data.mount /etc/systemd/system/
COPY setright-undo-demo.conf /etc/setright-undo-demo.conf
COPY --chmod=0755 undo-system /usr/local/bin/setright-system
COPY --chmod=0755 undo-guest /usr/local/bin/setright-undo-trial
COPY --chown=1500:1500 --chmod=0700 setright persistent-timer cycle-job boot-trial batch power-guest power-gate /home/srguest/.lab/

FROM ubuntu:24.04@sha256:541f4bc68ba6724c7bbf055e3f8e9fd1be134f690a5521a22e7904249ed82f09 AS disk
RUN apt-get update && apt-get install -y --no-install-recommends e2fsprogs
COPY --from=guest / /guest
RUN cp -L /guest/boot/vmlinuz /kernel && cp -L /guest/boot/initrd.img /initrd \
    && mkfs.ext4 -q -d /guest /root.img 2G
USER 1500:1500
WORKDIR /tmp
RUN umask 077 && /guest/home/srguest/.lab/power-gate seed \
    && mkfs.ext4 -q -E root_owner=1500:1500 -d seed seed.img 32M

FROM ubuntu:24.04@sha256:541f4bc68ba6724c7bbf055e3f8e9fd1be134f690a5521a22e7904249ed82f09
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    qemu-system-x86 seabios e2fsprogs && rm -rf /var/lib/apt/lists/* \
    && install -d -m 700 -o 1000 -g 1000 /vm/power
COPY --from=disk --chown=1000:1000 --chmod=0600 /kernel /initrd /root.img /vm/
COPY --from=disk --chown=1000:1000 --chmod=0600 /tmp/seed.img /vm/
COPY --chown=1000:1000 --chmod=0700 power-vm undo-vm /vm/
USER 1000:1000
WORKDIR /vm
