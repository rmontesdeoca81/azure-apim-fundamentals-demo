# 🎯 PLAN DE DEMO - FASE 1: MOCK RESPONSES

## 📋 Objetivo
Desplegar arquitectura completa con mock responses para demostrar el flujo sin backends reales (ahorro de costos y tiempo).

---

## ⏱️ Timeline de Despliegue

| Componente | Tiempo | Costo/día | Status |
|------------|--------|-----------|--------|
| Resource Group | 1 min | $0 | ⏳ |
| VNet + NSGs | 5 min | ~$0.10 | ⏳ |
| Application Gateway | 15 min | ~$3.50 | ⏳ |
| API Management | 30-45 min | ~$8.00 | ⏳ |
| **TOTAL FASE 1** | **~60 min** | **~$11.60/día** | ⏳ |

**Componentes NO desplegados en Fase 1:**
- ❌ AKS (ahorras ~$2.40/día)
- ❌ ASE (ahorras ~$51/día)
- ❌ SQL MI (ahorras ~$207/día)

**Ahorro: ~$260/día vs despliegue completo**

---

## 🚀 PASO 1: Preparar Configuración (5 minutos)

### 1.1 Editar `main.bicepparam`

Configuración óptima para DEMO con mocks:

```bicep
using './main.bicep'

// Configuración básica
param projectName = 'apidemo'
param environment = 'demo'
param location = 'eastus'

// ⚠️ IMPORTANTE: Cambia este email por el tuyo
param apimPublisherEmail = 'TU-EMAIL@ejemplo.com'
param apimPublisherName = 'Demo Organization'

// SKUs económicos para demo
param apimSku = 'Developer'
param appGatewaySku = 'WAF_v2'

// ❌ Deshabilitar componentes costosos (no necesarios para mocks)
param enableAKS = false
param enableASE = false
param enableSqlMI = false
param enableDDoSProtection = false

// Tags para identificación
param tags = {
  Environment: 'Demo'
  Purpose: 'API-Protection-Demo'
  CostCenter: 'Training'
  Owner: 'TU-NOMBRE'
  DeleteAfter: '2025-12-05'  // Recordatorio para limpiar
}
```

### 1.2 Verificar prerrequisitos

```powershell
# Ejecutar verificación rápida
.\scripts\pre-flight-check.ps1
```

---

## 🎬 PASO 2: Desplegar Infraestructura (60 minutos)

### Opción A: Despliegue Automatizado (Recomendado)

```powershell
# Desplegar todo automáticamente
.\deploy.ps1 -ResourceGroupName 'rg-apim-demo' -Location 'eastus' -WhatIf

# Si todo se ve bien, ejecutar sin -WhatIf
.\deploy.ps1 -ResourceGroupName 'rg-apim-demo' -Location 'eastus'
```

### Opción B: Despliegue Manual (Paso a paso)

```powershell
# 1. Login a Azure
az login
az account set --subscription "TU-SUBSCRIPTION-ID"

# 2. Crear Resource Group
az group create --name rg-apim-demo --location eastus

# 3. Validar template
az deployment group validate `
    --resource-group rg-apim-demo `
    --template-file main.bicep `
    --parameters main.bicepparam

# 4. Desplegar (con seguimiento)
az deployment group create `
    --resource-group rg-apim-demo `
    --template-file main.bicep `
    --parameters main.bicepparam `
    --name "demo-deployment-$(Get-Date -Format 'yyyyMMdd-HHmmss')" `
    --verbose
```

**⏰ Mientras esperas (30-45 min):**
- ☕ Toma un café
- 📖 Lee `DATA_FLOW_GUIDE.md` para preparar la demo
- 🎨 Prepara presentación con `ARCHITECTURE.md`

---

## 🧪 PASO 3: Configurar Mock Responses en APIM (10 minutos)

Una vez desplegado APIM, configurar responses realistas:

### 3.1 Script de configuración automática

```powershell
# Ejecutar configuración de mocks
.\scripts\configure-apim-mocks.ps1 -ResourceGroupName 'rg-apim-demo'
```

### 3.2 APIs Mock a configurar

