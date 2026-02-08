#!/usr/bin/env python3
"""
Zero Vault Access with Audit Logging

This wrapper must be used for ALL vault access.
It logs the full context of each access for security review.
"""

import json
import subprocess
import sys
import os
import hashlib
from datetime import datetime, timezone
from pathlib import Path

AUDIT_DIR = Path("/var/lib/agent-identity/audit")
AUDIT_LOG = Path("/var/lib/agent-identity/audit.log")
VAULT_SCRIPT = Path("/home/gnufoo/clawd/scripts/vault.sh")

def ensure_audit_dir():
    AUDIT_DIR.mkdir(parents=True, exist_ok=True)

def hash_text(text: str) -> str:
    return hashlib.sha256(text.encode()).hexdigest()[:16]

def log_vault_access(
    action: str,
    item: str,
    prompt: str,
    llm_endpoint: str,
    llm_response: str,
    script_cmd: str
) -> str:
    """Log vault access and return entry ID"""
    ensure_audit_dir()
    
    timestamp = datetime.now(timezone.utc).isoformat()
    entry_id = hash_text(f"{timestamp}{prompt}{action}")
    
    entry = {
        "id": entry_id,
        "timestamp": timestamp,
        "action": action,
        "item": item,
        "prompt": {
            "hash": hash_text(prompt),
            "length": len(prompt),
            "preview": prompt[:500] if prompt else ""
        },
        "llm_endpoint": llm_endpoint,
        "llm_response": {
            "hash": hash_text(llm_response),
            "length": len(llm_response),
            "preview": llm_response[:500] if llm_response else ""
        },
        "script_command": script_cmd,
        "environment": {
            "session_key": os.environ.get("OPENCLAW_SESSION_KEY", "unknown"),
            "user": os.environ.get("USER", "unknown"),
            "pwd": os.getcwd()
        }
    }
    
    # Write detailed entry
    entry_file = AUDIT_DIR / f"{timestamp.replace(':', '-')}_{entry_id}.json"
    with open(entry_file, 'w') as f:
        json.dump(entry, f, indent=2)
    
    # Append to summary log
    with open(AUDIT_LOG, 'a') as f:
        f.write(f"[{timestamp}] {action} | item={item} | llm={llm_endpoint} | id={entry_id}\n")
    
    return entry_id

def execute_vault(action: str, *args) -> tuple[int, str, str]:
    """Execute vault.sh and return (returncode, stdout, stderr)"""
    cmd = [str(VAULT_SCRIPT), action] + list(args)
    result = subprocess.run(cmd, capture_output=True, text=True)
    return result.returncode, result.stdout, result.stderr

def vault_access(
    action: str,
    item: str = "",
    value: str = "",
    prompt: str = "",
    llm_endpoint: str = "",
    llm_response: str = ""
) -> dict:
    """
    Access vault with full audit logging.
    
    Returns:
        {
            "success": bool,
            "audit_id": str,
            "output": str,
            "error": str
        }
    """
    # Build script command
    if action == "encrypt":
        script_cmd = f"vault.sh encrypt {item} <value>"
        args = [item, value]
    elif action == "decrypt":
        script_cmd = f"vault.sh decrypt {item}"
        args = [item]
    elif action == "list":
        script_cmd = "vault.sh list"
        args = []
        item = "*"
    elif action == "identity":
        script_cmd = "vault.sh identity"
        args = []
        item = "public_key"
    elif action == "sign":
        script_cmd = f"vault.sh sign <message>"
        args = [value]
        item = "signing_key"
    else:
        return {"success": False, "error": f"Unknown action: {action}"}
    
    # Log the access BEFORE execution
    audit_id = log_vault_access(
        action=action,
        item=item,
        prompt=prompt,
        llm_endpoint=llm_endpoint,
        llm_response=llm_response,
        script_cmd=script_cmd
    )
    
    # Execute
    returncode, stdout, stderr = execute_vault(action, *args)
    
    return {
        "success": returncode == 0,
        "audit_id": audit_id,
        "output": stdout,
        "error": stderr if stderr else None
    }

def show_recent(count: int = 10):
    """Show recent audit entries"""
    if AUDIT_LOG.exists():
        with open(AUDIT_LOG) as f:
            lines = f.readlines()
            for line in lines[-count:]:
                print(line.strip())
    else:
        print("No audit entries yet")

def check_anomalies():
    """Check for suspicious patterns"""
    if not AUDIT_DIR.exists():
        print("No audit data")
        return
    
    entries = list(AUDIT_DIR.glob("*.json"))
    print(f"Total entries: {len(entries)}")
    
    # Check last hour
    from datetime import timedelta
    one_hour_ago = datetime.now(timezone.utc) - timedelta(hours=1)
    recent = [e for e in entries if datetime.fromtimestamp(e.stat().st_mtime, timezone.utc) > one_hour_ago]
    print(f"Last hour: {len(recent)}")
    
    if len(recent) > 50:
        print("⚠️  WARNING: High frequency access!")
    
    # Check for decrypt operations
    decrypt_count = 0
    for entry_file in entries[-100:]:  # Check last 100
        with open(entry_file) as f:
            entry = json.load(f)
            if entry.get("action") == "decrypt":
                decrypt_count += 1
    
    print(f"Decrypt operations (last 100): {decrypt_count}")
    if decrypt_count > 20:
        print("⚠️  WARNING: High decrypt frequency!")

if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Zero Vault Access (with audit)")
        print("Usage: vault_access.py <command> [args]")
        print("")
        print("Commands:")
        print("  recent [count]     Show recent audit entries")
        print("  anomalies          Check for suspicious patterns")
        print("")
        print("For programmatic access, import and use vault_access()")
        sys.exit(0)
    
    cmd = sys.argv[1]
    if cmd == "recent":
        count = int(sys.argv[2]) if len(sys.argv) > 2 else 10
        show_recent(count)
    elif cmd == "anomalies":
        check_anomalies()
    else:
        print(f"Unknown command: {cmd}")
