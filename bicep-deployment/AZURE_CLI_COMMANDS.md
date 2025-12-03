# ============================================================================
# COMANDOS ÚTILES DE AZURE CLI
# Referencia rápida para gestionar la arquitectura desplegada
# ============================================================================

# ============================================================================
# COMANDOS BÁSICOS DE AZURE
# ============================================================================

# Login a Azure
az login

# Seleccionar suscripción
az account set --subscription "TU_SUBSCRIPTION_ID"

# Ver suscripción actual
az account show --output table

# Listar todas las suscripciones
az account list --output table

# Ver regiones disponibles
az account list-locations --output table

# ============================================================================
# RESOURCE GROUPS
# ============================================================================

# Crear Resource Group
az group create --name "rg-apim-demo" --location "eastus"

# Listar Resource Groups
az group list --output table

# Ver recursos en un Resource Group
az resource list --resource-group "rg-apim-demo" --output table

# Eliminar Resource Group
az group delete --name "rg-apim-demo" --yes --no-wait

# ============================================================================
# DESPLIEGUE BICEP
# ============================================================================

# Validar plantilla Bicep
az deployment group validate \
  --resource-group "rg-apim-demo" \
  --template-file main.bicep \
  --parameters main.bicepparam

# Desplegar plantilla Bicep
az deployment group create \
  --resource-group "rg-apim-demo" \
  --template-file main.bicep \
  --parameters main.bicepparam \
  --name "deployment-$(date +%Y%m%d-%H%M%S)"

# Ver estado del despliegue
az deployment group show \
  --resource-group "rg-apim-demo" \
  --name "DEPLOYMENT_NAME" \
  --query "properties.provisioningState"

# Ver outputs del despliegue
az deployment group show \
  --resource-group "rg-apim-demo" \
  --name "DEPLOYMENT_NAME" \
  --query "properties.outputs"

# Listar despliegues en un Resource Group
az deployment group list --resource-group "rg-apim-demo" --output table

# ============================================================================
# VIRTUAL NETWORK
# ============================================================================

# Listar Virtual Networks
az network vnet list --resource-group "rg-apim-demo" --output table

# Ver detalles de una VNet
az network vnet show \
  --resource-group "rg-apim-demo" \
  --name "apidemo-dev-vnet"

# Listar subnets
az network vnet subnet list \
  --resource-group "rg-apim-demo" \
  --vnet-name "apidemo-dev-vnet" \
  --output table

# Ver detalles de una subnet
az network vnet subnet show \
  --resource-group "rg-apim-demo" \
  --vnet-name "apidemo-dev-vnet" \
  --name "apim-subnet"

# ============================================================================
# NETWORK SECURITY GROUPS
# ============================================================================

# Listar NSGs
az network nsg list --resource-group "rg-apim-demo" --output table

# Ver reglas de un NSG
az network nsg rule list \
  --resource-group "rg-apim-demo" \
  --nsg-name "apim-subnet-nsg" \
  --output table

# Ver detalles de una regla específica
az network nsg rule show \
  --resource-group "rg-apim-demo" \
  --nsg-name "apim-subnet-nsg" \
  --name "AllowAppGatewayToAPIM"

# ============================================================================
# APPLICATION GATEWAY
# ============================================================================

# Listar Application Gateways
az network application-gateway list \
  --resource-group "rg-apim-demo" \
  --output table

# Ver detalles de Application Gateway
az network application-gateway show \
  --resource-group "rg-apim-demo" \
  --name "apidemo-dev-appgw"

# Ver backend health
az network application-gateway show-backend-health \
  --resource-group "rg-apim-demo" \
  --name "apidemo-dev-appgw"

# Obtener IP pública del Application Gateway
az network public-ip show \
  --resource-group "rg-apim-demo" \
  --name "apidemo-dev-appgw-pip" \
  --query "{IP:ipAddress, FQDN:dnsSettings.fqdn}" \
  --output table

