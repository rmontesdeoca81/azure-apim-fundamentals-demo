# 🚀 Azure API Protection Architecture - Demo

Este proyecto despliega una arquitectura completa de protección de APIs en Azure usando Application Gateway y API Management, basada en la arquitectura de referencia de Microsoft.

## 📐 Arquitectura

La solución implementa:

- **Virtual Network** con múltiples subnets segregadas
- **API Management** (modo VNET interno)
- **Application Gateway** con Web Application Firewall (WAF)
- **Azure Kubernetes Service** (AKS) para backend services
- **App Service Environment** (opcional)
- **SQL Managed Instance** (opcional)
- **Network Security Groups** para segmentación
- **DDoS Protection** (opcional)

![Arquitectura](../AIS%20Demo.png)

## 📋 Prerrequisitos

- Azure CLI instalado ([Instalar Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli))
- Suscripción de Azure activa
- Permisos de Contributor en la suscripción
- PowerShell 7+ (Windows, macOS, Linux)

## 💰 Estimación de Costos

⚠️ **IMPORTANTE**: Esta demo puede generar costos significativos.

### Configuración Mínima (Demo):
- API Management Developer: ~$50/mes
- Application Gateway WAF v2: ~$250/mes
- AKS (2 nodos D2s_v3): ~$150/mes
- Virtual Network: ~$5/mes
- **TOTAL**: ~$455/mes

### Configuración Completa:
- API Management Premium: ~$2,900/mes
- Application Gateway WAF v2: ~$250/mes
- AKS (2 nodos D2s_v3): ~$150/mes
- App Service Environment v3: ~$1,000/mes
- SQL Managed Instance: ~$700/mes
- DDoS Protection Plan: ~$2,944/mes
- **TOTAL**: ~$7,944/mes

💡 **Recomendación para demo**: Usar solo los componentes básicos (APIM Developer + AppGW + AKS) y eliminar los recursos después de la demostración.

## 🚀 Despliegue Rápido

### Paso 1: Clonar y configurar

```powershell
cd "c:\Code\Azure Fundamentals AIS PaaS Demo\bicep-deployment"
```

### Paso 2: Editar parámetros

Edita el archivo `main.bicepparam` y configura:

```bicep
// REQUERIDO: Cambia estos valores
param apimPublisherEmail = 'tu-email@ejemplo.com'
param apimPublisherName = 'Tu Empresa'
param projectName = 'apidemo'

// OPCIONAL: Configuración de componentes
param enableAKS = true          // true para incluir AKS
param enableASE = false         // ⚠️ Alto costo
param enableSqlMI = false       // ⚠️ Alto costo y 4h de despliegue
param enableDDoSProtection = false  // ⚠️ Alto costo
```

### Paso 3: Iniciar sesión en Azure

```powershell
# Iniciar sesión
az login

# Seleccionar suscripción
az account set --subscription "TU_SUBSCRIPTION_ID"

# Verificar suscripción actual
az account show --output table
```

### Paso 4: Crear Resource Group

```powershell
$resourceGroup = "rg-apim-demo"
$location = "eastus"

az group create `
  --name $resourceGroup `
  --location $location `
  --tags Environment=Demo Project=AzureFundamentals
```

### Paso 5: Desplegar la arquitectura

```powershell
# Despliegue usando el archivo de parámetros
az deployment group create `
  --resource-group $resourceGroup `
  --template-file main.bicep `
  --parameters main.bicepparam `
  --verbose
```

⏱️ **Tiempo estimado de despliegue**:
- Configuración básica: ~45-60 minutos
- Con SQL MI habilitado: ~4-5 horas
- Con ASE habilitado: ~2-3 horas

## 🔍 Verificar el Despliegue

### Ver los outputs del despliegue

```powershell
# Ver detalles del despliegue
az deployment group show `
  --resource-group $resourceGroup `
  --name main `
  --query properties.outputs
```

### Obtener información de API Management

```powershell
$apimName = "apidemo-dev-apim"

az apim show `
  --name $apimName `
  --resource-group $resourceGroup `
  --output table
```

### Obtener IP pública del Application Gateway

```powershell
$appGwName = "apidemo-dev-appgw"

az network public-ip show `
  --resource-group $resourceGroup `
  --name "$appGwName-pip" `
  --query '{IP:ipAddress, FQDN:dnsSettings.fqdn}' `
  --output table
```

### Conectar a AKS (si está habilitado)

```powershell
$aksName = "apidemo-dev-aks"

az aks get-credentials `
  --resource-group $resourceGroup `
  --name $aksName

kubectl get nodes
```

## 🧪 Probar la Arquitectura

### 1. Probar el Application Gateway

```powershell
# Obtener FQDN
$appGwFqdn = az network public-ip show `
  --resource-group $resourceGroup `
  --name "apidemo-dev-appgw-pip" `
  --query 'dnsSettings.fqdn' `
  --output tsv

