# secrets/

age-encrypted credentials for this bench. **These files are committed** — they
are ciphertext, and a flake's source tree is exactly its git-tracked files, so
an untracked one is invisible to the build.

Declare who may read them in `flake.nix`:

    frappe-nix.secrets = {
      dir = ./secrets;
      recipients.you = "ssh-ed25519 AAAA… you@host";
      sites."<your-site>" = { };
    };

Then, in the dev shell:

    edit-secret backup-access    # object-store credentials for `bench restore`
    check-secrets                # are the .age files encrypted to who we think?
    rekey-secrets                # after changing `recipients`

There is deliberately no `secrets.nix`: the recipient list in `flake.nix` is the
only place it is written down, and the rules file agenix reads is generated from
it. A hand-maintained rules file can be edited without re-encrypting anything,
and nothing notices.
