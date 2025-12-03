<#
.SYNOPSIS
    Muestra URLs y comandos para demostrar el flujo de datos en Azure Portal

.DESCRIPTION
    Este script proporciona las URLs directas a las secciones de monitoreo
    del portal de Azure para demostrar cómo fluye el tráfico a través de:
    - Application Gateway (WAF logs, métricas, backend health)
    - API Management (Analytics, Request tracing, Metrics)
    - Azure Function (Application Insights, Live Metrics)
    - AKS (Container Insights, Logs)

.PARAMETER ResourceGroupName
    Nombre del resource group

.EXAMPLE
    .\show-demo-flow.ps1 -ResourceGroupName 'rg-apim-demo'
#>

param(
    [Parameter(Mandatory=$true)]
    [string]$ResourceGroupName,
    
    [Parameter(Mandatory=$false)]
    [string]$SubscriptionId
)

$ErrorActionPreference = "SilentlyContinue"

# Obtener subscription ID si no se proporciona
if (-not $SubscriptionId) {
    $SubscriptionId = (az account show --query 'id' -o tsv)
}

# Obtener información de recursos
Write-Host "`n" -NoNewline
Write-Host "╔════════════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║                                                                    ║" -ForegroundColor Cyan
Write-Host "║     🔍 GUÍA DE DEMOSTRACIÓN - FLUJO DE DATOS EN AZURE PORTAL      ║" -ForegroundColor Cyan
Write-Host "║                                                                    ║" -ForegroundColor Cyan
Write-Host "╚════════════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
Write-Host ""

# Application Gateway
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Yellow
Write-Host "1️⃣  APPLICATION GATEWAY - Punto de entrada público" -ForegroundColor Yellow
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Yellow

$appgwName = (az network application-gateway list -g $ResourceGroupName --query '[0].name' -o tsv)
if ($appgwName) {
    $appgwId = "/subscriptions/$SubscriptionId/resourceGroups/$ResourceGroupName/providers/Microsoft.Network/applicationGateways/$appgwName"
    
    Write-Host "`n📊 Backend Health (Estado de backends):" -ForegroundColor White
    Write-Host "   Muestra si APIM está respondiendo correctamente" -ForegroundColor Gray
    Write-Host "   https://portal.azure.com/#@/resource$appgwId/backendHealth" -ForegroundColor Cyan
    
    Write-Host "`n📈 Métricas en tiempo real:" -ForegroundColor White
    Write-Host "   - Total Requests (requests totales)" -ForegroundColor Gray
    Write-Host "   - Failed Requests (requests fallidos)" -ForegroundColor Gray
    Write-Host "   - Response Status (códigos de respuesta: 2xx, 4xx, 5xx)" -ForegroundColor Gray
    Write-Host "   - Throughput (rendimiento)" -ForegroundColor Gray
    Write-Host "   https://portal.azure.com/#@/resource$appgwId/metrics" -ForegroundColor Cyan
    
    Write-Host "`n🛡️  WAF Logs (Firewall):" -ForegroundColor White
    Write-Host "   Muestra requests bloqueados o en modo detección" -ForegroundColor Gray
    Write-Host "   https://portal.azure.com/#@/resource$appgwId/logs" -ForegroundColor Cyan
    
    Write-Host "`n💡 Query útil en Logs (copiar y pegar):" -ForegroundColor White
    Write-Host @"
AzureDiagnostics
| where ResourceType == "APPLICATIONGATEWAYS"
| where TimeGenerated > ago(1h)
| project TimeGenerated, requestUri_s, httpStatus_s, clientIP_s, Message
| order by TimeGenerated desc
"@ -ForegroundColor Green
}

# API Management
Write-Host "`n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Yellow
Write-Host "2️⃣  API MANAGEMENT - Validación y enrutamiento" -ForegroundColor Yellow
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Yellow

