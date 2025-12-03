# Pre-Flight Check Script
# Verifica que todo esté listo antes del despliegue

param(
    [switch]$Fix = $false
)

Write-Host "🔍 Pre-Flight Check - Verificando prerrequisitos..." -ForegroundColor Cyan
Write-Host ""

$errors = @()
$warnings = @()
$checks = 0
$passed = 0

# Function to check and report
function Test-Requirement {
    param(
        [string]$Name,
        [scriptblock]$Test,
        [string]$ErrorMessage,
        [scriptblock]$Fix = $null
    )
    
    $script:checks++
    Write-Host "[$script:checks] Verificando $Name... " -NoNewline
    
    try {
        $result = & $Test
        if ($result) {
            Write-Host "✅" -ForegroundColor Green
            $script:passed++
            return $true
        } else {
            Write-Host "❌" -ForegroundColor Red
            $script:errors += $ErrorMessage
            
            if ($Fix -and $script:Fix) {
                Write-Host "   🔧 Intentando corregir..." -ForegroundColor Yellow
                & $Fix
            }
            return $false
        }
    } catch {
        Write-Host "❌" -ForegroundColor Red
        $script:errors += "$ErrorMessage - Error: $($_.Exception.Message)"
        return $false
    }
}

# Check 1: PowerShell Version
Test-Requirement -Name "PowerShell 7+" -Test {
    $PSVersionTable.PSVersion.Major -ge 7
} -ErrorMessage "PowerShell 7 o superior es requerido. Versión actual: $($PSVersionTable.PSVersion)"

# Check 2: Azure CLI instalado
Test-Requirement -Name "Azure CLI" -Test {
    $null -ne (Get-Command az -ErrorAction SilentlyContinue)
} -ErrorMessage "Azure CLI no está instalado. Descárgalo desde: https://aka.ms/installazurecliwindows"

# Check 3: Azure CLI versión
if (Get-Command az -ErrorAction SilentlyContinue) {
    Test-Requirement -Name "Azure CLI versión 2.50+" -Test {
        $versionJson = az version 2>$null | ConvertFrom-Json
        $version = $versionJson.'azure-cli'
        if ($null -ne $version) {
            $parts = $version.Split('.')
            $major = [int]$parts[0]
            $minor = [int]$parts[1]
            ($major -gt 2) -or ($major -eq 2 -and $minor -ge 50)
        } else {
            $true  # Si no podemos verificar, asumimos que está bien
        }
    } -ErrorMessage "Azure CLI versión 2.50+ requerida. Actualiza con: az upgrade"
}

# Check 4: Azure login
Test-Requirement -Name "Azure Login" -Test {
    $account = az account show 2>$null
    $null -ne $account
} -ErrorMessage "No estás autenticado en Azure. Ejecuta: az login" -Fix {
    az login
}

# Check 5: Subscription activa
if (Test-Requirement -Name "Subscription activa" -Test {
    $sub = az account show --query "state" -o tsv 2>$null
    $sub -eq "Enabled"
} -ErrorMessage "No tienes una subscription activa") {
    $subName = az account show --query "name" -o tsv
    $subId = az account show --query "id" -o tsv
    Write-Host "   📋 Subscription: $subName ($subId)" -ForegroundColor Gray
}

# Check 6: Bicep CLI
Test-Requirement -Name "Bicep CLI" -Test {
    az bicep version 2>$null
    $LASTEXITCODE -eq 0
} -ErrorMessage "Bicep no está instalado. Instala con: az bicep install" -Fix {
    az bicep install
}

# Check 7: Bicep versión
if (Get-Command az -ErrorAction SilentlyContinue) {
    $bicepVersion = az bicep version 2>$null
    if ($bicepVersion) {
        Write-Host "   📦 Bicep version: $bicepVersion" -ForegroundColor Gray
    }
}

# Check 8: Archivos requeridos
$requiredFiles = @(
    "main.bicep",
    "main.bicepparam",
    "modules\network.bicep",
    "modules\apim.bicep",
    "modules\app-gateway.bicep"
)

foreach ($file in $requiredFiles) {
    Test-Requirement -Name "Archivo: $file" -Test {
        Test-Path (Join-Path $PSScriptRoot "..\$file")
    } -ErrorMessage "Archivo requerido no encontrado: $file"
}

# Check 9: main.bicepparam configurado
Test-Requirement -Name "Email en main.bicepparam" -Test {
    $paramFile = Join-Path $PSScriptRoot "..\main.bicepparam"
    $content = Get-Content $paramFile -Raw
    $content -match "param apimPublisherEmail = '[^']+@[^']+'" -and 
    $content -notmatch "TU-EMAIL@ejemplo.com"
} -ErrorMessage "⚠️  Debes configurar tu email en main.bicepparam (apimPublisherEmail)" -Fix {
    Write-Host "   Por favor edita main.bicepparam y configura apimPublisherEmail" -ForegroundColor Yellow
}