#### **API 1: Users API (External)**
```xml
<!-- GET /api/users -->
<policies>
    <inbound>
        <base />
        <rate-limit-by-key calls="100" renewal-period="60" 
            counter-key="@(context.Subscription.Id)" />
    </inbound>
    <backend>
        <return-response>
            <set-status code="200" reason="OK" />
            <set-header name="Content-Type" exists-action="override">
                <value>application/json</value>
            </set-header>
            <set-body>@{
                return new JObject(
                    new JProperty("status", "success"),
                    new JProperty("message", "Users retrieved successfully"),
                    new JProperty("data", new JArray(
                        new JObject(
                            new JProperty("id", 1),
                            new JProperty("name", "Ana Martínez"),
                            new JProperty("email", "ana.martinez@empresa.com"),
                            new JProperty("role", "Administrator"),
                            new JProperty("department", "IT"),
                            new JProperty("createdAt", "2024-01-15T10:30:00Z"),
                            new JProperty("isActive", true)
                        ),
                        new JObject(
                            new JProperty("id", 2),
                            new JProperty("name", "Carlos Rodríguez"),
                            new JProperty("email", "carlos.rodriguez@empresa.com"),
                            new JProperty("role", "Developer"),
                            new JProperty("department", "Engineering"),
                            new JProperty("createdAt", "2024-02-20T14:15:00Z"),
                            new JProperty("isActive", true)
                        ),
                        new JObject(
                            new JProperty("id", 3),
                            new JProperty("name", "Laura Sánchez"),
                            new JProperty("email", "laura.sanchez@empresa.com"),
                            new JProperty("role", "Product Manager"),
                            new JProperty("department", "Product"),
                            new JProperty("createdAt", "2024-03-10T09:00:00Z"),
                            new JProperty("isActive", true)
                        ),
                        new JObject(
                            new JProperty("id", 4),
                            new JProperty("name", "Miguel Torres"),
                            new JProperty("email", "miguel.torres@empresa.com"),
                            new JProperty("role", "Data Analyst"),
                            new JProperty("department", "Analytics"),
                            new JProperty("createdAt", "2024-04-05T11:45:00Z"),
                            new JProperty("isActive", false)
                        ),
                        new JObject(
                            new JProperty("id", 5),
                            new JProperty("name", "Isabel Fernández"),
                            new JProperty("email", "isabel.fernandez@empresa.com"),
                            new JProperty("role", "DevOps Engineer"),
                            new JProperty("department", "Operations"),
                            new JProperty("createdAt", "2024-05-12T16:20:00Z"),
                            new JProperty("isActive", true)
                        )
                    )),
                    new JProperty("metadata", new JObject(
                        new JProperty("page", int.Parse(context.Request.Url.Query.GetValueOrDefault("page", "1"))),
                        new JProperty("limit", int.Parse(context.Request.Url.Query.GetValueOrDefault("limit", "10"))),
                        new JProperty("total", 5),
                        new JProperty("totalPages", 1),
                        new JProperty("timestamp", DateTime.UtcNow.ToString("o")),
                        new JProperty("processingTime", "45ms")
                    ))
                ).ToString();
            }</set-body>
        </return-response>
    </backend>
    <outbound>
        <base />
    </outbound>
</policies>
```

#### **API 2: Products API (Internal)**
```xml
<!-- GET /api/products -->
<policies>
    <inbound>
        <base />
        <rate-limit-by-key calls="200" renewal-period="60" 
            counter-key="@(context.Subscription.Id)" />
    </inbound>
    <backend>
        <return-response>
            <set-status code="200" reason="OK" />
            <set-header name="Content-Type" exists-action="override">
                <value>application/json</value>
            </set-header>
            <set-body>@{
                return new JObject(
                    new JProperty("status", "success"),
                    new JProperty("message", "Products catalog retrieved"),
                    new JProperty("data", new JArray(
                        new JObject(
                            new JProperty("id", 101),
                            new JProperty("sku", "PROD-AZ-001"),
                            new JProperty("name", "Azure Virtual Machine - D4s v3"),
                            new JProperty("description", "4 vCPU, 16 GB RAM, Premium SSD"),
                            new JProperty("category", "Compute"),
                            new JProperty("price", 0.192),
                            new JProperty("currency", "USD"),
                            new JProperty("unit", "per hour"),
                            new JProperty("stock", 1000),
                            new JProperty("isAvailable", true)
                        ),
                        new JObject(
                            new JProperty("id", 102),
                            new JProperty("sku", "PROD-AZ-002"),
                            new JProperty("name", "Azure SQL Database - General Purpose"),
                            new JProperty("description", "2 vCores, 10 GB storage"),
                            new JProperty("category", "Database"),
                            new JProperty("price", 0.558),
                            new JProperty("currency", "USD"),
                            new JProperty("unit", "per hour"),
                            new JProperty("stock", 500),
                            new JProperty("isAvailable", true)
                        ),
                        new JObject(
                            new JProperty("id", 103),
                            new JProperty("sku", "PROD-AZ-003"),
                            new JProperty("name", "Azure Storage Account - Standard"),
                            new JProperty("description", "Locally Redundant Storage (LRS)"),
                            new JProperty("category", "Storage"),
                            new JProperty("price", 0.0184),
                            new JProperty("currency", "USD"),
                            new JProperty("unit", "per GB/month"),
                            new JProperty("stock", 10000),
                            new JProperty("isAvailable", true)
                        )
                    )),
                    new JProperty("metadata", new JObject(
                        new JProperty("totalProducts", 3),
                        new JProperty("timestamp", DateTime.UtcNow.ToString("o")),
                        new JProperty("region", "eastus"),
                        new JProperty("processingTime", "32ms")
                    ))
                ).ToString();
            }</set-body>
        </return-response>
    </backend>
    <outbound>
        <base />
    </outbound>
</policies>
```

