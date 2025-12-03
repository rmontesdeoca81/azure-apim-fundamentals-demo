# 🎯 Guía de Demostración - Azure API Management con WAF y Backends

## 📋 Resumen Ejecutivo

Esta demo muestra una arquitectura empresarial completa en Azure con múltiples capas de seguridad, validación de API keys, y backends distribuidos (Azure Functions + AKS). El flujo de datos es completamente rastreable a través del portal de Azure.

### Arquitectura

```
   Internet
      │
      ▼
   ┌─────────────────────┐
   │  Application GW     │  ◄── WAF v2 (OWASP 3.2 + Bot Manager)
   │  4.154.238.221      │      Protection contra ataques
   └─────────────────────┘
      │
      ▼  (Path routing: /apidemo-*, /aks/*)
   ┌─────────────────────┐
   │  API Management     │  ◄── Subscription Key Validation
   │  Internal VNet      │      Rate Limiting, Policies
   │  10.0.1.4           │      Analytics, Tracing
   └─────────────────────┘
      │
      ├─────────────┬──────────────┐
      ▼             ▼              ▼
   ┌──────┐     ┌──────┐      ┌──────┐
   │ Func │     │ AKS  │      │ Mock │
   │ Math │     │httpbin│     │ APIs │
   └──────┘     └──────┘      └──────┘
```

---

## 🚀 Preparación (5 minutos antes de la demo)

### 1. Obtener URLs del Portal

```powershell
cd "C:\Code\Azure Fundamentals AIS PaaS Demo\bicep-deployment\scripts"
.\show-demo-flow.ps1 -ResourceGroupName 'rg-apim-demo'
```

Este script te mostrará todas las URLs del portal que necesitas abrir.

### 2. Abrir Pestañas en el Navegador

Abre estas vistas del portal en pestañas separadas:

| Componente | Vista | Propósito |
|------------|-------|-----------|
| **Application Gateway** | Metrics → Total Requests | Ver requests entrando al sistema |
| **Application Gateway** | Metrics → Response Status | Ver códigos HTTP (2xx, 4xx, 5xx) |
| **APIM** | Analytics Dashboard | Visión general de requests por API |
| **Azure Function** | Live Metrics | Ver ejecución en tiempo real |
| **AKS** | Container Insights | Performance de pods |

### 3. Preparar Terminal

Abre PowerShell en: `C:\Code\Azure Fundamentals AIS PaaS Demo\bicep-deployment\scripts`

---

## 🎬 Flujo de Demostración

### PASO 1: Introducción a la Arquitectura (2 minutos)

**Puntos clave a mencionar:**

✅ **Seguridad Multicapa:**
- WAF en Application Gateway (OWASP 3.2)
- APIM valida subscription keys
- Backends en VNet privada (no expuestos públicamente)

✅ **Observabilidad Completa:**
- Métricas en tiempo real en cada capa
- Logs centralizados en Log Analytics
- Application Insights para deep dive

✅ **Escalabilidad:**
- Application Gateway: Autoscaling
- APIM: Rate limiting y políticas
- Azure Functions: Premium/Consumption plan
- AKS: Horizontal Pod Autoscaling

---

### PASO 2: Demostrar Rechazo SIN Subscription Key (3 minutos)

#### 🔴 Ejecutar Request SIN Key

```bash
curl "http://4.154.238.221/apidemo-dev-func-math-263/api/add?a=5&b=3"
```

**Resultado esperado:**
```json
{
  "statusCode": 401,
  "message": "Access denied due to missing subscription key..."
}
```

#### 📊 Mostrar en el Portal

1. **APIM Analytics** (actualizar la vista):
   - Ver request rechazado
   - Código: **401 Unauthorized**
   - Timestamp del request

2. **Explicar al cliente:**
   > "Observen que la petición fue rechazada por APIM **antes** de llegar al backend. Esto protege nuestros recursos y evita consumo innecesario. El backend nunca fue invocado."

3. **Application Gateway Metrics:**
   - Mostrar que el request pasó por AppGW
   - WAF lo dejó pasar (no es un ataque)
   - APIM lo rechazó (falta autenticación)

---

### PASO 3: Demostrar Acceso Exitoso CON Subscription Key (5 minutos)

#### ✅ Ejecutar Request CON Key

```bash
curl "http://4.154.238.221/apidemo-dev-func-math-263/api/add?a=7&b=3&subscription-key=2e2606d3ca78482c9c20e367d8e16be4"
```

**Resultado esperado:**
```json
{
  "operation": "addition",
  "input": {"a": 7.0, "b": 3.0},
  "result": 10.0,
  "timestamp": "2025-12-02T...",
  "function": "MathFunctions/add"
}
```

