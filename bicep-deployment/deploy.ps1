# ============================================================================
# Script de Despliegue Automatizado - Azure API Protection Architecture
# ============================================================================

<#
.SYNOPSIS
    Despliega la arquitectura completa de protección de APIs en Azure

.DESCRIPTION
    Este script automatiza el despliegue de la arquitectura de referencia de Microsoft
    para protección de APIs usando Application Gateway y API Management.

.PARAMETER ResourceGroupName
    Nombre del Resource Group a crear

.PARAMETER Location
    Región de Azure para el despliegue

.PARAMETER ProjectName
    Nombre del proyecto (usado como prefijo)

.PARAMETER SkipLogin
    Omitir el inicio de sesión en Azure

.EXAMPLE
    .\deploy.ps1 -ResourceGroupName "rg-apim-demo" -Location "westus2" -ProjectName "apidemo"
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory=$false)]
    [string]$ResourceGroupName = "rg-apim-demo",
    
    [Parameter(Mandatory=$false)]
    [string]$Location = "westus2",
    
    [Parameter(Mandatory=$false)]
    [string]$ProjectName = "apidemo",
    
    [Parameter(Mandatory=$false)]
    [switch]$SkipLogin
)

# ============================================================================
# Funciones auxiliares
# ============================================================================

function Write-ColorOutput {
    param(
        [string]$Message,
        [string]$Color = "White"
    )
    Write-Host $Message -ForegroundColor $Color
}

function Write-Step {
    param([string]$Message)
    Write-Host "`n🔹 $Message" -ForegroundColor Cyan
}

function Write-Success {
    param([string]$Message)
    Write-Host "✅ $Message" -ForegroundColor Green
}

function Write-Error-Custom {
    param([string]$Message)
    Write-Host "❌ $Message" -ForegroundColor Red
}

function Write-Warning-Custom {
    param([string]$Message)
    Write-Host "⚠️  $Message" -ForegroundColor Yellow
}

# ============================================================================
# Banner
# ============================================================================

Clear-Host
Write-ColorOutput "═══════════════════════════════════════════════════════════════════" "Cyan"
Write-ColorOutput "     🚀 DESPLIEGUE DE ARQUITECTURA DE PROTECCIÓN DE APIs          " "Cyan"
Write-ColorOutput "═══════════════════════════════════════════════════════════════════" "Cyan"
Write-Host ""
Write-ColorOutput "Resource Group: " "White" -NoNewline
Write-ColorOutput "$ResourceGroupName" "Yellow"
Write-ColorOutput "Ubicación:      " "White" -NoNewline
Write-ColorOutput "$Location" "Yellow"
Write-ColorOutput "Proyecto:       " "White" -NoNewline
Write-ColorOutput "$ProjectName" "Yellow"
Write-Host ""

# ============================================================================
# Paso 1: Verificar Azure CLI y Login
# ============================================================================

Write-Step "Verificando Azure CLI..."

if (-not (Get-Command az -ErrorAction SilentlyContinue)) {
    Write-Error-Custom "Azure CLI no está instalado"
    Write-Host "Descárgalo desde: https://aka.ms/installazurecliwindows"
    exit 1
}

Write-Success "Azure CLI encontrado"

# Login
if (-not $SkipLogin) {
    Write-Step "Verificando autenticación en Azure..."
    
    $account = az account show 2>$null
    if (-not $account) {
        Write-Warning-Custom "No estás autenticado en Azure"
        Write-Host "Iniciando proceso de login..."
        az login
        
        if ($LASTEXITCODE -ne 0) {
            Write-Error-Custom "Error al autenticar en Azure"
            exit 1
        }
    }
    
    $subscription = az account show --query "name" -o tsv
    Write-Success "Autenticado en Azure"
    Write-Host "   📋 Subscription: $subscription" -ForegroundColor Gray
}

# ============================================================================
# Paso 2: Crear Resource Group
# ============================================================================

Write-Step "Creando Resource Group..."

$rgExists = az group exists --name $ResourceGroupName
if ($rgExists -eq "true") {
    Write-Warning-Custom "Resource Group '$ResourceGroupName' ya existe"
    $overwrite = Read-Host "¿Deseas continuar? (S/N)"
    if ($overwrite -ne 'S' -and $overwrite -ne 's') {
        Write-Warning-Custom "Despliegue cancelado"
        exit 0
    }
} else {
    az group create --name $ResourceGroupName --location $Location --output none
    
    if ($LASTEXITCODE -eq 0) {
        Write-Success "Resource Group creado: $ResourceGroupName"
    } else {
        Write-Error-Custom "Error al crear Resource Group"
        exit 1
    }
}