# Check 10: Recursos provider registrados
$requiredProviders = @(
    "Microsoft.Network",
    "Microsoft.ApiManagement"
)

foreach ($provider in $requiredProviders) {
    Test-Requirement -Name "Provider: $provider" -Test {
        $state = az provider show --namespace $provider --query "registrationState" -o tsv 2>$null
        $state -eq "Registered"
    } -ErrorMessage "Provider $provider no está registrado" -Fix {
        Write-Host "   Registrando $provider..." -ForegroundColor Yellow
        az provider register --namespace $provider --wait
    }
}

# Check 11: Suficientes cuotas (verificación básica)
Write-Host ""
Write-Host "📊 Verificando cuotas de recursos..." -ForegroundColor Cyan

$location = "eastus"
$quotaWarnings = @()

# Verificar cuota de Public IPs
$publicIpQuota = az network list-usages --location $location --query "[?name.value=='PublicIPAddresses'].{Current:currentValue,Limit:limit}" -o json | ConvertFrom-Json
if ($publicIpQuota) {
    $available = $publicIpQuota.Limit - $publicIpQuota.Current
    if ($available -lt 2) {
        $quotaWarnings += "⚠️  Pocas Public IPs disponibles: $available (necesitas 2)"
    } else {
        Write-Host "   ✅ Public IPs disponibles: $available" -ForegroundColor Green
    }
}

# Check 12: Espacio en disco
Test-Requirement -Name "Espacio en disco (>1GB)" -Test {
    $drive = Get-PSDrive -Name ($PSScriptRoot[0])
    ($drive.Free / 1GB) -gt 1
} -ErrorMessage "Poco espacio en disco disponible"

# Check 13: Conectividad a Azure
Test-Requirement -Name "Conectividad a Azure" -Test {
    $response = Test-NetConnection -ComputerName management.azure.com -Port 443 -WarningAction SilentlyContinue
    $response.TcpTestSucceeded
} -ErrorMessage "No hay conectividad a Azure endpoints"

Write-Host ""
Write-Host "═══════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "📊 RESUMEN DEL CHEQUEO" -ForegroundColor White
Write-Host "═══════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""

Write-Host "Total de verificaciones: $checks" -ForegroundColor White
Write-Host "Pasadas: " -NoNewline -ForegroundColor White
Write-Host "$passed" -ForegroundColor Green
Write-Host "Fallidas: " -NoNewline -ForegroundColor White
Write-Host "$($checks - $passed)" -ForegroundColor Red

if ($warnings.Count -gt 0) {
    Write-Host ""
    Write-Host "⚠️  ADVERTENCIAS:" -ForegroundColor Yellow
    foreach ($warning in $warnings) {
        Write-Host "   $warning" -ForegroundColor Yellow
    }
}

if ($quotaWarnings.Count -gt 0) {
    Write-Host ""
    foreach ($warning in $quotaWarnings) {
        Write-Host "   $warning" -ForegroundColor Yellow
    }
}

if ($errors.Count -gt 0) {
    Write-Host ""
    Write-Host "❌ ERRORES ENCONTRADOS:" -ForegroundColor Red
    foreach ($error in $errors) {
        Write-Host "   • $error" -ForegroundColor Red
    }
    Write-Host ""
    Write-Host "Por favor corrige los errores antes de continuar." -ForegroundColor Red
    
    if (-not $Fix) {
        Write-Host ""
        Write-Host "💡 Tip: Ejecuta con -Fix para intentar corregir automáticamente algunos problemas:" -ForegroundColor Yellow
        Write-Host "   .\scripts\pre-flight-check.ps1 -Fix" -ForegroundColor Gray
    }
    
    exit 1
} else {
    Write-Host ""
    Write-Host "✅ TODOS LOS PRERREQUISITOS CUMPLIDOS!" -ForegroundColor Green
    Write-Host ""
    Write-Host "🚀 Estás listo para desplegar. Ejecuta:" -ForegroundColor Cyan
    Write-Host "   .\deploy.ps1 -ResourceGroupName 'rg-apim-demo' -Location 'eastus'" -ForegroundColor White
    Write-Host ""
    
    # Mostrar estimación de costos
    Write-Host "💰 Estimación de costos (Fase 1 - Solo mocks):" -ForegroundColor Cyan
    Write-Host "   • Application Gateway (WAF_v2): ~$3.50/día" -ForegroundColor Gray
    Write-Host "   • API Management (Developer): ~$8.00/día" -ForegroundColor Gray
    Write-Host "   • VNet + NSGs: ~$0.10/día" -ForegroundColor Gray
    Write-Host "   ─────────────────────────────────────" -ForegroundColor Gray
    Write-Host "   TOTAL: ~$11.60/día (~$350/mes)" -ForegroundColor White
    Write-Host ""
    Write-Host "⏱️  Tiempo estimado de despliegue: 45-60 minutos" -ForegroundColor Cyan
    Write-Host ""
    
    exit 0
}
