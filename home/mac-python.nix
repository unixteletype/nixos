{ pkgs, ... }:
{
  home.packages = [
    (pkgs.python314.withPackages (ps: with ps; [
      jupyterlab
      jax
      ollama
      torchvision
      fqdn
      isoduration
      jsonpointer
      rfc3987-syntax
      threadpoolctl
      tinycss2
      uri-template
      webcolors
    ]))
  ];
}