# ============================================================================
# Paso 3: Validar Template de Bicep
# ============================================================================

Write-Step "Validando template de Bicep..."

$validation = az deployment group validate `
    --resource-group $ResourceGroupName `
    --template-file "main.bicep" `
    --parameters "main.bicepparam" `
    2>&1

if ($LASTEXITCODE -eq 0) {
    Write-Success "Template validado correctamente"
} else {
    Write-Error-Custom "Error en la validación del template"
    Write-Host $validation
    exit 1
}

# ============================================================================
# Paso 4: Desplegar Infraestructura
# ============================================================================

Write-Step "Iniciando despliegue de infraestructura..."
Write-Host ""
Write-ColorOutput "⏱️  ESTIMACIÓN DE TIEMPO:" "Yellow"
Write-Host "   • VNet y NSGs: ~5 minutos"
Write-Host "   • Application Gateway: ~15 minutos"
Write-Host "   • API Management: ~30-40 minutos"
Write-Host "   ────────────────────────────────"
Write-Host "   TOTAL: ~45-60 minutos"
Write-Host ""
Write-ColorOutput "💰 COSTO ESTIMADO (Fase 1):" "Yellow"
Write-Host "   • Application Gateway WAF_v2: ~$3.50/día"
Write-Host "   • API Management Developer: ~$1.67/día"
Write-Host "   • VNet + NSGs: ~$0.10/día"
Write-Host "   ────────────────────────────────"
Write-Host "   TOTAL: ~$5.27/día (~$158/mes)"
Write-Host ""

$continue = Read-Host "¿Continuar con el despliegue? (S/N)"
if ($continue -ne 'S' -and $continue -ne 's') {
    Write-Warning-Custom "Despliegue cancelado"
    exit 0
}

Write-Host ""
Write-ColorOutput "🚀 Iniciando despliegue... Por favor espera." "Green"
Write-Host "   Esto puede tardar entre 45-60 minutos."
Write-Host "   Puedes monitorear el progreso en Azure Portal:"
Write-Host "   https://portal.azure.com/#view/HubsExtension/DeploymentDetailsBlade/~/overview/id/%2Fsubscriptions%2F{subscription-id}%2FresourceGroups%2F$ResourceGroupName%2Fproviders%2FMicrosoft.Resources%2Fdeployments%2Fmain-deployment"
Write-Host ""

$startTime = Get-Date

# Ejecutar despliegue
az deployment group create --resource-group $ResourceGroupName --template-file "main.bicep" --parameters "main.bicepparam" --name "main-deployment-$(Get-Date -Format 'yyyyMMdd-HHmmss')" --verbose

$endTime = Get-Date
$duration = $endTime - $startTime

if ($LASTEXITCODE -eq 0) {
    Write-Host ""
    Write-ColorOutput "═══════════════════════════════════════════════════════════════════" "Green"
    Write-ColorOutput "                  ✅ DESPLIEGUE COMPLETADO                         " "Green"
    Write-ColorOutput "═══════════════════════════════════════════════════════════════════" "Green"
    Write-Host ""
    Write-Success "Infraestructura desplegada correctamente"
    Write-Host "   ⏱️  Tiempo de despliegue: $($duration.ToString('hh\:mm\:ss'))" -ForegroundColor Gray
    Write-Host ""
} else {
    Write-Error-Custom "Error durante el despliegue"
    Write-Host "   ⏱️  Tiempo transcurrido: $($duration.ToString('hh\:mm\:ss'))" -ForegroundColor Gray
    Write-Host ""
    Write-Host "Revisa los logs en Azure Portal para más detalles."
    exit 1
}

# ============================================================================
# Paso 5: Obtener información de recursos desplegados
# ============================================================================

Write-Step "Obteniendo información de recursos desplegados..."