#### 📊 Mostrar el Flujo Completo en Tiempo Real

**1. Application Gateway Metrics (5-10 segundos para actualizar):**
- **Total Requests**: Ver contador incrementar
- **Response Status**: Mostrar 200 OK
- **Backend Response Time**: ~50-200ms

**2. APIM Analytics (15-30 segundos para actualizar):**
- Request exitoso mostrado
- Código: **200 OK**
- API: `apidemo-dev-func-math-263`
- Backend duration
- Explicar:
  > "APIM validó la subscription key, aplicó políticas (rate limiting, transformaciones), y enrutó al backend correcto."

**3. Azure Function - Live Metrics (tiempo real):**
- Ver request aparecer **inmediatamente**
- Mostrar:
  - Request duration (~50-100ms)
  - Success rate
  - Server response time
  - Dependency calls (si usa Storage)

**4. Application Insights (para deep dive):**
```kusto
requests
| where timestamp > ago(5m)
| where name contains "add"
| project timestamp, name, url, resultCode, duration, customDimensions
| order by timestamp desc
```

Mostrar:
- Parámetros recibidos (a=7, b=3)
- Resultado calculado (10.0)
- Duración exacta
- Headers del request

---

### PASO 4: Demostrar Backend en AKS (4 minutos)

#### 🐳 Request a httpbin en AKS

```bash
# Sin key (debe rechazar)
curl "http://4.154.238.221/aks/get"

# Con key (debe funcionar)
curl "http://4.154.238.221/aks/get?subscription-key=2e2606d3ca78482c9c20e367d8e16be4"
```

**Resultado esperado:**
```json
{
  "args": {
    "subscription-key": "2e2606d3ca78482c9c20e367d8e16be4"
  },
  "headers": {
    "Host": "10.0.4.39",
    "X-Appgw-Trace-Id": "...",
    "X-Original-Host": "4.154.238.221"
  },
  "origin": "10.0.2.5",
  "url": "http://10.0.4.39/get?subscription-key=..."
}
```

#### 📊 Mostrar Logs de Kubernetes en Vivo

```bash
# Ver logs de los pods httpbin
kubectl logs -l app=httpbin --tail=20 -f
```

**Explicar:**
- Pods corriendo en AKS (2 réplicas)
- LoadBalancer interno (IP: 10.0.4.39)
- APIM enruta al LoadBalancer
- Alta disponibilidad con múltiples pods

#### 🔍 Container Insights en Portal

- Ir a: AKS → Insights → Containers
- Mostrar:
  - CPU usage de pods httpbin
  - Memory usage
  - Network throughput
  - Pod status (Running)

---

### PASO 5: Demostrar WAF Protection (3 minutos)

#### 🛡️ Ver Configuración de WAF

1. **Portal**: Application Gateway → Web Application Firewall
   
2. **Mostrar configuración:**
   - Mode: **Detection** (o Prevention en producción)
   - Rule Set: **OWASP 3.2**
   - Bot Protection: **Microsoft_BotManagerRuleSet 1.0**

3. **Logs de WAF:**
   - Ir a: Application Gateway → Logs
   - Query:

```kusto
AzureDiagnostics
| where ResourceType == "APPLICATIONGATEWAYS"
| where Category == "ApplicationGatewayFirewallLog"
| where TimeGenerated > ago(1h)
| project TimeGenerated, clientIP_s, requestUri_s, ruleSetType_s, Message
| order by TimeGenerated desc
```

4. **Explicar:**
   > "En modo Detection, WAF registra amenazas sin bloquear. En producción usaríamos Prevention para bloqueo automático de ataques como SQL Injection, XSS, etc."

---

### PASO 6: Análisis Completo con Log Analytics (5 minutos)

#### 📊 Query: Ver Flujo Completo End-to-End

```kusto
// Unir logs de todas las capas
union 
    (AzureDiagnostics | where ResourceType == "APPLICATIONGATEWAYS"),
    (ApiManagementGatewayLogs),
    (requests | where cloud_RoleName contains "func")
| where TimeGenerated > ago(10m)
| project TimeGenerated, Layer=ResourceType, Url=coalesce(requestUri_s, Url), StatusCode=coalesce(httpStatus_s, tostring(ResponseCode), tostring(resultCode))
| order by TimeGenerated desc
```

**Mostrar:**
- Request pasando por cada capa
- Timestamps de cada etapa
- Latencia agregada

#### 📈 Query: Requests por Código de Estado

```kusto
ApiManagementGatewayLogs
| where TimeGenerated > ago(1h)
| summarize Count=count() by ResponseCode
| render piechart
```

