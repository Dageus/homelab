{ lib, pkgs, ... }:
let
  user = "jobs";
  home = "/home/${user}";
  careerOps = "${home}/career-ops";
  dataRoot = "${home}/career-ops-data";
  repo = "https://github.com/career-ops-hq/career-ops";

  # nixpkgs' claude wrapper puts alsa-lib (voice) in LD_LIBRARY_PATH; built against the
  # system's newer glibc, it crashes the flake's Chromium. Same wrapper without it.
  claudeCode = pkgs.runCommand "claude-code-no-alsa" { } ''
    mkdir -p $out/bin
    grep -v LD_LIBRARY_PATH ${pkgs.claude-code}/bin/claude > $out/bin/claude
    chmod +x $out/bin/claude
    grep -q '/bin/.claude-wrapped' $out/bin/claude
  '';

  jobsShell = pkgs.writeShellScriptBin "jobs-shell" ''
    [ $# -gt 0 ] || set -- "''${SHELL:-bash}"
    cd ${careerOps} || exit 1
    exec env -u LD_LIBRARY_PATH nix develop ${careerOps} --command "$@"
  '';

  jobsAgent = pkgs.writeShellScriptBin "jobs-agent" ''
    [ $# -gt 0 ] || set -- claude
    exec ${jobsShell}/bin/jobs-shell "$@"
  '';

  jobsUpdate = pkgs.writeShellScriptBin "jobs-update" ''
    set -euo pipefail
    ${jobsShell}/bin/jobs-shell node update-system.mjs check || true
    read -rp "Apply the update? [y/N] " a
    [ "$a" = y ] || exit 0
    ${jobsShell}/bin/jobs-shell node update-system.mjs apply --confirm
    ${jobsShell}/bin/jobs-shell true
  '';

  scan = pkgs.writeShellScript "career-ops-scan" ''
    set -euo pipefail
    jobs-shell node scan.mjs
    if [ -d ${dataRoot}/plugins.local/job-alerts ]; then
      jobs-shell node plugins.mjs run job-alerts || true
    fi
  '';

  prune = pkgs.writeShellScript "career-ops-prune" ''
    jobs-shell node check-liveness.mjs --pipeline --discard-expired --apply || true
    jobs-shell node check-liveness.mjs --tracker --discard-expired --apply
  '';

  bootstrap = pkgs.writeShellScript "career-ops-bootstrap" ''
    set -euo pipefail
    mkdir -p ${dataRoot}
    git clone ${repo} ${careerOps}
    jobs-shell npm install --no-audit --no-fund
    jobs-shell true   # re-enter the shell: re-pins playwright after npm install
    printf '%s\n' '{ "mcpServers": { "playwright": { "command": "mcp-server-playwright" } } }' \
      > ${careerOps}/.mcp.json
    mkdir -p ${careerOps}/.claude
    printf '%s\n' '{ "enabledMcpjsonServers": [ "playwright" ] }' \
      > ${careerOps}/.claude/settings.local.json
    # Also tells career-ops where your data is when CAREER_OPS_ROOT isn't set.
    echo ${dataRoot} > ${careerOps}/.career-ops-data
  '';

  jobPath = [
    jobsShell
    pkgs.nix
    pkgs.git
    pkgs.bash
    pkgs.coreutils
  ];
  timed = name: script: onCalendar: {
    services.${name} = {
      description = "career-ops: ${name}";
      after = [
        "network-online.target"
        "career-ops-bootstrap.service"
      ];
      wants = [ "network-online.target" ];
      path = jobPath;
      environment.CAREER_OPS_ROOT = dataRoot;
      unitConfig.ConditionPathExists = "${careerOps}/.git";
      serviceConfig = {
        Type = "oneshot";
        User = user;
        WorkingDirectory = careerOps;
        ExecStart = script;
        Nice = 10;
      };
    };
    timers.${name} = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = onCalendar;
        Persistent = true;
        RandomizedDelaySec = 300;
      };
    };
  };
in
{
  nixpkgs.hostPlatform = "x86_64-linux";
  nixpkgs.config.allowUnfreePredicate = p: builtins.elem (lib.getName p) [ "claude-code" ];
  image.baseName = lib.mkForce "nixos-job-hunting";

  time.timeZone = "Europe/Lisbon";
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };

  services.openssh = {
    enable = true;
    settings.PasswordAuthentication = false;
    settings.PermitRootLogin = "prohibit-password";
  };
  users.users.root.openssh.authorizedKeys.keyFiles = [
    ./keys/ansible.pub
    ./keys/desktop.pub
  ];
  users.users.${user} = {
    isNormalUser = true;
    uid = 1000; # pinned so file ownership stays stable across rebuilds and restores
    openssh.authorizedKeys.keyFiles = [ ./keys/desktop.pub ];
  };

  environment.systemPackages = with pkgs; [
    claudeCode
    gh
    git
    tmux
    htop
    jobsShell
    jobsAgent
    jobsUpdate
  ];

  environment.variables.CAREER_OPS_ROOT = dataRoot;
  programs.git = {
    enable = true;
    config.user = {
      name = "career-ops updater";
      email = "jobs@job-hunting.local";
    };
  };

  systemd = lib.mkMerge [
    (timed "career-ops-scan" scan "*-*-* 07:00:00")
    (timed "career-ops-prune" prune "Mon *-*-* 08:30:00")
    { services.career-ops-prune.serviceConfig.SuccessExitStatus = [ 1 ]; }
    {
      services.career-ops-bootstrap = {
        description = "Clone and install career-ops (first boot only)";
        wantedBy = [ "multi-user.target" ];
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        path = jobPath;
        unitConfig.ConditionPathExists = "!${careerOps}/.git";
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          User = user;
          ExecStart = bootstrap;
        };
      };

      services.tmux-jobs = {
        description = "tmux session 'jobs' in the career-ops dev shell";
        wantedBy = [ "multi-user.target" ];
        after = [ "career-ops-bootstrap.service" ];
        path = jobPath ++ [ pkgs.tmux ];
        environment.CAREER_OPS_ROOT = dataRoot;
        unitConfig = {
          ConditionPathExists = "${careerOps}/.git";
          # Give up after 5 failures in 5 minutes instead of restarting forever.
          StartLimitIntervalSec = 300;
          StartLimitBurst = 5;
        };
        serviceConfig = {
          Type = "forking";
          User = user;
          WorkingDirectory = careerOps;
          ExecStart = "${pkgs.tmux}/bin/tmux new-session -d -s jobs jobs-shell";
          ExecStop = "${pkgs.tmux}/bin/tmux kill-session -t jobs";
          Restart = "on-failure";
          RestartSec = 5;
        };
      };
    }
  ];

  system.stateVersion = "26.11";
}
