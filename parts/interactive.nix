{ ... }: {
  environment.shellAliases = {
    nd = "nix develop";
    nfcheck = "nix flake check";
    gs = "git status --short --branch";
    v = "nvim";
  };
  environment.variables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
  };
}
