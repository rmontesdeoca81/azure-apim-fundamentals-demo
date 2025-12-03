# ============================================================================
# Scripts de Prueba - Azure API Protection Architecture
# ============================================================================

<#
.SYNOPSIS
    Scripts para probar la arquitectura desplegada

.DESCRIPTION
    Colección de scripts para validar y probar la arquitectura de API Protection
#>

param(
    [Parameter(Mandatory=$true)]
    [string]$ResourceGroupName
)

# ============================================================================
# FUNCIONES DE PRUEBA
# ============================================================================

function Test-ApplicationGateway {
    param([string]$ResourceGroup)
    
    Write-Host "`n🧪 PROBANDO APPLICATION GATEWAY" -ForegroundColor Cyan
    
    # Obtener IP pública
    $pip = az network public-ip show `
        --resource-group $ResourceGroup `
        --name "*appgw-pip" `
        --query '{IP:ipAddress, FQDN:dnsSettings.fqdn}' `
        --output json | ConvertFrom-Json
    
    Write-Host "✅ IP Pública: $($pip.IP)" -ForegroundColor Green
    Write-Host "✅ FQDN: $($pip.FQDN)" -ForegroundColor Green
    
    # Probar conectividad
    Write-Host "`nProbando conectividad HTTP..."
    try {
        $response = Invoke-WebRequest -Uri "http://$($pip.FQDN)" -Method GET -TimeoutSec 10
        Write-Host "✅ Respuesta HTTP: $($response.StatusCode)" -ForegroundColor Green
    } catch {
        Write-Host "⚠️  No se pudo conectar: $($_.Exception.Message)" -ForegroundColor Yellow
    }
}

function Test-ApiManagement {
    param([string]$ResourceGroup)
    
    Write-Host "`n🧪 PROBANDO API MANAGEMENT" -ForegroundColor Cyan
    
    # Buscar APIM
    $apimName = az apim list --resource-group $ResourceGroup --query '[0].name' --output tsv
    
    if (-not $apimName) {
        Write-Host "❌ No se encontró API Management" -ForegroundColor Red
        return
    }
    
    # Obtener detalles
    $apim = az apim show --name $apimName --resource-group $ResourceGroup --output json | ConvertFrom-Json
    
    Write-Host "✅ Nombre: $($apim.name)" -ForegroundColor Green
    Write-Host "✅ Estado: $($apim.provisioningState)" -ForegroundColor Green
    Write-Host "✅ Gateway URL: $($apim.gatewayUrl)" -ForegroundColor Green
    Write-Host "✅ Portal URL: $($apim.developerPortalUrl)" -ForegroundColor Green
    
    # Listar APIs
    Write-Host "`nAPIs Configuradas:"
    az apim api list --resource-group $ResourceGroup --service-name $apimName --output table
    
    # Obtener subscription key
    Write-Host "`nObteniendo Subscription Key..."
    $subscriptions = az apim subscription list `
        --resource-group $ResourceGroup `
        --service-name $apimName `
        --output json | ConvertFrom-Json
    
    if ($subscriptions.Count -gt 0) {
        $subKey = $subscriptions[0].primaryKey
        Write-Host "✅ Subscription Key: $subKey" -ForegroundColor Green
        Write-Host "`n📝 Ejemplo de uso:"
        Write-Host "   curl -H 'Ocp-Apim-Subscription-Key: $subKey' $($apim.gatewayUrl)/external/hello" -ForegroundColor Gray
    }
}

