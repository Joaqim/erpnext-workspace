# erpnext-workspace

A generic workspace for vanilla [Frappe](https://github.com/frappe/frappe) and [ERPNext](https://github.com/frappe/erpnext) v16, built and packaged with [frappe-nix](https://github.com/Avunu/frappe-nix) in its bench mode.
It contains no site, tenant, host or organization configuration.
Deployment configuration, secrets and site definitions live in the repositories that consume this flake.

## Layout

| Path | Purpose |
| --- | --- |
| `flake.nix` | The bench flake: `frappe-nix.lib.mkFlake` with `frappe-nix.flakeModules.default`, following frappe-nix's `release` branch. |
| `flake.lock` | Pins frappe-nix and, through it, nixpkgs, uv2nix and devenv. |
| `pyproject.toml` | The uv workspace root; `apps/*` are its members. |
| `uv.lock` | The resolved Python dependency set that uv2nix builds from. |
| `apps/frappe`, `apps/erpnext` | Git submodules pinned to release tags on the `version-16` branch. |
| `node-locks/frappe/ui` | A fallback `yarn.lock` forced over `apps/frappe/ui/yarn.lock`, which does not cover its `package.json` at v16.65.0 (`dompurify ^3.4.0` is missing). |
| `sites/apps.txt`, `sites/apps.json` | The app registry and each app's pinned commit. |
| `sites/common_site_config.json` | Bench-wide development defaults written by the frappe-nix scaffolder. |
| `secrets/` | Reserved for age-encrypted secrets; empty apart from its readme. |
| `justfile` | `bump`, `relock` and `build` recipes. |

The scaffolder that produced this layout is `nix run github:Avunu/frappe-nix/release -- --version version-16 --apps erpnext`.
See the frappe-nix documentation under `docs/scaffolding/` and `docs/development/` for what each file does.

## Flake outputs

On each supported system the flake exposes:

| Output | What it is |
| --- | --- |
| `packages.<system>.default`, `packages.<system>.builtBench` | The production bench: apps, Python environment, Node dependencies and compiled assets. |
| `packages.<system>.prodPythonEnv` | The production virtualenv. |
| `packages.<system>.devPythonEnv` | The development virtualenv with editable installs of `apps/*`. |
| `packages.<system>.benchRoot` | The unbuilt bench tree that `builtBench` starts from. |
| `apps.<system>.relock` | Regenerates `uv.lock`. |
| `devShells.<system>.default` | The devenv development shell; enter it with `nix develop --no-pure-eval` or direnv. |

The NixOS module is not re-exported here; import `frappe-nix.nixosModules.default` and point `services.frappe-nix.package` at this flake's bench package.

## Development

```sh
direnv allow                 # or: nix develop --no-pure-eval
devenv up                    # MariaDB, Redis, the Frappe runtime and the asset watcher
bench provision              # in another shell: create frappe.localhost and install the apps
```

On a fresh clone, `.envrc` checks out the submodules before the flake is evaluated, because the flake reads `apps/*` through `inputs.self.submodules`.
Without direnv, run `git submodule update --init --depth 1` first.

## Bumping Frappe or ERPNext

Pick the new tags from the upstream repositories:

```sh
git ls-remote --tags https://github.com/frappe/frappe 'refs/tags/v16.*'
git ls-remote --tags https://github.com/frappe/erpnext 'refs/tags/v16.*'
```

Then pin both submodules, update the commit hashes and versions in `sites/apps.json`, and re-lock:

```sh
just bump v16.66.0 v16.64.0   # frappe tag, then erpnext tag
just build
git commit -m "bump: frappe v16.66.0, erpnext v16.64.0"
```

`just bump` runs `nix run .#relock`, which rewrites `uv.lock` against the frappe-nix revision in `flake.lock`.
After a bump, check whether `apps/frappe/ui/yarn.lock` still misses entries; if upstream has fixed it, delete `node-locks/frappe/ui`, and if the build reports another uncovered lock, force a fallback with `nix run .#relock -- --node-locks <app>/<dir>`.
Commit the submodule pointers, `sites/apps.json` and `uv.lock` together; when an app gains a Python dependency, a stale `uv.lock` fails evaluation.
To move to a newer frappe-nix, run `nix flake update frappe-nix`, then `just relock`, and read frappe-nix's `docs/development/upgrading.md` before taking a major release.

## Security advisory floors

As of 2026-12-10 the published security advisories put the minimum safe versions at frappe 16.60.1 and erpnext 16.53.0.
These floors move: check the GitHub security advisories of frappe/frappe and frappe/erpnext for the current minimums before relying on them, and do not pin either submodule below the current floor.

## Consuming this flake

Add the repository as a flake input and let it share the consumer's frappe-nix, so the bench package and the NixOS module come from the same revision:

```nix
{
  inputs = {
    frappe-nix.url = "github:Avunu/frappe-nix/release";
    erpnext-workspace = {
      url = "git+https://github.com/Joaqim/erpnext-workspace";
      inputs.frappe-nix.follows = "frappe-nix";
    };
  };
}
```

Use a `git+https` URL, not `github:`: the `github:` fetcher downloads a tarball without the `apps/*` submodules, and evaluation fails with "Project root for package 'erpnext' is empty".

When the consumer overrides frappe-nix this way, `uv.lock` here was resolved against a possibly different frappe-nix revision; keep the two close, or relock here after updating.

In a NixOS configuration:

```nix
{ inputs, pkgs, ... }:
{
  imports = [ inputs.frappe-nix.nixosModules.default ];
  services.frappe-nix = {
    package = inputs.erpnext-workspace.packages.${pkgs.stdenv.hostPlatform.system}.default;
    # sites."<your-site>" = { ... };
  };
}
```

Site definitions, database settings, secrets, reverse proxies and access control belong in the consuming repository.

`sites/common_site_config.json` holds development defaults such as `developer_mode`.
The built package does not ship it: its `bench/sites/` holds only `apps.txt`, `apps.json` and `assets/`.
frappe-nix's NixOS module and container entrypoint would copy a shipped `common_site_config.json` into the runtime bench once, so re-check this after a frappe-nix update.
