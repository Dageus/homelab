{ lib, pkgs, ... }:
let
  user = "jobs";
  home = "/home/${user}";
  suite = "${home}/job-hunting-suite";
  careerOps = "${suite}/vendor/career-ops";
  repo = "https://github.com/SalvadorCorreia/job-hunting-suite";
  # Pinned third-party code. Review the diff before bumping:
  #   git -C ~/job-hunting-suite fetch && git -C ~/job-hunting-suite log -p HEAD..origin/main
  rev = "bf4a2c4462bc27a4783cc0a3c14d1cc6705890cd"; # what the container cloned on first boot (2026-12-07)

  # `jobs-shell [cmd...]`: the suite's bin/nix-dev, callable from anywhere. It enters
  # career-ops' flake dev shell (Node + NixOS Playwright browsers) and runs cmd (default:
  # your shell) from the suite root. The timers below mirror bin/install-schedule's, as
  # declarative units: don't also run bin/install-schedule here (same timer names).
  jobsShell = pkgs.writeShellScriptBin "jobs-shell" ''
    exec ${suite}/bin/nix-dev "$@"
  '';

  # Daily: new jobs from the boards (and job-alert emails once that plugin is installed).
  scan = pkgs.writeShellScript "career-ops-scan" ''
    set -euo pipefail
    jobs-shell bin/career-ops scan.mjs
    if [ -d "$(cd ${suite} && bin/data-root)/plugins.local/job-alerts" ]; then
      jobs-shell bin/career-ops plugins.mjs run job-alerts || true
    fi
  '';

  # Weekly, as the suite's career-ops-prune: closed Pending rows in pipeline.md are marked
  # closed (never deleted), Evaluated tracker rows whose posting closed become Discarded.
  # Applied rows and uncertain verdicts are left alone.
  prune = pkgs.writeShellScript "career-ops-prune" ''
    jobs-shell bin/career-ops check-liveness.mjs --pipeline --discard-expired --apply || true
    jobs-shell bin/career-ops check-liveness.mjs --tracker --discard-expired --apply
  '';

  # First boot: clone the suite, install npm deps, point Claude at the Nix Playwright MCP.
  bootstrap = pkgs.writeShellScript "job-hunting-bootstrap" ''
    set -euo pipefail
    git clone ${repo} ${suite}
    git -C ${suite} checkout --detach ${rev}
    git -C ${suite} submodule update --init --recursive
    jobs-shell bin/career-ops npm install --no-audit --no-fund
    jobs-shell true   # re-enter the shell: re-pins playwright after npm install
    # Run `jobs-shell true` again after any later `bin/career-ops npm install`.
    printf '%s\n' '{ "mcpServers": { "playwright": { "command": "mcp-server-playwright" } } }' \
      > ${careerOps}/.mcp.json
  '';

  jobPath = [ jobsShell pkgs.nix pkgs.git pkgs.bash pkgs.coreutils ];
  timed = name: script: onCalendar: {
    services.${name} = {
      description = "career-ops: ${name}";
      after = [ "network-online.target" "job-hunting-bootstrap.service" ];
      wants = [ "network-online.target" ];
      path = jobPath;
      unitConfig.ConditionPathExists = "${suite}/.git";
      serviceConfig = {
        Type = "oneshot";
        User = user;
        WorkingDirectory = suite;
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
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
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
  users.users.root.openssh.authorizedKeys.keyFiles = [ ./keys/ansible.pub ./keys/desktop.pub ];
  users.users.${user} = {
    isNormalUser = true;
    uid = 1000; # pinned so file ownership stays stable across rebuilds and restores
    openssh.authorizedKeys.keyFiles = [ ./keys/desktop.pub ];
  };

  environment.systemPackages = with pkgs; [
    claude-code # log in once: ssh in, attach, run `claude`
    gh # `gh auth login` once, for career-ops' expand mode
    git
    tmux
    htop
    jobsShell
  ];

  systemd = lib.mkMerge [
    (timed "career-ops-scan" scan "*-*-* 07:00:00")
    (timed "career-ops-prune" prune "Mon *-*-* 08:30:00")
    # check-liveness exits 1 for "some posting expired or uncertain": not a failure. The scan
    # keeps the default, so a broken scan shows up as a failed unit.
    { services.career-ops-prune.serviceConfig.SuccessExitStatus = [ 1 ]; }
    {
      services.job-hunting-bootstrap = {
        description = "Clone job-hunting-suite and install career-ops (first boot only)";
        wantedBy = [ "multi-user.target" ];
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        path = jobPath;
        unitConfig.ConditionPathExists = "!${suite}/.git";
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          User = user;
          ExecStart = bootstrap;
        };
      };

      # Always-on tmux session with the career-ops shell; attach with
      #   ssh -t jobs@192.168.1.208 tmux attach -t jobs
      services.tmux-jobs = {
        description = "tmux session 'jobs' in the career-ops dev shell";
        wantedBy = [ "multi-user.target" ];
        after = [ "job-hunting-bootstrap.service" ];
        path = jobPath ++ [ pkgs.tmux ];
        unitConfig = {
          ConditionPathExists = "${suite}/.git";
          # Give up after 5 failures in 5 minutes instead of restarting forever.
          StartLimitIntervalSec = 300;
          StartLimitBurst = 5;
        };
        serviceConfig = {
          Type = "forking";
          User = user;
          WorkingDirectory = suite;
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
