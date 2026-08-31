#!/usr/bin/env bash
# Idempotent bootstrap for the LiveKit Agents monorepo.
# Mirrors the install steps used by the GitHub Actions workflows
# (tests.yml, check-types.yml, ruff.yml) so lint, type-check and tests
# behave the same locally as in CI.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_root"

# --- System dependencies -----------------------------------------------------
# ffmpeg is required by the audio codec tests (livekit-agents[codecs]).
sudo apt-get update -qq
sudo apt-get install -y -qq --no-install-recommends ffmpeg

# --- Shell environment --------------------------------------------------------
# pip performs user installs on this image (PEP 668), so console scripts land in
# ~/.local/bin. Make sure future shells can find ruff/mypy/pytest, and provide
# dev-mode LiveKit credentials that match the local `livekit-server --dev`.
ensure_line() {
  local line="$1" file="$2"
  grep -qxF "$line" "$file" 2>/dev/null || echo "$line" >>"$file"
}
touch "$HOME/.bashrc"
ensure_line 'export PATH="$HOME/.local/bin:$PATH"' "$HOME/.bashrc"
ensure_line 'export LIVEKIT_URL="ws://localhost:7880"' "$HOME/.bashrc"
ensure_line 'export LIVEKIT_API_KEY="devkey"' "$HOME/.bashrc"
ensure_line 'export LIVEKIT_API_SECRET="secret"' "$HOME/.bashrc"
export PATH="$HOME/.local/bin:$PATH"

# --- Python packages ----------------------------------------------------------
python3 -m pip install --upgrade pip

# Core library + test/lint/type-check tooling.
python3 -m pip install \
  pytest pytest-asyncio pytest-timeout psutil ruff mypy \
  './livekit-agents[codecs]'

# Test-only dependencies.
python3 -m pip install -r ./tests/test-requirements.txt

# All first-party plugins (editable-friendly install of each package).
for dir in livekit-plugins/*/; do
  python3 -m pip install "$dir"
done

# Type stubs consumed by the check-types workflow.
python3 -m pip install \
  pandas-stubs \
  types-Pygments \
  types-cachetools \
  types-cffi \
  types-psutil \
  types-pyOpenSSL \
  types-requests \
  types-openpyxl

# --- LiveKit server -----------------------------------------------------------
# Local dev server so an agent worker can register and run jobs end to end.
if ! command -v livekit-server >/dev/null 2>&1; then
  curl -sSL https://get.livekit.io | sudo bash
fi

echo "LiveKit Agents environment ready."
