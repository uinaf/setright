FROM ubuntu:24.04
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends openssh-server python3 && \
    rm -f /etc/ssh/ssh_host_* && mkdir -p /run/sshd && useradd -m -s /bin/sh tester
WORKDIR /home/tester
CMD ["/usr/sbin/sshd", "-D", "-e", "-f", "/dev/null", "-h", "/host_key", "-o", "LogLevel=VERBOSE", "-o", "UsePAM=yes", "-o", "AuthorizedKeysFile=/client.pub", "-o", "AllowUsers=tester", "-o", "AuthenticationMethods=publickey", "-o", "DisableForwarding=yes", "-o", "Subsystem=sftp internal-sftp"]
