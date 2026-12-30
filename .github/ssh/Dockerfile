FROM ubuntu:24.04@sha256:541f4bc68ba6724c7bbf055e3f8e9fd1be134f690a5521a22e7904249ed82f09 AS base

FROM base AS link
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends iproute2
ENTRYPOINT ["/usr/sbin/ip", "link", "set", "dev", "eth0"]

FROM base AS ssh
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends openssh-server python3 && \
    rm -f /etc/ssh/ssh_host_* && mkdir -p /run/sshd && useradd -m -s /bin/sh tester
WORKDIR /home/tester
CMD ["/usr/sbin/sshd", "-D", "-e", "-f", "/dev/null", "-h", "/host_key", "-o", "LogLevel=VERBOSE", "-o", "UsePAM=yes", "-o", "AuthorizedKeysFile=/client.pub", "-o", "AllowUsers=tester", "-o", "AuthenticationMethods=publickey", "-o", "DisableForwarding=yes", "-o", "Subsystem=sftp internal-sftp"]
