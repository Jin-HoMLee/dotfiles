#!/usr/bin/env bash
# Regression tests for Homebrew activation declarations.
set -euo pipefail

# shellcheck source=tests/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

CONFIG=$(cat "$ROOT/configuration.nix")
README=$(cat "$ROOT/README.md")

assert_contains "$CONFIG" 'onActivation.cleanup = "zap"' \
  "Homebrew cleanup policy remains explicit"
assert_contains "$CONFIG" '"handy"' \
  "Handy is declared as a reproducible cask"
assert_not_contains "$CONFIG" '"opensuperwhisper"' \
  "the superseded transcription cask is no longer declared"
assert_contains "$README" 'official Homebrew `handy` cask' \
  "documentation explains how Handy survives activation cleanup"

pass "Homebrew activation preserves the declarative Handy cask"

# Check the literal lists before nix-darwin deduplicates Brewfile lines. A bare
# token would keep the app but lose its tap and the cask-only trust request.
perl -0777 -ne '
  s{\#[^\n]*|/\*.*?\*/}{}gs;
  my ($brew) = /^  homebrew\s*=\s*\{(.*?)^  \};/ms;
  die "missing Homebrew configuration\n" unless defined $brew;
  die "expected zap cleanup\n" unless $brew =~ /onActivation\.cleanup\s*=\s*"zap"\s*;/;
  my ($taps) = $brew =~ /\btaps\s*=\s*\[([^]]*)\]\s*;/;
  die "unexpected Infinitary tap\n" if !defined $taps || $taps =~ /infinitary/i;

  my ($list) = $brew =~ /\bcasks\s*=\s*\[([^]]*)\]\s*;/;
  die "expected plain cask strings with default trust\n"
    unless defined $list && $list =~ /\A(?:\s*"[^"\s]+")*\s*\z/;
  my @casks = $list =~ /"([^"]+)"/g;
  my @matches = grep { $casks[$_] =~ /infinitary|firstmate/i } 0 .. $#casks;
  die "expected exactly one stable Infinitary cask after Vault
"
    unless @matches == 1 && $matches[0] > 0
      && $casks[$matches[0]] eq "infinitary-labs/tap/infinitary"
      && $casks[$matches[0] - 1] eq "automic-vault/isotopes/automic-vault";
' "$ROOT/configuration.nix" || fail "Homebrew must retain stable Infinitary with cask-only trust"
assert_contains "$README" '`infinitary-labs/tap/infinitary`' \
  "cleanup warning names the stable Infinitary cask"

pass "Homebrew declares stable Infinitary once with cask-only trust"
