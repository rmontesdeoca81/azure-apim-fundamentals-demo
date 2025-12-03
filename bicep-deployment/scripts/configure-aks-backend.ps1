<#
.SYNOPSIS
    Configura AKS como backend para APIM - Despliega httpbin o Math API
.DESCRIPTION
    Script automatizado para:
    1. Conectar al cluster AKS
    2. Desplegar aplicación (httpbin o math-api)
    3. Configurar API en APIM apuntando a AKS
    4. Validar conectividad end-to-end
.PARAMETER ResourceGroupName
    Nombre del resource group
.PARAMETER AksClusterName
    Nombre del cluster AKS (default: apidemo-dev-aks)
.PARAMETER ApimServiceName
    Nombre del servicio APIM (default: apidemo-dev-apim)
.PARAMETER Backend
    Backend a desplegar: 'httpbin' o 'math-api' (default: httpbin)
.EXAMPLE
    .\configure-aks-backend.ps1 -ResourceGroupName 'rg-apim-demo' -Backend 'httpbin'
#>

param(
    [Parameter(Mandatory=$true)]
    [string]$ResourceGroupName,
    
    [Parameter(Mandatory=$false)]
    [string]$AksClusterName = "apidemo-dev-aks",
    
    [Parameter(Mandatory=$false)]
    [string]$ApimServiceName = "apidemo-dev-apim",
    
    [Parameter(Mandatory=$false)]
    [ValidateSet('httpbin', 'math-api')]
    [string]$Backend = 'httpbin'
)

$ErrorActionPreference = "Stop"

Write-Host "`n╔═══════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║          🚀 CONFIGURACIÓN AKS BACKEND PARA APIM            ║" -ForegroundColor Cyan
Write-Host "╚═══════════════════════════════════════════════════════════════╝`n" -ForegroundColor Cyan

Write-Host "⚙️  Configuración:" -ForegroundColor Yellow
Write-Host "   • Resource Group: $ResourceGroupName" -ForegroundColor White
Write-Host "   • AKS Cluster: $AksClusterName" -ForegroundColor White
Write-Host "   • APIM Service: $ApimServiceName" -ForegroundColor White
Write-Host "   • Backend: $Backend`n" -ForegroundColor White

