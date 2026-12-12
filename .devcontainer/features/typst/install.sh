#!/usr/bin/env bash

# Install the Typst compiler from the official GitHub release tarballs. There is no
# apt package, and the devcontainer registry features for Typst are third-party, so
# fetching the release binary directly is both simpler and easier to pin.
#
# Every download is checked against a SHA-256 digest listed in `digest` below, so only
# versions listed there can be installed. To upgrade, add the new version's digests
# (https://api.github.com/repos/<repo>/releases/tags/vX.Y.Z lists them) and change the
# default in devcontainer-feature.json.

set -eu

VERSION="${VERSION:-0.15.1}"
INSTALLTYPSTYLE="${INSTALLTYPSTYLE:-true}"

TYPST_REPO=typst/typst
TYPSTYLE_REPO=typstyle-rs/typstyle

# Prints the SHA-256 of a release file, named <tool>-<version>-<target>; fails for one
# not listed.
digest() {
    case "$1" in
        typst-0.15.1-x86_64-unknown-linux-musl) echo a6d077d0a95eed5a2eba715b2dae06be954f624ccbf85758a03f389ded33118c ;;
        typst-0.15.1-aarch64-unknown-linux-musl) echo 5aa8d74a3d906e60ea12a66ac2f37f8eef1b14cbad7182a745e393a10c23dcee ;;
        typstyle-0.15.1-x86_64-unknown-linux-musl) echo 7aaa0b0fe54ee859c2e138c3f8d307960b06fe072ab9eb14bcf6ab50b5fe9c86 ;;
        typstyle-0.15.1-aarch64-unknown-linux-gnu) echo 2e7bff51079d2f1faaf8629972e79c3d51a3deeaf9b16386ea83334b94773ad1 ;;
        *) return 1 ;;
    esac
}

export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y --no-install-recommends ca-certificates curl tar xz-utils
rm -rf /var/lib/apt/lists/*

case "$(uname -m)" in
    x86_64 | amd64)
        TYPST_TARGET=x86_64-unknown-linux-musl
        TYPSTYLE_TARGET=x86_64-unknown-linux-musl
        ;;
    aarch64 | arm64)
        TYPST_TARGET=aarch64-unknown-linux-musl
        # typstyle publishes no musl build for arm64.
        TYPSTYLE_TARGET=aarch64-unknown-linux-gnu
        ;;
    *)
        echo "typst: ERROR --- unsupported architecture $(uname -m)" >&2
        exit 1
        ;;
esac

TYPST_SHA256="$(digest "typst-$VERSION-$TYPST_TARGET")" || {
    echo "typst: ERROR --- no SHA-256 digest listed for Typst $VERSION ($TYPST_TARGET); add it to install.sh" >&2
    exit 1
}

WORKDIR="$(mktemp -d)"
trap 'rm -rf "$WORKDIR"' EXIT

echo "typst: installing v$VERSION ($TYPST_TARGET)"
curl -sSfL "https://github.com/$TYPST_REPO/releases/download/v${VERSION}/typst-${TYPST_TARGET}.tar.xz" \
    -o "$WORKDIR/typst.tar.xz"
echo "$TYPST_SHA256  $WORKDIR/typst.tar.xz" | sha256sum -c -
tar -xJf "$WORKDIR/typst.tar.xz" -C "$WORKDIR"
install -m 0755 "$WORKDIR/typst-${TYPST_TARGET}/typst" /usr/local/bin/typst

if [ "$INSTALLTYPSTYLE" = "true" ]; then
    # typstyle's version numbers track Typst's, so install the matching release. The
    # formatter is a convenience, so a failure here must not fail the build.
    if TYPSTYLE_SHA256="$(digest "typstyle-$VERSION-$TYPSTYLE_TARGET")"; then
        curl -sSfL "https://github.com/$TYPSTYLE_REPO/releases/download/v${VERSION}/typstyle-${TYPSTYLE_TARGET}" \
            -o "$WORKDIR/typstyle" \
            && echo "$TYPSTYLE_SHA256  $WORKDIR/typstyle" | sha256sum -c - \
            && install -m 0755 "$WORKDIR/typstyle" /usr/local/bin/typstyle \
            && echo "typst: installed typstyle v$VERSION" \
            || true
    else
        echo "typst: no SHA-256 digest listed for typstyle $VERSION ($TYPSTYLE_TARGET)" >&2
    fi
    [ -x /usr/local/bin/typstyle ] || echo "typst: WARNING --- could not install typstyle" >&2
fi

echo "typst: $(typst --version)"
