# 📐 Arquitectura Técnica Detallada

## Vista General

Esta arquitectura implementa un patrón de **API Gateway con WAF** en Azure, proporcionando múltiples capas de seguridad, observabilidad y escalabilidad para APIs empresariales.

## Diagrama de Arquitectura

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              INTERNET / CLIENTES                             │
└─────────────────────────────────────────────────────────────────────────────┘
                                       │
                                       │ HTTPS/HTTP
                                       ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                         AZURE PUBLIC IP (Standard)                           │
│                            4.154.238.221 / FQDN                              │
└─────────────────────────────────────────────────────────────────────────────┘
                                       │
                                       ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                     APPLICATION GATEWAY WAF_v2                               │
│  ┌────────────────────────────────────────────────────────────────────────┐ │
│  │ WAF Policy                                                             │ │
│  │  - OWASP 3.2 Ruleset                                                  │ │
│  │  - Microsoft Bot Manager 1.0                                          │ │
│  │  - Custom Rules:                                                      │ │
│  │    * Block Path Traversal (../, %2e%2e)                              │ │
│  │    * Rate Limit: 100 req/min per IP                                  │ │
│  │  - Mode: Detection (cambiar a Prevention en prod)                    │ │
│  └────────────────────────────────────────────────────────────────────────┘ │
│                                                                               │
│  ┌────────────────────────────────────────────────────────────────────────┐ │
│  │ URL Path Map (Path-based routing)                                     │ │
│  │  /math/*  ──────────────────────┐                                     │ │
│  │  /aks/*   ──────────────────────┼──► Backend Pool: APIM (10.0.1.4)  │ │
│  │  /echo/*  ──────────────────────┤    HTTP Settings: HTTPS/443        │ │
│  │  /*       ──────────────────────┘    Host: apidemo-dev-apim...       │ │
│  └────────────────────────────────────────────────────────────────────────┘ │
│                                                                               │
│  Health Probe: /status-0123456789abcdef (cada 30s)                           │
│  Autoscaling: 1-3 instancias                                                 │
└─────────────────────────────────────────────────────────────────────────────┘
                                       │
                                       │ HTTPS/443
                                       ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                  AZURE VIRTUAL NETWORK (10.0.0.0/16)                         │
│                                                                               │
│  ┌─────────────────────────────────────────────────────────────────────┐    │
│  │ APIM Subnet (10.0.1.0/24)                                           │    │
│  │                                                                      │    │
│  │  ┌──────────────────────────────────────────────────────────────┐  │    │
│  │  │          API MANAGEMENT (Internal VNet)                       │  │    │
│  │  │            Private IP: 10.0.1.4                               │  │    │
│  │  │                                                               │  │    │
│  │  │  ┌────────────────────────────────────────────────────────┐  │  │    │
│  │  │  │ Inbound Policy                                         │  │  │    │
│  │  │  │  1. Validate Subscription Key (header/query)          │  │  │    │
│  │  │  │  2. Rate Limit: 100 calls/60s                         │  │  │    │
│  │  │  │  3. Set Backend Service (based on API)                │  │  │    │
│  │  │  └────────────────────────────────────────────────────────┘  │  │    │
│  │  │                                                               │  │    │
│  │  │  APIs Configuradas:                                           │  │    │
│  │  │  ┌───────────────────────────────────────────────────────┐   │  │    │
│  │  │  │ Math API (/math)                                      │   │  │    │
│  │  │  │  - GET/POST /add                                      │   │  │    │
│  │  │  │  - Backend: math-function-backend                     │   │  │    │
│  │  │  │  - URL: https://<function-app>.azurewebsites.net/api │   │  │    │
│  │  │  └───────────────────────────────────────────────────────┘   │  │    │
│  │  │  ┌───────────────────────────────────────────────────────┐   │  │    │
│  │  │  │ AKS API (/aks)                                        │   │  │    │
│  │  │  │  - GET /get, /headers, /status/*                      │   │  │    │
│  │  │  │  - Backend: aks-httpbin-backend                       │   │  │    │
│  │  │  │  - URL: http://10.0.4.39                              │   │  │    │
│  │  │  └───────────────────────────────────────────────────────┘   │  │    │
│  │  │  ┌───────────────────────────────────────────────────────┐   │  │    │
│  │  │  │ Echo API (/echo)                                      │   │  │    │
│  │  │  │  - GET /hello                                         │   │  │    │
│  │  │  │  - Mock response (no backend)                         │   │  │    │
│  │  │  └───────────────────────────────────────────────────────┘   │  │    │
│  │  │                                                               │  │    │
│  │  │  Products:                                                    │  │    │
│  │  │  └─ All APIs (published, subscription required)              │  │    │
│  │  │                                                               │  │    │
│  │  │  Subscriptions:                                               │  │    │
│  │  │  └─ builtin-all-access (scope: /apis, tracing enabled)       │  │    │
│  │  └──────────────────────────────────────────────────────────────┘  │    │
│  └──────────────────────────────────────────────────────────────────────┘    │
│                                                                               │
│  ┌─────────────────────────────────────────────────────────────────────┐    │
│  │ AKS Subnet (10.0.4.0/23)                                            │    │
│  │                                                                      │    │
│  │  ┌──────────────────────────────────────────────────────────────┐  │    │
│  │  │ AZURE KUBERNETES SERVICE (AKS)                                │  │    │
│  │  │                                                               │  │    │
│  │  │  Node Pool: 2x Standard_D2s_v3                               │  │    │
│  │  │  Network Plugin: Azure CNI                                   │  │    │
│  │  │  Service CIDR: 10.10.0.0/16                                  │  │    │
│  │  │                                                               │  │    │
│  │  │  ┌────────────────────────────────────────────────────────┐  │  │    │
│  │  │  │ Deployment: httpbin                                    │  │  │    │
│  │  │  │   Replicas: 2                                          │  │  │    │
│  │  │  │   Image: kennethreitz/httpbin:latest                   │  │  │    │
│  │  │  │   Resources:                                           │  │  │    │
│  │  │  │     Requests: 64Mi / 100m CPU                          │  │  │    │
│  │  │  │     Limits: 128Mi / 200m CPU                           │  │  │    │
│  │  │  │   Probes:                                              │  │  │    │
│  │  │  │     Liveness: /get (10s delay, 10s interval)           │  │  │    │
│  │  │  │     Readiness: /get (5s delay, 5s interval)            │  │  │    │
│  │  │  └────────────────────────────────────────────────────────┘  │  │    │
│  │  │                        │                                      │  │    │
│  │  │                        ▼                                      │  │    │
│  │  │  ┌────────────────────────────────────────────────────────┐  │  │    │
│  │  │  │ Service: httpbin (LoadBalancer)                        │  │  │    │
│  │  │  │   Type: LoadBalancer                                   │  │  │    │
│  │  │  │   Internal: true                                       │  │  │    │
│  │  │  │   IP: 10.0.4.39 (from aks-subnet)                      │  │  │    │
│  │  │  │   Port: 80 → targetPort: 80                            │  │  │    │
│  │  │  └────────────────────────────────────────────────────────┘  │  │    │
│  │  └──────────────────────────────────────────────────────────────┘  │    │
│  └──────────────────────────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────────────────────────┘
                                       
┌─────────────────────────────────────────────────────────────────────────────┐
│                    AZURE FUNCTION APP (Regional)                             │
│                                                                               │
│  Name: apidemo-dev-func-math-XXXX                                            │
│  Plan: Premium EP1 (Always On)                                               │
│  Runtime: Python 3.11                                                        │
│                                                                               │
│  ┌────────────────────────────────────────────────────────────────────────┐  │
│  │ MathFunctions                                                          │  │
│  │  - Trigger: HTTP (GET/POST)                                            │  │
│  │  - Route: api/add                                                      │  │
│  │  - Auth Level: Function                                                │  │
│  │  - Input: a, b (query or JSON body)                                   │  │
│  │  - Output: {"operation": "addition", "result": a+b, ...}              │  │
│  │  - Managed Identity: System Assigned                                  │  │
│  └────────────────────────────────────────────────────────────────────────┘  │
│                                                                               │
│  Application Insights: Enabled                                               │
│  VNet Integration: Optional (APIM subnet)                                    │
└─────────────────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────────────────┐
│                      MONITORING & OBSERVABILITY                              │
│                                                                               │
│  ┌──────────────────────────────────────────────────────────────────────┐   │
│  │ Log Analytics Workspace (apidemo-dev-ai-law)                         │   │
│  │                                                                       │   │
│  │  Data Sources:                                                        │   │
│  │   - Application Gateway:                                              │   │
│  │     * ApplicationGatewayAccessLog                                     │   │
│  │     * ApplicationGatewayPerformanceLog                                │   │
│  │     * ApplicationGatewayFirewallLog                                   │   │
│  │   - API Management:                                                   │   │
│  │     * ApiManagementGatewayLogs                                        │   │
│  │   - AKS:                                                              │   │
│  │     * ContainerInsights                                               │   │
│  │     * KubePodInventory, KubeNodeInventory                             │   │
│  │   - Function App:                                                     │   │
│  │     * FunctionAppLogs (via App Insights)                              │   │
│  │                                                                       │   │
│  │  Retention: 30 days                                                   │   │
│  └──────────────────────────────────────────────────────────────────────┘   │
│                                                                               │
│  ┌──────────────────────────────────────────────────────────────────────┐   │
│  │ Application Insights (apidemo-dev-ai)                                │   │
│  │                                                                       │   │
│  │  Connected To:                                                        │   │
│  │   - Function App (auto-instrumentation)                               │   │
│  │   - APIM (logger configuration)                                       │   │
│  │                                                                       │   │
│  │  Features:                                                            │   │
│  │   - Live Metrics Stream                                               │   │
│  │   - Distributed Tracing                                               │   │
│  │   - Performance Profiling                                             │   │
│  │   - Failure Analysis                                                  │   │
│  └──────────────────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────────────────┘
```

## Flujo de Requests

### 1. Request sin Subscription Key

```
Cliente
  │
  ├─► HTTP GET http://4.154.238.221/math/add?a=5&b=3
  │
  ▼
Application Gateway
  │
  ├─► WAF: ✅ Pass (no malicious pattern)
  │
  ▼
API Management
  │
  ├─► Inbound Policy: ❌ Missing subscription key
  │
  ├─► Return: 401 Unauthorized
  │   {
  │     "statusCode": 401,
  │     "message": "Access denied due to missing subscription key..."
  │   }
  │
  ▼
Cliente recibe 401
```

**Backend nunca es invocado** - Protección de recursos

### 2. Request con Subscription Key (Exitoso)

```
Cliente
  │
  ├─► HTTP GET http://4.154.238.221/math/add?a=7&b=3&subscription-key=2e2606...
  │
  ▼
Application Gateway
  │
  ├─► WAF: ✅ Pass
  ├─► Path Match: /math/* → APIM Backend Pool
  ├─► Forward to: https://10.0.1.4/math/add?a=7&b=3&subscription-key=...
  │
  ▼
API Management (10.0.1.4)
  │
  ├─► Inbound Policy:
  │     1. ✅ Validate subscription key
  │     2. ✅ Rate limit check (< 100 req/min)
  │     3. Set backend: math-function-backend
  │
  ├─► Forward to: https://<function-app>.azurewebsites.net/api/add?a=7&b=3
  │                Header: x-functions-key: <function-key>
  │
  ▼
Azure Function App
  │
  ├─► Validate Function Key: ✅
  ├─► Execute MathFunctions/__init__.py
  │     - Parse parameters: a=7, b=3
  │     - Calculate: 7 + 3 = 10
  │     - Build response JSON
  │
  ├─► Return: 200 OK
  │   {
  │     "operation": "addition",
  │     "input": {"a": 7.0, "b": 3.0},
  │     "result": 10.0,
  │     "timestamp": "2025-12-03T...",
  │     "function": "MathFunctions/add"
  │   }
  │
  ▼
API Management
  │
  ├─► Outbound Policy: ✅ Pass through
  │
  ▼
Application Gateway
  │
  ├─► Forward response
  │
  ▼
Cliente recibe 200 OK con resultado
```

**Latencia total:** ~100-150ms
- AppGW → APIM: ~20ms
- APIM processing: ~10ms
- APIM → Function: ~50ms
- Function execution: ~30ms
- Response back: ~40ms

### 3. Request a AKS httpbin

```
Cliente
  │
  ├─► HTTP GET http://4.154.238.221/aks/get?subscription-key=2e2606...
  │
  ▼
Application Gateway → API Management
  │
  ├─► Backend: aks-httpbin-backend
  ├─► Forward to: http://10.0.4.39/get
  │
  ▼
AKS Internal LoadBalancer (10.0.4.39)
  │
  ├─► Round-robin to httpbin pods
  │
  ▼
httpbin Pod (1 or 2)
  │
  ├─► Process request
  ├─► Return: 200 OK
  │   {
  │     "args": {...},
  │     "headers": {...},
  │     "origin": "10.0.2.5",  ← AppGW backend IP
  │     "url": "http://10.0.4.39/get?..."
  │   }
  │
  ▼
Cliente recibe respuesta
```

## Configuración de Seguridad

### Network Security Groups (NSGs)

Cada subnet tiene un NSG con reglas específicas:

#### APIM Subnet NSG

```
Inbound Rules:
  100: Allow HTTPS from AppGW subnet (10.0.2.0/24) → Port 443
  110: Allow APIM Management (Azure backbone) → Port 3443
  65000: Allow VNet internal traffic
  65001: Allow Azure Load Balancer
  65500: Deny all other

Outbound Rules:
  100: Allow to Function App (via HTTPS/443)
  110: Allow to AKS subnet (10.0.4.0/23)
  65000: Allow VNet internal traffic
  65001: Allow Internet (for external backends)
  65500: Deny all other
```

#### AKS Subnet NSG

```
Inbound Rules:
  100: Allow HTTP from APIM subnet (10.0.1.0/24) → Port 80
  110: Allow Kubernetes API (from Azure)
  65000: Allow VNet internal traffic
  65500: Deny all other

Outbound Rules:
  100: Allow to Internet (for pulling images)
  65000: Allow VNet internal traffic
  65500: Allow all (required for AKS operations)
```

### API Management Policies

#### Global Policy (All APIs)

```xml
<policies>
  <inbound>
    <!-- Remove backend security headers from requests -->
    <set-header name="x-functions-key" exists-action="delete" />
    <set-header name="x-api-key" exists-action="delete" />
    
    <!-- Add correlation ID -->
    <set-variable name="correlationId" value="@(Guid.NewGuid().ToString())" />
    <set-header name="X-Correlation-ID" exists-action="override">
      <value>@((string)context.Variables["correlationId"])</value>
    </set-header>
    
    <!-- CORS (si es necesario) -->
    <cors allow-credentials="false">
      <allowed-origins>
        <origin>*</origin>
      </allowed-origins>
      <allowed-methods>
        <method>GET</method>
        <method>POST</method>
      </allowed-methods>
    </cors>
  </inbound>
  
  <backend>
    <forward-request timeout="30" />
  </backend>
  
  <outbound>
    <!-- Remove sensitive headers from responses -->
    <set-header name="X-Powered-By" exists-action="delete" />
    <set-header name="X-AspNet-Version" exists-action="delete" />
    
    <!-- Add API version header -->
    <set-header name="X-API-Version" exists-action="override">
      <value>2.0</value>
    </set-header>
  </outbound>
  
  <on-error>
    <set-header name="X-Error-Correlation-ID" exists-action="override">
      <value>@((string)context.Variables["correlationId"])</value>
    </set-header>
    <set-body>@{
      return new JObject(
        new JProperty("statusCode", context.Response.StatusCode),
        new JProperty("message", context.LastError.Message),
        new JProperty("correlationId", context.Variables["correlationId"])
      ).ToString();
    }</set-body>
  </on-error>
</policies>
```

## Monitoreo y Alertas

### Métricas Clave

#### Application Gateway

- **Total Requests**: Volumen de tráfico
- **Failed Requests**: Tasa de errores
- **Backend Response Time**: Latencia de APIM
- **Current Connections**: Conexiones activas
- **Matched Requests** (WAF): Requests que coinciden con reglas

#### API Management

- **Requests**: Total por API
- **Backend Duration**: Tiempo en backend
- **Client Time**: Tiempo total del cliente
- **Failed Requests**: Por código de estado (401, 500, etc.)
- **Capacity**: Utilización de APIM

#### Azure Function

- **Function Execution Count**: Invocaciones
- **Function Execution Units**: Consumo
- **Response Time**: P50, P95, P99
- **Errors**: Excepciones no manejadas
- **HTTP 5xx**: Errores del servidor

#### AKS

- **Node CPU Usage**: Por nodo
- **Node Memory Usage**: Por nodo
- **Pod Count**: Total y por deployment
- **Container Restarts**: Estabilidad
- **Network Traffic**: In/Out por servicio

### Queries KQL Útiles

#### Ver flujo end-to-end

```kusto
union 
    (AzureDiagnostics | where ResourceType == "APPLICATIONGATEWAYS"),
    (ApiManagementGatewayLogs),
    (requests | where cloud_RoleName contains "func")
| where TimeGenerated > ago(10m)
| project TimeGenerated, 
    Layer = case(
        ResourceType == "APPLICATIONGATEWAYS", "AppGW",
        ResourceType == "APIMANAGEMENT", "APIM",
        "Function"
    ),
    Url = coalesce(requestUri_s, Url),
    StatusCode = coalesce(httpStatus_s, tostring(ResponseCode), tostring(resultCode)),
    Duration = coalesce(timeTaken_d, Duration, duration)
| order by TimeGenerated asc
```

## Costos y Optimización

### Desglose Detallado

| Componente | Factor de Costo | Optimización |
|-----------|-----------------|--------------|
| **Application Gateway** | • Instancias (2 avg)<br>• Capacity Units<br>• Data processed | • Ajustar autoscaling<br>• Optimizar routing rules |
| **APIM** | • Unit count<br>• API calls (Premium) | • Developer SKU para dev<br>• Caché responses |
| **Function** | • Plan (Premium EP1)<br>• Execution time<br>• Bandwidth | • Consumption plan si VNet no es necesaria<br>• Optimizar código |
| **AKS** | • Node count<br>• VM size<br>• Storage | • Usar Spot VMs<br>• Cluster autoscaler<br>• Stop cluster when not in use |

### Comando para Detener Recursos

```powershell
# Detener AKS (ahorra ~$140/mes)
az aks stop --name <AKS> --resource-group rg-apim-demo

# Iniciar cuando sea necesario
az aks start --name <AKS> --resource-group rg-apim-demo
```

## Conclusión

Esta arquitectura proporciona:
- ✅ Seguridad multicapa (WAF → APIM → Backend auth)
- ✅ Observabilidad completa (logs, metrics, tracing)
- ✅ Alta disponibilidad (autoscaling, múltiples réplicas)
- ✅ Escalabilidad horizontal y vertical
- ✅ Gestión centralizada de APIs
- ✅ Costos optimizados para dev/test

**Ideal para:**
- Arquitecturas de microservicios
- APIs públicas con autenticación
- Entornos multi-backend (Functions, AKS, VMs)
- Compliance y auditoría
- Demostración de capacidades de Azure
