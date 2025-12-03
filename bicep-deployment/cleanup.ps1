# ============================================================================
# Script de Limpieza - Azure API Protection Architecture
# ============================================================================

<#
.SYNOPSIS
    Elimina todos los recursos de la arquitectura desplegada

.DESCRIPTION
    Script para limpiar de forma segura todos los recursos desplegados.
    Incluye validaciones y confirmaciones para evitar eliminaciones accidentales.

.PARAMETER ResourceGroupName
    Nombre del Resource Group a eliminar

.PARAMETER Force
    Forzar eliminación sin confirmación

.EXAMPLE
    .\cleanup.ps1 -ResourceGroupName "rg-apim-demo"
    
.EXAMPLE
    .\cleanup.ps1 -ResourceGroupName "rg-apim-demo" -Force
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)]
    [string]$ResourceGroupName,
    
    [Parameter(Mandatory=$false)]
    [switch]$Force
)

# ============================================================================
# FUNCIONES
# ============================================================================

function Write-ColorOutput {
    param(
        [string]$Message,
        [string]$Color = "White"
    )
    Write-Host $Message -ForegroundColor $Color
}

# ============================================================================
# VALIDACIONES
# ============================================================================

Write-ColorOutput @"

╔═══════════════════════════════════════════════════════════════════╗
║  🧹 LIMPIEZA DE RECURSOS - Azure API Protection Architecture     ║
╚═══════════════════════════════════════════════════════════════════╝

"@ "Yellow"

# Verificar que el Resource Group existe
Write-Host "🔍 Verificando que el Resource Group existe..." -ForegroundColor Cyan
$rgExists = az group exists --name $ResourceGroupName

if ($rgExists -eq 'false') {
    Write-ColorOutput "❌ El Resource Group '$ResourceGroupName' no existe." "Red"
    exit 1
}

Write-ColorOutput "✅ Resource Group encontrado: $ResourceGroupName" "Green"

# Listar recursos
Write-Host "`n📋 Recursos a eliminar:" -ForegroundColor Cyan
az resource list --resource-group $ResourceGroupName --output table

# Obtener estimación de recursos
$resources = az resource list --resource-group $ResourceGroupName --output json | ConvertFrom-Json
$resourceCount = $resources.Count

Write-ColorOutput "`n⚠️  ADVERTENCIA: Se eliminarán $resourceCount recursos" "Yellow"

# Mostrar recursos costosos si existen
$costlyResources = $resources | Where-Object { 
    $_.type -in @(
        'Microsoft.Sql/managedInstances',
        'Microsoft.Web/hostingEnvironments',
        'Microsoft.ApiManagement/service',
        'Microsoft.Network/applicationGateways'
    )
}

if ($costlyResources.Count -gt 0) {
    Write-ColorOutput "`n💰 Recursos costosos detectados:" "Yellow"
    foreach ($resource in $costlyResources) {
        Write-Host "   - $($resource.name) ($($resource.type))" -ForegroundColor Gray
    }
}

# Confirmación
if (-not $Force) {
    Write-ColorOutput @"

⚠️  CONFIRMACIÓN REQUERIDA

Esta acción:
1. Eliminará el Resource Group: $ResourceGroupName
2. Eliminará todos los $resourceCount recursos contenidos
3. Esta acción NO SE PUEDE DESHACER

"@ "Red"

    $confirmation1 = Read-Host "Escribe el nombre del Resource Group para confirmar"
    
    if ($confirmation1 -ne $ResourceGroupName) {
        Write-ColorOutput "❌ Confirmación fallida. Operación cancelada." "Red"
        exit 1
    }
    
    $confirmation2 = Read-Host "¿Estás completamente seguro? (escribir 'SI' en mayúsculas)"
    
    if ($confirmation2 -ne 'SI') {
        Write-ColorOutput "❌ Operación cancelada por el usuario." "Yellow"
        exit 0
    }
}

# ============================================================================
# ELIMINACIÓN
# ============================================================================

Write-Host "`n🗑️  Iniciando eliminación de recursos..." -ForegroundColor Cyan

# Opción 1: Eliminación rápida (asíncrona)
Write-Host "`nOpciones de eliminación:"
Write-Host "1. Eliminación rápida (asíncrona) - Recomendada"
Write-Host "2. Eliminación sincrónica (esperar a que termine)"
Write-Host "3. Cancelar"

$deleteOption = Read-Host "`nSelecciona una opción (1-3)"

