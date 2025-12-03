# 🚀 INICIO RÁPIDO - DEMO CON MOCK RESPONSES

## ⚡ Quick Start (3 comandos)

```powershell
# 1. Pre-check (2 min)
.\scripts\pre-flight-check.ps1

# 2. Deploy (60 min)
.\deploy.ps1 -ResourceGroupName 'rg-apim-demo' -Location 'eastus'

# 3. Demo (15 min)
.\scripts\demo-presentation.ps1 -ResourceGroupName 'rg-apim-demo'
```

---

## ✅ Checklist Previo

### Antes de empezar:
- [ ] PowerShell 7+ instalado
- [ ] Azure CLI instalado y actualizado (`az upgrade`)
- [ ] Logged in Azure (`az login`)
- [ ] Editado `main.bicepparam` con tu email
- [ ] Subscription con cuotas suficientes

### Verificar:
```powershell
.\scripts\pre-flight-check.ps1 -Fix
```

---

## 📋 Plan de Demo - Fase 1

### ⏱️ Timeline Completo

| Fase | Actividad | Tiempo | Acción |
|------|-----------|--------|--------|
| **PRE** | Pre-flight check | 2 min | `.\scripts\pre-flight-check.ps1` |
| **1** | Deploy infraestructura | 60 min | `.\deploy.ps1 -ResourceGroupName 'rg-apim-demo'` |
| **2** | Configurar mocks | 5 min | Automático o `.\scripts\configure-apim-mocks.ps1` |
| **3** | Validar despliegue | 10 min | `.\test-architecture.ps1 -ResourceGroupName 'rg-apim-demo'` |
| **4** | Preparar presentación | 15 min | Revisar `DEMO_PLAN.md` |
| **5** | Ejecutar demo | 15 min | `.\scripts\demo-presentation.ps1` |
| **POST** | Cleanup (opcional) | 10 min | `.\cleanup.ps1 -ResourceGroupName 'rg-apim-demo'` |

**Total: ~2 horas (1 hora activa, 1 hora esperando despliegue)**

---

## 🎯 Lo Que Vas a Demostrar

### 1️⃣ **Seguridad con WAF** (3 min)
- ✅ Request normal pasa
- ❌ SQL Injection bloqueado (403)
- ❌ Sin subscription key rechazado (401)

### 2️⃣ **API Management** (5 min)
- ✅ Múltiples APIs (users, products, orders)
- ✅ Rate limiting (429 después de 10 requests)
- ✅ Transformación de requests/responses
- ✅ Mock responses realistas

### 3️⃣ **Path-Based Routing** (2 min)
- ✅ `/external/*` → APIM
- ✅ `/internal/*` → APIM
- ❌ Otros paths → 404 (sinkpool)

### 4️⃣ **Monitoreo** (2 min)
- ✅ Application Gateway metrics
- ✅ WAF logs
- ✅ APIM Analytics

### 5️⃣ **Arquitectura** (3 min)
- ✅ VNet privada
- ✅ NSGs configurados
- ✅ Alta disponibilidad

---

## 💰 Costos - Fase 1 (Solo Mocks)

```
┌─────────────────────────────────┬──────────┬──────────┐
│ Componente                      │ Por día  │ Por mes  │
├─────────────────────────────────┼──────────┼──────────┤
│ Application Gateway (WAF_v2)    │ $3.50    │ $105.00  │
│ API Management (Developer)      │ $8.00    │ $240.00  │
│ VNet + NSGs                     │ $0.10    │ $3.00    │
│ Public IP                       │ $0.00    │ $0.00    │
├─────────────────────────────────┼──────────┼──────────┤
│ TOTAL                           │ $11.60   │ $348.00  │
└─────────────────────────────────┴──────────┴──────────┘

❌ NO desplegados (ahorro):
  • AKS: $2.40/día
  • ASE: $51/día
  • SQL MI: $207/día
  • DDoS Protection: $3.00/día
  
💰 Ahorro total vs producción: ~$260/día
```

---

## 🧪 Tests Disponibles

### Test rápido manual:
```powershell
# Obtener info
$rg = "rg-apim-demo"
$appGwIp = az network public-ip show --resource-group $rg --name "apidemo-appgw-pip" --query ipAddress -o tsv
$key = az apim subscription list --resource-group $rg --service-name "apidemo-apim" --query "[0].primaryKey" -o tsv

# Test 1: GET users
Invoke-RestMethod -Uri "https://$appGwIp/external/api/users" `
    -Headers @{ 'Ocp-Apim-Subscription-Key' = $key } `
    -SkipCertificateCheck

# Test 2: POST order
$order = @{ userId=1; items=@(@{productId=101;quantity=2}) } | ConvertTo-Json
Invoke-RestMethod -Method Post -Uri "https://$appGwIp/external/api/orders" `
    -Headers @{ 'Ocp-Apim-Subscription-Key' = $key } `
    -Body $order -ContentType 'application/json' `
    -SkipCertificateCheck

