{
  description = "NixOS LXC for job-hunting-suite / career-ops: daily scan, closed-posting prune, tmux + Claude Code";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  # Build the Proxmox template (from this folder; path: keeps the rest of the repo out of the store):
  #   nix build path:.#nixosConfigurations.job-hunting.config.system.build.tarball
  # Update a running container:
  #   nixos-rebuild switch --flake path:.#job-hunting --target-host root@192.168.1.208
  outputs =
    { nixpkgs, ... }:
    {
      nixosConfigurations.job-hunting = nixpkgs.lib.nixosSystem {
        modules = [
          "${nixpkgs}/nixos/modules/virtualisation/proxmox-lxc.nix"
          ./configuration.nix
        ];
      };
    };
}