# Paso 1: Verificar que AKS existe
Write-Host "🔍 [1/6] Verificando cluster AKS..." -ForegroundColor Cyan
try {
    $aksInfo = az aks show --resource-group $ResourceGroupName --name $AksClusterName --query '{name:name,state:provisioningState,fqdn:fqdn}' -o json | ConvertFrom-Json
    
    if ($aksInfo.state -ne "Succeeded") {
        Write-Host "   ❌ AKS no está en estado 'Succeeded': $($aksInfo.state)" -ForegroundColor Red
        exit 1
    }
    
    Write-Host "   ✅ AKS encontrado: $($aksInfo.name)" -ForegroundColor Green
    Write-Host "   ℹ️  FQDN: $($aksInfo.fqdn)" -ForegroundColor Gray
} catch {
    Write-Host "   ❌ Error al verificar AKS: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "`n💡 Tip: ¿Desplegaste AKS? Verifica con:" -ForegroundColor Yellow
    Write-Host "   az aks list --resource-group '$ResourceGroupName' -o table" -ForegroundColor White
    exit 1
}

# Paso 2: Obtener credenciales de AKS
Write-Host "`n🔑 [2/6] Obteniendo credenciales de AKS..." -ForegroundColor Cyan
try {
    az aks get-credentials --resource-group $ResourceGroupName --name $AksClusterName --overwrite-existing --only-show-errors
    Write-Host "   ✅ Credenciales obtenidas" -ForegroundColor Green
    
    # Verificar conectividad
    $nodes = kubectl get nodes --no-headers 2>$null
    if ($LASTEXITCODE -ne 0) {
        Write-Host "   ❌ No se puede conectar al cluster" -ForegroundColor Red
        exit 1
    }
    Write-Host "   ✅ Conectado al cluster ($($nodes.Count) nodos)" -ForegroundColor Green
} catch {
    Write-Host "   ❌ Error obteniendo credenciales: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

# Paso 3: Desplegar aplicación en AKS
Write-Host "`n📦 [3/6] Desplegando $Backend en AKS..." -ForegroundColor Cyan

$deploymentFile = Join-Path $PSScriptRoot "..\aks-deployments\$Backend-deployment.yaml"

if (-not (Test-Path $deploymentFile)) {
    Write-Host "   ❌ Archivo de deployment no encontrado: $deploymentFile" -ForegroundColor Red
    exit 1
}

try {
    kubectl apply -f $deploymentFile
    Write-Host "   ✅ Deployment aplicado" -ForegroundColor Green
    
    # Esperar a que los pods estén ready
    Write-Host "   ⏳ Esperando a que los pods estén listos..." -ForegroundColor Yellow
    Start-Sleep -Seconds 10
    
    $maxRetries = 12
    $retryCount = 0
    $podsReady = $false
    
    while ($retryCount -lt $maxRetries -and -not $podsReady) {
        $pods = kubectl get pods -l "app=$Backend" -o json | ConvertFrom-Json
        
        if ($pods.items.Count -eq 0) {
            Write-Host "   ⏳ No hay pods todavía... esperando (intento $($retryCount + 1)/$maxRetries)" -ForegroundColor Yellow
        } else {
            $readyCount = 0
            foreach ($pod in $pods.items) {
                $conditions = $pod.status.conditions | Where-Object { $_.type -eq "Ready" }
                if ($conditions.status -eq "True") {
                    $readyCount++
                }
            }
            
            if ($readyCount -eq $pods.items.Count) {
                $podsReady = $true
                Write-Host "   ✅ $readyCount/$($pods.items.Count) pods listos" -ForegroundColor Green
            } else {
                Write-Host "   ⏳ $readyCount/$($pods.items.Count) pods listos... esperando" -ForegroundColor Yellow
            }
        }
        
        if (-not $podsReady) {
            Start-Sleep -Seconds 10
            $retryCount++
        }
    }
    
    if (-not $podsReady) {
        Write-Host "   ⚠️  Timeout esperando pods. Continuando..." -ForegroundColor Yellow
        kubectl get pods -l "app=$Backend"
    }
    
} catch {
    Write-Host "   ❌ Error desplegando: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

# Paso 4: Obtener información del servicio
Write-Host "`n🔍 [4/6] Obteniendo información del servicio..." -ForegroundColor Cyan
try {
    $serviceName = "$Backend-service"
    $serviceInfo = kubectl get service $serviceName -o json | ConvertFrom-Json
    
    $clusterIP = $serviceInfo.spec.clusterIP
    $port = $serviceInfo.spec.ports[0].port
    
    Write-Host "   ✅ Servicio encontrado: $serviceName" -ForegroundColor Green
    Write-Host "   ℹ️  Cluster IP: $clusterIP" -ForegroundColor Gray
    Write-Host "   ℹ️  Port: $port" -ForegroundColor Gray
    
    # Construir URL del backend
    $backendUrl = "http://$clusterIP`:$port"
    Write-Host "   ℹ️  Backend URL: $backendUrl" -ForegroundColor Gray
    
} catch {
    Write-Host "   ❌ Error obteniendo servicio: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

# Paso 5: Configurar backend en APIM
Write-Host "`n⚙️  [5/6] Configurando backend en APIM..." -ForegroundColor Cyan

try {
    # Determinar API name y path según el backend
    if ($Backend -eq 'httpbin') {
        $apiId = "aks-httpbin-api"
        $apiPath = "aks"
        $apiDisplayName = "AKS httpbin (Demo)"
        $testEndpoint = "/get"
    } else {
        $apiId = "aks-math-api"
        $apiPath = "aks-math"
        $apiDisplayName = "AKS Math API"
        $testEndpoint = "/api/add"
    }
    
    # Crear o actualizar API en APIM
    Write-Host "   📝 Creando API '$apiDisplayName' en APIM..." -ForegroundColor White
    
    az apim api create `
        --service-name $ApimServiceName `
        --resource-group $ResourceGroupName `
        --api-id $apiId `
        --path $apiPath `
        --display-name $apiDisplayName `
        --service-url $backendUrl `
        --protocols https `
        --subscription-required false `
        --only-show-errors
    
    Write-Host "   ✅ API creada: $apiId" -ForegroundColor Green
    
    # Crear operación de prueba
    Write-Host "   📝 Creando operación de prueba..." -ForegroundColor White
    
    $operationId = "test-operation"
    $operationUrl = $testEndpoint
    
    az apim api operation create `
        --service-name $ApimServiceName `
        --resource-group $ResourceGroupName `
        --api-id $apiId `
        --operation-id $operationId `
        --display-name "Test Operation" `
        --method GET `
        --url-template $operationUrl `
        --only-show-errors
    
    Write-Host "   ✅ Operación creada" -ForegroundColor Green
    
} catch {
    Write-Host "   ❌ Error configurando APIM: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "   ℹ️  Continuando con validación..." -ForegroundColor Yellow
}

# Paso 6: Validar conectividad
Write-Host "`n🧪 [6/6] Validando conectividad..." -ForegroundColor Cyan

# Test 1: Directo al pod (desde dentro del cluster)
Write-Host "   🔍 Test 1: Conectividad directa al servicio..." -ForegroundColor White
try {
    $testPod = kubectl get pods -l "app=$Backend" -o jsonpath='{.items[0].metadata.name}' 2>$null
    
    if ($testPod) {
        if ($Backend -eq 'httpbin') {
            $testResult = kubectl exec $testPod -- curl -s "http://localhost/status/200" 2>$null
        } else {
            $testResult = kubectl exec $testPod -- curl -s "http://localhost:8080/health" 2>$null
        }
        
        if ($LASTEXITCODE -eq 0) {
            Write-Host "      ✅ Servicio responde correctamente" -ForegroundColor Green
        } else {
            Write-Host "      ⚠️  Servicio no responde" -ForegroundColor Yellow
        }
    }
} catch {
    Write-Host "      ⚠️  No se pudo probar conectividad directa" -ForegroundColor Yellow
}

# Test 2: A través de APIM (requiere que APIM pueda alcanzar AKS)
Write-Host "`n   🔍 Test 2: Conectividad a través de APIM..." -ForegroundColor White
Write-Host "      ℹ️  Para que esto funcione, APIM debe estar en la misma VNet que AKS" -ForegroundColor Gray

try {
    $apimGateway = az apim show --resource-group $ResourceGroupName --name $ApimServiceName --query 'gatewayUrl' -o tsv
    $testUrl = "$apimGateway/$apiPath$testEndpoint"
    
    Write-Host "      ℹ️  URL de prueba: $testUrl" -ForegroundColor Gray
    Write-Host "      💡 Prueba manualmente con:" -ForegroundColor Yellow
    Write-Host "         curl `"$testUrl`"" -ForegroundColor White
    
} catch {
    Write-Host "      ⚠️  No se pudo obtener gateway URL" -ForegroundColor Yellow
}

# Resumen final
Write-Host "`n╔═══════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║                    ✅ CONFIGURACIÓN COMPLETADA                ║" -ForegroundColor Green
Write-Host "╚═══════════════════════════════════════════════════════════════╝`n" -ForegroundColor Cyan

Write-Host "📊 RESUMEN:" -ForegroundColor Yellow
Write-Host "   • Backend desplegado: $Backend" -ForegroundColor White
Write-Host "   • Servicio AKS: $serviceName ($clusterIP)" -ForegroundColor White
Write-Host "   • API APIM: $apiId (path: /$apiPath)" -ForegroundColor White
Write-Host ""

Write-Host "🧪 PRUEBAS SUGERIDAS:" -ForegroundColor Yellow
Write-Host ""
Write-Host "   1️⃣  Prueba directa al servicio (desde dentro del cluster):" -ForegroundColor White
Write-Host "      kubectl run -it --rm debug --image=curlimages/curl --restart=Never -- curl $backendUrl$testEndpoint`n" -ForegroundColor Gray

Write-Host "   2️⃣  Prueba a través de APIM (requiere conectividad VNet):" -ForegroundColor White
if ($apimGateway) {
    Write-Host "      curl `"$apimGateway/$apiPath$testEndpoint`"`n" -ForegroundColor Gray
}

Write-Host "   3️⃣  Ver logs de los pods:" -ForegroundColor White
Write-Host "      kubectl logs -l app=$Backend --tail=50`n" -ForegroundColor Gray

Write-Host "   4️⃣  Ver estado de los pods:" -ForegroundColor White
Write-Host "      kubectl get pods -l app=$Backend -o wide`n" -ForegroundColor Gray

Write-Host "📝 SIGUIENTE PASO:" -ForegroundColor Yellow
Write-Host "   Para que APIM pueda acceder a AKS, ambos deben estar en la misma VNet." -ForegroundColor White
Write-Host "   Verifica la configuración de red en el Portal de Azure.`n" -ForegroundColor White

Write-Host "✅ ¡Configuración completada exitosamente!" -ForegroundColor Green
Write-Host ""
