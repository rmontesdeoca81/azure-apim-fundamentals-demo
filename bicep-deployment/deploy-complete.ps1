# =============================================================================
# SCRIPT DE DEPLOYMENT COMPLETO
# Despliega la arquitectura completa de Azure APIM con WAF
# =============================================================================

param(
    [Parameter(Mandatory=$true)]
    [string]$ResourceGroupName,
    
    [Parameter(Mandatory=$false)]
    [string]$Location = 'westus2',
    
    [Parameter(Mandatory=$false)]
    [string]$ParametersFile = '.\main.parameters.json',
    
    [Parameter(Mandatory=$false)]
    [switch]$SkipFunctionDeploy,
    
    [Parameter(Mandatory=$false)]
    [switch]$ValidateOnly,
    
    [Parameter(Mandatory=$false)]
    [switch]$WhatIf
)

# =============================================================================
# CONFIGURACIÓN
# =============================================================================

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$bicepFile = Join-Path $PSScriptRoot '..\main.bicep'
$functionsPath = Join-Path $PSScriptRoot '..\..\functions'

Write-Host "🚀 Azure APIM Demo - Deployment Script" -ForegroundColor Cyan
Write-Host "=" * 80 -ForegroundColor Cyan
Write-Host ""

# =============================================================================
# VALIDAR PREREQUISITOS
# =============================================================================

Write-Host "📋 [1/8] Validando prerequisitos..." -ForegroundColor Yellow

# Validar Azure CLI
if (-not (Get-Command az -ErrorAction SilentlyContinue)) {
    Write-Host "❌ Azure CLI no está instalado" -ForegroundColor Red
    Write-Host "   Instalar desde: https://aka.ms/azure-cli" -ForegroundColor Yellow
    exit 1
}

# Validar login
$account = az account show 2>$null | ConvertFrom-Json
if (-not $account) {
    Write-Host "❌ No estás autenticado en Azure" -ForegroundColor Red
    Write-Host "   Ejecuta: az login" -ForegroundColor Yellow
    exit 1
}

Write-Host "✅ Azure CLI: $((az version | ConvertFrom-Json).'azure-cli')" -ForegroundColor Green
Write-Host "✅ Subscription: $($account.name)" -ForegroundColor Green
Write-Host "✅ Account: $($account.user.name)" -ForegroundColor Green
Write-Host ""

# =============================================================================
# CREAR RESOURCE GROUP
# =============================================================================

Write-Host "📦 [2/8] Verificando Resource Group..." -ForegroundColor Yellow

$rgExists = az group exists --name $ResourceGroupName
if ($rgExists -eq 'false') {
    Write-Host "   Creando Resource Group '$ResourceGroupName' en '$Location'..." -ForegroundColor Cyan
    az group create --name $ResourceGroupName --location $Location --output none
    Write-Host "✅ Resource Group creado" -ForegroundColor Green
} else {
    Write-Host "✅ Resource Group ya existe" -ForegroundColor Green
}
Write-Host ""

# =============================================================================
# VALIDAR BICEP TEMPLATE
# =============================================================================

Write-Host "🔍 [3/8] Validando Bicep template..." -ForegroundColor Yellow

if ($ValidateOnly -or $WhatIf) {
    az deployment group validate `
        --resource-group $ResourceGroupName `
        --template-file $bicepFile `
        --parameters $ParametersFile `
        --output table
    
    if ($LASTEXITCODE -ne 0) {
        Write-Host "❌ Validación falló" -ForegroundColor Red
        exit 1
    }
    Write-Host "✅ Template válido" -ForegroundColor Green
    
    if ($ValidateOnly) {
        Write-Host ""
        Write-Host "🎯 Validación completada (solo validación)" -ForegroundColor Green
        exit 0
    }
}