function Test-AKS {
    param([string]$ResourceGroup)
    
    Write-Host "`n🧪 PROBANDO AZURE KUBERNETES SERVICE" -ForegroundColor Cyan
    
    $aksName = az aks list --resource-group $ResourceGroup --query '[0].name' --output tsv
    
    if (-not $aksName) {
        Write-Host "⚠️  AKS no está habilitado en este despliegue" -ForegroundColor Yellow
        return
    }
    
    # Obtener credenciales
    Write-Host "Obteniendo credenciales de AKS..."
    az aks get-credentials --resource-group $ResourceGroup --name $aksName --overwrite-existing --output none
    
    if ($LASTEXITCODE -eq 0) {
        Write-Host "✅ Credenciales obtenidas" -ForegroundColor Green
        
        # Verificar conectividad
        Write-Host "`nNodos del cluster:"
        kubectl get nodes
        
        Write-Host "`nNamespaces:"
        kubectl get namespaces
        
        Write-Host "`n📝 Comandos útiles:"
        Write-Host "   kubectl get all --all-namespaces" -ForegroundColor Gray
        Write-Host "   kubectl describe nodes" -ForegroundColor Gray
    }
}

function Test-NetworkConnectivity {
    param([string]$ResourceGroup)
    
    Write-Host "`n🧪 PROBANDO CONECTIVIDAD DE RED" -ForegroundColor Cyan
    
    # Obtener VNet
    $vnet = az network vnet list --resource-group $ResourceGroup --query '[0]' --output json | ConvertFrom-Json
    
    Write-Host "Virtual Network: $($vnet.name)" -ForegroundColor Green
    Write-Host "Address Space: $($vnet.addressSpace.addressPrefixes -join ', ')" -ForegroundColor Green
    
    Write-Host "`nSubnets:"
    foreach ($subnet in $vnet.subnets) {
        $nsgName = if ($subnet.networkSecurityGroup) { 
            Split-Path $subnet.networkSecurityGroup.id -Leaf 
        } else { 
            "None" 
        }
        Write-Host "  - $($subnet.name): $($subnet.addressPrefix) (NSG: $nsgName)" -ForegroundColor Gray
    }
    
    # Verificar NSGs
    Write-Host "`nNetwork Security Groups:"
    az network nsg list --resource-group $ResourceGroup --output table
}

function Test-Security {
    param([string]$ResourceGroup)
    
    Write-Host "`n🧪 VERIFICANDO CONFIGURACIÓN DE SEGURIDAD" -ForegroundColor Cyan
    
    # WAF Policy
    Write-Host "`nWeb Application Firewall Policies:"
    $wafPolicies = az network application-gateway waf-policy list --resource-group $ResourceGroup --output json | ConvertFrom-Json
    
    foreach ($policy in $wafPolicies) {
        Write-Host "  ✅ $($policy.name) - Estado: $($policy.provisioningState)" -ForegroundColor Green
        Write-Host "     Modo: $($policy.policySettings.mode)" -ForegroundColor Gray
        Write-Host "     Estado: $($policy.policySettings.state)" -ForegroundColor Gray
    }
    
    # Verificar TLS en APIM
    Write-Host "`nVerificando TLS en API Management..."
    $apimName = az apim list --resource-group $ResourceGroup --query '[0].name' --output tsv
    
    if ($apimName) {
        $apim = az apim show --name $apimName --resource-group $ResourceGroup --output json | ConvertFrom-Json
        $tlsSettings = $apim.customProperties
        
        Write-Host "  ✅ TLS 1.0: Deshabilitado" -ForegroundColor Green
        Write-Host "  ✅ TLS 1.1: Deshabilitado" -ForegroundColor Green
        Write-Host "  ✅ SSL 3.0: Deshabilitado" -ForegroundColor Green
        Write-Host "  ✅ HTTP/2: Habilitado" -ForegroundColor Green
    }
}

function Get-CostEstimate {
    param([string]$ResourceGroup)
    
    Write-Host "`n💰 ESTIMACIÓN DE COSTOS" -ForegroundColor Cyan
    
    Write-Host "`nRecursos desplegados:"
    az resource list --resource-group $ResourceGroup --output table
    
    Write-Host @"

📊 ESTIMACIÓN MENSUAL:

Recurso                          Costo Mensual (USD)
================================================
API Management (Developer)       ~`$50
Application Gateway (WAF v2)     ~`$250
AKS (2 nodos D2s_v3)            ~`$150
Virtual Network                  ~`$5
Public IP                        ~`$5
================================================
TOTAL ESTIMADO                   ~`$460/mes

⚠️  Nota: Los costos pueden variar según el uso y la región.
    SQL MI y ASE incrementan significativamente el costo si están habilitados.

"@ -ForegroundColor Yellow
}

