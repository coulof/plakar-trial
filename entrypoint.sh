#!/bin/sh
# Pull the Plakar packages, import the mounted store, then run the command.
# PLAKAR_TOKEN     required to download pre-built packages (see README.md)
# PLAKAR_PACKAGES  packages to install, default is the tested pair
# PLAKAR_STORES    store file to import if present
set -eu
PLAKAR_PACKAGES=${PLAKAR_PACKAGES:-k8s@v1.1.16 s3@v1.1.14}
PLAKAR_STORES=${PLAKAR_STORES:-/etc/plakar/stores.yml}

plakar -disable-security-check >/dev/null
for pkg in $PLAKAR_PACKAGES; do
    if ! plakar pkg list | grep -qxF "$pkg"; then
        plakar pkg add "$pkg"
    fi
done
if [ -f "$PLAKAR_STORES" ]; then
    plakar store import -config "$PLAKAR_STORES"
fi
touch /tmp/plakar-ready
exec "$@"
