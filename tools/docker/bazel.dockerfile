ARG BASE_IMAGE_OS_NAME=ubuntu
ARG BASE_IMAGE_OS_VERSION=noble
FROM ${BASE_IMAGE_OS_NAME}:${BASE_IMAGE_OS_VERSION}
ARG TARGETARCH

COPY --chown=0:0 bazel/install-deps.sh /

RUN apt-get update && apt install -y wget python3 python3-venv curl pigz patchelf devscripts debhelper rpm zip maven default-jdk
RUN wget -O /usr/local/bin/bazel \
        https://github.com/bazelbuild/bazelisk/releases/latest/download/bazelisk-linux-${TARGETARCH} && \
        chmod +x /usr/local/bin/bazel

# run after wget installation to take advantage of pkg cache cleaning
RUN CLEAN_PKG_CACHE=true /install-deps.sh && rm /install-deps.sh

# install docker
RUN bash -c \
        "curl -fsSLo - https://download.docker.com/linux/static/stable/$(uname -m)/docker-27.2.1.tgz | \
           tar xzvf - --strip 1 -C /usr/local/bin docker/docker && \
         mkdir -p /root/.docker/cli-plugins && \
         curl -fsSL https://github.com/docker/buildx/releases/download/v0.17.1/buildx-v0.17.1.linux-${TARGETARCH} -o /root/.docker/cli-plugins/docker-buildx && \
         chmod +x /root/.docker/cli-plugins/docker-buildx"

# CI will run this container as root, but a non-root user will clone the repo and set it up,
# so we should just ignore these warnings for now.
RUN git config --global --add safe.directory '*'

# task shell emulation doesn't implement hash but this is needed for venvs
# Provide a wrapper, fedora does this out of the box but ubuntu doesn't
RUN printf '#!/usr/bin/bash\nbuiltin hash "$@"\n' > /usr/bin/hash && chmod +x /usr/bin/hash

# OMB for PGO/bolt training
RUN git clone https://github.com/redpanda-data/openmessaging-benchmark && \
        cd openmessaging-benchmark && git checkout 0c0d504e474e142d9ba38d4b16e3c50b8933118a && \
        mvn install -Dlicense.skip -DskipTests && \
        mkdir /opt/openmessaging-benchmark && \
        tar xvf package-minimal/target/openmessaging-benchmark-0.0.1-SNAPSHOT-bin.tar.gz -C /opt/openmessaging-benchmark --strip-components=1 && \
        cd .. && rm -rf openmessaging-benchmark && rm -rf $HOME/.m2