# Listar WAF policies
az network application-gateway waf-policy list \
  --resource-group "rg-apim-demo" \
  --output table

# ============================================================================
# API MANAGEMENT
# ============================================================================

# Listar instancias de APIM
az apim list --resource-group "rg-apim-demo" --output table

# Ver detalles de APIM
az apim show \
  --resource-group "rg-apim-demo" \
  --name "apidemo-dev-apim"

# Ver estado de provisión de APIM
az apim show \
  --resource-group "rg-apim-demo" \
  --name "apidemo-dev-apim" \
  --query "provisioningState" \
  --output tsv

# Listar APIs en APIM
az apim api list \
  --resource-group "rg-apim-demo" \
  --service-name "apidemo-dev-apim" \
  --output table

# Ver detalles de una API
az apim api show \
  --resource-group "rg-apim-demo" \
  --service-name "apidemo-dev-apim" \
  --api-id "external-api"

# Listar productos
az apim product list \
  --resource-group "rg-apim-demo" \
  --service-name "apidemo-dev-apim" \
  --output table

# Listar suscripciones
az apim subscription list \
  --resource-group "rg-apim-demo" \
  --service-name "apidemo-dev-apim" \
  --output table

# Obtener subscription key
az apim subscription show \
  --resource-group "rg-apim-demo" \
  --service-name "apidemo-dev-apim" \
  --subscription-id "master" \
  --query "{PrimaryKey:primaryKey, SecondaryKey:secondaryKey}" \
  --output table

# Crear una nueva API
az apim api create \
  --resource-group "rg-apim-demo" \
  --service-name "apidemo-dev-apim" \
  --api-id "my-api" \
  --display-name "My API" \
  --path "myapi" \
  --protocols "https"

# ============================================================================
# AZURE KUBERNETES SERVICE (AKS)
# ============================================================================

# Listar clusters AKS
az aks list --resource-group "rg-apim-demo" --output table

# Ver detalles del cluster
az aks show \
  --resource-group "rg-apim-demo" \
  --name "apidemo-dev-aks"

# Obtener credenciales de kubectl
az aks get-credentials \
  --resource-group "rg-apim-demo" \
  --name "apidemo-dev-aks" \
  --overwrite-existing

# Ver versiones disponibles de Kubernetes
az aks get-versions --location "eastus" --output table

# Ver node pools
az aks nodepool list \
  --resource-group "rg-apim-demo" \
  --cluster-name "apidemo-dev-aks" \
  --output table

# Escalar node pool
az aks nodepool scale \
  --resource-group "rg-apim-demo" \
  --cluster-name "apidemo-dev-aks" \
  --name "nodepool1" \
  --node-count 3

# Actualizar cluster
az aks upgrade \
  --resource-group "rg-apim-demo" \
  --name "apidemo-dev-aks" \
  --kubernetes-version "1.28.3"

# ============================================================================
# SQL MANAGED INSTANCE
# ============================================================================

# Listar SQL Managed Instances
az sql mi list --resource-group "rg-apim-demo" --output table

# Ver detalles de SQL MI
az sql mi show \
  --resource-group "rg-apim-demo" \
  --name "apidemo-dev-sqlmi"

# Ver estado de SQL MI
az sql mi show \
  --resource-group "rg-apim-demo" \
  --name "apidemo-dev-sqlmi" \
  --query "state" \
  --output tsv

# ============================================================================
# MONITOREO Y LOGS
# ============================================================================

# Ver activity log
az monitor activity-log list \
  --resource-group "rg-apim-demo" \
  --output table

# Ver métricas de Application Gateway
az monitor metrics list \
  --resource "/subscriptions/SUBSCRIPTION_ID/resourceGroups/rg-apim-demo/providers/Microsoft.Network/applicationGateways/apidemo-dev-appgw" \
  --metric "TotalRequests" \
  --start-time 2025-01-01T00:00:00Z \
  --end-time 2025-12-31T23:59:59Z \
  --output table

