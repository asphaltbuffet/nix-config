# home/users/grue.nix
{
  lib,
  pkgs,
  config,
  inputs,
  ...
}: let
  identity = {
    name = "Ben Lechlitner";
    email = "30903912+asphaltbuffet@users.noreply.github.com";
  };

  secretEnvs = [
    {
      secret = "goreleaser";
      env = "GORELEASER_KEY";
    }
    {
      secret = "context7";
      env = "CONTEXT7_API_KEY";
    }
    {
      secret = "github";
      env = "GH_TOKEN";
    }
    {
      secret = "githubMcp";
      env = "GITHUB_PERSONAL_ACCESS_TOKEN";
    }
    {
      secret = "protonmailUsername";
      env = "POP_SMTP_USERNAME";
    }
    {
      secret = "protonmailPassword";
      env = "POP_SMTP_PASSWORD";
    }
    {
      secret = "resend";
      env = "RESEND_API_KEY";
    }
  ];

  mkSecretExport = {
    secret,
    env,
  }: let
    inherit (config.age.secrets.${secret}) path;
  in ''
    if [[ -r "${path}" ]]; then
      ${env}="$(< "${path}")"
      export ${env}
    fi
  '';
in {
  imports = [
    inputs.agenix.homeManagerModules.default

    ../roles/desktop.nix
    ../roles/admin.nix
    ../roles/dev.nix
    ../roles/player.nix
    ../roles/maker.nix

    ../modules/ssh
    ../modules/protonmail
    ../modules/pop
  ];

  home = {
    username = "grue";
    homeDirectory = "/home/grue";
  };

  programs = {
    git.settings.user = identity;
    jujutsu.settings.user = identity;
  };

  # Personal touches
  home.packages = with pkgs; [
    obsidian
  ];

  # Protonmail bridge uses fixed local addresses — not secrets
  home.sessionVariables = {
    POP_SMTP_HOST = "127.0.0.1";
    POP_SMTP_PORT = "1025";
  };

  # PQ user identity (ADR-0028), the same key on every workstation; SSH key
  # kept as fallback until the cutover lands.
  age.identityPaths = [
    "${config.home.homeDirectory}/.config/agenix/grue-pq.key"
    "${config.home.homeDirectory}/.ssh/id_ed25519"
  ];

  # Agenix secrets
  age.secrets = lib.listToAttrs (map ({secret, ...}: {
      name = secret;
      value = {
        file = ../../secrets/grue/${secret}.age;
        mode = "0400";
      };
    })
    secretEnvs);

  # Set ENVs from secrets in shell init
  programs.zsh.initContent = lib.concatMapStrings mkSecretExport secretEnvs;
}
