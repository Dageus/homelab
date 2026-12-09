{
  description = "Proxmox Environment";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs =
    {
      self,
      nixpkgs,
      flake-utils,
    }:
    flake-utils.lib.eachDefaultSystem (
      system:
      let
        pkgs = import nixpkgs {
          inherit system;
          config.allowUnfree = true; # ← allow terraform
        };
      in
      {
        devShells.default = pkgs.mkShell {
          buildInputs = with pkgs; [
            # Infrastructure
            terraform
            (python3.withPackages (
              ps: with ps; [
                ansible
                ansible-core
                proxmoxer
                requests
              ]
            ))

            # NixOS
            nixos-rebuild

            # Containers
            docker
            docker-compose

            # Utilities
            sops
            openssh
            jq
            yq
            gnused
            gawk
            curl
            wget
          ];

          shellHook = ''
            repo_root="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
            export ANSIBLE_CONFIG="$repo_root/ansible/ansible.cfg"
            export CHECKPOINT_DISABLE=1
            # .env: inventory token (written by proxmox_init), R2 creds, PROXMOX_VE_* for terraform
            if [ -f "$repo_root/.env" ]; then set -a; . "$repo_root/.env"; set +a; fi

            echo "Proxmox shell"
            echo ""
            echo "  terraform $(terraform version | head -1)"
            echo "  ansible $(ansible --version | head -1)"
            echo ""
            [ -f .envrc ] || echo "Create .envrc with 'use flake' and run 'direnv allow'"
          '';
        };
      }
    );
}
