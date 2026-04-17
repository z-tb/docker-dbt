#!/usr/bin/env bash
# .devcontainer/on-create.sh
# Runs once when the devcontainer is first created (onCreateCommand).
# Safe to re-run manually if you need to re-install deps.
set -euo pipefail

# Clean up Yarn repo if it’s injected by the base image
echo "==> Removing Yarn APT repo to avoid signature errors"
sudo rm -f /etc/apt/sources.list.d/yarn.list

echo "==> Installing system libraries (SASL / ODBC / compiler / Terraform deps)"
sudo apt-get update -qq
sudo apt-get install -y --no-install-recommends \
    gcc \
    gnupg \
    libsasl2-dev \
    libsasl2-modules \
    libpq-dev \
    iputils-ping \
    lsb-release \
    pass \
    python3-dev \
    software-properties-common \
    unixodbc-dev \
    wget

echo "==> Installing Terraform via HashiCorp apt repo"
wget -O- https://apt.releases.hashicorp.com/gpg \
    | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(lsb_release -cs) main" \
    | sudo tee /etc/apt/sources.list.d/hashicorp.list
sudo apt-get update -qq
sudo apt-get install -y terraform

# lsb-release interferes with some Python packages — remove it post-Terraform install
# (same pattern as the original Dockerfile)
sudo apt-get purge -y lsb-release && sudo apt-get autoremove -y

sudo apt-get clean
sudo rm -rf /var/lib/apt/lists/*

echo "==> Upgrading pip / setuptools / wheel"
pip install --upgrade pip setuptools wheel --no-cache-dir

echo "==> Installing dbt adapters"
pip install --no-cache-dir -r .devcontainer/requirements-dbt.txt

echo "==> Appending custom shell config"
BASHRC_ADDITION=".devcontainer/bashrc-addition"
if [[ -f "$BASHRC_ADDITION" ]]; then
    if ! grep -qF "# BEGIN dbt devcontainer additions" ~/.bashrc; then
        {
            echo ""
            echo "# BEGIN dbt devcontainer additions"
            cat "$BASHRC_ADDITION"
            echo "# END dbt devcontainer additions"
        } >> ~/.bashrc
        echo "  -> appended $BASHRC_ADDITION to ~/.bashrc"
    else
        echo "  -> bashrc-addition already present, skipping"
    fi
else
    echo "  -> no bashrc-addition file found, skipping"
fi

echo "==> dbt version info"
dbt --version

echo "==> Terraform version info"
terraform version
