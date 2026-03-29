import argparse, json, os, stat
from pathlib import Path
from azure.keyvault.secrets import SecretClient
from azure.identity import DefaultAzureCredential

# add args and change them at deploy bash script if needed
DEFAULT_PYTHON_INTERPRETER = "/usr/bin/python3"


def fetch_ssh_key(vault_url: str, secret_name: str, output_path: Path) -> None:
    print(f"Fetching secret '{secret_name}' from {vault_url}")

    credential = DefaultAzureCredential()
    client = SecretClient(vault_url=vault_url, credential=credential)
    secret = client.get_secret(secret_name)

    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text(secret.value, encoding="utf-8")

    # chmod 600 owner read/write only
    os.chmod(output_path, stat.S_IRUSR | stat.S_IWUSR)

    print(f"SSH key saved to: {output_path}")


def generate_inventory(tf_output: dict, ssh_key_path: Path) -> str:
    inventory_data = tf_output["ansible_inventory"]["value"]
    ansible_user = inventory_data["ansible_user"]
    hosts = inventory_data["hosts"]

    groups: dict[str, list[str]] = {}

    for host in hosts:
        group = host.get("group")
        if not group:
            raise ValueError(f"Missing 'group' for host: {host}")

        ansible_host = host.get("ansible_host")
        if not ansible_host:
            raise ValueError(f"Missing 'ansible_host' for host: {host}")

        groups.setdefault(group, []).append(ansible_host)

    lines: list[str] = []

    for group in sorted(groups):
        lines.append(f"[{group}]")
        lines.extend(groups[group])
        lines.append("")

    lines.append("[all:vars]")
    lines.append(f"ansible_user={ansible_user}")
    lines.append(f"ansible_ssh_private_key_file={ssh_key_path}")
    lines.append(f"ansible_python_interpreter={DEFAULT_PYTHON_INTERPRETER}")
    lines.append("")

    for group in sorted(groups):
        lines.append(f"[{group}:vars]")
        lines.append(f"env={group}")
        lines.append("")

    return "\n".join(lines).rstrip() + "\n"


def main():
    parser = argparse.ArgumentParser(description="Generate inventory script")

    parser.add_argument(
        "--env",
        choices=["dev", "prod"],
        required=True,
        help="Target environment",
    )
    parser.add_argument(
        "--input-json",
        required=True,
        help="Path to Terraform output json file",
    )
    parser.add_argument(
        "--output-inventory",
        required=True,
        help="Path to output inventory file (hosts.ini)",
    )
    parser.add_argument(
        "--ssh-key-output",
        required=True,
        help="Path to write the SSH private key fetched from Key Vault",
    )

    args = parser.parse_args()

    input_path = Path(args.input_json)
    output_path = Path(args.output_inventory)
    ssh_key_path = Path(args.ssh_key_output)

    if not input_path.exists():
        raise FileNotFoundError(f"Input JSON not found: {input_path}")

    with input_path.open("r", encoding="utf-8") as f:
        tf_output = json.load(f)

    # Fetch SSH key from Key Vault
    vault_url   = tf_output["key_vault_uri"]["value"]
    secret_name = tf_output["ssh_private_key_kv_secret"]["value"]

    fetch_ssh_key(vault_url, secret_name, ssh_key_path)

    # Generate inventory
    inventory_content = generate_inventory(tf_output, ssh_key_path)

    output_path.parent.mkdir(parents=True, exist_ok=True)
    with output_path.open("w", encoding="utf-8") as f:
        f.write(inventory_content)

    print(f"Inventory generated at: {output_path}")
    print(f"Environment: {args.env}")


if __name__ == "__main__":
    main()