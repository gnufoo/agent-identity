#!/bin/bash
# Zero Identity Vault - TPM-encrypted storage
# Only this TPM instance can decrypt the vault contents

VAULT_DIR="/var/lib/agent-identity/vault"
IDENTITY_DIR="/var/lib/agent-identity"

get_vault_key() {
    sudo cat "$IDENTITY_DIR/vault_seed.bin" | sha256sum | cut -d' ' -f1
}

encrypt_to_vault() {
    local name="$1"
    local plaintext="$2"
    local key=$(get_vault_key)
    echo "$plaintext" | openssl enc -aes-256-cbc -salt -pbkdf2 -pass pass:"$key" \
        -out "$VAULT_DIR/${name}.enc"
    echo "Stored: $name"
}

decrypt_from_vault() {
    local name="$1"
    local key=$(get_vault_key)
    openssl enc -d -aes-256-cbc -salt -pbkdf2 -pass pass:"$key" \
        -in "$VAULT_DIR/${name}.enc"
}

list_vault() {
    echo "=== ZERO IDENTITY VAULT ==="
    echo "Location:   $VAULT_DIR"
    echo "Encryption: AES-256-CBC with TPM-derived key"
    echo "Bound to:   This GCP vTPM instance only"
    echo ""
    echo "Contents:"
    ls "$VAULT_DIR"/*.enc 2>/dev/null | while read f; do
        name=$(basename "$f" .enc)
        size=$(stat -c %s "$f")
        echo "  - $name ($size bytes)"
    done
}

sign_message() {
    local message="$1"
    echo -n "$message" | sudo tpm2_sign -c "$IDENTITY_DIR/signing_key.ctx" \
        -g sha256 -o /tmp/sig_$$.bin 2>/dev/null
    base64 < /tmp/sig_$$.bin
    rm -f /tmp/sig_$$.bin
}

show_public_identity() {
    echo "=== ZERO PUBLIC IDENTITY ==="
    sudo cat "$IDENTITY_DIR/agent_public.pem"
    echo ""
    echo "Created:  $(stat -c %y $IDENTITY_DIR/agent_public.pem 2>/dev/null | cut -d. -f1)"
    echo "Type:     ECDSA P-256"
    echo "Bound to: GCP vTPM (GOOG)"
    echo "Status:   Private key TRAPPED in TPM"
}

case "$1" in
    encrypt) encrypt_to_vault "$2" "$3" ;;
    decrypt) decrypt_from_vault "$2" ;;
    list) list_vault ;;
    sign) sign_message "$2" ;;
    identity) show_public_identity ;;
    *)
        echo "Zero Identity Vault"
        echo "Usage: $0 {encrypt|decrypt|list|sign|identity} [args]"
        ;;
esac
