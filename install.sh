#!/bin/sh
# Installs the `ci-once` command on macOS and Linux. Rerun it to update.
#   curl -fsSL https://raw.githubusercontent.com/shubhtanna/CI-ONCE/main/install.sh | sh
# Uninstall: rm -rf ~/.ci-once, then remove the "# ci-once" line from your shell profile.
set -eu

fail() {
  echo "ci-once: $1" >&2
  exit 1
}

# Everything is in a function called on the last line, so a cut-off download runs nothing.
main() {
  base="${CI_ONCE_BASE_URL:-https://raw.githubusercontent.com/shubhtanna/CI-ONCE/main}"
  home="$HOME/.ci-once"
  bin="$home/bin"

  command -v git >/dev/null 2>&1 || fail "git is required: https://git-scm.com"
  command -v node >/dev/null 2>&1 || fail "Node.js 20 or newer is required: https://nodejs.org"
  node -e 'process.exit(parseInt(process.versions.node, 10) >= 20 ? 0 : 1)' ||
    fail "Node.js 20 or newer is required (you have $(node -v)): https://nodejs.org"

  # Download everything before replacing anything, so a failed update keeps the old version.
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT
  for f in ci-once.mjs lib.mjs disk.mjs; do
    # GitHub's file server sometimes answers 503; curl waits and tries again.
    curl -fsSL --retry 4 "$base/cli/$f" -o "$tmp/$f" || fail "could not download $base/cli/$f"
  done

  mkdir -p "$home/cli" "$bin"
  cp "$tmp"/*.mjs "$home/cli/"
  # shellcheck disable=SC2016 # expanded when ci-once runs, not now
  printf '%s\n' '#!/bin/sh' 'exec node "$HOME/.ci-once/cli/ci-once.mjs" "$@"' >"$bin/ci-once"
  chmod +x "$bin/ci-once"

  echo "ci-once is installed in $home"
  case ":$PATH:" in
    *":$bin:"*) ;;
    *) add_to_path ;;
  esac
  echo "Next, in any repository that uses Jest and GitHub Actions:"
  echo "  ci-once init"
}

add_to_path() {
  # shellcheck disable=SC2016 # expanded by the user's shell at start-up
  line='export PATH="$HOME/.ci-once/bin:$PATH" # ci-once'
  case "${SHELL:-}" in
    */zsh) profile="${ZDOTDIR:-$HOME}/.zshrc" ;;
    */bash) if [ "$(uname)" = Darwin ]; then profile="$HOME/.bash_profile"; else profile="$HOME/.bashrc"; fi ;;
    */fish)
      profile="${XDG_CONFIG_HOME:-$HOME/.config}/fish/conf.d/ci-once.fish"
      # shellcheck disable=SC2016
      line='set -gx PATH "$HOME/.ci-once/bin" $PATH # ci-once'
      ;;
    *) profile="$HOME/.profile" ;;
  esac
  mkdir -p "$(dirname "$profile")"
  if ! grep -qF "$line" "$profile" 2>/dev/null; then
    printf '\n%s\n' "$line" >>"$profile"
    echo "Added it to your PATH in $profile"
  fi
  echo "Open a new terminal window so the ci-once command is found."
}

main "$@"
