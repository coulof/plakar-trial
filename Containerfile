# Plakar CLI on SUSE BCI. Unofficial, linux/amd64.
# No Plakar package is baked in: entrypoint.sh pulls them at start with PLAKAR_TOKEN.
FROM registry.suse.com/bci/bci-base:16.0
ARG PLAKAR_VERSION=1.1.8
LABEL org.opencontainers.image.title="plakar-k8s (unofficial)" \
      org.opencontainers.image.description="Plakar CLI on SUSE BCI, packages pulled at start" \
      org.opencontainers.image.version="${PLAKAR_VERSION}" \
      org.opencontainers.image.licenses="ISC"
RUN base=https://github.com/PlakarKorp/plakar/releases/download/v${PLAKAR_VERSION} \
 && cd /tmp \
 && curl -sSfLO $base/plakar_${PLAKAR_VERSION}_linux_amd64.rpm \
 && curl -sSfLO $base/plakar_${PLAKAR_VERSION}_checksums.txt \
 && grep " plakar_${PLAKAR_VERSION}_linux_amd64.rpm\$" plakar_${PLAKAR_VERSION}_checksums.txt | sha256sum -c - \
 && rpm -i plakar_${PLAKAR_VERSION}_linux_amd64.rpm \
 && rm plakar_${PLAKAR_VERSION}_* \
 && useradd --create-home --uid 1000 plakar
COPY --chmod=0755 entrypoint.sh /usr/local/bin/entrypoint.sh
USER 1000
ENV HOME=/home/plakar
WORKDIR /home/plakar
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["sleep", "infinity"]
