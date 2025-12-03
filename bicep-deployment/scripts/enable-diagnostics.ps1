<#
.SYNOPSIS
    Habilita y configura diagnósticos para la demo

.DESCRIPTION
    Configura Log Analytics y Diagnostic Settings para:
    - Application Gateway
    - API Management
    - Azure Function (Application Insights)
    - AKS (Container Insights)

.PARAMETER ResourceGroupName
    Nombre del resource group

.EXAMPLE
    .\enable-diagnostics.ps1 -ResourceGroupName 'rg-apim-demo'
#>

param(
    [Parameter(Mandatory=$true)]
    [string]$ResourceGroupName
)

$ErrorActionPreference = "Continue"

Write-Host "╔════════════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║           🔧 CONFIGURACIÓN DE DIAGNÓSTICOS Y MONITOREO            ║" -ForegroundColor Cyan
Write-Host "╚════════════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
Write-Host ""

# Obtener o crear Log Analytics Workspace
Write-Host "📊 [1/5] Verificando Log Analytics Workspace..." -ForegroundColor Yellow

$workspace = az monitor log-analytics workspace list -g $ResourceGroupName --query '[0]' | ConvertFrom-Json

if (-not $workspace) {
    Write-Host "   ⚠️  No se encontró workspace, creando uno nuevo..." -ForegroundColor Yellow
    $workspaceName = "$ResourceGroupName-workspace"
    az monitor log-analytics workspace create `
        --resource-group $ResourceGroupName `
        --workspace-name $workspaceName `
        --location 'westus2' | Out-Null
    
    $workspace = az monitor log-analytics workspace show `
        -g $ResourceGroupName `
        -n $workspaceName | ConvertFrom-Json
    
    Write-Host "   ✅ Workspace creado: $workspaceName" -ForegroundColor Green
} else {
    Write-Host "   ✅ Workspace encontrado: $($workspace.name)" -ForegroundColor Green
}

$workspaceId = $workspace.id

# Application Gateway Diagnostics
Write-Host "`n🌐 [2/5] Configurando diagnósticos de Application Gateway..." -ForegroundColor Yellow

$appgw = az network application-gateway list -g $ResourceGroupName --query '[0]' | ConvertFrom-Json

if ($appgw) {
    $diagName = "appgw-diagnostics"
    
    # Verificar si ya existe
    $existing = az monitor diagnostic-settings list --resource $appgw.id --query "value[?name=='$diagName']" | ConvertFrom-Json
    
    if ($existing.Count -eq 0) {
        az monitor diagnostic-settings create `
            --name $diagName `
            --resource $appgw.id `
            --workspace $workspaceId `
            --logs '[
                {"category": "ApplicationGatewayAccessLog", "enabled": true},
                {"category": "ApplicationGatewayPerformanceLog", "enabled": true},
                {"category": "ApplicationGatewayFirewallLog", "enabled": true}
            ]' `
            --metrics '[{"category": "AllMetrics", "enabled": true}]' | Out-Null
        
        Write-Host "   ✅ Diagnósticos configurados para Application Gateway" -ForegroundColor Green
    } else {
        Write-Host "   ℹ️  Diagnósticos ya configurados" -ForegroundColor Gray
    }
}

# API Management Diagnostics
Write-Host "`n🔌 [3/5] Configurando diagnósticos de API Management..." -ForegroundColor Yellow

$apim = az apim list -g $ResourceGroupName --query '[0]' | ConvertFrom-Json