# Test 3: WAF block
Invoke-RestMethod -Uri "https://$appGwIp/external/api/users?id=1' OR '1'='1" `
    -Headers @{ 'Ocp-Apim-Subscription-Key' = $key } `
    -SkipCertificateCheck
# Debería dar 403 Forbidden
```

### Test automatizado:
```powershell
.\test-architecture.ps1 -ResourceGroupName 'rg-apim-demo'
```

### Demo interactiva:
```powershell
.\scripts\demo-presentation.ps1 -ResourceGroupName 'rg-apim-demo'
```

---

## 📱 Endpoints Disponibles

Una vez desplegado, tendrás estos endpoints:

```
Base URL: https://[tu-appgw-ip]/

APIs Externas (accesibles desde internet):
  GET  /external/api/users          → Lista de usuarios
  GET  /external/api/users/{id}     → Usuario específico
  POST /external/api/orders         → Crear orden
  PUT  /external/api/orders/{id}    → Actualizar orden

APIs Internas (para microservicios):
  GET  /internal/api/data           → Datos internos
  GET  /internal/api/status         → Health check

Todas requieren header:
  Ocp-Apim-Subscription-Key: [tu-key-aqui]
```

---

## 🎭 Guión de la Demo (15 min)

### 📝 Script sugerido:

**[Minuto 0-2] Introducción**
> "Hoy vamos a ver una arquitectura de referencia de Microsoft para proteger APIs. 
> Tenemos Application Gateway con WAF en la capa externa, y API Management 
> en red privada para gestionar las APIs."

**[Minuto 2-5] Demostrar Seguridad**
```powershell
# Mostrar request normal
Invoke-RestMethod -Uri "$baseUrl/external/api/users" -Headers $headers

# Mostrar SQL Injection bloqueado
Invoke-RestMethod -Uri "$baseUrl/external/api/users?id=1' OR '1'='1" -Headers $headers
```
> "Como pueden ver, el WAF detecta y bloquea automáticamente ataques conocidos 
> usando las reglas OWASP Top 10."

**[Minuto 5-8] APIs y Rate Limiting**
```powershell
# Mostrar múltiples APIs
GET /external/api/users    # Lista usuarios
POST /external/api/orders  # Crear orden
GET /internal/api/data     # Datos internos

# Demostrar rate limiting
1..15 | % { Invoke-RestMethod ... }  # Requests 11-15 fallan con 429
```
> "APIM nos permite gestionar múltiples APIs, aplicar rate limiting, 
> transformar responses y mucho más."

**[Minuto 8-11] Arquitectura y Monitoreo**
> "La arquitectura está completamente en red privada. APIM no tiene IP pública.
> Application Gateway actúa como punto de entrada único."

```powershell
# Abrir dashboards en portal
Start-Process "[application-gateway-metrics-url]"
Start-Process "[apim-analytics-url]"
```

**[Minuto 11-13] Mock vs Producción**
> "Actualmente estamos usando mock responses para la demo. 
> En la siguiente fase desplegaríamos AKS con microservicios reales 
> y SQL Managed Instance para persistencia."

**[Minuto 13-15] Q&A y Siguiente Pasos**
> "¿Preguntas? La siguiente fase incluiría:
> - Backends en Kubernetes
> - Microservicios contenedorizados
> - Base de datos SQL MI
> - Implementación de CI/CD"

---

## ❓ Q&A Preparadas

### P: ¿Por qué usar mocks en lugar de backends reales?
**R:** Para esta demo, los mocks nos permiten:
- Desplegar en 60 minutos vs 4-5 horas
- Ahorrar ~$260/día en costos
- Demostrar el flujo completo sin complejidad adicional
- Enfocarnos en la seguridad y gestión de APIs

### P: ¿Cuánto cuesta en producción?
**R:** 
- Demo actual: ~$350/mes
- Producción básica: ~$1,500/mes (con backends)
- Producción enterprise: ~$8,000/mes (multi-región, SQL MI, ASE)

### P: ¿Cómo escala?
**R:** 
- Application Gateway: Autoscaling 2-10 instancias
- APIM: En producción usar Standard/Premium con multi-región
- AKS: Horizontal Pod Autoscaler + Cluster Autoscaler
- SQL MI: Business Critical con read replicas

### P: ¿Qué pasa si cae un componente?
**R:** 
- App Gateway: SLA 99.95% con múltiples instancias
- APIM: SLA 99.95% (Premium: 99.99% multi-región)
- AKS: Pods con réplicas + health checks
- SQL MI: SLA 99.99% con automatic backups

### P: ¿Cuánto tarda el despliegue completo?
**R:** 
- Fase 1 (mocks): 60 minutos
- Fase 2 (con AKS): +45 minutos
- Fase 2 (con SQL MI): +4-5 horas

---

## 🚨 Troubleshooting Rápido

### Application Gateway no responde
```powershell
# Verificar estado
az network application-gateway show --resource-group rg-apim-demo --name apidemo-appgw --query "operationalState"
# Debe ser: "Running"

