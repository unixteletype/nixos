{ ... }: {
  # Keep the existing login shell and privileged wrappers on NixOS.
  programs.bash.interactiveShellInit = ''
    if [[ $USER == unix && -z ''${IN_NIX_SHELL-} && -z ''${VIRTUAL_ENV-} && -z ''${CONDA_PREFIX-} ]]; then
      case "$PATH" in
        /run/wrappers/bin:/etc/profiles/per-user/unix/bin:*) ;;
        *) export PATH="/run/wrappers/bin:/etc/profiles/per-user/unix/bin:/run/current-system/sw/bin:$PATH" ;;
      esac
    fi
  '';

  users.users.unix = {
    isNormalUser = true;

    extraGroups = [
      "networkmanager"
      "wheel"
      "audio"
    ];
  };
}
