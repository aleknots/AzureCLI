#!/usr/bin/env bash
# Cria UMA VM Linux no Azure a partir de uma imagem da Azure Compute Gallery:
# NSG + NIC sem IP público, criptografia no host, identidade gerenciada,
# login com Entra ID (AADSSHLoginForLinux) e discos de dados.
#
# Uso:   ./create-vm.sh
#        RG=meu-rg VM_NAME=minha-vm DATA_DISK_COUNT=2 ./create-vm.sh
# Teste: DRY_RUN=1 ./create-vm.sh   (só mostra os comandos az, não cria nada)
set -euo pipefail

# ---------- Configuração (pode sobrescrever por variável de ambiente) ----------
RG="${RG:-customer-az-region-env-rg}"
LOCATION="${LOCATION:-eastus2}"
VM_NAME="${VM_NAME:-customer-az-region-env-mg02}"
NICNAME="${NICNAME:-${VM_NAME}-ni01}"
NSGNAME="${NSGNAME:-${VM_NAME}-sg}"
VNETNAME="${VNETNAME:-customer-az-region-env-vnet}"
SNETNAME="${SNETNAME:-default}"
# ID de uma VERSÃO da imagem: .../galleries/<galeria>/images/<definição>/versions/<versão>
GALLERY_IMAGE="${GALLERY_IMAGE:-/subscriptions/<subscription-id>/resourceGroups/<rg-galeria>/providers/Microsoft.Compute/galleries/<galeria>/images/ubuntu-24/versions/0.0.1}"
ADMIN_USER="${ADMIN_USER:-azureuser}"
VM_SIZE="${VM_SIZE:-Standard_D2s_v5}"
VM_ZONE="${VM_ZONE:-}"                 # vazio = sem zona; 1, 2 ou 3 para zona de disponibilidade
OS_DISK_SIZE="${OS_DISK_SIZE:-64}"
OS_DISK_TYPE="${OS_DISK_TYPE:-StandardSSD_LRS}"
DATA_DISK_SKU="${DATA_DISK_SKU:-StandardSSD_LRS}"
DATA_DISK_SIZE="${DATA_DISK_SIZE:-256}"
DATA_DISK_COUNT="${DATA_DISK_COUNT:-1}"

az_run() {
  if [[ "${DRY_RUN:-0}" == "1" ]]; then printf 'az'; printf ' %q' "$@"; echo; else az "$@"; fi
}

if [[ "${DRY_RUN:-0}" != "1" ]]; then
  command -v az >/dev/null || { echo "Instale o Azure CLI: https://learn.microsoft.com/cli/azure/install-azure-cli" >&2; exit 1; }
  az account show --output none 2>/dev/null || { echo "Faça login antes: az login" >&2; exit 1; }
fi
[[ "$GALLERY_IMAGE" == */versions/* ]] || { echo "GALLERY_IMAGE precisa ser o ID de uma versão (.../images/<nome>/versions/<versão>)" >&2; exit 1; }

ZONE_ARGS=(); [[ -n "$VM_ZONE" ]] && ZONE_ARGS=(--zone "$VM_ZONE")
# Padrão: chave SSH. Com ADMIN_PASSWORD definido, usa senha (ex.: imagem que já tem senha).
if [[ -n "${ADMIN_PASSWORD:-}" ]]; then
  AUTH_ARGS=(--authentication-type password --admin-password "$ADMIN_PASSWORD")
else
  AUTH_ARGS=(--authentication-type ssh --generate-ssh-keys)
fi

echo "==> Registrando os recursos EncryptionAtHost e UseStandardSecurityType (idempotente)"
az_run feature register --namespace Microsoft.Compute --name EncryptionAtHost --output none
az_run feature register --namespace Microsoft.Compute --name UseStandardSecurityType --output none

echo "==> NSG ${NSGNAME}"
az_run network nsg create -g "$RG" -n "$NSGNAME" --location "$LOCATION" --output none

echo "==> NIC ${NICNAME} (sem IP público)"
az_run network nic create -g "$RG" -n "$NICNAME" --location "$LOCATION" \
  --vnet-name "$VNETNAME" --subnet "$SNETNAME" --network-security-group "$NSGNAME" --output none

echo "==> VM ${VM_NAME}"
az_run vm create -g "$RG" -n "$VM_NAME" --location "$LOCATION" "${ZONE_ARGS[@]}" \
  --image "$GALLERY_IMAGE" --size "$VM_SIZE" --security-type Standard \
  --admin-username "$ADMIN_USER" "${AUTH_ARGS[@]}" \
  --nics "$NICNAME" --nic-delete-option Delete \
  --os-disk-size-gb "$OS_DISK_SIZE" --storage-sku "$OS_DISK_TYPE" --os-disk-delete-option Delete \
  --encryption-at-host true --assign-identity --output none

echo "==> Login com Entra ID (extensão AADSSHLoginForLinux)"
az_run vm extension set -g "$RG" --vm-name "$VM_NAME" \
  --publisher Microsoft.Azure.ActiveDirectory --name AADSSHLoginForLinux --output none

for (( i=1; i<=DATA_DISK_COUNT; i++ )); do
  DISK="$(printf '%s-data%02d' "$VM_NAME" "$i")"
  echo "==> Disco de dados ${DISK} (${DATA_DISK_SIZE} GB, ${DATA_DISK_SKU})"
  az_run disk create -g "$RG" -n "$DISK" --location "$LOCATION" "${ZONE_ARGS[@]}" \
    --size-gb "$DATA_DISK_SIZE" --sku "$DATA_DISK_SKU" --output none
  az_run vm disk attach -g "$RG" --vm-name "$VM_NAME" --name "$DISK" --output none
done

echo "✅ VM ${VM_NAME} pronta. Acesso: az ssh vm -g ${RG} -n ${VM_NAME}"
