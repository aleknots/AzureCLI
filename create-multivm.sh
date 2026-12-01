#!/usr/bin/env bash
# Cria VÁRIAS VMs Linux no Azure a partir do arquivo "list" (CSV), uma por linha:
#   nome,tamanho,zona,sku_disco_dados,tamanho_disco_dados_gb,quantidade_discos_dados
# Linhas vazias e começadas com # são ignoradas. Cada VM usa o create-vm.sh desta pasta.
#
# Uso:   ./create-multivm.sh            (lê ./list)
#        ./create-multivm.sh outra.csv
# Teste: DRY_RUN=1 ./create-multivm.sh  (só mostra os comandos az)
# Variáveis comuns (RG, LOCATION, VNETNAME, SNETNAME, GALLERY_IMAGE, ADMIN_USER...) valem para todas.
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
LIST_FILE="${1:-$DIR/list}"
[[ -r "$LIST_FILE" ]] || { echo "Arquivo não encontrado: $LIST_FILE" >&2; exit 1; }

n=0
while IFS=, read -r name size zone sku disk_size disk_count || [[ -n "${name:-}" ]]; do
  name="${name//[[:space:]]/}"
  [[ -z "$name" || "$name" == \#* ]] && continue
  n=$((n + 1))
  echo "################ VM ${n}: ${name}"
  VM_NAME="$name" VM_SIZE="$size" VM_ZONE="$zone" \
  DATA_DISK_SKU="$sku" DATA_DISK_SIZE="$disk_size" DATA_DISK_COUNT="${disk_count:-0}" \
    bash "$DIR/create-vm.sh"
done < "$LIST_FILE"

echo "✅ ${n} VM(s) processada(s)."
