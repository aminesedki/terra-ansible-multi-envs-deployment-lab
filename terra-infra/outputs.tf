output "ansible_inventory" {
  value = {
    ansible_user = var.admin_username
    hosts = [
      for i in range(var.vm_count) : {
        ansible_host = azurerm_public_ip.pip[i].ip_address
        group        = var.environment_name
      }
    ]
  }
}

output "key_vault_uri" {
  description = "Key Vault URI for SDK access"
  value       = azurerm_key_vault.kv.vault_uri
}

output "ssh_private_key_kv_secret" {
  description = "Key Vault secret name holding the SSH private key"
  value       = azurerm_key_vault_secret.ssh_private_key.name
}