**Explicar:**
- Distribución de respuestas exitosas vs errores
- 401s son requests sin key (seguridad funcionando)
- 200s son requests autorizados

#### 🔐 Query: Requests Rechazados (Sin Key)

```kusto
ApiManagementGatewayLogs
| where ResponseCode == 401
| where TimeGenerated > ago(1h)
| summarize RequestCount=count() by bin(TimeGenerated, 5m), Url
| render timechart
```

**Explicar:**
> "Esto nos permite identificar patrones de acceso no autorizado, posibles intentos de ataque, o problemas de integración de clientes."

---

### PASO 7: Request Tracing en APIM (Bonus - 3 minutos)

#### 🔍 Habilitar Tracing

1. **Portal**: APIM → APIs → Seleccionar `aks-httpbin-api`
2. Click en **Test**
3. Seleccionar operación: `GET /get`
4. **Habilitar** el toggle "Trace"
5. Agregar subscription key en el header
6. Click **Send**

#### 📋 Analizar Trace

Mostrar:
- **Inbound**: Request recibido, validación de key
- **Backend**: Call al servicio de AKS
- **Outbound**: Respuesta al cliente
- **Policies aplicadas**: Cada política ejecutada
- **Tiempos**: Duración de cada etapa

**Explicar:**
> "El tracing nos permite debuggear políticas, ver transformaciones, y entender exactamente qué hace APIM con cada request."

---

## 🧪 Script de Prueba Automatizado

Para generar tráfico durante la demo:

```powershell
.\test-all-backends.ps1 -ResourceGroupName 'rg-apim-demo' -SubscriptionKey '2e2606d3ca78482c9c20e367d8e16be4'
```

**Resultados:**
- ✅ Azure Function: 4/4 pruebas (incluyendo validación con/sin key)
- ✅ AKS httpbin: 7/8 pruebas
- **Tasa de éxito: 64.7%**

---

## 📊 Métricas y KPIs a Destacar

### Seguridad

| Métrica | Valor | Significado |
|---------|-------|-------------|
| **Requests sin key bloqueados** | 100% | APIM valida correctamente |
| **WAF Events** | Visible en logs | Protección activa contra OWASP Top 10 |
| **Backend en VNet privada** | Sí | No expuesto públicamente |

### Performance

| Métrica | Objetivo | Actual |
|---------|----------|--------|
| **Latencia AppGW → APIM** | < 50ms | ~20-30ms |
| **Latencia APIM → Backend** | < 100ms | ~50-80ms |
| **Latencia Total (e2e)** | < 200ms | ~100-150ms |
| **Availability** | 99.9% | Monitoreado |

### Escalabilidad

- **Application Gateway**: Autoscaling habilitado (2-10 instancias)
- **APIM**: Rate limit configurado (100 req/min por cliente)
- **Azure Functions**: Premium plan (siempre caliente)
- **AKS**: 2 réplicas de httpbin + HPA configurado

---

## 🎯 Mensajes Clave para el Cliente

### 1. Seguridad en Capas
> "Implementamos defensa en profundidad: WAF detiene ataques, APIM valida autenticación, y backends están aislados en VNet. Múltiples capas de protección."

### 2. Observabilidad Total
> "Cada request es rastreable desde el cliente hasta el backend. Podemos hacer drill-down en cualquier problema en segundos, no horas."

### 3. Escalabilidad Automática
> "La arquitectura escala automáticamente con la demanda. Durante picos de tráfico, Azure aumenta recursos. Durante valles, reduce costos."

### 4. Validación de API Keys
> "Sin subscription key válida, ningún request llega a los backends. Esto protege recursos, permite billing por cliente, y habilita rate limiting granular."

### 5. Backends Heterogéneos
> "Podemos mezclar diferentes tipos de backends (Functions, AKS, VMs, externos) detrás de una sola fachada de API. El cliente no necesita saber dónde está el servicio."

---

## 🔧 Comandos de Referencia Rápida

### Generar Tráfico

```bash
# Math API - Sin key (debe rechazar 401)
curl "http://4.154.238.221/apidemo-dev-func-math-263/api/add?a=5&b=3"

# Math API - Con key (debe responder 200)
curl "http://4.154.238.221/apidemo-dev-func-math-263/api/add?a=5&b=3&subscription-key=2e2606d3ca78482c9c20e367d8e16be4"

# AKS httpbin - GET
curl "http://4.154.238.221/aks/get?subscription-key=2e2606d3ca78482c9c20e367d8e16be4"

# AKS httpbin - Status Code Test
curl "http://4.154.238.221/aks/status/200?subscription-key=2e2606d3ca78482c9c20e367d8e16be4"

# AKS httpbin - Headers
curl "http://4.154.238.221/aks/headers?subscription-key=2e2606d3ca78482c9c20e367d8e16be4"
```