# Ver logs
az network application-gateway show-backend-health --resource-group rg-apim-demo --name apidemo-appgw
```

### APIM devuelve 401
```powershell
# Regenerar key
az apim subscription list --resource-group rg-apim-demo --service-name apidemo-apim
# Usar secondaryKey como backup
```

### Certificado SSL inválido
```powershell
# En PowerShell: agregar -SkipCertificateCheck
Invoke-RestMethod -Uri $url -SkipCertificateCheck

# En cURL: agregar -k
curl -k https://...
```

### WAF bloqueando requests válidos
```powershell
# Temporalmente modo Detection
az network application-gateway waf-policy update `
    --resource-group rg-apim-demo `
    --name apidemo-waf-policy `
    --mode Detection
```

---

## 📂 Archivos de Referencia

```
bicep-deployment/
├── START_HERE.txt              ← Empieza aquí
├── QUICKSTART_DEMO.md          ← Este archivo
├── DEMO_PLAN.md                ← Plan detallado
├── DATA_FLOW_GUIDE.md          ← Flujo de datos explicado
├── README.md                   ← Documentación completa
├── ARCHITECTURE.md             ← Diagramas técnicos
├── deploy.ps1                  ← Script de despliegue
├── test-architecture.ps1       ← Tests automatizados
├── cleanup.ps1                 ← Limpieza de recursos
└── scripts/
    ├── pre-flight-check.ps1    ← Verificación previa
    ├── configure-apim-mocks.ps1 ← Configurar mocks
    └── demo-presentation.ps1   ← Demo interactiva
```

---

## ⏭️ Siguiente Fase: Backends Reales

Una vez aprobada esta demo, la **Fase 2** incluirá:

### Componentes adicionales:
- ✅ Azure Kubernetes Service (AKS)
- ✅ Microservicios en .NET/Node.js
- ✅ SQL Managed Instance
- ✅ Container Registry (ACR)
- ✅ Azure Key Vault para secrets
- ✅ Application Insights para APM

### Tiempo adicional:
- Sin SQL MI: +45 minutos
- Con SQL MI: +4-5 horas

### Costo adicional:
- +$260/día (~$7,800/mes)

---

## 🧹 Cleanup

Cuando termines la demo:

```powershell
# Opción 1: Script guiado (recomendado)
.\cleanup.ps1 -ResourceGroupName 'rg-apim-demo'

# Opción 2: Eliminación directa
az group delete --name rg-apim-demo --yes --no-wait

# Opción 3: Solo detener recursos costosos
az apim stop --resource-group rg-apim-demo --name apidemo-apim
az network application-gateway stop --resource-group rg-apim-demo --name apidemo-appgw
```

---

## ✅ Checklist Final

### Antes de la demo con el cliente:
- [ ] Despliegue exitoso (todos los componentes Running)
- [ ] Mocks configurados y testeados
- [ ] Subscription key guardada
- [ ] PowerShell con variables precargadas
- [ ] Azure Portal abierto en tabs
- [ ] Backup de WiFi disponible
- [ ] Presentación preparada

### Durante la demo:
- [ ] Mostrar arquitectura visual
- [ ] Demostrar WAF bloqueando ataques
- [ ] Ejecutar requests a múltiples APIs
- [ ] Mostrar rate limiting
- [ ] Abrir dashboards de monitoreo

### Después de la demo:
- [ ] Recopilar feedback
- [ ] Planificar Fase 2 si aprobado
- [ ] Exportar métricas y screenshots
- [ ] Ejecutar cleanup si no continúas

---

## 📞 Referencias

- **Documentación completa:** `README.md`
- **Plan detallado:** `DEMO_PLAN.md`
- **Flujo de datos:** `DATA_FLOW_GUIDE.md`
- **Arquitectura:** `ARCHITECTURE.md`
- **Comandos CLI:** `AZURE_CLI_COMMANDS.md`

---

**✅ ¡TODO LISTO PARA LA DEMO!**

Ejecuta: `.\scripts\pre-flight-check.ps1` para empezar 🚀
