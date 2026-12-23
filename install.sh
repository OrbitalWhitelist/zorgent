#!/usr/bin/env bash
# ZorGent installer — detect agent type, install skills to the right place.
# Usage: ./install.sh [--all|--hermes|--claude|--codex|--generic]

set -euo pipefail
REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
TARGET="${1:---detect}"

installed=""

install_hermes() {
  local base="${HOME}/.hermes/skills/roblox-script-patching"
  mkdir -p "$base"/{zorgent,game-hierarchy-search,function-support,ro-engineer}
  cp "$REPO_DIR/skills/zorgent/SKILL.md"                 "$base/zorgent/"
  cp "$REPO_DIR/skills/game-hierarchy-search/SKILL.md"   "$base/game-hierarchy-search/"
  cp "$REPO_DIR/skills/function-support/SKILL.md"        "$base/function-support/"
  cp "$REPO_DIR/skills/ro-engineer/SKILL.md"             "$base/ro-engineer/"
  installed="$installed hermes($base)"
}

install_claude() {
  local base="${HOME}/.claude/skills"
  mkdir -p "$base"/{zorgent,game-hierarchy-search,function-support,ro-engineer}
  cp "$REPO_DIR/skills/"*/SKILL.md "$base"/zorgent/ 2>/dev/null || true
  cp "$REPO_DIR/skills/zorgent/SKILL.md"               "$base/zorgent/SKILL.md"
  cp "$REPO_DIR/skills/game-hierarchy-search/SKILL.md" "$base/game-hierarchy-search/SKILL.md"
  cp "$REPO_DIR/skills/function-support/SKILL.md"      "$base/function-support/SKILL.md"
  cp "$REPO_DIR/skills/ro-engineer/SKILL.md"           "$base/ro-engineer/SKILL.md"
  installed="$installed claude-code($base)"
}

install_codex() {
  local base="${HOME}/.codex/skills"
  mkdir -p "$base"/{zorgent,game-hierarchy-search,function-support,ro-engineer}
  cp "$REPO_DIR/skills/zorgent/SKILL.md"               "$base/zorgent/SKILL.md"
  cp "$REPO_DIR/skills/game-hierarchy-search/SKILL.md" "$base/game-hierarchy-search/SKILL.md"
  cp "$REPO_DIR/skills/function-support/SKILL.md"      "$base/function-support/SKILL.md"
  cp "$REPO_DIR/skills/ro-engineer/SKILL.md"           "$base/ro-engineer/SKILL.md"
  installed="$installed codex($base)"
}

install_generic() {
  # No skill system? Just keep the files next to the repo; agent reads them by path.
  installed="$installed generic(read files in $REPO_DIR/skills/ directly)"
}

detect_and_install() {
  if [ -d "$HOME/.hermes" ]; then install_hermes; fi
  if [ -d "$HOME/.claude" ]; then install_claude; fi
  if [ -d "$HOME/.codex" ]; then install_codex; fi
  if [ -z "$installed" ]; then install_generic; fi
}

case "$TARGET" in
  --hermes)  install_hermes ;;
  --claude)  install_claude ;;
  --codex)   install_codex ;;
  --generic) install_generic ;;
  --all)     install_hermes; install_claude; install_codex ;;
  --detect)  detect_and_install ;;
  *) echo "Usage: ./install.sh [--all|--hermes|--claude|--codex|--generic]"; exit 1 ;;
esac

echo "✅ ZorGent installed to:$installed"
echo ""
echo "How to use (in your agent's chat):"
echo '  Pakai skill "zorgent". Sebelum eksekusi: (1) audit game dulu, jangan tebak'
echo '  payload remote (dump sendiri); (2) error wajib tampak: xpcall + debug.traceback,'
echo '  no silent pcall; (3) semua API dari kode proven/docs resmi, sisanya HIPOTESIS.'
echo ""
echo "Full docs: $(basename "$REPO_DIR")/ZorGent.md (630KB gabungan — jangan dipaste ke prompt,"
echo "pakai per-skill SKILL.md atau knowledge-file yang diload on demand)"