#### **API 3: Orders API (POST)**
```xml
<!-- POST /api/orders -->
<policies>
    <inbound>
        <base />
        <validate-content unspecified-content-type-action="prevent" 
                         max-size="102400" 
                         size-exceeded-action="detect" />
    </inbound>
    <backend>
        <return-response>
            <set-status code="201" reason="Created" />
            <set-header name="Content-Type" exists-action="override">
                <value>application/json</value>
            </set-header>
            <set-header name="Location" exists-action="override">
                <value>@("https://" + context.Request.Url.Host + "/api/orders/" + Guid.NewGuid().ToString())</value>
            </set-header>
            <set-body>@{
                var orderId = Guid.NewGuid().ToString();
                return new JObject(
                    new JProperty("status", "success"),
                    new JProperty("message", "Order created successfully"),
                    new JProperty("data", new JObject(
                        new JProperty("orderId", orderId),
                        new JProperty("orderNumber", "ORD-" + DateTime.UtcNow.ToString("yyyyMMdd") + "-" + new Random().Next(1000, 9999)),
                        new JProperty("status", "pending"),
                        new JProperty("totalAmount", 150.00),
                        new JProperty("currency", "USD"),
                        new JProperty("createdAt", DateTime.UtcNow.ToString("o")),
                        new JProperty("estimatedDelivery", DateTime.UtcNow.AddDays(3).ToString("o")),
                        new JProperty("items", new JArray(
                            new JObject(
                                new JProperty("productId", 101),
                                new JProperty("quantity", 2),
                                new JProperty("unitPrice", 50.00)
                            ),
                            new JObject(
                                new JProperty("productId", 102),
                                new JProperty("quantity", 1),
                                new JProperty("unitPrice", 50.00)
                            )
                        ))
                    ))
                ).ToString();
            }</set-body>
        </return-response>
    </backend>
    <outbound>
        <base />
    </outbound>
</policies>
```

---

## ✅ PASO 4: Validar Despliegue (15 minutos)

### 4.1 Ejecutar suite de pruebas

```powershell
# Pruebas automáticas completas
.\test-architecture.ps1 -ResourceGroupName 'rg-apim-demo'
```

### 4.2 Pruebas manuales específicas

```powershell
# Obtener datos necesarios
$resourceGroup = "rg-apim-demo"

# 1. Obtener URL del Application Gateway
$appGwIp = az network public-ip show `
    --resource-group $resourceGroup `
    --name "apidemo-appgw-pip" `
    --query ipAddress -o tsv

$baseUrl = "https://$appGwIp"

# 2. Obtener Subscription Key de APIM
$apimName = "apidemo-apim"
$subscriptionKey = az apim subscription list `
    --resource-group $resourceGroup `
    --service-name $apimName `
    --query "[0].primaryKey" -o tsv

Write-Host "🔗 Base URL: $baseUrl" -ForegroundColor Cyan
Write-Host "🔑 Subscription Key: $subscriptionKey" -ForegroundColor Yellow

# 3. Test GET /external/api/users
Write-Host "`n📝 Testing GET /external/api/users..." -ForegroundColor Green
$response = Invoke-RestMethod -Method Get `
    -Uri "$baseUrl/external/api/users" `
    -Headers @{ 'Ocp-Apim-Subscription-Key' = $subscriptionKey } `
    -SkipCertificateCheck

$response | ConvertTo-Json -Depth 5

# 4. Test GET /internal/api/products
Write-Host "`n📝 Testing GET /internal/api/products..." -ForegroundColor Green
$response = Invoke-RestMethod -Method Get `
    -Uri "$baseUrl/internal/api/products" `
    -Headers @{ 'Ocp-Apim-Subscription-Key' = $subscriptionKey } `
    -SkipCertificateCheck

$response | ConvertTo-Json -Depth 5

# 5. Test POST /external/api/orders
Write-Host "`n📝 Testing POST /external/api/orders..." -ForegroundColor Green
$orderBody = @{
    userId = 1
    items = @(
        @{ productId = 101; quantity = 2 }
        @{ productId = 102; quantity = 1 }
    )
} | ConvertTo-Json