$apimName = (az apim list -g $ResourceGroupName --query '[0].name' -o tsv)
if ($apimName) {
    $apimId = "/subscriptions/$SubscriptionId/resourceGroups/$ResourceGroupName/providers/Microsoft.ApiManagement/service/$apimName"
    
    Write-Host "`n📊 Analytics Dashboard:" -ForegroundColor White
    Write-Host "   Vista completa de requests, latencia, errores por API" -ForegroundColor Gray
    Write-Host "   https://portal.azure.com/#@/resource$apimId/analytics" -ForegroundColor Cyan
    
    Write-Host "`n🔍 Request Tracing (Trazabilidad de requests):" -ForegroundColor White
    Write-Host "   1. Ir a: APIs → Seleccionar API → Test" -ForegroundColor Gray
    Write-Host "   2. Habilitar 'Trace' antes de enviar request" -ForegroundColor Gray
    Write-Host "   3. Ver políticas aplicadas, transformaciones, backend calls" -ForegroundColor Gray
    Write-Host "   https://portal.azure.com/#@/resource$apimId/apis" -ForegroundColor Cyan
    
    Write-Host "`n📈 Métricas clave:" -ForegroundColor White
    Write-Host "   - Requests (total, successful, failed)" -ForegroundColor Gray
    Write-Host "   - Backend Duration (tiempo de respuesta del backend)" -ForegroundColor Gray
    Write-Host "   - Other Requests (401 Unauthorized por subscription key)" -ForegroundColor Gray
    Write-Host "   https://portal.azure.com/#@/resource$apimId/metrics" -ForegroundColor Cyan
    
    Write-Host "`n🔐 Subscription Keys:" -ForegroundColor White
    Write-Host "   Ver y gestionar las keys de suscripción" -ForegroundColor Gray
    Write-Host "   https://portal.azure.com/#@/resource$apimId/subscriptions" -ForegroundColor Cyan
}

# Azure Function
Write-Host "`n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Yellow
Write-Host "3️⃣  AZURE FUNCTION - Backend de cálculo" -ForegroundColor Yellow
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Yellow

$functionName = (az functionapp list -g $ResourceGroupName --query '[0].name' -o tsv)
if ($functionName) {
    $functionId = "/subscriptions/$SubscriptionId/resourceGroups/$ResourceGroupName/providers/Microsoft.Web/sites/$functionName"
    
    Write-Host "`n📊 Application Insights (Monitoreo completo):" -ForegroundColor White
    Write-Host "   - Ver requests, dependencias, excepciones" -ForegroundColor Gray
    Write-Host "   - Performance, response times" -ForegroundColor Gray
    Write-Host "   https://portal.azure.com/#@/resource$functionId/applicationInsights" -ForegroundColor Cyan
    
    Write-Host "`n⚡ Live Metrics (Métricas en vivo):" -ForegroundColor White
    Write-Host "   Ejecuta requests y velos aparecer en tiempo real" -ForegroundColor Gray
    Write-Host "   https://portal.azure.com/#@/resource$functionId/liveMetrics" -ForegroundColor Cyan
    
    Write-Host "`n📝 Logs en tiempo real:" -ForegroundColor White
    Write-Host "   https://portal.azure.com/#@/resource$functionId/logStream" -ForegroundColor Cyan
    
    Write-Host "`n💡 Query útil en Application Insights:" -ForegroundColor White
    Write-Host @"
requests
| where timestamp > ago(1h)
| where name contains "add"
| project timestamp, name, url, resultCode, duration, customDimensions
| order by timestamp desc
"@ -ForegroundColor Green
}

# AKS
Write-Host "`n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Yellow
Write-Host "4️⃣  AZURE KUBERNETES SERVICE - Backend containerizado" -ForegroundColor Yellow
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Yellow

$aksName = (az aks list -g $ResourceGroupName --query '[0].name' -o tsv)
if ($aksName) {
    $aksId = "/subscriptions/$SubscriptionId/resourceGroups/$ResourceGroupName/providers/Microsoft.ContainerService/managedClusters/$aksName"
    
    Write-Host "`n📊 Container Insights:" -ForegroundColor White
    Write-Host "   - Ver performance de pods y containers" -ForegroundColor Gray
    Write-Host "   - CPU, memoria, network" -ForegroundColor Gray
    Write-Host "   https://portal.azure.com/#@/resource$aksId/insights" -ForegroundColor Cyan
    
    Write-Host "`n📝 Logs de Containers:" -ForegroundColor White
    Write-Host "   Ver logs de los pods httpbin" -ForegroundColor Gray
    Write-Host "   https://portal.azure.com/#@/resource$aksId/logs" -ForegroundColor Cyan
    
    Write-Host "`n💡 Query útil en Container Logs:" -ForegroundColor White
    Write-Host @"
ContainerLog
| where PodName contains "httpbin"
| where TimeGenerated > ago(1h)
| project TimeGenerated, LogEntry, PodName
| order by TimeGenerated desc
"@ -ForegroundColor Green
    
    Write-Host "`n🐳 Ver desde kubectl:" -ForegroundColor White
    Write-Host "   kubectl logs -l app=httpbin --tail=50 -f" -ForegroundColor Green
}

