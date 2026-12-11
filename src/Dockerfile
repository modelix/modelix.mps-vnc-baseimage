# syntax=docker/dockerfile:1@sha256:572cebbc2b15e6f84c077742952674889cb63cd5e9b80abdffcbe587b6f19183

FROM jlesage/baseimage-gui:debian-13-v4.15.3@sha256:1ee0d34e84660e8432251aef6252d3c04fed39e1209dfefe68ca8403d5f27dcd AS base


# Only for the download stages, so that changes to the packages of the final image don't cause new downloads
# add-pkg is the package installer of the base image. Unlike a plain apt-get it creates the directories that /var/log
# and /var/run link to, which only exist in a running container and are written by some package scripts.
FROM base AS downloader
RUN add-pkg ca-certificates curl unzip zip
COPY download.sh /usr/local/bin/download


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
# Format: <version>b<build>, as in the tags of the releases
# renovate: datasource=github-releases depName=JetBrains/JetBrainsRuntime
ARG JBR_VERSION=25.0.5.1b635.117

RUN set -eu \
    && case "$(uname -m)" in \
         x86_64) ARCH=x64 ;; \
         aarch64) ARCH=aarch64 ;; \
       esac \
    && JBR_URL="https://cache-redirector.jetbrains.com/intellij-jbr/jbr-${JBR_VERSION%b*}-linux-${ARCH}-b${JBR_VERSION##*b}.tar.gz" \
    && download "$JBR_URL" "$JBR_URL.checksum" sha512 /tmp/jbr.tar.gz \
    && mkdir /opt/jbr \
    && tar -xzf /tmp/jbr.tar.gz -C /opt/jbr --strip-components=1 \
    && rm /tmp/jbr.tar.gz


FROM downloader AS build-tools
# renovate: datasource=maven depName=org.apache.maven:apache-maven
ARG MAVEN_VERSION=3.10.3
# renovate: datasource=maven depName=org.apache.ant:ant
ARG ANT_VERSION=1.10.18

# The Apache CDN has only the latest release of Ant. The archive has all of them, but often refuses connections from CI
# runners. Apache asks to get the checksums from its own server instead of the CDN.
RUN set -eu \
    && MAVEN_URL="https://repo1.maven.org/maven2/org/apache/maven/apache-maven/${MAVEN_VERSION}/apache-maven-${MAVEN_VERSION}-bin.tar.gz" \
    && download "$MAVEN_URL" "$MAVEN_URL.sha512" sha512 /tmp/maven.tar.gz \
    && mkdir /opt/maven \
    && tar -xzf /tmp/maven.tar.gz -C /opt/maven --strip-components=1 \
    && ANT_FILE="ant/binaries/apache-ant-${ANT_VERSION}-bin.tar.gz" \
    && { download "https://dlcdn.apache.org/${ANT_FILE}" "https://downloads.apache.org/${ANT_FILE}.sha512" sha512 /tmp/ant.tar.gz \
        || download "https://archive.apache.org/dist/${ANT_FILE}" "https://archive.apache.org/dist/${ANT_FILE}.sha512" sha512 /tmp/ant.tar.gz; } \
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