# Probar endpoint externo
Invoke-WebRequest -Uri "http://$appGwFqdn/external/hello" -Method GET
```

### 2. Acceder al Portal de APIM

```powershell
# Obtener URL del portal
az apim show `
  --name $apimName `
  --resource-group $resourceGroup `
  --query 'developerPortalUrl' `
  --output tsv
```

### 3. Obtener suscription keys

```powershell
# Listar suscripciones
az apim subscription list `
  --resource-group $resourceGroup `
  --service-name $apimName `
  --output table

# Obtener la key de una suscripción
az apim subscription show `
  --resource-group $resourceGroup `
  --service-name $apimName `
  --subscription-id "master" `
  --query 'primaryKey' `
  --output tsv
```

## 📊 Monitoreo

### Ver métricas de Application Gateway

```powershell
az monitor metrics list `
  --resource "/subscriptions/SUBSCRIPTION_ID/resourceGroups/$resourceGroup/providers/Microsoft.Network/applicationGateways/$appGwName" `
  --metric "TotalRequests" `
  --output table
```

### Ver logs de API Management

```powershell
# Habilitar diagnósticos (si no está habilitado)
az monitor diagnostic-settings create `
  --resource "/subscriptions/SUBSCRIPTION_ID/resourceGroups/$resourceGroup/providers/Microsoft.ApiManagement/service/$apimName" `
  --name "apim-diagnostics" `
  --logs '[{"category": "GatewayLogs", "enabled": true}]' `
  --metrics '[{"category": "AllMetrics", "enabled": true}]'
```

## 🔐 Seguridad

La arquitectura implementa múltiples capas de seguridad:

- ✅ WAF con OWASP Core Rule Set 3.2
- ✅ Bot protection
- ✅ Rate limiting
- ✅ NSGs en todas las subnets
- ✅ API Management en modo VNET interno
- ✅ TLS 1.2+ obligatorio
- ✅ Identidades administradas del sistema
- ✅ Private endpoints donde sea aplicable

## 🛠️ Personalización

### Agregar un nuevo backend a APIM

```powershell
# Ejemplo: agregar un backend de AKS
az apim api create `
  --resource-group $resourceGroup `
  --service-name $apimName `
  --api-id "my-backend-api" `
  --display-name "My Backend API" `
  --path "myapi" `
  --protocols "https" `
  --service-url "http://backend-service.default.svc.cluster.local"
```

### Configurar custom domain en Application Gateway

Edita `modules/app-gateway.bicep` y agrega certificados SSL en Key Vault.

### Habilitar autoscaling en APIM

```powershell
az apim update `
  --resource-group $resourceGroup `
  --name $apimName `
  --enable-managed-identity true
```

## 🧹 Limpieza

### Eliminar todos los recursos

```powershell
# ⚠️ ESTO ELIMINARÁ TODOS LOS RECURSOS
az group delete `
  --name $resourceGroup `
  --yes `
  --no-wait
```

### Eliminar solo componentes costosos

```powershell
# Eliminar SQL MI (si existe)
az sql mi delete --name "apidemo-dev-sqlmi" --resource-group $resourceGroup --yes

# Eliminar ASE (si existe)
az appservice ase delete --name "apidemo-dev-ase" --resource-group $resourceGroup --yes
```

## 📚 Referencias

- [Arquitectura de Referencia](https://learn.microsoft.com/azure/architecture/web-apps/api-management/architectures/protect-apis)
- [API Management Documentation](https://learn.microsoft.com/azure/api-management/)
- [Application Gateway Documentation](https://learn.microsoft.com/azure/application-gateway/)
- [Azure Bicep Documentation](https://learn.microsoft.com/azure/azure-resource-manager/bicep/)

## 🐛 Troubleshooting

### Error: "Subnet is not empty"

Si necesitas redesplegar, asegúrate de que todas las subnets estén vacías:

```powershell
# Ver recursos en la VNet
az network vnet subnet show `
  --resource-group $resourceGroup `
  --vnet-name "apidemo-dev-vnet" `
  --name "apim-subnet"
```

### Error: "API Management deployment taking too long"

APIM puede tardar 30-45 minutos en desplegarse. Verifica el estado:

```powershell
az apim show `
  --name $apimName `
  --resource-group $resourceGroup `
  --query 'provisioningState'
```

### Error: "Insufficient quota"

Verifica tus cuotas en la región:

```powershell
az vm list-usage --location $location --output table
```

## 📞 Soporte

Para problemas con la demo, crea un issue en el repositorio o contacta al equipo de Azure.

## 📝 Licencia

Este proyecto es solo para fines educativos y de demostración.

---

**Creado por**: [Tu Nombre]  
**Fecha**: Noviembre 2025  
**Versión**: 1.0
