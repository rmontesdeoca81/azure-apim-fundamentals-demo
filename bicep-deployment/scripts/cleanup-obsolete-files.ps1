# 🧹 Script de Limpieza de Archivos Obsoletos
# Elimina archivos duplicados y documentación antigua

param(
    [Parameter(Mandatory=$false)]
    [switch]$WhatIf
)

$ErrorActionPreference = 'Stop'

Write-Host "🧹 Limpiando archivos obsoletos..." -ForegroundColor Cyan
Write-Host ""

$filesToDelete = @(
    # Documentación duplicada (ahora tenemos README.md principal y DEMO-GUIDE.md)
    "bicep-deployment\ARCHITECTURE.md",
    "bicep-deployment\DEMO_PLAN.md",
    "bicep-deployment\QUICKSTART_DEMO.md",
    "bicep-deployment\START_HERE.txt",
    
    # Scripts antiguos (reemplazados por deploy-complete.ps1)
    "bicep-deployment\deploy.ps1",
    "bicep-deployment\test-architecture.ps1",
    "bicep-deployment\cleanup.ps1",
    
    # Archivo de parámetros antiguo
    "bicep-deployment\main.bicepparam",
    
    # README duplicado (solo necesitamos el de la raíz)
    "bicep-deployment\README.md",
    
    # Archivos de ejemplo en bicep-deployment\examples (si existen)
    "bicep-deployment\examples"
)

$deletedCount = 0
$skippedCount = 0

foreach ($file in $filesToDelete) {
    $fullPath = Join-Path $PSScriptRoot "..\$file"
    
    if (Test-Path $fullPath) {
        if ($WhatIf) {
            Write-Host "  [WHAT-IF] Eliminaría: $file" -ForegroundColor Yellow
        } else {
            try {
                if (Test-Path $fullPath -PathType Container) {
                    Remove-Item $fullPath -Recurse -Force
                    Write-Host "  ✅ Eliminado (directorio): $file" -ForegroundColor Green
                } else {
                    Remove-Item $fullPath -Force
                    Write-Host "  ✅ Eliminado: $file" -ForegroundColor Green
                }
                $deletedCount++
            } catch {
                Write-Host "  ❌ Error al eliminar $file : $_" -ForegroundColor Red
                $skippedCount++
            }
        }
    } else {
        Write-Host "  ⏭️  No existe: $file" -ForegroundColor Gray
        $skippedCount++
    }
}

Write-Host ""
Write-Host "=" * 60 -ForegroundColor Cyan

if ($WhatIf) {
    Write-Host "🔍 MODO WHAT-IF - Ningún archivo fue eliminado" -ForegroundColor Yellow
    Write-Host "   Ejecuta sin -WhatIf para eliminar realmente" -ForegroundColor Yellow
} else {
    Write-Host "✅ Limpieza completada" -ForegroundColor Green
    Write-Host "   Archivos eliminados: $deletedCount" -ForegroundColor White
    Write-Host "   Archivos omitidos: $skippedCount" -ForegroundColor White
}

Write-Host ""
Write-Host "📁 Estructura actual:" -ForegroundColor Cyan
Write-Host "   /" -ForegroundColor White
Write-Host "   ├── README.md                 (Documentación principal)" -ForegroundColor White
Write-Host "   ├── DEMO-GUIDE.md             (Guía de demostración)" -ForegroundColor White
Write-Host "   ├── .gitignore                (Configuración Git)" -ForegroundColor White
Write-Host "   ├── bicep-deployment/" -ForegroundColor White
Write-Host "   │   ├── main.bicep            (Template principal)" -ForegroundColor White
Write-Host "   │   ├── main.parameters.json  (Parámetros configurables)" -ForegroundColor White
Write-Host "   │   ├── deploy-complete.ps1   (Script de deployment)" -ForegroundColor White
Write-Host "   │   ├── modules/              (Módulos Bicep)" -ForegroundColor White
Write-Host "   │   │   ├── network.bicep" -ForegroundColor White
Write-Host "   │   │   ├── apim.bicep" -ForegroundColor White
Write-Host "   │   │   ├── apim-configuration.bicep     (NUEVO)" -ForegroundColor Green
Write-Host "   │   │   ├── app-gateway-complete.bicep   (NUEVO)" -ForegroundColor Green
Write-Host "   │   │   ├── aks.bicep" -ForegroundColor White
Write-Host "   │   │   ├── aks-httpbin-deployment.bicep (NUEVO)" -ForegroundColor Green
Write-Host "   │   │   ├── function-app.bicep" -ForegroundColor White
Write-Host "   │   │   └── ..." -ForegroundColor White
Write-Host "   │   ├── scripts/              (Scripts de testing)" -ForegroundColor White
Write-Host "   │   │   ├── test-all-backends.ps1" -ForegroundColor White
Write-Host "   │   │   ├── show-demo-flow.ps1" -ForegroundColor White
Write-Host "   │   │   └── enable-diagnostics.ps1" -ForegroundColor White
Write-Host "   │   └── aks-deployments/      (Manifiestos K8s)" -ForegroundColor White
Write-Host "   │       └── httpbin-deployment.yaml" -ForegroundColor White
Write-Host "   └── functions/                (Código Azure Function)" -ForegroundColor White
Write-Host "       ├── MathFunctions/" -ForegroundColor White
Write-Host "       ├── host.json" -ForegroundColor White
Write-Host "       └── requirements.txt" -ForegroundColor White
Write-Host ""
Write-Host "🚀 Siguiente paso: Commit y push a GitHub" -ForegroundColor Cyan
Write-Host "   git add ." -ForegroundColor White
Write-Host '   git commit -m "feat: Complete IaC implementation with Bicep"' -ForegroundColor White
Write-Host "   git push origin main" -ForegroundColor White
Write-Host ""
