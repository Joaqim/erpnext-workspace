# Pin apps/frappe and apps/erpnext to release tags, then re-lock.
# Example: just bump v16.66.0 v16.64.0
bump frappe_tag erpnext_tag:
    just _pin frappe {{frappe_tag}}
    just _pin erpnext {{erpnext_tag}}
    just relock
    git add apps/frappe apps/erpnext sites/apps.json uv.lock
    git status --short

# Regenerate uv.lock (and node-locks/ when an app ships no yarn.lock).
relock:
    nix run .#relock

# Build the production bench package.
build:
    nix build .#builtBench -L

[private]
_pin app tag:
    git -C apps/{{app}} fetch --depth 1 origin tag {{tag}}
    git -C apps/{{app}} checkout --detach {{tag}}
    jq --indent 4 \
        --arg app {{app}} \
        --arg rev "$(git -C apps/{{app}} rev-parse HEAD)" \
        --arg version "$(echo {{tag}} | sed 's/^v//')" \
        '.[$app].resolution.commit_hash = $rev | .[$app].version = $version' \
        sites/apps.json > sites/apps.json.tmp
    mv sites/apps.json.tmp sites/apps.json
