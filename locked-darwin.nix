{ lockFile }:
let
  lock = builtins.fromJSON (builtins.readFile (builtins.toPath lockFile));
  node = lock.nodes.${lock.nodes.${lock.root}.inputs.nix-darwin}.locked;
  valid = node.type == "github"
    && node.owner == "nix-darwin"
    && node.repo == "nix-darwin"
    && builtins.isString node.rev
    && builtins.match "[0-9a-f]{40}" node.rev != null;
in
  if valid then "github:nix-darwin/nix-darwin/${node.rev}#darwin-rebuild"
  else throw "Invalid locked nix-darwin GitHub revision"