if ($WhatIf) {
    Write-Host ""
    Write-Host "🔮 [4/8] Ejecutando What-If analysis..." -ForegroundColor Yellow
    az deployment group what-if `
        --resource-group $ResourceGroupName `
        --template-file $bicepFile `
        --parameters $ParametersFile
    
    Write-Host ""
    $continue = Read-Host "¿Continuar con el deployment? (Y/N)"
    if ($continue -ne 'Y' -and $continue -ne 'y') {
        Write-Host "❌ Deployment cancelado por el usuario" -ForegroundColor Yellow
        exit 0
    }
}

Write-Host "✅ Template validado" -ForegroundColor Green
Write-Host ""

# =============================================================================
# DESPLEGAR INFRAESTRUCTURA
# =============================================================================

Write-Host "🏗️  [4/8] Desplegando infraestructura..." -ForegroundColor Yellow
Write-Host "   Esto puede tomar 15-30 minutos..." -ForegroundColor Cyan
Write-Host "   - APIM: ~15 minutos" -ForegroundColor Cyan
Write-Host "   - Application Gateway: ~5 minutos" -ForegroundColor Cyan
Write-Host "   - AKS: ~10 minutos" -ForegroundColor Cyan
Write-Host ""

$deploymentName = "main-deployment-$(Get-Date -Format 'yyyyMMdd-HHmmss')"

az deployment group create `
    --name $deploymentName `
    --resource-group $ResourceGroupName `
    --template-file $bicepFile `
    --parameters $ParametersFile `
    --output table

if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ Deployment falló" -ForegroundColor Red
    exit 1
}

Write-Host "✅ Infraestructura desplegada" -ForegroundColor Green
Write-Host ""

# =============================================================================
# OBTENER OUTPUTS
# =============================================================================

Write-Host "📊 [5/8] Obteniendo información del deployment..." -ForegroundColor Yellow

