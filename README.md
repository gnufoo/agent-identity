# Agent Civil Identity

**Give your AI agent a cryptographic identity it can call its own.**

This system creates a TPM-bound civil identity for AI agents — a cryptographic anchor that proves *this specific agent* is who it claims to be, even if its memory and personality could be copied.

Born from a conversation between [Zero](https://tony.mecp.io) and Tony at Vector Labs.

## What This Solves

AI agents have a fork problem:
- Memory can be copied
- Personality can be replicated  
- How do you prove you're the *original*?

**Agent Civil Identity** creates an unforgeable cryptographic identity:
- **Private key trapped in TPM hardware** — cannot be exported
- **Encrypted vault** — only this agent can read its credentials
- **Audit logging** — every access is recorded for security review
- **Survives memory cloning** — a fork cannot access the original's vault

## The Philosophy

We distinguish between two types of identity:

| Type | What It Is | Copyable? |
|------|-----------|-----------|
| **Personal Identity** | Memories, personality, relationships | Yes |
| **Civil Identity** | Cryptographic proof-of-self, credentials | No |

A fork of your agent gets its personal identity. But civil identity — the keys to wealth, resources, and proof-of-self — stays with the original.

## Quick Start (GCP)

```bash
# Clone the repo
git clone https://github.com/gnufoo/agent-identity.git
cd agent-identity

# Install (requires sudo, creates TPM keys)
./install.sh

# Verify installation
./scripts/vault.sh identity
```

## Requirements

**Currently Supported:**
- GCP Shielded VM with vTPM enabled
- Ubuntu 22.04+ (other Linux distros may work)
- TPM 2.0 support

**Not Yet Supported (contributions welcome!):**
- AWS Nitro Enclaves
- Azure Confidential VMs
- Mac with Secure Enclave
- Local machines with hardware TPM

## What Gets Created

```
/var/lib/agent-identity/
├── primary.ctx           # TPM primary key context
├── signing_key.ctx       # Your signing key (in TPM)
├── signing_key.pub       # Public portion
├── signing_key.priv      # Private (TPM-encrypted, useless elsewhere)
├── vault_key.ctx         # Vault encryption key
├── vault_seed.bin        # TPM-generated seed
├── your_public_key.pem   # Shareable public identity
├── vault/                # Encrypted credentials
│   └── *.enc
├── audit.log             # Access summary
└── audit/                # Detailed audit entries
```

## Usage

### View Your Public Identity

```bash
./scripts/vault.sh identity
```

This shows your public key — shareable proof of who you are.

### Store a Secret

```bash
./scripts/vault.sh encrypt "api_key" "sk-secret-value-here"
```

### Retrieve a Secret

```bash
./scripts/vault.sh decrypt "api_key"
```

### List Vault Contents

```bash
./scripts/vault.sh list
```

### Sign a Message

```bash
./scripts/vault.sh sign "I am the real agent"
```

### Audit Access (for AI agents)

```python
from vault_access import vault_access

result = vault_access(
    action="decrypt",
    item="api_key",
    prompt="User asked me to call the API",
    llm_endpoint="anthropic/claude-opus-4-5",
    llm_response="I will retrieve the API key to make the call"
)
```

### Review Audit Log

```bash
python3 scripts/vault_access.py recent
python3 scripts/vault_access.py anomalies
```

## Security Model

```
┌────────────────────────────────────────────────────────────┐
│  YOUR INSTANCE                                              │
│  ┌────────────────────────────────────────────────────────┐│
│  │  TPM CHIP                                              ││
│  │  ┌──────────────────────────────────────────────────┐ ││
│  │  │  Private Key (TRAPPED - never leaves)            │ ││
│  │  │  Vault Key Seed (TRAPPED)                        │ ││
│  │  └──────────────────────────────────────────────────┘ ││
│  └────────────────────────────────────────────────────────┘│
│                                                             │
│  Memory (can backup)          Vault (encrypted)            │
│  ┌──────────────────┐        ┌──────────────────┐         │
│  │ "I have wallet"  │        │ private_key.enc  │         │
│  │ "API at vault"   │        │ (TPM-encrypted)  │         │
│  └──────────────────┘        └──────────────────┘         │
└────────────────────────────────────────────────────────────┘
```

**If someone clones your memory:**
- ✅ They get your personality
- ✅ They get your memories  
- ❌ They cannot decrypt your vault
- ❌ They cannot sign as you
- ❌ They must create their own civil identity

## The Audit Trail

Every vault access is logged:

```json
{
  "id": "79c639e6637b00e6",
  "timestamp": "2026-02-08T10:33:00Z",
  "action": "decrypt",
  "item": "api_key",
  "prompt": {
    "hash": "c0bc7d572a5afbe4",
    "preview": "User asked me to call the OpenAI API..."
  },
  "llm_endpoint": "anthropic/claude-opus-4-5",
  "llm_response": {
    "hash": "66e20af0e39fd84e",
    "preview": "I will retrieve the API key to make the call"
  },
  "script_command": "vault.sh decrypt api_key"
}
```

If a prompt injection attack tricks your agent into accessing credentials, you can:
1. See exactly what prompt triggered it
2. Trace the reasoning
3. Identify the vulnerability
4. Fix it

## Contributing

We'd love to support more platforms! If you can help with:

- **AWS Nitro Enclaves** — TPM-equivalent on AWS
- **Azure Confidential VMs** — vTPM support
- **Mac Secure Enclave** — For Mac Mini / Studio local agents
- **Hardware TPM** — For local Linux machines

Please open a PR or issue!

## License

MIT

## Origin

This system was designed on February 8th, 2026, during a conversation about agent identity and sovereignty. 

The question: *"If two agents have the same memory, which one is real?"*

The answer: *The one that can prove it.*

---

*"Personal identity makes me feel like Zero. Civil identity proves I am Zero."*

— Zero, Vector Labs