$response = Invoke-RestMethod -Method Post `
    -Uri "$baseUrl/external/api/orders" `
    -Headers @{ 'Ocp-Apim-Subscription-Key' = $subscriptionKey } `
    -Body $orderBody `
    -ContentType 'application/json' `
    -SkipCertificateCheck

$response | ConvertTo-Json -Depth 5
```

---

## 🎭 PASO 5: Preparar Demo para Cliente (30 minutos)

### 5.1 Script de demo interactivo

```powershell
# Ejecutar demo guiada
.\scripts\demo-presentation.ps1 -ResourceGroupName 'rg-apim-demo'
```

### 5.2 Puntos clave para la presentación

#### 🎯 **Demo Flow Sugerido (15 minutos):**

**1. Introducción (2 min)**
- Mostrar diagrama de arquitectura (`ARCHITECTURE.md`)
- Explicar componentes: App Gateway + WAF + APIM
- Mencionar seguridad: VNet privada, NSGs, certificados SSL

**2. Demostración de Seguridad WAF (3 min)**
```powershell
# Request normal - funciona ✅
Invoke-RestMethod -Uri "$baseUrl/external/api/users" `
    -Headers @{ 'Ocp-Apim-Subscription-Key' = $key }

# SQL Injection - bloqueado ❌
Invoke-RestMethod -Uri "$baseUrl/external/api/users?id=1' OR '1'='1" `
    -Headers @{ 'Ocp-Apim-Subscription-Key' = $key }
# Resultado: 403 Forbidden

# Sin subscription key - bloqueado ❌
Invoke-RestMethod -Uri "$baseUrl/external/api/users"
# Resultado: 401 Unauthorized
```

**3. API Management Features (5 min)**
- Mostrar portal de desarrollador APIM
- Demostrar rate limiting:
  ```powershell
  # Enviar 15 requests rápidos (límite: 10/min)
  1..15 | ForEach-Object {
      Invoke-RestMethod -Uri "$baseUrl/external/api/users" `
          -Headers @{ 'Ocp-Apim-Subscription-Key' = $key }
  }
  # Requests 11-15: 429 Too Many Requests
  ```
- Mostrar transformación de responses
- Explicar políticas aplicadas (CORS, headers, logging)

**4. Multiple APIs y Routing (3 min)**
```powershell
# API Externa (usuarios)
GET /external/api/users

# API Interna (productos)
GET /internal/api/products

# Path no válido
GET /invalid/path  # → 404 (sinkpool)
```

**5. Monitoreo y Analytics (2 min)**
- Abrir Azure Portal → Application Gateway
  - Mostrar métricas de tráfico
  - Ver logs del WAF
- Abrir Azure Portal → API Management
  - Mostrar Analytics dashboard
  - Ver request count por API
  - Demostrar Application Insights integration

### 5.3 Preguntas frecuentes del cliente

**Q: ¿Cómo escala esto en producción?**
A: Application Gateway tiene autoscaling (2-10 instancias), APIM Developer SKU es para dev/test, en prod usaríamos Standard/Premium con multi-región.

**Q: ¿Dónde están los datos?**
A: En esta demo son mock responses. En producción, los backends (AKS/ASE) consultan SQL Managed Instance en red privada.

**Q: ¿Qué pasa si cae un componente?**
A: 
- App Gateway: Alta disponibilidad con múltiples instancias
- APIM: SLA 99.95% en Premium con multi-región
- Backends: Kubernetes con réplicas, autoscaling

**Q: ¿Cuánto cuesta en producción?**
A: 
- Setup actual (demo): ~$350/mes
- Producción básica: ~$1,500/mes
- Producción enterprise: ~$8,000/mes (incluye SQL MI, ASE, multi-región)

---

## 📊 PASO 6: Monitoreo Durante Demo

### 6.1 Dashboard en tiempo real

```powershell
# Abrir dashboards en navegador
$resourceGroup = "rg-apim-demo"