# Flujo de demostración
Write-Host "`n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Yellow
Write-Host "5️⃣  FLUJO DE DEMOSTRACIÓN SUGERIDO" -ForegroundColor Yellow
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Yellow

Write-Host "`n🎬 PASO 1: Preparar el Portal" -ForegroundColor Cyan
Write-Host "   1. Abrir AppGW → Métricas (seleccionar 'Total Requests')" -ForegroundColor White
Write-Host "   2. Abrir APIM → Analytics (en otra pestaña)" -ForegroundColor White
Write-Host "   3. Abrir Function → Live Metrics (en otra pestaña)" -ForegroundColor White
Write-Host ""

Write-Host "🎬 PASO 2: Demostrar rechazo SIN subscription key" -ForegroundColor Cyan
Write-Host "   1. Ejecutar request sin key:" -ForegroundColor White
$appgwIp = (az network public-ip show -g $ResourceGroupName -n 'apidemo-dev-appgw-pip' --query 'ipAddress' -o tsv 2>$null)
if ($appgwIp) {
    Write-Host "      curl `"http://$appgwIp/apidemo-dev-func-math-263/api/add?a=5&b=3`"" -ForegroundColor Green
}
Write-Host "   2. Mostrar en APIM Analytics: 401 Unauthorized" -ForegroundColor White
Write-Host "   3. Explicar: APIM valida subscription key antes de llegar al backend" -ForegroundColor White
Write-Host ""

Write-Host "🎬 PASO 3: Demostrar acceso CON subscription key" -ForegroundColor Cyan
Write-Host "   1. Ejecutar request con key:" -ForegroundColor White
if ($appgwIp) {
    Write-Host "      curl `"http://$appgwIp/apidemo-dev-func-math-263/api/add?a=5&b=3&subscription-key=YOUR_KEY`"" -ForegroundColor Green
}
Write-Host "   2. Ver en tiempo real:" -ForegroundColor White
Write-Host "      • AppGW Metrics: Request counter incrementa" -ForegroundColor Gray
Write-Host "      • APIM Analytics: Request exitoso (200 OK)" -ForegroundColor Gray
Write-Host "      • Function Live Metrics: Request procesado, resultado calculado" -ForegroundColor Gray
Write-Host ""

Write-Host "🎬 PASO 4: Demostrar AKS backend" -ForegroundColor Cyan
Write-Host "   1. Ejecutar request a AKS:" -ForegroundColor White
if ($appgwIp) {
    Write-Host "      curl `"http://$appgwIp/aks/get?subscription-key=YOUR_KEY`"" -ForegroundColor Green
}
Write-Host "   2. Ver logs de kubectl:" -ForegroundColor White
Write-Host "      kubectl logs -l app=httpbin --tail=20" -ForegroundColor Green
Write-Host ""

Write-Host "🎬 PASO 5: Demostrar WAF Protection" -ForegroundColor Cyan
Write-Host "   1. Ir a AppGW → WAF Policy → Logs" -ForegroundColor White
Write-Host "   2. Mostrar eventos bloqueados o detectados" -ForegroundColor White
Write-Host "   3. Explicar: WAF v2 con OWASP 3.2 + Bot Manager" -ForegroundColor White
Write-Host ""

# Queries útiles
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Yellow
Write-Host "6️⃣  QUERIES ÚTILES PARA LOG ANALYTICS" -ForegroundColor Yellow
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Yellow

Write-Host "`n📊 Ver flujo completo de un request:" -ForegroundColor White
Write-Host @"
// En Log Analytics Workspace
union 
    (AzureDiagnostics | where ResourceType == "APPLICATIONGATEWAYS"),
    (ApiManagementGatewayLogs),
    (requests | where cloud_RoleName contains "func")
| where TimeGenerated > ago(5m)
| project TimeGenerated, ResourceType, url_s, httpStatus_s, resultCode, name
| order by TimeGenerated desc
"@ -ForegroundColor Green

Write-Host "`n📈 Contar requests por código de estado (última hora):" -ForegroundColor White
Write-Host @"
ApiManagementGatewayLogs
| where TimeGenerated > ago(1h)
| summarize Count=count() by ResponseCode
| order by Count desc
"@ -ForegroundColor Green

