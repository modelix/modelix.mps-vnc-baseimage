# syntax=docker/dockerfile:1

FROM jlesage/baseimage-gui:debian-13-v4.15.3@sha256:1ee0d34e84660e8432251aef6252d3c04fed39e1209dfefe68ca8403d5f27dcd AS base


# Only for the download stages, so that changes to the packages of the final image don't cause new downloads
# add-pkg is the package installer of the base image. Unlike a plain apt-get it creates the directories that /var/log
# and /var/run link to, which only exist in a running container and are written by some package scripts.
FROM base AS downloader
RUN add-pkg ca-certificates curl unzip zip


FROM downloader AS mps
ARG MPS_VERSION

COPY install-mps.sh patch-branding.sh /build/
RUN test -n "$MPS_VERSION" || { echo "Build argument MPS_VERSION is required" >&2; exit 1; } \
    && /build/install-mps.sh "$MPS_VERSION" \
    && /build/patch-branding.sh

RUN sed -i '/-Xmx/d' /mps/bin/mps64.vmoptions \
    && echo "-agentlib:jdwp=transport=dt_socket,server=y,suspend=n,address=*:5071" >> /mps/bin/mps64.vmoptions \
    && echo "-XX:MaxRAMPercentage=85" >> /mps/bin/mps64.vmoptions \
    && echo "-Didea.disable.collect.statistics=true" >> /mps/bin/mps64.vmoptions \
    && cp /mps/bin/mps64.vmoptions /mps/bin/mps.vmoptions


# Java for tools running next to MPS (Maven, Ant, the modelix workspace job). MPS itself uses the JBR it ships with.
FROM downloader AS jbr
ARG JBR_VERSION=25.0.5.1
ARG JBR_BUILD=b635.117
ARG JBR_SHA512_X64=ded03b3348312b8e0007c7cb8b5155b7126f3882486af637be58824adce60b3b43aca73e5bcbd922bfce1a32103415fa86dbb77d7a587dfc65e88366b504c549
ARG JBR_SHA512_AARCH64=7fef9f5b70e701b09e2d89e775ee856e593a8cd200add7adafacee3fe05cc6eb446e50e1f604a306d35076370f9b44bbd74f114d47321182045d438d7cd0bb3f

RUN set -eu \
    && case "$(uname -m)" in \
         x86_64) ARCH=x64; SHA512="$JBR_SHA512_X64" ;; \
         aarch64) ARCH=aarch64; SHA512="$JBR_SHA512_AARCH64" ;; \
       esac \
    && curl -fsSL --retry 5 -o /tmp/jbr.tar.gz \
        "https://cache-redirector.jetbrains.com/intellij-jbr/jbr-${JBR_VERSION}-linux-${ARCH}-${JBR_BUILD}.tar.gz" \
    && echo "$SHA512  /tmp/jbr.tar.gz" | sha512sum --check --quiet \
    && mkdir /opt/jbr \
    && tar -xzf /tmp/jbr.tar.gz -C /opt/jbr --strip-components=1 \
    && rm /tmp/jbr.tar.gz


FROM downloader AS build-tools
ARG MAVEN_VERSION=3.9.16
ARG MAVEN_SHA512=831a8591fe20c8243b1dbe7d71e3244f31d1665b0804b2e825e38cbbe5ce0cafb8338851f90780735568773e0a6cd07bbec107cda0b896b008b861075358b6f6
ARG ANT_VERSION=1.10.18
ARG ANT_SHA512=c510d744876d8da48dabc9495b023b6ec5284a0f18b40ee50d98ce099e791ca5c73e3cd4c80d3c90d3efc03f9620be43aad0a373ed47198284f7e3373e0db2c3

# The Apache CDN has only the latest release. The archive has all of them, but often refuses connections from CI runners.
RUN set -eu \
    && curl -fsSL --retry 5 -o /tmp/maven.tar.gz \
        "https://repo1.maven.org/maven2/org/apache/maven/apache-maven/${MAVEN_VERSION}/apache-maven-${MAVEN_VERSION}-bin.tar.gz" \
    && echo "$MAVEN_SHA512  /tmp/maven.tar.gz" | sha512sum --check --quiet \
    && mkdir /opt/maven \
    && tar -xzf /tmp/maven.tar.gz -C /opt/maven --strip-components=1 \
    && ANT_FILE="ant/binaries/apache-ant-${ANT_VERSION}-bin.tar.gz" \
    && { curl -fsSL --retry 5 -o /tmp/ant.tar.gz "https://dlcdn.apache.org/${ANT_FILE}" \
        || curl -fsSL --retry 5 --connect-timeout 30 -o /tmp/ant.tar.gz "https://archive.apache.org/dist/${ANT_FILE}"; } \
    && echo "$ANT_SHA512  /tmp/ant.tar.gz" | sha512sum --check --quiet \
    && mkdir /opt/ant \
    && tar -xzf /tmp/ant.tar.gz -C /opt/ant --strip-components=1 \
    && rm -rf /opt/ant/manual \
    && rm /tmp/maven.tar.gz /tmp/ant.tar.gz


