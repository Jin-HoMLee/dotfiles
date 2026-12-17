#!/usr/bin/env bash
# Keep Pi on the locked Node runtime, selected for a worker-thread file-descriptor regression
# in the previous primary input, until worker I/O is checked against its successor.
set -eu

# Keep the corrected Node first on PATH so any child Node processes Pi spawns
# also get the corrected runtime, then exec the pinned store-path bundle
# directly. There is deliberately no fallback that searches PATH for a floating
# `pi` install: the pin is the only source.
exec env PATH="@UNSTABLE_NODE_BIN@:$PATH" "@UNSTABLE_NODE_BIN@/node" "@PI_CLI@" "$@"
