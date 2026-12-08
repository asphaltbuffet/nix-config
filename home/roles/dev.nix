# home/roles/dev.nix
{
  pkgs,
  inputs,
  ...
}: {
  imports = [
    ../modules/claude
    ../modules/delta
    ../modules/direnv
    ../modules/gh
    ../modules/jj
    ../modules/mise
    ../modules/nvim/dev.nix
  ];

  home.packages =
    (with pkgs; [
      gum
      ijq
      jq
      yq
      presenterm
    ])
    ++ [inputs.serena.packages.${pkgs.stdenv.hostPlatform.system}.serena];
}
