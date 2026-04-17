# dbt Devcontainer

A VS Code devcontainer configuration for dbt development. This replaces the standalone Docker/Makefile workflow with a native Dev Containers experience.

## Overview

The `.devcontainer/` directory contains three files:

| File | Purpose |
|---|---|
| `devcontainer.json` | Container image, mounts, extensions, and lifecycle hooks |
| `requirements-dbt.txt` | Pinned dbt-core and adapter versions |
| `on-create.sh` | One-time provisioning script (system packages, Terraform, dbt install) |

## requirements-dbt.txt - dbt Version Pinning

Adapter versions use the `~=` (compatible release) specifier, which locks to a minor series while allowing patch updates. For example, `dbt-core~=1.11.0` permits `1.11.*` but not `1.12.0`.

```text
dbt-core~=1.11.0
dbt-postgres~=1.10.0
dbt-snowflake~=1.11.0
dbt-spark[all]~=1.10.0
```

Not every adapter releases on the same minor as dbt-core. Check the official compatibility matrix before changing versions:

> [https://docs.getdbt.com/docs/dbt-versions](https://docs.getdbt.com/docs/dbt-versions)

To lock exact patch versions for full reproducibility:

```bash
pip install -r .devcontainer/requirements-dbt.txt
pip freeze | grep dbt > .devcontainer/requirements-dbt.lock
```

Commit the `.lock` file alongside the `.txt` file.

## on-create.sh - Provisioning Script

`on-create.sh` runs once when the container is first created (`onCreateCommand` in `devcontainer.json`). It does not run on subsequent starts of the same container. The script:

1. Removes a stale Yarn APT repo injected by the base image to prevent GPG signature errors.
2. Installs system libraries required by dbt-spark/SASL, ODBC, and compilation toolchains.
3. Installs Terraform from the HashiCorp APT repository.
4. Upgrades pip/setuptools/wheel, then installs dbt adapters from `requirements-dbt.txt`.
5. Appends custom shell configuration (aliases, colored prompt, git helpers) to `~/.bashrc` if a `bashrc-addition` file is present.

The script is safe to re-run manually (`bash .devcontainer/on-create.sh`) if you need to reinstall dependencies.

## UID/GID Mapping

The container runs as the `vscode` user. The `updateRemoteUserUID: true` setting in `devcontainer.json` remaps the vscode user's UID and GID to match the host user that opened the workspace. This means files created inside the container on host-mounted volumes retain the correct ownership on the host filesystem. Without this mapping, files written to mounts would be owned by a mismatched UID, causing permission issues on the host.

## Mounting Host Filesystems

To bind-mount host directories into the container, uncomment or add entries to the `"mounts"` array in `devcontainer.json`. Each entry is a Docker mount string:

```jsonc
"mounts": [
  "source=${localEnv:HOME}/.dbt,target=/home/vscode/.dbt,type=bind,consistency=cached",
  "source=${localEnv:HOME}/my-dbt-project,target=/workspaces/my-dbt-project,type=bind,consistency=cached"
]
```

- `source` - host path. Use `${localEnv:HOME}` to reference the host user's home directory.
- `target` - path inside the container.
- `type=bind` - standard bind mount.
- `consistency=cached` - improves performance on macOS by allowing the container's view to lag slightly behind the host.

Add as many mount entries as needed. Each is a comma-separated string in the array.

## Sudo Access

The `vscode` user has passwordless sudo inside the container. Use it to install additional packages or test system-level changes without rebuilding:

```bash
sudo apt-get install -y <package>
```

Changes made via sudo are ephemeral and lost when the container is removed.

## Container Removal on Exit

The container is started with `--rm` (`runArgs` in `devcontainer.json`). This means the container is automatically deleted when it stops. This is intentional - credentials or tokens written into the container during a session (e.g., `dbt profiles.yml` with passwords, cloud provider tokens) are destroyed on exit rather than lingering in a stopped container.

Rebuild is fast since the base image and pip cache layers are retained by Docker.

## Warning - Credentials and Mounted Filesystems

Do not store credentials, secrets, or tokens in any host-mounted directory that is tracked by git or otherwise visible on the host. Files on bind mounts are plaintext on the host filesystem and are accessible to git, other users, and any process with read access to those paths. Use environment variables, a secrets manager, or a `.gitignore`-protected path outside of any repository tree for sensitive material.