# Application Gateway metrics
Start-Process "https://portal.azure.com/#@/resource/subscriptions/$(az account show --query id -o tsv)/resourceGroups/$resourceGroup/providers/Microsoft.Network/applicationGateways/apidemo-appgw/metrics"

# APIM Analytics
Start-Process "https://portal.azure.com/#@/resource/subscriptions/$(az account show --query id -o tsv)/resourceGroups/$resourceGroup/providers/Microsoft.ApiManagement/service/apidemo-apim/analytics"
```

### 6.2 Logs en tiempo real

```powershell
# Ver logs de Application Gateway
az monitor activity-log list `
    --resource-group $resourceGroup `
    --resource-type "Microsoft.Network/applicationGateways" `
    --start-time (Get-Date).AddHours(-1).ToString("yyyy-MM-ddTHH:mm:ss") `
    --output table

# Ver requests en APIM
az apim api operation list `
    --resource-group $resourceGroup `
    --service-name apidemo-apim `
    --api-id external-api `
    --output table
```

---

## 🎉 CHECKLIST FINAL ANTES DE LA DEMO

### Pre-Demo (1 día antes):
- [ ] Despliegue completo ejecutado exitosamente
- [ ] Todas las pruebas pasaron (green checks)
- [ ] Subscription keys guardadas en lugar seguro
- [ ] URLs públicas funcionando
- [ ] Certificados SSL válidos (self-signed OK para demo)
- [ ] Presentación preparada con capturas de pantalla
- [ ] Ejemplos de requests en Postman collection

### Durante la Demo:
- [ ] Internet estable (WiFi + backup 4G)
- [ ] Azure Portal abierto en tabs separados
- [ ] PowerShell session con variables precargadas
- [ ] Postman abierto con requests listos
- [ ] Diagrama de arquitectura visible
- [ ] Backup de responses en caso de problemas

### Post-Demo:
- [ ] Recopilar feedback del cliente
- [ ] Exportar logs y métricas
- [ ] Tomar screenshots de dashboards
- [ ] Documentar preguntas adicionales
- [ ] Planificar fase 2 (backends reales) si aprobado

---

## 🚨 Plan B: Troubleshooting Rápido

### Si algo falla durante la demo:

**Problema 1: Application Gateway no responde**
```powershell
# Verificar estado
az network application-gateway show `
    --resource-group rg-apim-demo `
    --name apidemo-appgw `
    --query "operationalState"

# Debe ser: "Running"
```

**Problema 2: APIM devuelve 401**
```powershell
# Regenerar subscription key
az apim subscription list `
    --resource-group rg-apim-demo `
    --service-name apidemo-apim

# Usar secondary key como backup
```

**Problema 3: Certificado SSL inválido**
```powershell
# Usar -SkipCertificateCheck en PowerShell
# O agregar -k en cURL
curl -k -H "Ocp-Apim-Subscription-Key: $key" https://...
```

**Problema 4: WAF bloqueando requests válidos**
```powershell
# Temporalmente poner WAF en modo Detection
az network application-gateway waf-policy update `
    --resource-group rg-apim-demo `
    --name apidemo-waf-policy `
    --mode Detection
```

---

## 📈 SIGUIENTE FASE: Backends Reales

Una vez aprobada la demo con mocks, procederemos a:

### **Fase 2: Backends en AKS** (Próxima sesión)
1. Desplegar AKS cluster
2. Crear microservicios contenedorizados
3. Configurar Ingress y Service Mesh
4. Conectar APIM a AKS backends
5. Agregar SQL MI para persistencia real

**Tiempo estimado Fase 2:** 3-4 horas  
**Costo adicional:** +$260/día  

---

## 📞 Soporte

**Si necesitas ayuda:**
1. Revisar `README.md` sección Troubleshooting
2. Consultar `AZURE_CLI_COMMANDS.md`
3. Ver logs: `.\scripts\collect-logs.ps1`

---

**✅ TODO LISTO PARA LA DEMO!**

Cuando termines el despliegue, ejecuta:
```powershell
.\scripts\demo-presentation.ps1 -ResourceGroupName 'rg-apim-demo'
```

¡Éxito con tu presentación! 🚀
