# 🚀 Azure API Management Demo - Arquitectura Completa con WAF

[![Azure](https://img.shields.io/badge/Azure-0078D4?style=flat&logo=microsoft-azure&logoColor=white)](https://portal.azure.com)
[![Bicep](https://img.shields.io/badge/Bicep-0078D4?style=flat&logo=microsoft-azure&logoColor=white)](https://docs.microsoft.com/azure/azure-resource-manager/bicep/)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

Demo completa de arquitectura empresarial en Azure con API Management, Application Gateway con WAF, Azure Functions y Azure Kubernetes Service. Todo como código (IaC) usando Bicep.

## 📋 Tabla de Contenidos

- [Arquitectura](#-arquitectura)
- [Componentes](#-componentes)
- [Prerequisitos](#-prerequisitos)
- [Inicio Rápido](#-inicio-rápido)
- [Deployment Detallado](#-deployment-detallado)
- [Configuración](#%EF%B8%8F-configuración)
- [Testing](#-testing)
- [Demostración](#-demostración)
- [Troubleshooting](#-troubleshooting)
- [Costos](#-costos)
- [Limpieza](#%EF%B8%8F-limpieza)
- [Contribuir](#-contribuir)

## 🏗️ Arquitectura

```
   Internet
      │
      ▼
   ┌─────────────────────┐
   │  Application GW     │  ◄── WAF v2 (OWASP 3.2 + Bot Protection)
   │  Public IP          │      Rate Limiting, Custom Rules
   └─────────────────────┘
      │
      ▼  Path-based Routing (/math/*, /aks/*, /echo/*)
   ┌─────────────────────┐
   │  API Management     │  ◄── Subscription Key Validation
   │  Internal VNet      │      Rate Limiting (100 req/min)
   │  10.0.1.4           │      Policies, Transformations
   └─────────────────────┘
      │
      ├─────────────┬──────────────┬──────────────┐
      ▼             ▼              ▼              ▼
   ┌──────┐     ┌──────┐      ┌──────┐      ┌──────┐
   │ Math │     │ AKS  │      │ Echo │      │Mock  │
   │ API  │     │httpbin│     │ API  │      │ APIs │
   │      │     │  LB  │      │      │      │      │
   └──────┘     └──────┘      └──────┘      └──────┘
  Function     Kubernetes    Mock in APIM   Examples
  Premium       2 Replicas
```

### Características Clave

✅ **Seguridad Multicapa**
- WAF v2 con OWASP 3.2 y Microsoft Bot Manager
- APIM en VNet interna (no expuesto públicamente)
- Subscription keys obligatorias para todas las APIs
- NSGs en todas las subnets
- TLS 1.2+ obligatorio

✅ **Observabilidad Completa**
- Application Insights para Function App
- Diagnostic settings en todos los recursos
- Log Analytics Workspace centralizado
- Métricas en tiempo real
- Request tracing end-to-end

✅ **Alta Disponibilidad**
- Application Gateway con autoscaling (1-3 instancias)
- AKS con 2 réplicas de httpbin
- Function App en Premium Plan (always-on)
- APIM con SLA 99.95%

✅ **Infraestructura como Código**
- 100% Bicep (ARM templates modernos)
- Modular y reutilizable
- Parametrizable para múltiples ambientes
- CI/CD ready

## 🧩 Componentes

| Componente | Propósito | SKU | Costo Aprox/Mes |
|-----------|-----------|-----|-----------------|
| **Application Gateway** | WAF + Load Balancer público | WAF_v2 | ~$225 |
| **API Management** | API Gateway + Policies | Developer | ~$50 |
| **Azure Function** | Math API (suma de números) | Premium EP1 | ~$155 |
| **AKS** | Kubernetes para httpbin | Standard_D2s_v3 x2 | ~$140 |
| **Virtual Network** | Red privada para todos los servicios | Standard | Gratis |
| **Log Analytics** | Logs centralizados | Pay-as-you-go | ~$10 |
| **Storage Account** | Function App storage | Standard LRS | ~$1 |
| **Application Insights** | Telemetría de aplicaciones | Pay-as-you-go | ~$5 |
| **Public IP** | IP estática para AppGW | Standard | ~$4 |

**Total Estimado:** ~$590/mes (ambiente dev)

> 💡 **Tip:** Para reducir costos en demos, usa APIM Developer (no producción) y escala AKS a 1 nodo.

## 📦 Prerequisitos

### Software Requerido

- [Azure CLI](https://aka.ms/azure-cli) (v2.50.0+)
- [Azure Functions Core Tools](https://aka.ms/azfunc-install) (v4.x)
- [PowerShell](https://aka.ms/powershell) (7.0+) o PowerShell Core
- [kubectl](https://kubernetes.io/docs/tasks/tools/) (opcional, para AKS)
- [Git](https://git-scm.com/) para clonar el repositorio

### Cuenta de Azure

- Subscription activa de Azure
- Permisos de **Contributor** en la subscription
- Suficiente quota para:
  - 1 Application Gateway WAF_v2
  - 1 API Management (Developer o Premium)
  - 1 Function App (Premium Plan)
  - 1 AKS cluster (2 nodos Standard_D2s_v3)

### Validar Quotas

```bash
# Verificar quotas disponibles
az vm list-usage --location westus2 --output table
az network application-gateway list --query "length([?sku.tier=='WAF_v2'])"
```

## ⚡ Inicio Rápido

### Opción 1: Deployment Automático (Recomendado)

```bash
# 1. Clonar el repositorio
git clone https://github.com/your-org/azure-apim-demo.git
cd azure-apim-demo

# 2. Login en Azure
az login

# 3. Actualizar parámetros (editar main.parameters.json)
code bicep-deployment/main.parameters.json

# 4. Ejecutar deployment completo (15-30 minutos)
cd bicep-deployment
.\deploy-complete.ps1 -ResourceGroupName 'rg-apim-demo' -Location 'westus2'
```

### Opción 2: Deployment Manual

```bash
# 1. Crear Resource Group
az group create --name rg-apim-demo --location westus2

# 2. Desplegar infraestructura
az deployment group create \
  --resource-group rg-apim-demo \
  --template-file bicep-deployment/main.bicep \
  --parameters bicep-deployment/main.parameters.json

# 3. Desplegar Function App
cd functions
func azure functionapp publish <FUNCTION_APP_NAME> --python --build remote

# 4. Obtener outputs
az deployment group show \
  --resource-group rg-apim-demo \
  --name main-deployment-XXXXXX \
  --query properties.outputs
```

## 🔧 Deployment Detallado

### Paso 1: Preparación

```powershell
# Verificar Azure CLI
az --version

# Login
az login

# Seleccionar subscription
az account set --subscription "YOUR_SUBSCRIPTION_ID"

# Verificar selección
az account show --output table
```

### Paso 2: Configurar Parámetros

Edita `bicep-deployment/main.parameters.json`:

```json
{
  "projectName": "apidemo",           // 3-10 caracteres
  "environment": "dev",               // dev, test, prod
  "apimPublisherEmail": "you@company.com",
  "apimPublisherName": "Your Company",
  "apimSku": "Developer",            // Developer o Premium
  "allowedSourceIP": "*",            // Tu IP o * para todas
  "enableAKS": true,                 // true para incluir httpbin
  "enableSqlMI": false,              // false para ahorrar costos
  "enableASE": false,                // false para ahorrar costos
  "enableDDoSProtection": false      // false para ahorrar costos
}
```

### Paso 3: Validar Template

```powershell
cd bicep-deployment

# Validar sintaxis
az deployment group validate \
  --resource-group rg-apim-demo \
  --template-file main.bicep \
  --parameters main.parameters.json

# Ver cambios que se aplicarán
az deployment group what-if \
  --resource-group rg-apim-demo \
  --template-file main.bicep \
  --parameters main.parameters.json
```

### Paso 4: Ejecutar Deployment

```powershell
# Deployment automático (recomendado)
.\deploy-complete.ps1 -ResourceGroupName 'rg-apim-demo' -Location 'westus2'

# O deployment manual con az CLI
az deployment group create \
  --name "main-deployment-$(Get-Date -Format 'yyyyMMdd-HHmmss')" \
  --resource-group rg-apim-demo \
  --template-file main.bicep \
  --parameters main.parameters.json \
  --output table
```

**Tiempos estimados:**
- Virtual Network: ~2 minutos
- API Management: ~15 minutos ⏰
- Application Gateway: ~5 minutos
- AKS: ~10 minutos
- Function App: ~3 minutos
- httpbin deployment: ~2 minutos

**Total: 15-30 minutos**

### Paso 5: Desplegar Código de Function App

```powershell
# Obtener nombre de Function App
$functionAppName = az deployment group show \
  --resource-group rg-apim-demo \
  --name main-deployment-XXXXX \
  --query 'properties.outputs.functionAppName.value' \
  --output tsv

# Desplegar función
cd ..\functions
func azure functionapp publish $functionAppName --python --build remote
```

### Paso 6: Obtener Información

```powershell
# Obtener todos los outputs
az deployment group show \
  --resource-group rg-apim-demo \
  --name main-deployment-XXXXX \
  --query 'properties.outputs' \
  --output json > deployment-outputs.json

# Variables importantes
$appGatewayIP = "<IP_FROM_OUTPUTS>"
$subscriptionKey = "<KEY_FROM_OUTPUTS>"
```

## ⚙️ Configuración

### Configuración Post-Deployment

#### 1. Verificar Function Key en APIM

```powershell
# Obtener Function Key
$functionKey = az functionapp keys list \
  --name <FUNCTION_APP_NAME> \
  --resource-group rg-apim-demo \
  --query 'functionKeys.default' \
  --output tsv

# Actualizar Named Value en APIM
az apim nv update \
  --service-name <APIM_NAME> \
  --resource-group rg-apim-demo \
  --named-value-id 'math-function-key' \
  --value $functionKey \
  --secret true
```

#### 2. Configurar Diagnósticos

```powershell
cd bicep-deployment\scripts
.\enable-diagnostics.ps1 -ResourceGroupName 'rg-apim-demo'
```

#### 3. Verificar AKS httpbin

```powershell
# Obtener credenciales de AKS
az aks get-credentials \
  --resource-group rg-apim-demo \
  --name <AKS_CLUSTER_NAME>

# Verificar pods
kubectl get pods -l app=httpbin

# Verificar servicio LoadBalancer
kubectl get svc httpbin
```

### Configuración de WAF

Por defecto, WAF está en modo **Detection**. Para cambiar a **Prevention**:

```powershell
az network application-gateway waf-policy policy-setting update \
  --resource-group rg-apim-demo \
  --policy-name <WAF_POLICY_NAME> \
  --mode Prevention \
  --state Enabled
```

## 🧪 Testing

### Test Suite Completa

```powershell
cd bicep-deployment\scripts
.\test-all-backends.ps1 -ResourceGroupName 'rg-apim-demo' -SubscriptionKey '<YOUR_KEY>'
```

### Tests Manuales

#### 1. Test Echo API (sin backend externo)

```bash
# Con subscription key (debe retornar 200)
curl "http://<APPGW_IP>/echo/hello?subscription-key=<YOUR_KEY>"

# Sin subscription key (debe retornar 401)
curl "http://<APPGW_IP>/echo/hello"
```

#### 2. Test Math Function

```bash
# GET con query parameters
curl "http://<APPGW_IP>/math/add?a=7&b=3&subscription-key=<YOUR_KEY>"

# POST con JSON body
curl -X POST "http://<APPGW_IP>/math/add?subscription-key=<YOUR_KEY>" \
  -H "Content-Type: application/json" \
  -d '{"a": 10, "b": 5}'

# Sin subscription key (debe retornar 401)
curl "http://<APPGW_IP>/math/add?a=5&b=3"
```

#### 3. Test AKS httpbin

```bash
# GET endpoint
curl "http://<APPGW_IP>/aks/get?subscription-key=<YOUR_KEY>"

# Headers endpoint
curl "http://<APPGW_IP>/aks/headers?subscription-key=<YOUR_KEY>"

# Status code test
curl "http://<APPGW_IP>/aks/status/200?subscription-key=<YOUR_KEY>"
```

### Resultados Esperados

- ✅ Echo API: 3/3 tests (100%)
- ✅ Math Function: 4/4 tests (100%)
- ✅ AKS httpbin: 7/8 tests (87.5%)
- **Total: 64.7% - 11/17 tests**

> Nota: Los tests directos a APIM Gateway (internal VNet) fallan intencionalmente desde fuera de la VNet.

## 🎬 Demostración

### Guía de Demostración al Cliente

```powershell
# Ver guía completa con URLs del portal
cd bicep-deployment\scripts
.\show-demo-flow.ps1 -ResourceGroupName 'rg-apim-demo'
```

La guía incluye:
- URLs directas al portal de Azure para cada componente
- Paso a paso de demostración (7 pasos, ~25 minutos)
- Queries KQL para Log Analytics
- Comandos de prueba listos para copiar/pegar
- Puntos clave para explicar al cliente

Ver también: [DEMO-GUIDE.md](DEMO-GUIDE.md) para la guía completa.

### Flujo de Demostración Rápido

1. **Mostrar arquitectura** (diagrama en ASCII)
2. **Demostrar rechazo sin key** (401)
3. **Demostrar acceso con key** (200)
4. **Mostrar métricas en tiempo real** (AppGW, APIM, Function)
5. **Demostrar AKS backend** (httpbin)
6. **Mostrar WAF protection** (logs)
7. **Query end-to-end en Log Analytics**

## 🔍 Troubleshooting

### Problemas Comunes

#### 1. APIM tarda mucho en desplegar

**Problema:** APIM puede tardar hasta 30 minutos en modo Developer, 45+ en Premium.

**Solución:**
```powershell
# Verificar estado
az apim show --name <APIM_NAME> --resource-group rg-apim-demo --query 'provisioningState'
```

#### 2. Function App devuelve 500

**Problema:** Function Key no configurada en APIM o función no desplegada.

**Solución:**
```powershell
# Re-deploy función
cd functions
func azure functionapp publish <FUNCTION_APP_NAME> --python --build remote

# Actualizar key en APIM
$key = az functionapp keys list --name <NAME> --resource-group rg-apim-demo --query 'functionKeys.default' -o tsv
az apim nv update --service-name <APIM> --resource-group rg-apim-demo --named-value-id 'math-function-key' --value $key --secret true
```

#### 3. AKS LoadBalancer en pending

**Problema:** Service principal sin permisos en la VNet.

**Solución:**
```powershell
# Obtener identity del AKS
$aksIdentity = az aks show --name <AKS> --resource-group rg-apim-demo --query 'identity.principalId' -o tsv

# Asignar rol Network Contributor
az role assignment create \
  --assignee $aksIdentity \
  --role 'Network Contributor' \
  --scope /subscriptions/<SUB_ID>/resourceGroups/rg-apim-demo/providers/Microsoft.Network/virtualNetworks/<VNET_NAME>

# Forzar reconciliación
kubectl delete svc httpbin
kubectl apply -f aks-deployments/httpbin-deployment.yaml
```

#### 4. Application Gateway backend unhealthy

**Problema:** APIM no responde en health probe.

**Solución:**
```powershell
# Verificar configuración de APIM
az apim show --name <APIM> --resource-group rg-apim-demo --query '{virtualNetworkType:virtualNetworkType, privateIpAddresses:privateIpAddresses}'

# Verificar health probe en AppGW
az network application-gateway probe show \
  --gateway-name <APPGW> \
  --resource-group rg-apim-demo \
  --name apim-health-probe
```

#### 5. WAF bloqueando requests legítimos

**Problema:** WAF en modo Prevention bloqueando tráfico válido.

**Solución:**
```powershell
# Cambiar a Detection temporalmente
az network application-gateway waf-policy policy-setting update \
  --policy-name <WAF_POLICY> \
  --resource-group rg-apim-demo \
  --mode Detection

# Revisar logs para identificar regla problemática
# Luego crear exclusión o desactivar regla específica
```

### Logs y Diagnósticos

```powershell
# Logs de Application Gateway (WAF)
az network application-gateway show-backend-health \
  --name <APPGW> \
  --resource-group rg-apim-demo

# Logs de APIM
az monitor diagnostic-settings list \
  --resource-id <APIM_RESOURCE_ID>

# Logs de Function App
az webapp log tail \
  --name <FUNCTION_APP> \
  --resource-group rg-apim-demo

# Logs de AKS pods
kubectl logs -l app=httpbin --tail=50 -f
```

## 💰 Costos

### Estimación Detallada

| Recurso | SKU | Precio/Hora | Horas/Mes | Costo/Mes |
|---------|-----|-------------|-----------|-----------|
| Application Gateway WAF_v2 | 2 instancias (promedio) | $0.30 | 730 | $219 |
| APIM Developer | 1 unidad | $0.07 | 730 | $51 |
| Function Premium EP1 | 1 instancia | $0.212 | 730 | $155 |
| AKS Nodes (D2s_v3) | 2 nodos | $0.096 | 1460 | $140 |
| Storage Account | Standard LRS | - | - | $1 |
| Public IP | Standard | $0.005 | 730 | $4 |
| Log Analytics | 5GB ingestion | $2.30/GB | - | $12 |
| **TOTAL ESTIMADO** | | | | **$582/mes** |

### Optimización de Costos

**Para Demos/Development:**
- Usar APIM Developer (no Premium): Ahorra ~$2,700/mes
- Escalar AKS a 1 nodo: Ahorra $70/mes
- Detener AKS cuando no se usa: `az aks stop`
- Usar Function Consumption (no Premium): Ahorra $150/mes

**Para Producción:**
- APIM Premium: $2,800/mes (multi-region, mayor SLA)
- Function Premium: Mantener para VNet integration
- AKS con autoscaling: 2-10 nodos según demanda
- WAF en modo Prevention

### Eliminar para Evitar Costos

```powershell
# Detener AKS sin eliminar (ahorra ~$140/mes)
az aks stop --name <AKS> --resource-group rg-apim-demo

# Eliminar todo el Resource Group
az group delete --name rg-apim-demo --yes --no-wait

# Verificar eliminación
az group show --name rg-apim-demo
```

## 🗑️ Limpieza

### Eliminar Recursos

```powershell
# Opción 1: Eliminar Resource Group completo (recomendado)
az group delete --name rg-apim-demo --yes --no-wait

# Opción 2: Solo detener servicios costosos
az aks stop --name <AKS> --resource-group rg-apim-demo
az apim delete --name <APIM> --resource-group rg-apim-demo --yes --no-wait

# Verificar eliminación completa
az group show --name rg-apim-demo
```

### Limpieza de Archivos Locales

```powershell
# Eliminar archivos de output
Remove-Item .\deployment-outputs.json -ErrorAction SilentlyContinue
Remove-Item .\scripts\*.log -ErrorAction SilentlyContinue
```

## 🤝 Contribuir

Las contribuciones son bienvenidas! Por favor:

1. Fork el repositorio
2. Crea una rama para tu feature (`git checkout -b feature/AmazingFeature`)
3. Commit tus cambios (`git commit -m 'Add some AmazingFeature'`)
4. Push a la rama (`git push origin feature/AmazingFeature`)
5. Abre un Pull Request

### Guidelines

- Mantener código Bicep modular
- Documentar cambios en README
- Agregar tests para nuevos componentes
- Seguir convenciones de naming de Azure

## 📄 Licencia

Este proyecto está bajo la licencia MIT - ver [LICENSE](LICENSE) para detalles.

## 📞 Soporte

- 📧 Email: support@yourcompany.com
- 🐛 Issues: [GitHub Issues](https://github.com/your-org/azure-apim-demo/issues)
- 📚 Docs: [Azure API Management](https://learn.microsoft.com/azure/api-management/)

## 🙏 Agradecimientos

- Equipo de Azure API Management
- Comunidad de Bicep
- Contribuidores del proyecto

---

**Hecho con ❤️ para la comunidad de Azure**