# Ver métricas de APIM
az monitor metrics list \
  --resource "/subscriptions/SUBSCRIPTION_ID/resourceGroups/rg-apim-demo/providers/Microsoft.ApiManagement/service/apidemo-dev-apim" \
  --metric "Requests" \
  --output table

# Habilitar diagnósticos para APIM
az monitor diagnostic-settings create \
  --resource "/subscriptions/SUBSCRIPTION_ID/resourceGroups/rg-apim-demo/providers/Microsoft.ApiManagement/service/apidemo-dev-apim" \
  --name "apim-diagnostics" \
  --logs '[{"category": "GatewayLogs", "enabled": true}]' \
  --metrics '[{"category": "AllMetrics", "enabled": true}]'

# ============================================================================
# TROUBLESHOOTING
# ============================================================================

# Ver operaciones del Resource Group
az deployment operation group list \
  --resource-group "rg-apim-demo" \
  --name "DEPLOYMENT_NAME" \
  --output table

# Ver errores de un despliegue
az deployment operation group list \
  --resource-group "rg-apim-demo" \
  --name "DEPLOYMENT_NAME" \
  --query "[?properties.provisioningState=='Failed']"

# Ver cuotas de VM en una región
az vm list-usage --location "eastus" --output table

# Test de conectividad de red
az network vnet check-ip-address \
  --resource-group "rg-apim-demo" \
  --name "apidemo-dev-vnet" \
  --ip-address "10.0.1.4"

# ============================================================================
# COSTOS
# ============================================================================

# Ver costos acumulados del Resource Group
az consumption usage list \
  --start-date "2025-01-01" \
  --end-date "2025-12-31"

# Listar recursos con sus costos estimados
az resource list \
  --resource-group "rg-apim-demo" \
  --query "[].{Name:name, Type:type, Location:location}" \
  --output table

# ============================================================================
# TAGS
# ============================================================================

# Ver tags de un Resource Group
az group show \
  --name "rg-apim-demo" \
  --query "tags"

# Agregar tags a un Resource Group
az group update \
  --name "rg-apim-demo" \
  --tags "Owner=YourName" "Environment=Demo"

# Ver todos los recursos con un tag específico
az resource list --tag "Environment=Demo" --output table

# ============================================================================
# LIMPIEZA
# ============================================================================

# Eliminar Resource Group (elimina todos los recursos)
az group delete --name "rg-apim-demo" --yes --no-wait

# Ver progreso de eliminación
az group exists --name "rg-apim-demo"

# Eliminar recursos específicos
az apim delete --resource-group "rg-apim-demo" --name "apidemo-dev-apim" --yes
az network application-gateway delete --resource-group "rg-apim-demo" --name "apidemo-dev-appgw"
az aks delete --resource-group "rg-apim-demo" --name "apidemo-dev-aks" --yes

# ============================================================================
# KUBECTL COMMANDS (después de conectar a AKS)
# ============================================================================

# Ver nodos
kubectl get nodes

# Ver todos los recursos
kubectl get all --all-namespaces

# Ver pods
kubectl get pods --all-namespaces

# Ver servicios
kubectl get services --all-namespaces

# Describir un nodo
kubectl describe node <NODE_NAME>

# Ver logs de un pod
kubectl logs <POD_NAME> -n <NAMESPACE>

# Ejecutar comando en un pod
kubectl exec -it <POD_NAME> -n <NAMESPACE> -- /bin/bash

# ============================================================================
# NOTAS
# ============================================================================

# Reemplaza los siguientes valores en los comandos:
#   - rg-apim-demo          → Tu Resource Group name
#   - apidemo-dev-*         → Tus nombres de recursos
#   - SUBSCRIPTION_ID       → Tu Azure Subscription ID
#   - DEPLOYMENT_NAME       → Nombre de tu despliegue
#   - eastus                → Tu región de Azure

# Para obtener tu Subscription ID:
az account show --query "id" --output tsv

# Para obtener nombres exactos de recursos:
az resource list --resource-group "rg-apim-demo" --query "[].name" --output tsv
