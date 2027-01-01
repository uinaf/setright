FROM debian:12-slim@sha256:8fc23199a66929a35c183c2592c022cd5a99f07fd512fc0e1b9cee4b7329fe2c AS guest
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    linux-image-cloud-amd64 initramfs-tools systemd systemd-sysv dbus dbus-user-session libpam-systemd udev \
    util-linux login passwd dpkg openssh-server sudo python3 unattended-upgrades \
    && rm -rf /var/lib/apt/lists/* \
    && rm -f /etc/ssh/ssh_host_* \
    && printf 'virtio_pci\nvirtio_blk\next4\n' >> /etc/initramfs-tools/modules \
    && update-initramfs -u -k all \
    && ln -sfn "$(basename "$(ls /boot/vmlinuz-* | head -n 1)")" /boot/vmlinuz \
    && ln -sfn "$(basename "$(ls /boot/initrd.img-* | head -n 1)")" /boot/initrd.img \
    && test -s /boot/initrd.img && test -s /boot/vmlinuz
RUN useradd --create-home --uid 1505 --user-group --shell /bin/sh --password '*' srbench \
    && chmod 700 /home/srbench \
    && printf '/dev/vda / ext4 defaults 0 1\n' > /etc/fstab \
    && : > /etc/machine-id \
    && install -d -m 755 -o root -g root /trial \
    && for unit in ssh.service ssh.socket serial-getty@ttyS0.service; do \
        ln -sfn /dev/null "/etc/systemd/system/$unit"; \
    done
COPY --chown=0:0 --chmod=0644 role-sshd_config /etc/ssh/role-sshd.conf
COPY --chown=0:0 --chmod=0440 role-sudoers /etc/sudoers.d/setright-role
COPY --chown=0:0 --chmod=0644 role.network /etc/systemd/network/10-setright-role.network
COPY --chown=0:0 --chmod=0644 role-ssh.service /etc/systemd/system/role-ssh.service
COPY --chown=0:0 --chmod=0755 role-guest /trial/role-guest
COPY --chown=0:0 --chmod=0755 system /trial/system
COPY --chown=0:0 --chmod=0755 system-cut /trial/system-cut
RUN visudo -c

FROM ubuntu:24.04@sha256:541f4bc68ba6724c7bbf055e3f8e9fd1be134f690a5521a22e7904249ed82f09 AS disk
RUN apt-get update && apt-get install -y --no-install-recommends e2fsprogs
COPY --from=guest / /guest
# Docker mounts its own hostname and hosts files during RUN, so set the guest's copies here.
RUN printf 'setright-role\n' > /guest/etc/hostname \
    && printf '127.0.0.1 localhost setright-role\n::1 localhost setright-role\n' > /guest/etc/hosts \
    && test -u /guest/usr/bin/sudo \
    && test -z "$(find /guest/etc/ssh /guest/trial /guest/home /guest/root -name '*host*key*' -o -name authorized_keys -o -name bench.pub)" \
    && cp -L /guest/boot/vmlinuz /kernel && cp -L /guest/boot/initrd.img /initrd \
    && mkfs.ext4 -q -d /guest /root.img 2G

FROM ubuntu:24.04@sha256:541f4bc68ba6724c7bbf055e3f8e9fd1be134f690a5521a22e7904249ed82f09 AS base
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    qemu-system-x86 seabios e2fsprogs openssh-client && rm -rf /var/lib/apt/lists/* \
    && getent passwd 1000 && install -d -m 0700 -o 1000 -g 1000 /vm

FROM base AS controller
COPY requirements.txt congestion-requirements.yml /opt/
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    python3-venv ca-certificates && rm -rf /var/lib/apt/lists/* \
    && python3 -m venv /opt/tools \
    && /opt/tools/bin/pip install --disable-pip-version-check --no-cache-dir --only-binary=:all: -r /opt/requirements.txt \
    && /opt/tools/bin/ansible-galaxy collection install --no-deps -r /opt/congestion-requirements.yml -p /usr/share/ansible/collections
COPY --from=disk --chown=1000:1000 --chmod=0600 /kernel /initrd /root.img /vm/
COPY --chown=1000:1000 --chmod=0700 role-study package-updates timezone congestion /vm/
COPY --chown=1000:1000 --chmod=0600 updates.yml updates.ini updates.cfg updates-routine.j2 updates-stop.yml timezone.yml timezone.ini timezone.cfg timezone-stop.yml congestion.yml congestion.ini congestion.cfg congestion-stop.yml /vm/
USER 1000:1000
WORKDIR /vm
