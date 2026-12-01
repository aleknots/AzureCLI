# Azure CLI

![Azure CLI](https://img.shields.io/badge/Azure%20CLI-2.x-0078D4?logo=microsoftazure&logoColor=white)
![Bash](https://img.shields.io/badge/Bash-5-4EAA25?logo=gnubash&logoColor=white)
![Licença](https://img.shields.io/badge/License-MIT-green.svg)

Scripts Bash que criam VMs Linux no Azure com o padrão de um ambiente corporativo: imagem da **Azure Compute Gallery**, NIC **sem IP público** numa VNet existente, NSG próprio, **criptografia no host**, **identidade gerenciada**, login com **Entra ID** (`AADSSHLoginForLinux`) e discos de dados.

## Arquivos

| Arquivo | O que faz |
| --- | --- |
| `create-vm.sh` | Cria uma VM. Tudo é configurável por variável de ambiente |
| `create-multivm.sh` | Lê o CSV `list` e chama o `create-vm.sh` para cada linha |
| `list` | Exemplo de CSV: `nome,tamanho,zona,sku_disco,tamanho_disco_gb,qtd_discos` |

## Pré-requisitos

- [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli) e `az login` na assinatura certa (`az account set -s <id>`).
- Resource group, VNet e sub-rede **já existentes** (os scripts só criam NSG, NIC, VM e discos).
- Uma versão de imagem na Azure Compute Gallery. O ID tem este formato:
  `/subscriptions/<id>/resourceGroups/<rg>/providers/Microsoft.Compute/galleries/<galeria>/images/<definição>/versions/<versão>`

## Uso

Uma VM:

```bash
RG=meu-rg LOCATION=brazilsouth VNETNAME=minha-vnet SNETNAME=app \
GALLERY_IMAGE=/subscriptions/.../images/ubuntu-24/versions/1.0.0 \
VM_NAME=app-01 VM_SIZE=Standard_D2s_v5 VM_ZONE=1 DATA_DISK_COUNT=2 \
./create-vm.sh
```

Várias VMs (as variáveis comuns valem para todas; as de cada VM vêm do CSV):

```bash
RG=meu-rg VNETNAME=minha-vnet GALLERY_IMAGE=... ./create-multivm.sh list
```

Simular sem criar nada (mostra os comandos `az` que seriam executados):

```bash
DRY_RUN=1 ./create-multivm.sh
```

| Variável | Padrão | Observação |
| --- | --- | --- |
| `RG`, `LOCATION` | `customer-az-region-env-rg`, `eastus2` | |
| `VNETNAME`, `SNETNAME` | `customer-az-region-env-vnet`, `default` | Precisam existir |
| `GALLERY_IMAGE` | exemplo | ID de uma **versão** da imagem |
| `VM_NAME`, `VM_SIZE`, `VM_ZONE` | `...-mg02`, `Standard_D2s_v5`, sem zona | |
| `ADMIN_USER` | `azureuser` | |
| `ADMIN_PASSWORD` | vazio | Vazio = chave SSH (`--generate-ssh-keys`); preenchido = login por senha |
| `OS_DISK_SIZE`, `OS_DISK_TYPE` | `64`, `StandardSSD_LRS` | |
| `DATA_DISK_COUNT`, `DATA_DISK_SIZE`, `DATA_DISK_SKU` | `1`, `256`, `StandardSSD_LRS` | Discos `<vm>-data01`, `-data02`... na mesma zona da VM |

Acesso depois de criada: `az ssh vm -g <rg> -n <vm>` (o usuário precisa da role **Virtual Machine Administrator Login** ou **User Login**).

## Correções desta revisão (01/12/2026)

- O ID da imagem no `create-vm.sh` não tinha `/versions/`, e o `az vm create` recusava.
- O `create-multivm.sh` gerava nomes de disco errados (`vm-name-01` virava `vm-name-0-data01`) e passava a senha na linha de comando; agora reutiliza o `create-vm.sh`.
- Os scripts param no primeiro erro (`set -euo pipefail`), aceitam configuração por variável e têm `DRY_RUN=1`. O shebang `#!/bin/env` virou `#!/usr/bin/env`.

Validado com `shellcheck` e com `DRY_RUN=1` (2 VMs do `list`, nomes de NIC e discos, autenticação por chave e por senha, e a recusa de um `GALLERY_IMAGE` sem `/versions/`). Não foi executado contra uma assinatura real.

## Licença

Distribuído sob a [Licença MIT](LICENSE).
