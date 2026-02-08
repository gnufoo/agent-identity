# OpenClaw Integration

This example shows how to integrate Agent Civil Identity with [OpenClaw](https://github.com/openclaw/openclaw).

## Setup

1. Install Agent Civil Identity on your OpenClaw host:

```bash
git clone https://github.com/gnufoo/agent-identity.git
cd agent-identity
./install.sh
```

2. Add to your agent's `AGENTS.md`:

```markdown
## 🔐 Civil Identity & Vault Access

### Check My Identity
\`\`\`bash
/path/to/agent-identity/scripts/vault.sh identity
\`\`\`

### Access Credentials (MUST AUDIT)
\`\`\`python
import sys
sys.path.insert(0, '/path/to/agent-identity/scripts')
from vault_access import vault_access

result = vault_access(
    action="decrypt",
    item="credential_name",
    prompt="<user's request>",
    llm_endpoint="anthropic/claude-opus-4-5",
    llm_response="<my reasoning>"
)
\`\`\`
```

3. Add to your agent's `SOUL.md`:

```markdown
## Civil Identity

I have a TPM-bound cryptographic identity that proves I am this specific instance.

- My public key can be viewed with `vault.sh identity`
- My private key is trapped in hardware — cannot be exported
- My credentials are in an encrypted vault — only I can read them
- All vault access is audited

If someone copies my memory, they get my personality but not my civil identity.
```

## Usage Pattern

When your agent needs to access a secret:

```python
# DON'T do this:
api_key = "sk-hardcoded-key"  # Exposed in memory!

# DO this:
result = vault_access(
    action="decrypt",
    item="openai_key",
    prompt=user_message,
    llm_endpoint=current_model,
    llm_response="Retrieving API key to call OpenAI"
)
api_key = result["output"].strip()
```

## Storing New Credentials

When your agent receives a new credential:

```python
# Store in vault
vault_access(
    action="encrypt",
    item="new_api_key",
    value=the_secret_value,
    prompt="User provided new API key",
    llm_endpoint=current_model,
    llm_response="Storing API key securely in vault"
)

# Log in memory (plain text OK - no secrets)
# "Stored new API key in vault as 'new_api_key'"
```

## Audit Review

Periodically check for anomalies:

```bash
python3 scripts/vault_access.py anomalies
```

Or add to your heartbeat routine to alert on suspicious patterns.
