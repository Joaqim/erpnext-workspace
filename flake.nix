{
  description = "erpnext-workspace — Frappe bench (frappe-nix)";

  inputs = {
    # apps/* are git submodules; expose their contents to the flake source tree.
    self.submodules = true;
    frappe-nix.url = "github:Avunu/frappe-nix/release";
    # flake-parts resolves perSystem `pkgs` from an input literally named `nixpkgs`.
    nixpkgs.follows = "frappe-nix/nixpkgs";
    # devenv's container outputs (packages.container-*) require it by this name.
    mk-shell-bin.url = "github:rrbutani/nix-mk-shell-bin";
  };

  nixConfig = {
    extra-substituters = [ "https://devenv.cachix.org" ];
    extra-trusted-public-keys = [
      "devenv.cachix.org-1:w1cLUi8dv3hnoSPGAuibQv+f9TZLr6cv/Hm9XgU50cw="
    ];
  };

  # This flake exposes:
  #   packages.<system>.default  — the built bench package (apps + python + node + assets)
  #
  # Deployment servers import the NixOS module directly from frappe-nix:
  #   imports = [ frappe-nix.nixosModules.default ];
  #   services.frappe-nix.package = benchFlake.packages.x86_64-linux.default;
  #   services.frappe-nix.sites."mysite.example.com" = { ... };

  outputs =
    { self, frappe-nix, ... }@inputs:
    frappe-nix.lib.mkFlake { inherit inputs; } (
      { ... }:
      {
        imports = [ frappe-nix.flakeModules.default ];

        systems = [
          "aarch64-darwin"
          "aarch64-linux"
          "x86_64-linux"
        ];

        # ── Secrets ──────────────────────────────────────────────────────
        # Uncomment and add your SSH public key, then `edit-secret
        # backup-access` in the dev shell — after that, `bench restore` pulls
        # the latest production backup and restores it, creating the site if it
        # does not exist yet.
        #
        # Top-level, not under perSystem: who may decrypt is a fact about the
        # bench, not about a platform. `.age` files are committed; there is no
        # secrets.nix to maintain. See the frappe-nix README, "Secrets".
        #
        # frappe-nix.secrets = {
        #   dir = ./secrets;
        #   recipients.you = "ssh-ed25519 AAAA… you@host";
        #   # Deployment host keys, added to the per-site secrets only:
        #   # hostRecipients.myserver = "ssh-ed25519 AAAA… root@myserver";
        #   sites."frappe.localhost" = { };
        # };

        perSystem =
          { pkgs, ... }:
          {
            frappe-nix = {
              enable = true;
              name = "erpnext-workspace";
              defaultSite = "frappe.localhost";
              workspaceRoot = ./.;
              python = pkgs.python314;
              nodejs = pkgs.nodejs_24;

              # Build production OCI images with `nix build .#container-runtime` (etc.).
              # containers.enable = true;
            };
          };
      }
    );
}