switch ($deleteOption) {
    '1' {
        # Eliminación asíncrona
        Write-Host "`n⏳ Iniciando eliminación asíncrona..." -ForegroundColor Yellow
        Write-Host "El proceso continuará en segundo plano y puede tardar 30-60 minutos." -ForegroundColor Gray
        
        az group delete `
            --name $ResourceGroupName `
            --yes `
            --no-wait
        
        if ($LASTEXITCODE -eq 0) {
            Write-ColorOutput @"

✅ Eliminación iniciada correctamente

El Resource Group '$ResourceGroupName' se está eliminando en segundo plano.

📋 Para verificar el estado:
   az group show --name $ResourceGroupName

📊 Para ver las operaciones de eliminación:
   az monitor activity-log list --resource-group $ResourceGroupName --output table

⏱️  Tiempo estimado: 30-60 minutos

"@ "Green"
        } else {
            Write-ColorOutput "❌ Error al iniciar la eliminación" "Red"
            exit 1
        }
    }
    
    '2' {
        # Eliminación sincrónica
        Write-Host "`n⏳ Eliminando recursos (esto puede tardar 30-60 minutos)..." -ForegroundColor Yellow
        
        $startTime = Get-Date
        
        az group delete `
            --name $ResourceGroupName `
            --yes `
            --verbose
        
        $endTime = Get-Date
        $duration = $endTime - $startTime
        
        if ($LASTEXITCODE -eq 0) {
            Write-ColorOutput @"

✅ ¡Eliminación completada exitosamente!

⏱️  Tiempo total: $($duration.ToString('hh\:mm\:ss'))

Todos los recursos han sido eliminados y ya no generarán costos.

"@ "Green"
        } else {
            Write-ColorOutput "❌ Error durante la eliminación" "Red"
            exit 1
        }
    }
    
    '3' {
        Write-ColorOutput "`n❌ Operación cancelada" "Yellow"
        exit 0
    }
    
    default {
        Write-ColorOutput "`n❌ Opción inválida. Operación cancelada." "Red"
        exit 1
    }
}

# ============================================================================
# LIMPIEZA ADICIONAL
# ============================================================================

Write-Host "`n🧹 Limpieza adicional..." -ForegroundColor Cyan

# Limpiar credenciales de AKS (si existen)
$kubeconfig = "$env:USERPROFILE\.kube\config"
if (Test-Path $kubeconfig) {
    Write-Host "Limpiando contextos de Kubernetes..."
    try {
        kubectl config delete-context "*$ResourceGroupName*" 2>$null
        Write-ColorOutput "✅ Contextos de Kubernetes limpiados" "Green"
    } catch {
        Write-Host "⚠️  No se encontraron contextos de Kubernetes para limpiar" -ForegroundColor Gray
    }
}

# Limpiar exportaciones locales
$exportsPath = ".\exports"
if (Test-Path $exportsPath) {
    $cleanupExports = Read-Host "`n¿Deseas eliminar las exportaciones locales? (Y/N)"
    if ($cleanupExports -eq 'Y' -or $cleanupExports -eq 'y') {
        Remove-Item -Path $exportsPath -Recurse -Force
        Write-ColorOutput "✅ Exportaciones locales eliminadas" "Green"
    }
}

# ============================================================================
# VERIFICACIÓN FINAL
# ============================================================================

Write-Host "`n🔍 Verificación final..." -ForegroundColor Cyan

# Esperar un momento para que Azure procese
Start-Sleep -Seconds 5

# Intentar verificar si el grupo aún existe
try {
    $stillExists = az group exists --name $ResourceGroupName 2>$null
    
    if ($stillExists -eq 'true') {
        Write-ColorOutput @"
⚠️  El Resource Group aún existe y está siendo eliminado en segundo plano.

Verifica manualmente después de unos minutos con:
   az group show --name $ResourceGroupName

"@ "Yellow"
    } else {
        Write-ColorOutput "✅ Resource Group eliminado completamente" "Green"
    }
} catch {
    Write-Host "⚠️  No se pudo verificar el estado (probablemente ya eliminado)" -ForegroundColor Gray
}

# ============================================================================
# RESUMEN
# ============================================================================

Write-ColorOutput @"

╔═══════════════════════════════════════════════════════════════════╗
║  ✅ LIMPIEZA COMPLETADA                                           ║
╚═══════════════════════════════════════════════════════════════════╝

📊 RESUMEN:
   - Resource Group: $ResourceGroupName
   - Recursos eliminados: $resourceCount
   - Estado: En proceso de eliminación

💡 PRÓXIMOS PASOS:

1. Verifica que no queden recursos huérfanos:
   az resource list --output table

2. Revisa tu facturación en el portal de Azure:
   https://portal.azure.com/#blade/Microsoft_Azure_Billing/BillingMenuBlade/Overview

3. Si deseas volver a desplegar:
   .\deploy.ps1 -ResourceGroupName "nuevo-rg-name"

¡Gracias por usar esta arquitectura de demostración!

"@ "Cyan"
