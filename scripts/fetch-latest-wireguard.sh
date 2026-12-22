#!/bin/bash
set -e
USER_AGENT="WireGuard-AndroidROMBuild/0.3 ($(uname -a))"

exec 9>.wireguard-fetch-lock
flock -n 9 || exit 0

[[ $(( $(date +%s) - $(stat -c %Y "net/wireguard/.check" 2>/dev/null || echo 0) )) -gt 86400 ]] || exit 0

while read -r distro package version _; do
	if [[ $distro == upstream && $package == linuxcompat ]]; then
		VERSION="$version"
		break
	fi
done < <(curl -A "$USER_AGENT" -LSs https://build.wireguard.com/distros.txt)

if [[ -z $VERSION ]]; then
	echo "fetch-latest-wireguard: cannot get version, keeping existing net/wireguard" >&2
	exit 0
fi

if [[ -f net/wireguard/version.h && $(< net/wireguard/version.h) == *$VERSION* ]]; then
	touch net/wireguard/.check
	exit 0
fi

# download into a temp dir first: a failed download must not wipe the existing net/wireguard
TMP=$(mktemp -d net/.wireguard-fetch.XXXXXX)
trap 'rm -rf "$TMP"' EXIT
chmod 755 "$TMP"
if ! curl -A "$USER_AGENT" -LsS --connect-timeout 30 --max-time 300 "https://git.zx2c4.com/wireguard-linux-compat/snapshot/wireguard-linux-compat-$VERSION.tar.xz" | tar -C "$TMP" -xJf - --strip-components=2 "wireguard-linux-compat-$VERSION/src" 2>/dev/null || [[ ! -f $TMP/Kconfig ]]; then
	echo "fetch-latest-wireguard: download failed, keeping existing net/wireguard" >&2
	exit 0
fi
sed -i 's/tristate/bool/;s/default m/default y/;' "$TMP/Kconfig"
rm -rf net/wireguard
mv "$TMP" net/wireguard
trap - EXIT
touch net/wireguard/.check
