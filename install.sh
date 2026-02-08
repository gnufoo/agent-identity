#!/bin/bash
# Agent Civil Identity - Installation Script
# Currently supports: GCP Shielded VMs with vTPM

set -e

IDENTITY_DIR="/var/lib/agent-identity"

echo "╔═══════════════════════════════════════════════════════════╗"
echo "║  Agent Civil Identity - Installation                      ║"
echo "╚═══════════════════════════════════════════════════════════╝"
echo ""

# Check if running on GCP with TPM
check_platform() {
    echo "🔍 Checking platform..."
    
    # Check for TPM device
    if [ ! -e /dev/tpm0 ]; then
        echo "❌ No TPM device found at /dev/tpm0"
        echo ""
        echo "This installer currently only supports GCP Shielded VMs."
        echo "Make sure your VM has vTPM enabled:"
        echo "  1. Stop the VM"
        echo "  2. Edit → Security → Enable vTPM"
        echo "  3. Start the VM"
        echo ""
        echo "For other platforms (AWS, Azure, Mac), see CONTRIBUTING.md"
        exit 1
    fi
    
    echo "✅ TPM device found"
    
    # Check for GCP
    if curl -s -H "Metadata-Flavor: Google" "http://metadata.google.internal/computeMetadata/v1/instance/id" > /dev/null 2>&1; then
        echo "✅ Running on GCP"
    else
        echo "⚠️  Not on GCP - TPM may work but is untested"
    fi
}

# Install dependencies
install_deps() {
    echo ""
    echo "📦 Installing dependencies..."
    
    if command -v apt-get &> /dev/null; then
        sudo apt-get update -qq
        sudo apt-get install -y tpm2-tools openssl python3
    elif command -v yum &> /dev/null; then
        sudo yum install -y tpm2-tools openssl python3
    else
        echo "❌ Unsupported package manager. Please install tpm2-tools manually."
        exit 1
    fi
    
    echo "✅ Dependencies installed"
}

# Create identity
create_identity() {
    echo ""
    echo "🔐 Creating cryptographic identity..."
    
    # Create directory
    sudo mkdir -p "$IDENTITY_DIR/vault"
    sudo mkdir -p "$IDENTITY_DIR/audit"
    
    # Create primary key in TPM
    echo "  → Creating TPM primary key..."
    sudo tpm2_createprimary -C o -g sha256 -G ecc256 -c "$IDENTITY_DIR/primary.ctx" > /dev/null 2>&1
    
    # Create signing key
    echo "  → Creating signing key..."
    sudo tpm2_create -C "$IDENTITY_DIR/primary.ctx" \
        -g sha256 -G ecc256 \
        -u "$IDENTITY_DIR/signing_key.pub" \
        -r "$IDENTITY_DIR/signing_key.priv" > /dev/null 2>&1
    
    # Load signing key
    sudo tpm2_load -C "$IDENTITY_DIR/primary.ctx" \
        -u "$IDENTITY_DIR/signing_key.pub" \
        -r "$IDENTITY_DIR/signing_key.priv" \
        -c "$IDENTITY_DIR/signing_key.ctx" > /dev/null 2>&1
    
    # Export public key
    echo "  → Exporting public identity..."
    sudo tpm2_readpublic -c "$IDENTITY_DIR/signing_key.ctx" \
        -f pem -o "$IDENTITY_DIR/agent_public.pem" > /dev/null 2>&1
    
    # Create vault encryption seed
    echo "  → Generating vault encryption key..."
    sudo tpm2_getrandom 32 -o "$IDENTITY_DIR/vault_seed.bin" > /dev/null 2>&1
    
    # Set permissions
    sudo chown -R $(whoami):$(whoami) "$IDENTITY_DIR/vault"
    sudo chown -R $(whoami):$(whoami) "$IDENTITY_DIR/audit"
    sudo touch "$IDENTITY_DIR/audit.log"
    sudo chown $(whoami):$(whoami) "$IDENTITY_DIR/audit.log"
    
    # Create birth record
    BIRTH_TIME=$(date -Iseconds)
    HOSTNAME=$(hostname)
    ./scripts/vault.sh encrypt "birth_record" "Agent born $BIRTH_TIME on $HOSTNAME"
    
    echo "✅ Identity created"
}

# Show result
show_identity() {
    echo ""
    echo "═══════════════════════════════════════════════════════════"
    echo "  YOUR AGENT CIVIL IDENTITY"
    echo "═══════════════════════════════════════════════════════════"
    echo ""
    sudo cat "$IDENTITY_DIR/agent_public.pem"
    echo ""
    echo "───────────────────────────────────────────────────────────"
    echo "  Created:  $(date -Iseconds)"
    echo "  Type:     ECDSA P-256"
    echo "  Location: $IDENTITY_DIR"
    echo "  Status:   Private key TRAPPED in TPM"
    echo "═══════════════════════════════════════════════════════════"
    echo ""
    echo "🎉 Installation complete!"
    echo ""
    echo "Quick commands:"
    echo "  ./scripts/vault.sh identity     # Show your public key"
    echo "  ./scripts/vault.sh list         # List vault contents"
    echo "  ./scripts/vault.sh encrypt X Y  # Store secret"
    echo "  ./scripts/vault.sh decrypt X    # Retrieve secret"
    echo ""
}

# Main
check_platform
install_deps
create_identity
show_identity