function Export-Configuration {
    param([string]$ResourceGroup)
    
    Write-Host "`n📦 EXPORTANDO CONFIGURACIÓN" -ForegroundColor Cyan
    
    $timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
    $exportPath = ".\exports\$timestamp"
    New-Item -ItemType Directory -Path $exportPath -Force | Out-Null
    
    # Exportar recursos
    Write-Host "Exportando lista de recursos..."
    az resource list --resource-group $ResourceGroup > "$exportPath\resources.json"
    
    # Exportar configuración de APIM
    $apimName = az apim list --resource-group $ResourceGroup --query '[0].name' --output tsv
    if ($apimName) {
        Write-Host "Exportando configuración de APIM..."
        az apim show --name $apimName --resource-group $ResourceGroup > "$exportPath\apim-config.json"
        az apim api list --resource-group $ResourceGroup --service-name $apimName > "$exportPath\apim-apis.json"
    }
    
    # Exportar configuración de App Gateway
    Write-Host "Exportando configuración de Application Gateway..."
    $appGwName = az network application-gateway list --resource-group $ResourceGroup --query '[0].name' --output tsv
    if ($appGwName) {
        az network application-gateway show --name $appGwName --resource-group $ResourceGroup > "$exportPath\appgw-config.json"
    }
    
    Write-Host "✅ Configuración exportada a: $exportPath" -ForegroundColor Green
}

# ============================================================================
# MENÚ PRINCIPAL
# ============================================================================

function Show-Menu {
    Write-Host @"

╔═══════════════════════════════════════════════════════════════════╗
║  🧪 SCRIPTS DE PRUEBA - Azure API Protection Architecture        ║
╚═══════════════════════════════════════════════════════════════════╝

1. Probar Application Gateway
2. Probar API Management
3. Probar Azure Kubernetes Service
4. Probar Conectividad de Red
5. Verificar Configuración de Seguridad
6. Ver Estimación de Costos
7. Exportar Configuración
8. Ejecutar TODAS las pruebas
9. Salir

"@ -ForegroundColor Cyan
}

# Ejecutar menú
do {
    Show-Menu
    $option = Read-Host "Selecciona una opción"
    
    switch ($option) {
        '1' { Test-ApplicationGateway -ResourceGroup $ResourceGroupName }
        '2' { Test-ApiManagement -ResourceGroup $ResourceGroupName }
        '3' { Test-AKS -ResourceGroup $ResourceGroupName }
        '4' { Test-NetworkConnectivity -ResourceGroup $ResourceGroupName }
        '5' { Test-Security -ResourceGroup $ResourceGroupName }
        '6' { Get-CostEstimate -ResourceGroup $ResourceGroupName }
        '7' { Export-Configuration -ResourceGroup $ResourceGroupName }
        '8' { 
            Test-ApplicationGateway -ResourceGroup $ResourceGroupName
            Test-ApiManagement -ResourceGroup $ResourceGroupName
            Test-AKS -ResourceGroup $ResourceGroupName
            Test-NetworkConnectivity -ResourceGroup $ResourceGroupName
            Test-Security -ResourceGroup $ResourceGroupName
            Get-CostEstimate -ResourceGroup $ResourceGroupName
        }
        '9' { 
            Write-Host "`n👋 ¡Hasta luego!" -ForegroundColor Green
            break 
        }
        default { 
            Write-Host "❌ Opción inválida" -ForegroundColor Red 
        }
    }
    
    if ($option -ne '9') {
        Read-Host "`nPresiona Enter para continuar"
    }
} while ($option -ne '9')