if ($apim) {
    $diagName = "apim-diagnostics"
    
    $existing = az monitor diagnostic-settings list --resource $apim.id --query "value[?name=='$diagName']" | ConvertFrom-Json
    
    if ($existing.Count -eq 0) {
        az monitor diagnostic-settings create `
            --name $diagName `
            --resource $apim.id `
            --workspace $workspaceId `
            --logs '[
                {"category": "GatewayLogs", "enabled": true},
                {"category": "WebSocketConnectionLogs", "enabled": true}
            ]' `
            --metrics '[{"category": "AllMetrics", "enabled": true}]' | Out-Null
        
        Write-Host "   ✅ Diagnósticos configurados para APIM" -ForegroundColor Green
    } else {
        Write-Host "   ℹ️  Diagnósticos ya configurados" -ForegroundColor Gray
    }
    
    # Habilitar Application Insights para APIM (si existe)
    $appInsights = az monitor app-insights component list -g $ResourceGroupName --query '[0]' | ConvertFrom-Json
    
    if ($appInsights) {
        Write-Host "   📊 Verificando Application Insights en APIM..." -ForegroundColor White
        
        $loggers = az apim logger list -g $ResourceGroupName --service-name $apim.name | ConvertFrom-Json
        $aiLogger = $loggers | Where-Object { $_.loggerType -eq "applicationInsights" }
        
        if (-not $aiLogger) {
            Write-Host "   ⚙️  Configurando Application Insights logger..." -ForegroundColor Yellow
            
            $instrumentationKey = $appInsights.instrumentationKey
            
            az apim logger create `
                --resource-group $ResourceGroupName `
                --service-name $apim.name `
                --logger-id 'apim-ai-logger' `
                --logger-type 'applicationInsights' `
                --description 'Application Insights for APIM' `
                --credentials "instrumentationKey=$instrumentationKey" | Out-Null
            
            Write-Host "   ✅ Application Insights logger configurado" -ForegroundColor Green
        } else {
            Write-Host "   ℹ️  Application Insights ya configurado" -ForegroundColor Gray
        }
    }
}

# Azure Function (Application Insights verificación)
Write-Host "`n⚡ [4/5] Verificando Application Insights de Azure Function..." -ForegroundColor Yellow

$function = az functionapp list -g $ResourceGroupName --query '[0]' | ConvertFrom-Json

if ($function) {
    $appInsightsKey = az functionapp config appsettings list `
        -g $ResourceGroupName `
        -n $function.name `
        --query "[?name=='APPINSIGHTS_INSTRUMENTATIONKEY'].value" -o tsv
    
    if ($appInsightsKey) {
        Write-Host "   ✅ Application Insights ya configurado" -ForegroundColor Green
    } else {
        Write-Host "   ⚠️  Application Insights no configurado" -ForegroundColor Yellow
    }
}

# AKS Container Insights
Write-Host "`n🐳 [5/5] Verificando Container Insights de AKS..." -ForegroundColor Yellow

$aks = az aks list -g $ResourceGroupName --query '[0]' | ConvertFrom-Json

if ($aks) {
    $addon = az aks show -g $ResourceGroupName -n $aks.name --query 'addonProfiles.omsagent.enabled' -o tsv
    
    if ($addon -eq "true") {
        Write-Host "   ✅ Container Insights ya habilitado" -ForegroundColor Green
    } else {
        Write-Host "   ⚙️  Habilitando Container Insights..." -ForegroundColor Yellow
        
        az aks enable-addons `
            --resource-group $ResourceGroupName `
            --name $aks.name `
            --addons monitoring `
            --workspace-resource-id $workspaceId | Out-Null
        
        Write-Host "   ✅ Container Insights habilitado" -ForegroundColor Green
        Write-Host "   ℹ️  Nota: Los datos pueden tardar 5-10 minutos en aparecer" -ForegroundColor Gray
    }
}

# Resumen
Write-Host "`n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Green
Write-Host "✅ CONFIGURACIÓN COMPLETADA" -ForegroundColor Green
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Green

Write-Host "`n📊 Log Analytics Workspace:" -ForegroundColor White
Write-Host "   Nombre: $($workspace.name)" -ForegroundColor Cyan
Write-Host "   ID: $workspaceId" -ForegroundColor Gray

Write-Host "`n🔗 Acceso rápido a Log Analytics:" -ForegroundColor White
Write-Host "   https://portal.azure.com/#blade/Microsoft_Azure_Monitoring_Logs/LogsBlade/resourceId/$([uri]::EscapeDataString($workspaceId))" -ForegroundColor Cyan

Write-Host "`n💡 Próximos pasos:" -ForegroundColor Yellow
Write-Host "   1. Ejecutar: .\test-all-backends.ps1 -ResourceGroupName '$ResourceGroupName' -SubscriptionKey 'YOUR_KEY'" -ForegroundColor White
Write-Host "   2. Esperar 5-10 minutos para que aparezcan los logs" -ForegroundColor White
Write-Host "   3. Ejecutar: .\show-demo-flow.ps1 -ResourceGroupName '$ResourceGroupName'" -ForegroundColor White
Write-Host "   4. Abrir las URLs del portal y ejecutar las queries" -ForegroundColor White

Write-Host ""