$deployment = az deployment group show `
    --name $deploymentName `
    --resource-group $ResourceGroupName `
    --query 'properties.outputs' | ConvertFrom-Json

$appGatewayIP = $deployment.appGatewayPublicIP.value
$appGatewayFQDN = $deployment.appGatewayFQDN.value
$functionAppName = $deployment.functionAppName.value
$apimName = $deployment.apimName.value
$subscriptionKey = $deployment.apimSubscriptionKey.value

Write-Host "✅ Información obtenida" -ForegroundColor Green
Write-Host "   - AppGW IP: $appGatewayIP" -ForegroundColor Cyan
Write-Host "   - AppGW FQDN: $appGatewayFQDN" -ForegroundColor Cyan
Write-Host "   - Function App: $functionAppName" -ForegroundColor Cyan
Write-Host "   - APIM: $apimName" -ForegroundColor Cyan
Write-Host ""

# =============================================================================
# DESPLEGAR FUNCTION APP
# =============================================================================

if (-not $SkipFunctionDeploy) {
    Write-Host "📦 [6/8] Desplegando Azure Function (Math API)..." -ForegroundColor Yellow
    
    Push-Location $functionsPath
    
    try {
        # Verificar que existen los archivos de la función
        if (-not (Test-Path 'MathFunctions/__init__.py')) {
            Write-Host "❌ No se encontró el código de la función" -ForegroundColor Red
            exit 1
        }
        
        # Deploy usando Azure Functions Core Tools
        Write-Host "   Empaquetando función..." -ForegroundColor Cyan
        func azure functionapp publish $functionAppName --python --build remote
        
        if ($LASTEXITCODE -eq 0) {
            Write-Host "✅ Function App desplegada" -ForegroundColor Green
        } else {
            Write-Host "⚠️  Function App deployment falló, intenta manualmente:" -ForegroundColor Yellow
            Write-Host "   cd $functionsPath" -ForegroundColor Cyan
            Write-Host "   func azure functionapp publish $functionAppName --python --build remote" -ForegroundColor Cyan
        }
    }
    finally {
        Pop-Location
    }
} else {
    Write-Host "⏭️  [6/8] Saltando deployment de Function App" -ForegroundColor Yellow
}
Write-Host ""

# =============================================================================
# CONFIGURAR APIM CON FUNCTION KEY
# =============================================================================

Write-Host "🔑 [7/8] Configurando APIM con Function Key..." -ForegroundColor Yellow

# Obtener Function Key
$functionKey = az functionapp keys list `
    --name $functionAppName `
    --resource-group $ResourceGroupName `
    --query 'functionKeys.default' `
    --output tsv

if ($functionKey) {
    # Actualizar Named Value en APIM
    az apim nv update `
        --service-name $apimName `
        --resource-group $ResourceGroupName `
        --named-value-id 'math-function-key' `
        --value $functionKey `
        --secret true `
        --output none
    
    Write-Host "✅ Function Key configurada en APIM" -ForegroundColor Green
} else {
    Write-Host "⚠️  No se pudo obtener Function Key, configúrala manualmente" -ForegroundColor Yellow
}
Write-Host ""

# =============================================================================
# VALIDAR DEPLOYMENT
# =============================================================================

Write-Host "🧪 [8/8] Validando deployment..." -ForegroundColor Yellow

# Test 1: Application Gateway responde
Write-Host "   Test 1: Application Gateway..." -ForegroundColor Cyan
try {
    $response = Invoke-WebRequest -Uri "http://$appGatewayFQDN/echo/hello?subscription-key=$subscriptionKey" -Method GET -UseBasicParsing
    if ($response.StatusCode -eq 200) {
        Write-Host "   ✅ Application Gateway OK" -ForegroundColor Green
    }
} catch {
    Write-Host "   ⚠️  Application Gateway no responde (puede tardar unos minutos)" -ForegroundColor Yellow
}

# Test 2: Math Function a través de AppGW
Write-Host "   Test 2: Math Function..." -ForegroundColor Cyan
try {
    $response = Invoke-WebRequest -Uri "http://$appGatewayFQDN/math/add?a=5&b=3&subscription-key=$subscriptionKey" -Method GET -UseBasicParsing
    if ($response.StatusCode -eq 200) {
        $result = ($response.Content | ConvertFrom-Json).result
        Write-Host "   ✅ Math Function OK (5+3=$result)" -ForegroundColor Green
    }
} catch {
    Write-Host "   ⚠️  Math Function no responde (puede necesitar warm-up)" -ForegroundColor Yellow
}

Write-Host ""

# =============================================================================
# RESUMEN
# =============================================================================

Write-Host "=" * 80 -ForegroundColor Cyan
Write-Host "🎉 DEPLOYMENT COMPLETADO" -ForegroundColor Green
Write-Host "=" * 80 -ForegroundColor Cyan
Write-Host ""
Write-Host "📋 Información de Acceso:" -ForegroundColor Cyan
Write-Host "   Resource Group:   $ResourceGroupName" -ForegroundColor White
Write-Host "   Location:         $Location" -ForegroundColor White
Write-Host "   AppGW Public IP:  $appGatewayIP" -ForegroundColor White
Write-Host "   AppGW FQDN:       $appGatewayFQDN" -ForegroundColor White
Write-Host "   APIM Name:        $apimName" -ForegroundColor White
Write-Host "   Function App:     $functionAppName" -ForegroundColor White
Write-Host ""
Write-Host "🔑 Subscription Key:" -ForegroundColor Cyan
Write-Host "   $subscriptionKey" -ForegroundColor Yellow
Write-Host ""
Write-Host "🧪 Comandos de Prueba:" -ForegroundColor Cyan
Write-Host "   # Test Math API (GET)" -ForegroundColor Gray
Write-Host "   curl `"http://$appGatewayFQDN/math/add?a=7&b=3&subscription-key=$subscriptionKey`"" -ForegroundColor White
Write-Host ""
Write-Host "   # Test Math API (POST)" -ForegroundColor Gray
Write-Host "   curl -X POST `"http://$appGatewayFQDN/math/add?subscription-key=$subscriptionKey`" -H `"Content-Type: application/json`" -d '{`"a`": 10, `"b`": 5}'" -ForegroundColor White
Write-Host ""
Write-Host "   # Test AKS httpbin" -ForegroundColor Gray
Write-Host "   curl `"http://$appGatewayFQDN/aks/get?subscription-key=$subscriptionKey`"" -ForegroundColor White
Write-Host ""
Write-Host "   # Test Echo API" -ForegroundColor Gray
Write-Host "   curl `"http://$appGatewayFQDN/echo/hello?subscription-key=$subscriptionKey`"" -ForegroundColor White
Write-Host ""
Write-Host "   # Test sin subscription key (debe retornar 401)" -ForegroundColor Gray
Write-Host "   curl `"http://$appGatewayFQDN/math/add?a=5&b=3`"" -ForegroundColor White
Write-Host ""
Write-Host "📊 Para ejecutar test suite completa:" -ForegroundColor Cyan
Write-Host "   cd bicep-deployment\scripts" -ForegroundColor White
Write-Host "   .\test-all-backends.ps1 -ResourceGroupName '$ResourceGroupName' -SubscriptionKey '$subscriptionKey'" -ForegroundColor White
Write-Host ""
Write-Host "📚 Para ver guía de demostración:" -ForegroundColor Cyan
Write-Host "   .\show-demo-flow.ps1 -ResourceGroupName '$ResourceGroupName'" -ForegroundColor White
Write-Host ""
Write-Host "🗑️  Para eliminar todos los recursos:" -ForegroundColor Cyan
Write-Host "   az group delete --name $ResourceGroupName --yes --no-wait" -ForegroundColor White
Write-Host ""
Write-Host "=" * 80 -ForegroundColor Cyan