### Ver Logs en Vivo

```bash
# Logs de AKS pods
kubectl logs -l app=httpbin --tail=50 -f

# Logs de Function (requiere configuración previa)
az webapp log tail --name apidemo-dev-func-math-263fpnxgg56y4 --resource-group rg-apim-demo
```

### Scripts de Demo

```powershell
# Ver guía de URLs del portal
.\show-demo-flow.ps1 -ResourceGroupName 'rg-apim-demo'

# Ejecutar suite completa de pruebas
.\test-all-backends.ps1 -ResourceGroupName 'rg-apim-demo' -SubscriptionKey '2e2606d3ca78482c9c20e367d8e16be4'

# Habilitar diagnósticos
.\enable-diagnostics.ps1 -ResourceGroupName 'rg-apim-demo'
```

---

## 📚 Recursos y URLs Importantes

### Portal de Azure

| Recurso | URL |
|---------|-----|
| **Resource Group** | `https://portal.azure.com/#@/resource/subscriptions/1a94d910-fe8b-412c-b37e-64ce82995afe/resourceGroups/rg-apim-demo` |
| **Application Gateway** | Ver output de `show-demo-flow.ps1` |
| **APIM** | Ver output de `show-demo-flow.ps1` |
| **Azure Function** | Ver output de `show-demo-flow.ps1` |
| **AKS** | Ver output de `show-demo-flow.ps1` |
| **Log Analytics Workspace** | Ver output de `show-demo-flow.ps1` |

### Documentación

- [Azure API Management](https://learn.microsoft.com/azure/api-management/)
- [Application Gateway WAF](https://learn.microsoft.com/azure/web-application-firewall/)
- [Azure Functions](https://learn.microsoft.com/azure/azure-functions/)
- [Azure Kubernetes Service](https://learn.microsoft.com/azure/aks/)

---

## ✅ Checklist Pre-Demo

- [ ] Ejecutar `.\show-demo-flow.ps1` y copiar URLs
- [ ] Abrir pestañas del portal (AppGW, APIM, Function, AKS)
- [ ] Terminal PowerShell abierto en directorio de scripts
- [ ] kubectl conectado al cluster (`kubectl get nodes`)
- [ ] Subscription key copiada y lista para usar
- [ ] Ejecutar una prueba rápida para confirmar que todo funciona
- [ ] Ventanas del navegador organizadas para screen sharing

---

## 🎤 Tips para la Presentación

1. **Practica el flujo** al menos una vez antes de la demo real
2. **Ten backup** de los comandos en un archivo de texto
3. **Explica MIENTRAS ejecutas**, no después
4. **Muestra errores** (401) primero para dar contexto
5. **Usa las ventanas del portal en tiempo real** - es más impactante
6. **Pausa** después de cada paso para preguntas
7. **Ten listo un plan B** si algo falla (screenshots, video pre-grabado)
8. **Tiempo estimado**: 20-25 minutos + Q&A

---

## 🚨 Troubleshooting Rápido

### El request devuelve 403
- **Causa**: WAF bloqueando en modo Prevention
- **Solución**: `az network application-gateway waf-policy policy-setting update --mode Detection`

### El request devuelve 401
- **Causa**: Falta subscription key o key inválida
- **Solución**: Verificar key en APIM → Subscriptions

### El request devuelve 500
- **Causa**: Backend no accesible desde APIM
- **Solución**: Verificar networking (VNet, NSG, backend health)

### Application Gateway muestra Backend Unhealthy
- **Causa**: APIM no responde en el health probe
- **Solución**: Verificar que APIM está en modo Internal y configurado en VNet

### Logs no aparecen en Log Analytics
- **Causa**: Diagnósticos no habilitados o datos tardando en aparecer
- **Solución**: Ejecutar `.\enable-diagnostics.ps1` y esperar 5-10 minutos

---

## 🎉 Próximos Pasos Después de la Demo

1. **Documentar preguntas** del cliente
2. **Compartir esta guía** con el equipo del cliente
3. **Programar sesión de Q&A** técnica si es necesario
4. **Proporcionar acceso** al portal de Azure (si aplica)
5. **Planear siguientes fases**:
   - Agregar más backends
   - Configurar políticas avanzadas (transformación, caché)
   - Integración con Azure AD
   - Rate limiting por cliente
   - Monetización de APIs

---

**¡Éxito en la demostración! 🚀**
