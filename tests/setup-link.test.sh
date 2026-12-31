#!/usr/bin/env bash
# Both Mac setup commands must use this checkout without clobbering an existing ~/.dotfiles.
set -euo pipefail

# shellcheck source=tests/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

scratch=$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-link.XXXXXX")
trap 'rm -rf "$scratch"' EXIT
bin="$scratch/bin"
mkdir "$bin"
# Allow only the local setup tools. Neither an installer nor a real switch is on PATH.
ln -s /bin/bash /bin/ln /usr/bin/dirname /usr/bin/head /usr/bin/sed "$bin"
ln -s /usr/bin/true "$bin/nix"
printf '#!/bin/sh\necho developer\n' > "$bin/whoami"
cat > "$bin/sudo" <<'EOF'
#!/bin/sh
: > "$HOME/sudo-called"
EOF
chmod +x "$bin/whoami" "$bin/sudo"

run_setup() {
  env -i HOME="$home" PATH="$bin" "$repo/$script" </dev/null
}

expect_conflict() {
  local output
  if output=$(run_setup 2>&1); then
    fail "$script accepted an unrelated $1 at ~/.dotfiles"
  fi
  assert_contains "$output" "$target" "$script did not identify the conflicting path"
  [[ ! -e "$home/sudo-called" ]] || fail "$script attempted a switch despite the $1"
  if [[ -L "$target" || -L "$2" ]] || ! cmp -s "$scratch/original" "$2"; then
    fail "$script overwrote the $1 or its contents"
  fi
}

expect_ready() {
  run_setup >/dev/null || fail "$script rejected $1"
  [[ -f "$home/sudo-called" && "$target" -ef "$repo" ]] \
    || fail "$script did not reach the switch with this checkout for $1"
  rm "$home/sudo-called"
}

printf 'local configuration\n' > "$scratch/original"
for script in bootstrap.sh rebuild.sh; do
  home="$scratch/$script home"
  target="$home/.dotfiles"
  repo="$home/dotfiles"
  mkdir -p "$repo"
  cp "$ROOT/$script" "$ROOT/link-dotfiles.sh" "$repo/"
  printf '  user = "developer";\n' > "$repo/flake.nix"

  cp "$scratch/original" "$target"
  expect_conflict file "$target"
  rm "$target"

  # Even without -f, ln can succeed inside a directory if the checkout name is free.
  mkdir "$target"
  cp "$scratch/original" "$target/settings"
  expect_conflict directory "$target/settings"
  [[ ! -L "$target/dotfiles" ]] || fail "$script linked into an unrelated directory"
  mv "$target/settings" "$target/dotfiles"
  expect_conflict directory "$target/dotfiles"
  mv "$target" "$home/previous"

  expect_ready 'a fresh home'
  expect_ready 'a link to this checkout'
  rm "$target"
  ln -s "$home/previous" "$target"
  expect_ready 'a link to a previous checkout'
  rm "$target"

  mv "$repo" "$target"
  repo="$target"
  expect_ready 'a checkout at ~/.dotfiles'
  [[ ! -L "$target/.dotfiles" ]] || fail "$script linked the checkout into itself"
  pass "$script protects existing files and directories and resolves the intended checkout"
done
