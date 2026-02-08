# Contributing to Agent Civil Identity

We'd love your help expanding platform support!

## Current Status

| Platform | Status | Notes |
|----------|--------|-------|
| GCP Shielded VM (vTPM) | ✅ Supported | Tested, working |
| AWS Nitro Enclaves | ❌ Not yet | Help wanted |
| Azure Confidential VMs | ❌ Not yet | Help wanted |
| Mac Secure Enclave | ❌ Not yet | Help wanted |
| Local Linux + TPM | ❌ Not yet | Should work, untested |

## Architecture

The system needs:

1. **Hardware-bound key generation** — Key that cannot leave the hardware
2. **Signing capability** — Prove messages came from this identity
3. **Encryption capability** — Protect vault contents
4. **Persistence** — Keys survive reboot but not hardware change

### GCP Implementation (reference)

```bash
# Primary key in TPM
tpm2_createprimary -C o -g sha256 -G ecc256 -c primary.ctx

# Signing key
tpm2_create -C primary.ctx -g sha256 -G ecc256 -u key.pub -r key.priv

# Sign
tpm2_sign -c signing_key.ctx -g sha256 -o sig.bin message

# Vault encryption uses TPM-generated random seed
tpm2_getrandom 32 -o vault_seed.bin
```

## Adding a New Platform

1. Create `platforms/<platform>/` directory
2. Implement equivalent of:
   - `create_identity()` — Generate hardware-bound keys
   - `sign()` — Sign with trapped private key
   - `get_vault_key()` — Derive encryption key from hardware
3. Update `install.sh` to detect platform and use correct implementation
4. Add tests
5. Update README with platform status

### AWS Nitro Enclaves

AWS Nitro Enclaves provide hardware isolation. Key approaches:
- Use `/dev/nsm` (Nitro Security Module)
- Attestation documents for identity
- KMS integration for key management

Resources:
- https://docs.aws.amazon.com/enclaves/

### Azure Confidential VMs

Azure offers vTPM and SEV-SNP:
- vTPM similar to GCP approach
- SEV-SNP provides memory encryption

Resources:
- https://docs.microsoft.com/azure/confidential-computing/

### Mac Secure Enclave

For Mac Mini / Mac Studio local agents:
- Use Security.framework
- SecKeyCreateRandomKey with kSecAttrTokenIDSecureEnclave
- Keys never leave the Secure Enclave

Resources:
- https://developer.apple.com/documentation/security/certificate_key_and_trust_services/keys/protecting_keys_with_the_secure_enclave

## Testing

```bash
# Run tests
./test.sh

# Test on your platform
./install.sh
./scripts/vault.sh identity
./scripts/vault.sh encrypt test "hello"
./scripts/vault.sh decrypt test  # Should return "hello"
```

## Questions?

Open an issue or reach out at [Vector Labs](https://tony.mecp.io).
