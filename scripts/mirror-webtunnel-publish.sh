#!/usr/bin/env bash
# Publish webtunnel-client to mirror-cry (run on VPS with gitlab access).
set -euo pipefail

REPO_SLUG="${MIRROR_CRY_REPO:-krygag1234-a11y/mirror-cry}"
UPSTREAM="${WEBTUNNEL_UPSTREAM:-https://gitlab.torproject.org/tpo/anti-censorship/pluggable-transports/webtunnel.git}"
REF="${WEBTUNNEL_REF:-main}"
WORKDIR="${TMPDIR:-/tmp}/webtunnel-mirror-$$"
TOKEN="${GITHUB_TOKEN:-${GH_TOKEN:-}}"

[[ -n "$TOKEN" ]] || { echo "Set GITHUB_TOKEN" >&2; exit 1; }
command -v go >/dev/null || { echo "go required" >&2; exit 1; }

cleanup() { rm -rf "$WORKDIR"; }
trap cleanup EXIT

git clone --depth 1 -b "$REF" "$UPSTREAM" "$WORKDIR/src"
SHA="$(git -C "$WORKDIR/src" rev-parse --short HEAD)"
DATE="$(date -u +%Y%m%d)"
TAG="webtunnel-${DATE}-${SHA}"

cd "$WORKDIR/src"
CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -trimpath -ldflags='-s -w' -o "$WORKDIR/webtunnel-client-linux-amd64" ./main/client
CGO_ENABLED=0 GOOS=linux GOARCH=arm64 go build -trimpath -ldflags='-s -w' -o "$WORKDIR/webtunnel-client-linux-arm64" ./main/client
tar --exclude='.git' -czf "$WORKDIR/webtunnel-src.tar.gz" -C "$WORKDIR/src" .
cd "$WORKDIR"
sha256sum webtunnel-client-linux-amd64 > webtunnel-client-linux-amd64.sha256
sha256sum webtunnel-client-linux-arm64 > webtunnel-client-linux-arm64.sha256
sha256sum webtunnel-src.tar.gz > webtunnel-src.tar.gz.sha256

if curl -fsS -H "Authorization: Bearer $TOKEN" "https://api.github.com/repos/${REPO_SLUG}/releases/tags/${TAG}" >/dev/null; then
  echo "Release $TAG already exists"
  exit 0
fi

BODY="Mirror of gitlab webtunnel @${SHA} (./main/client). Published from VPS bootstrap."
payload="$(jq -n --arg tag "$TAG" --arg name "$TAG" --arg body "$BODY" '{tag_name:$tag,name:$name,body:$body,target_commitish:"main",draft:false,prerelease:false}')"
resp="$(curl -sS -w "\n%{http_code}" -X POST \
  -H "Authorization: Bearer ${TOKEN}" \
  -H "Accept: application/vnd.github+json" \
  "https://api.github.com/repos/${REPO_SLUG}/releases" \
  -d "$payload")"
code="${resp##*$'\n'}"
rel="$(echo "${resp%$'\n'*}" | jq -r '.upload_url // empty' | sed 's/{?name,label}//')"
[[ "$code" == "201" && -n "$rel" ]] || { echo "release create failed: $resp" >&2; exit 1; }

for f in webtunnel-client-linux-amd64 webtunnel-client-linux-amd64.sha256 \
         webtunnel-client-linux-arm64 webtunnel-client-linux-arm64.sha256 \
         webtunnel-src.tar.gz webtunnel-src.tar.gz.sha256; do
  curl -sS -X POST \
    -H "Authorization: Bearer ${TOKEN}" \
    -H "Accept: application/vnd.github+json" \
    -H "Content-Type: application/octet-stream" \
    "${rel}?name=${f}" \
    --data-binary @"$WORKDIR/$f" >/dev/null
  echo "uploaded $f"
done

# latest alias
curl -sS -X DELETE -H "Authorization: Bearer $TOKEN" \
  "https://api.github.com/repos/${REPO_SLUG}/git/refs/tags/latest" 2>/dev/null || true
curl -sS -X DELETE -H "Authorization: Bearer $TOKEN" \
  "https://api.github.com/repos/${REPO_SLUG}/releases/tags/latest" 2>/dev/null || true

payload2="$(jq -n --arg tag "latest" --arg name "latest ($TAG)" --arg body "Alias for $TAG" '{tag_name:$tag,name:$name,body:$body,target_commitish:"main",draft:false,prerelease:false}')"
resp2="$(curl -sS -w "\n%{http_code}" -X POST \
  -H "Authorization: Bearer ${TOKEN}" \
  -H "Accept: application/vnd.github+json" \
  "https://api.github.com/repos/${REPO_SLUG}/releases" \
  -d "$payload2")"
rel2="$(echo "${resp2%$'\n'*}" | jq -r '.upload_url // empty' | sed 's/{?name,label}//')"
for f in webtunnel-client-linux-amd64 webtunnel-client-linux-amd64.sha256 \
         webtunnel-client-linux-arm64 webtunnel-client-linux-arm64.sha256 \
         webtunnel-src.tar.gz webtunnel-src.tar.gz.sha256; do
  curl -sS -X POST \
    -H "Authorization: Bearer ${TOKEN}" \
    -H "Accept: application/vnd.github+json" \
    -H "Content-Type: application/octet-stream" \
    "${rel2}?name=${f}" \
    --data-binary @"$WORKDIR/$f" >/dev/null
done

echo "Published https://github.com/${REPO_SLUG}/releases/tag/${TAG}"
