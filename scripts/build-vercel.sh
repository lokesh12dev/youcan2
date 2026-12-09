#!/usr/bin/env bash
set -euo pipefail

flutter_version=3.47.9
flutter_revision=c197ca5199e9ee5661e865596c9c07294dfab51c
flutter_sdk=".dart_tool/vercel/flutter-$flutter_version"

if [[ ! -d "$flutter_sdk/.git" ]]; then
  mkdir -p "$(dirname "$flutter_sdk")"
  git clone --depth 1 --branch "$flutter_version" \
    https://github.com/flutter/flutter.git "$flutter_sdk"
fi

if [[ "$(git -C "$flutter_sdk" rev-parse HEAD)" != "$flutter_revision" ]]; then
  echo "Unexpected Flutter SDK revision for $flutter_version" >&2
  exit 1
fi

"$flutter_sdk/bin/flutter" pub get --enforce-lockfile

defines=()
for name in \
  CLERK_PUBLISHABLE_KEY \
  YOUCAN_CONNECT_URL \
  YOUCAN_CONNECT_TERMS_URL \
  YOUCAN_CONNECT_PRIVACY_URL \
  YOUCAN_SKIN_VIDEO_BASE; do
  if [[ -n "${!name:-}" ]]; then
    defines+=("--dart-define=$name=${!name}")
  fi
done

"$flutter_sdk/bin/flutter" build web --release --no-pub --no-web-resources-cdn --no-wasm-dry-run "${defines[@]}"