FROM base

# The libraries are the ones the JBR and the native libraries of MPS need. The base image provides an X server, but no X
# client libraries.
RUN add-pkg \
        ca-certificates \
        curl \
        fontconfig \
        fonts-dejavu-core \
        git \
        less \
        libasound2t64 \
        libegl1 \
        libext2fs2t64 \
        libfontconfig1 \
        libfreetype6 \
        libgl1 \
        libx11-6 \
        libxext6 \
        libxi6 \
        libxinerama1 \
        libxrandr2 \
        libxrender1 \
        libxtst6 \
        openssh-client \
        procps \
        unzip \
        wget \
        zip

ENV APP_NAME="MPS" \
    KEEP_APP_RUNNING=1 \
    MPS_JDK=/mps/jbr \
    JAVA_HOME=/opt/jbr \
    MAVEN_HOME=/opt/maven \
    ANT_HOME=/opt/ant

# Browsers reach Xvnc only through nginx (websockify -> /tmp/vnc.sock), so Xvnc sees the same peer address for every
# client. Its blacklist counts every connection that doesn't complete authentication, so a few aborted connections
# (page reloads, closed tabs) would lock out all users with "Too many security failures". There is no VNC password
# (SecurityTypes=None) and access is authenticated in front of the pod, so the blacklist protects nothing.
# Note: -BlacklistThreshold=0 does not disable it, it blocks every connection.
ENV XVNC_SERVER_CUSTOM_PARAMS="-UseBlacklist=0"
# Only nginx talks to Xvnc, via the unix socket. Don't listen on TCP port 5900.
ENV VNC_LISTENING_PORT=-1

COPY --from=jbr /opt/jbr /opt/jbr
COPY --from=build-tools /opt/maven /opt/maven
COPY --from=build-tools /opt/ant /opt/ant
RUN ln -s /opt/jbr/bin/java /usr/local/bin/java \
    && ln -s /opt/maven/bin/mvn /usr/local/bin/mvn \
    && ln -s /opt/ant/bin/ant /usr/local/bin/ant

# ensure MPS uses the same directories during index warmup and final startup
RUN echo "/config/home" > /etc/cont-env.d/HOME \
    && echo "/config/home/.cache" > /etc/cont-env.d/XDG_CACHE_HOME \
    && echo "/config/home/.config" > /etc/cont-env.d/XDG_CONFIG_HOME \
    && echo "/config/home/.local/share" > /etc/cont-env.d/XDG_DATA_HOME \
    && echo "/config/home/.local/state" > /etc/cont-env.d/XDG_STATE_HOME

COPY --from=mps --chown=1000:1000 /mps /mps
COPY 99-set-user-home.sh /etc/cont-init.d/99-set-user-home.sh
COPY startapp.sh pre-startup.sh run-indexer.sh update-recent-projects.sh install-plugins.sh /

# public API
RUN mkdir /mps-plugins /mps-languages \
    && mkdir -p /config/home/mps-projects \
    && ln -s /config/home/mps-projects /mps-projects \
    && ln -s /config/home /mps-user-home

# default MPS project
COPY --chown=1000:1000 default-mps-project /config/home/mps-projects/default-mps-project

# MPS config directory
COPY --chown=1000:1000 mps-config /config/home/.config/Modelix/current
RUN set -e \
    && PATHS_SELECTOR="$(sed -n 's/^IDEA_PATHS_SELECTOR=//p' /mps/bin/mps.sh)" \
    && test -n "$PATHS_SELECTOR" \
    && mv /config/home/.config/Modelix/current "/config/home/.config/Modelix/${PATHS_SELECTOR}" \
    && ln -s "/config/home/.config/Modelix/${PATHS_SELECTOR}" /mps-config \
    && ln -s /config/home/.config/Modelix /config/home/.config/JetBrains

# The base image creates the users when the container starts. The indexer runs during the build and needs them earlier.
RUN chown -R 1000:1000 /config /mps-plugins /mps-languages \
    && /etc/cont-init.d/10-init-users.sh \
    && /etc/cont-init.d/99-set-user-home.sh

USER app
RUN /run-indexer.sh
USER root