Write-Host "`n🔐 Ver requests rechazados por falta de subscription key:" -ForegroundColor White
Write-Host @"
ApiManagementGatewayLogs
| where ResponseCode == 401
| where TimeGenerated > ago(1h)
| project TimeGenerated, Method, Url, ClientIP, ResponseCode
| order by TimeGenerated desc
"@ -ForegroundColor Green

# Test script
Write-Host "`n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Yellow
Write-Host "7️⃣  SCRIPT DE PRUEBA AUTOMATIZADO" -ForegroundColor Yellow
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Yellow

Write-Host "`nPara generar tráfico durante la demo:" -ForegroundColor White
Write-Host "   .\test-all-backends.ps1 -ResourceGroupName '$ResourceGroupName' -SubscriptionKey 'YOUR_KEY'" -ForegroundColor Green

Write-Host "`nPara ver el resultado de las pruebas:" -ForegroundColor White
Write-Host "   cat .\test-results.log" -ForegroundColor Green

# Arquitectura
Write-Host "`n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Yellow
Write-Host "8️⃣  DIAGRAMA DE FLUJO" -ForegroundColor Yellow
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Yellow

Write-Host ""
Write-Host "   Internet" -ForegroundColor White
Write-Host "      │" -ForegroundColor DarkGray
Write-Host "      ▼" -ForegroundColor DarkGray
Write-Host "   ┌─────────────────────┐" -ForegroundColor Cyan
Write-Host "   │  Application GW     │  ◄── WAF v2 (OWASP 3.2)" -ForegroundColor Cyan
Write-Host "   │  $appgwIp           │" -ForegroundColor Cyan
Write-Host "   └─────────────────────┘" -ForegroundColor Cyan
Write-Host "      │" -ForegroundColor DarkGray
Write-Host "      ▼  (Path routing)" -ForegroundColor DarkGray
Write-Host "   ┌─────────────────────┐" -ForegroundColor Magenta
Write-Host "   │  API Management     │  ◄── Subscription Key validation" -ForegroundColor Magenta
Write-Host "   │  Internal VNet      │      Rate limiting, Policies" -ForegroundColor Magenta
Write-Host "   └─────────────────────┘" -ForegroundColor Magenta
Write-Host "      │" -ForegroundColor DarkGray
Write-Host "      ├─────────────┬──────────────┐" -ForegroundColor DarkGray
Write-Host "      ▼             ▼              ▼" -ForegroundColor DarkGray
Write-Host "   ┌──────┐     ┌──────┐      ┌──────┐" -ForegroundColor Green
Write-Host "   │ Func │     │ AKS  │      │ Mock │" -ForegroundColor Green
Write-Host "   │ Math │     │httpbin     │ APIs │" -ForegroundColor Green
Write-Host "   └──────┘     └──────┘      └──────┘" -ForegroundColor Green
Write-Host ""

# Resumen
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Yellow
Write-Host "💡 PUNTOS CLAVE PARA LA DEMO" -ForegroundColor Yellow
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Yellow

Write-Host ""
Write-Host "✅ Seguridad en capas:" -ForegroundColor Green
Write-Host "   • WAF en AppGW: Protección contra ataques OWASP Top 10" -ForegroundColor White
Write-Host "   • APIM: Validación de subscription keys y rate limiting" -ForegroundColor White
Write-Host "   • VNet: Aislamiento de red, APIM no expuesto públicamente" -ForegroundColor White

Write-Host ""
Write-Host "✅ Observabilidad completa:" -ForegroundColor Green
Write-Host "   • Métricas en tiempo real en cada capa" -ForegroundColor White
Write-Host "   • Logs centralizados en Log Analytics" -ForegroundColor White
Write-Host "   • Application Insights para deep dive en backends" -ForegroundColor White

Write-Host ""
Write-Host "✅ Escalabilidad:" -ForegroundColor Green
Write-Host "   • AppGW: Autoscaling" -ForegroundColor White
Write-Host "   • APIM: Políticas de rate limiting" -ForegroundColor White
Write-Host "   • Function: Consumption/Premium plan" -ForegroundColor White
Write-Host "   • AKS: Horizontal Pod Autoscaling" -ForegroundColor White

Write-Host ""
Write-Host "╔════════════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║  ✅ Guía de demostración lista! Buena suerte con la presentación  ║" -ForegroundColor Cyan
Write-Host "╚════════════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
Write-Host ""