try {
    # Application Gateway
    $appGwName = az network application-gateway list `
        --resource-group $ResourceGroupName `
        --query "[0].name" -o tsv 2>$null
    
    if ($appGwName) {
        $appGwPip = az network application-gateway show `
            --name $appGwName `
            --resource-group $ResourceGroupName `
            --query "frontendIpConfigurations[0].publicIpAddress.id" -o tsv 2>$null
        
        if ($appGwPip) {
            $pipName = Split-Path $appGwPip -Leaf
            $appGwIp = az network public-ip show `
                --name $pipName `
                --resource-group $ResourceGroupName `
                --query "ipAddress" -o tsv 2>$null
        }
    }
    
    # API Management
    $apimName = az apim list `
        --resource-group $ResourceGroupName `
        --query "[0].name" -o tsv 2>$null
    
    if ($apimName) {
        $apimGatewayUrl = az apim show `
            --name $apimName `
            --resource-group $ResourceGroupName `
            --query "gatewayUrl" -o tsv 2>$null
    }
    
    Write-Host ""
    Write-ColorOutput "📋 INFORMACIÓN DE RECURSOS DESPLEGADOS:" "Cyan"
    Write-Host ""
    
    if ($appGwName) {
        Write-Host "🔷 Application Gateway:" -ForegroundColor Yellow
        Write-Host "   Nombre: $appGwName"
        if ($appGwIp) {
            Write-Host "   IP Pública: $appGwIp"
            Write-Host "   URL: https://$appGwIp"
        }
    }
    
    Write-Host ""
    
    if ($apimName) {
        Write-Host "🔷 API Management:" -ForegroundColor Yellow
        Write-Host "   Nombre: $apimName"
        if ($apimGatewayUrl) {
            Write-Host "   Gateway URL: $apimGatewayUrl"
        }
    }
    
    Write-Host ""
    
} catch {
    Write-Warning-Custom "No se pudo obtener información detallada de algunos recursos"
}

# ============================================================================
# Paso 6: Configurar Mock Responses (Opcional)
# ============================================================================

Write-Host ""
Write-ColorOutput "═══════════════════════════════════════════════════════════════════" "Yellow"
Write-ColorOutput "              🎭 CONFIGURACIÓN DE MOCK RESPONSES                   " "Yellow"
Write-ColorOutput "═══════════════════════════════════════════════════════════════════" "Yellow"
Write-Host ""

$configureMocks = Read-Host "¿Deseas configurar mock responses ahora? (S/N)"

if ($configureMocks -eq 'S' -or $configureMocks -eq 's') {
    Write-Host ""
    Write-Step "Configurando mock responses..."
    
    if (Test-Path ".\scripts\configure-apim-mocks.ps1") {
        .\scripts\configure-apim-mocks.ps1 -ResourceGroupName $ResourceGroupName
        
        if ($LASTEXITCODE -eq 0) {
            Write-Success "Mock responses configurados correctamente"
        } else {
            Write-Warning-Custom "Hubo problemas al configurar los mocks"
            Write-Host "Puedes ejecutar manualmente: .\scripts\configure-apim-mocks.ps1 -ResourceGroupName $ResourceGroupName"
        }
    } else {
        Write-Warning-Custom "Script de configuración de mocks no encontrado"
    }
} else {
    Write-Host ""
    Write-Host "Para configurar mocks más tarde, ejecuta:"
    Write-Host "   .\scripts\configure-apim-mocks.ps1 -ResourceGroupName $ResourceGroupName"
}

# ============================================================================
# Paso 7: Resumen Final y Próximos Pasos
# ============================================================================

Write-Host ""
Write-ColorOutput "═══════════════════════════════════════════════════════════════════" "Green"
Write-ColorOutput "                    🎉 ¡DESPLIEGUE FINALIZADO!                     " "Green"
Write-ColorOutput "═══════════════════════════════════════════════════════════════════" "Green"
Write-Host ""

Write-ColorOutput "📚 PRÓXIMOS PASOS:" "Cyan"
Write-Host ""
Write-Host "1️⃣  Validar el despliegue:"
Write-Host "   .\test-architecture.ps1 -ResourceGroupName $ResourceGroupName"
Write-Host ""
Write-Host "2️⃣  Ejecutar demo interactiva:"
Write-Host "   .\scripts\demo-presentation.ps1 -ResourceGroupName $ResourceGroupName"
Write-Host ""
Write-Host "3️⃣  Ver documentación:"
Write-Host "   • DEMO_PLAN.md - Plan detallado de la demo"
Write-Host "   • DATA_FLOW_GUIDE.md - Flujo de datos explicado"
Write-Host "   • QUICKSTART_DEMO.md - Guía rápida"
Write-Host ""
Write-Host "4️⃣  Monitorear en Azure Portal:"
Write-Host "   https://portal.azure.com/#@/resource/subscriptions/{subscription-id}/resourceGroups/$ResourceGroupName/overview"
Write-Host ""

Write-ColorOutput "💰 RECORDATORIO DE COSTOS:" "Yellow"
Write-Host "   Fase 1 (actual): ~$5.27/día (~$158/mes)"
Write-Host "   Para eliminar recursos: .\cleanup.ps1 -ResourceGroupName $ResourceGroupName"
Write-Host ""

Write-ColorOutput "═══════════════════════════════════════════════════════════════════" "Green"
Write-Host ""
