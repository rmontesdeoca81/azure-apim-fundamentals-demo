<#
.SYNOPSIS
    Suite completa de pruebas para todos los backends APIM
.DESCRIPTION
    Prueba end-to-end de todos los backends configurados:
    1. Azure Function (Math API)
    2. AKS httpbin
    3. Mock APIs (External/Internal)
    
    Prueba cada backend en 3 niveles:
    - Directo al backend
    - A través de APIM
    - A través de Application Gateway
.PARAMETER ResourceGroupName
    Nombre del resource group
.PARAMETER ApimServiceName
    Nombre del servicio APIM (default: apidemo-dev-apim)
.PARAMETER FunctionAppName
    Nombre de la Azure Function (default: detecta automáticamente)
.PARAMETER AksClusterName
    Nombre del cluster AKS (default: apidemo-dev-aks)
.PARAMETER SkipAKS
    Omite pruebas de AKS si no está desplegado
.PARAMETER SubscriptionKey
    APIM Subscription Key (detecta automáticamente si no se proporciona)
.EXAMPLE
    .\test-all-backends.ps1 -ResourceGroupName 'rg-apim-demo'
.EXAMPLE
    .\test-all-backends.ps1 -ResourceGroupName 'rg-apim-demo' -SubscriptionKey 'tu-key'
#>

param(
    [Parameter(Mandatory=$true)]
    [string]$ResourceGroupName,
    
    [Parameter(Mandatory=$false)]
    [string]$ApimServiceName = "apidemo-dev-apim",
    
    [Parameter(Mandatory=$false)]
    [string]$FunctionAppName,
    
    [Parameter(Mandatory=$false)]
    [string]$AksClusterName = "apidemo-dev-aks",
    
    [Parameter(Mandatory=$false)]
    [switch]$SkipAKS = $false,
    
    [Parameter(Mandatory=$false)]
    [string]$SubscriptionKey
)

$ErrorActionPreference = "Continue"

# Colores y formateo
function Write-TestHeader($text) {
    Write-Host "`n╔═══════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
    Write-Host "║  $text" -ForegroundColor Cyan
    Write-Host "╚═══════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
}

function Write-TestSection($text) {
    Write-Host "`n▶ $text" -ForegroundColor Yellow
    Write-Host ("─" * 65) -ForegroundColor Gray
}

function Write-TestResult($name, $status, $message = "") {
    $icon = if ($status -eq "OK") { "✅" } elseif ($status -eq "FAIL") { "❌" } else { "⚠️" }
    $color = if ($status -eq "OK") { "Green" } elseif ($status -eq "FAIL") { "Red" } else { "Yellow" }
    
    Write-Host "  $icon $name" -ForegroundColor $color
    if ($message) {
        Write-Host "     $message" -ForegroundColor Gray
    }
}

# Variables globales para resultados
$script:totalTests = 0
$script:passedTests = 0
$script:failedTests = 0
$script:skippedTests = 0

function Invoke-Test($testName, $scriptBlock) {
    $script:totalTests++
    try {
        $result = & $scriptBlock
        if ($result -eq $true) {
            $script:passedTests++
            Write-TestResult $testName "OK"
            return $true
        } else {
            $script:failedTests++
            Write-TestResult $testName "FAIL" $result
            return $false
        }
    } catch {
        $script:failedTests++
        Write-TestResult $testName "FAIL" $_.Exception.Message
        return $false
    }
}

function Skip-Test($testName, $reason) {
    $script:totalTests++
    $script:skippedTests++
    Write-TestResult $testName "SKIP" $reason
}

# Función para hacer requests HTTP
function Invoke-HttpTest($url, $method = "GET", $body = $null, $headers = @{}) {
    try {
        $params = @{
            Uri = $url
            Method = $method
            TimeoutSec = 30
            UseBasicParsing = $true
            ErrorAction = "Stop"
        }
        
        if ($headers.Count -gt 0) {
            $params.Headers = $headers
        }
        
        if ($body) {
            $params.Body = $body
            $params.ContentType = "application/json"
        }
        
        $response = Invoke-WebRequest @params
        
        if ($response.StatusCode -ge 200 -and $response.StatusCode -lt 300) {
            return @{
                Success = $true
                StatusCode = $response.StatusCode
                Content = $response.Content
            }
        } else {
            return @{
                Success = $false
                StatusCode = $response.StatusCode
                Content = $response.Content
            }
        }
    } catch {
        # Capturar StatusCode del error si está disponible
        $statusCode = $null
        if ($_.Exception.Response) {
            $statusCode = [int]$_.Exception.Response.StatusCode
        }
        
        return @{
            Success = $false
            StatusCode = $statusCode
            Error = $_.Exception.Message
        }
    }
}

# Banner inicial
Clear-Host
Write-Host ""
Write-Host "╔════════════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║                                                                    ║" -ForegroundColor Cyan
Write-Host "║     🧪 SUITE COMPLETA DE PRUEBAS - ARQUITECTURA APIM              ║" -ForegroundColor Cyan
Write-Host "║                                                                    ║" -ForegroundColor Cyan
Write-Host "╚════════════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
Write-Host ""

Write-Host "📋 Configuración:" -ForegroundColor Yellow
Write-Host "   • Resource Group: $ResourceGroupName" -ForegroundColor White
Write-Host "   • APIM Service: $ApimServiceName" -ForegroundColor White
Write-Host ""

# ============================================================================
# FASE 0: RECOLECTAR INFORMACIÓN DE INFRAESTRUCTURA
# ============================================================================

Write-TestHeader "FASE 0: RECOLECCIÓN DE INFORMACIÓN"

Write-Host "`n🔍 Recolectando información de infraestructura..." -ForegroundColor Cyan

# Application Gateway
Write-Host "   • Application Gateway..." -ForegroundColor White
$appGwIp = az network public-ip show `
    --name 'apidemo-dev-appgw-pip' `
    --resource-group $ResourceGroupName `
    --query 'ipAddress' -o tsv 2>$null

if ($appGwIp) {
    Write-Host "     ✅ IP Pública: $appGwIp" -ForegroundColor Green
} else {
    Write-Host "     ⚠️  No se encontró Application Gateway" -ForegroundColor Yellow
}

# APIM
Write-Host "   • API Management..." -ForegroundColor White
$apimInfo = az apim show `
    --resource-group $ResourceGroupName `
    --name $ApimServiceName `
    --query '{gatewayUrl:gatewayUrl, publicIp:publicIpAddresses[0], privateIp:privateIpAddresses[0]}' `
    -o json 2>$null | ConvertFrom-Json

if ($apimInfo) {
    Write-Host "     ✅ Gateway URL: $($apimInfo.gatewayUrl)" -ForegroundColor Green
    if ($apimInfo.privateIp) {
        Write-Host "     ℹ️  Private IP: $($apimInfo.privateIp) (Internal VNet mode)" -ForegroundColor Gray
    }
} else {
    Write-Host "     ❌ No se encontró APIM" -ForegroundColor Red
    exit 1
}

# Subscription Key
Write-Host "   • APIM Subscription Key..." -ForegroundColor White
if (-not $SubscriptionKey) {
    $subscriptions = az apim subscription list `
        --service-name $ApimServiceName `
        --resource-group $ResourceGroupName `
        --query "[?state=='active'].{name:name, primaryKey:primaryKey}" `
        -o json 2>$null | ConvertFrom-Json
    
    if ($subscriptions -and $subscriptions.Count -gt 0) {
        $SubscriptionKey = $subscriptions[0].primaryKey
        Write-Host "     ✅ Key detectada: $($SubscriptionKey.Substring(0,8))..." -ForegroundColor Green
    } else {
        Write-Host "     ⚠️  No se encontró subscription key activa" -ForegroundColor Yellow
        Write-Host "     ℹ️  Las pruebas a través de APIM fallarán (401)" -ForegroundColor Gray
    }
} else {
    Write-Host "     ✅ Key proporcionada: $($SubscriptionKey.Substring(0,8))..." -ForegroundColor Green
}

# Azure Function
Write-Host "   • Azure Function..." -ForegroundColor White
if (-not $FunctionAppName) {
    $functions = az functionapp list `
        --resource-group $ResourceGroupName `
        --query "[?contains(name, 'math')].name" -o tsv 2>$null
    
    if ($functions) {
        $FunctionAppName = ($functions -split "`n")[0]
    }
}

if ($FunctionAppName) {
    $functionUrl = "https://$FunctionAppName.azurewebsites.net"
    Write-Host "     ✅ Function App: $FunctionAppName" -ForegroundColor Green
    Write-Host "     ℹ️  URL: $functionUrl" -ForegroundColor Gray
} else {
    Write-Host "     ⚠️  No se encontró Azure Function" -ForegroundColor Yellow
}

# AKS
Write-Host "   • Azure Kubernetes Service..." -ForegroundColor White
if (-not $SkipAKS) {
    $aksExists = az aks show `
        --resource-group $ResourceGroupName `
        --name $AksClusterName `
        --query 'name' -o tsv 2>$null
    
    if ($aksExists) {
        Write-Host "     ✅ AKS Cluster: $AksClusterName" -ForegroundColor Green
        
        # Obtener credenciales
        az aks get-credentials `
            --resource-group $ResourceGroupName `
            --name $AksClusterName `
            --overwrite-existing `
            --only-show-errors 2>$null
        
        # Verificar conectividad
        $aksConnected = kubectl get nodes --no-headers 2>$null
        if ($LASTEXITCODE -eq 0) {
            Write-Host "     ✅ kubectl conectado" -ForegroundColor Green
        } else {
            Write-Host "     ⚠️  kubectl no puede conectar" -ForegroundColor Yellow
            $SkipAKS = $true
        }
    } else {
        Write-Host "     ⚠️  AKS no encontrado (se omitirán pruebas de AKS)" -ForegroundColor Yellow
        $SkipAKS = $true
    }
} else {
    Write-Host "     ⏭️  Pruebas de AKS omitidas (SkipAKS)" -ForegroundColor Gray
}

# APIs configuradas en APIM
Write-Host "   • APIs en APIM..." -ForegroundColor White
$apis = az apim api list `
    --service-name $ApimServiceName `
    --resource-group $ResourceGroupName `
    --query "[].{name:name, path:path}" -o json 2>$null | ConvertFrom-Json

if ($apis) {
    Write-Host "     ✅ $($apis.Count) APIs encontradas" -ForegroundColor Green
    foreach ($api in $apis) {
        Write-Host "        • $($api.name) → /$($api.path)" -ForegroundColor Gray
    }
} else {
    Write-Host "     ⚠️  No se encontraron APIs" -ForegroundColor Yellow
}

Write-Host ""
Read-Host "Presiona Enter para continuar con las pruebas"

# ============================================================================
# FASE 1: PRUEBAS DE AZURE FUNCTION (MATH API)
# ============================================================================

Write-TestHeader "FASE 1: AZURE FUNCTION (MATH API)"

if ($FunctionAppName) {
    Write-TestSection "1.1 - Prueba Directa a Azure Function"
    
    Invoke-Test "Function - Endpoint /api/add (GET)" {
        $result = Invoke-HttpTest "$functionUrl/api/add?a=5&b=3"
        if ($result.Success) {
            $json = $result.Content | ConvertFrom-Json
            if ($json.result -eq 8) {
                return $true
            } else {
                return "Resultado incorrecto: $($json.result)"
            }
        } else {
            return "Error: $($result.Error)"
        }
    }
    
    Invoke-Test "Function - Endpoint /api/add (POST)" {
        $body = @{ a = 10; b = 20 } | ConvertTo-Json
        $result = Invoke-HttpTest "$functionUrl/api/add" -method "POST" -body $body
        if ($result.Success) {
            $json = $result.Content | ConvertFrom-Json
            if ($json.result -eq 30) {
                return $true
            } else {
                return "Resultado incorrecto: $($json.result)"
            }
        } else {
            return "Error: $($result.Error)"
        }
    }
    
    Write-TestSection "1.2 - Prueba a través de APIM"
    
    $mathApiPath = ($apis | Where-Object { $_.name -like "*math*" } | Select-Object -First 1).path
    
    if ($mathApiPath) {
        Invoke-Test "APIM - Math API Gateway" {
            $url = "$($apimInfo.gatewayUrl)/$mathApiPath/api/add?a=7&b=3"
            $result = Invoke-HttpTest $url
            if ($result.Success) {
                return $true
            } else {
                return "APIM Internal - Solo accesible desde VNet"
            }
        }
    } else {
        Skip-Test "APIM - Math API Gateway" "API no encontrada en APIM"
    }
    
    Write-TestSection "1.3 - Prueba a través de Application Gateway"
    
    if ($appGwIp -and $mathApiPath) {
        # Prueba SIN subscription key - debe fallar (401)
        Invoke-Test "AppGW - Math API SIN subscription key (debe rechazar)" {
            $url = "http://$appGwIp/$mathApiPath/api/add?a=12&b=8"
            $result = Invoke-HttpTest $url
            if (-not $result.Success -and $result.StatusCode -eq 401) {
                return $true  # Esperamos que falle con 401
            } elseif ($result.Success) {
                return "ERROR: Debería rechazar sin subscription key"
            } else {
                return "Error inesperado: $($result.StatusCode) - $($result.Error)"
            }
        }
        
        # Prueba CON subscription key - debe funcionar
        if ($SubscriptionKey) {
            Invoke-Test "AppGW - Math API CON subscription key (debe aceptar)" {
                $url = "http://$appGwIp/$mathApiPath/api/add?a=12&b=8&subscription-key=$SubscriptionKey"
                $result = Invoke-HttpTest $url
                if ($result.Success) {
                    $json = $result.Content | ConvertFrom-Json
                    if ($json.result -eq 20) {
                        return $true
                    } else {
                        return "Resultado incorrecto: $($json.result)"
                    }
                } else {
                    return "Error: $($result.Error)"
                }
            }
        } else {
            Skip-Test "AppGW - Math API CON subscription key" "Subscription key no proporcionada"
        }
    } else {
        Skip-Test "AppGW - Math API tests" "AppGW o path no configurado"
    }
    
} else {
    Skip-Test "Azure Function Tests" "Function App no encontrada"
}

# ============================================================================
# FASE 2: PRUEBAS DE AKS (httpbin)
# ============================================================================

Write-TestHeader "FASE 2: AKS (httpbin)"

if (-not $SkipAKS) {
    Write-TestSection "2.1 - Verificación de Pods y Servicios"
    
    Invoke-Test "AKS - Pods httpbin en estado Running" {
        $pods = kubectl get pods -l app=httpbin -o json 2>$null | ConvertFrom-Json
        if ($pods.items.Count -gt 0) {
            $runningPods = ($pods.items | Where-Object { $_.status.phase -eq "Running" }).Count
            if ($runningPods -eq $pods.items.Count) {
                return $true
            } else {
                return "$runningPods/$($pods.items.Count) pods running"
            }
        } else {
            return "No hay pods de httpbin desplegados"
        }
    }
    
    Invoke-Test "AKS - Servicio httpbin-service existe" {
        $service = kubectl get service httpbin-service -o json 2>$null | ConvertFrom-Json
        if ($service) {
            return $true
        } else {
            return "Servicio no encontrado"
        }
    }
    
    Write-TestSection "2.2 - Prueba Directa al Servicio (desde cluster)"
    
    Invoke-Test "AKS - Conectividad interna al servicio" {
        # Crear pod temporal para hacer curl
        $testResult = kubectl run test-curl --image=curlimages/curl --rm -i --restart=Never --timeout=30s -- curl -s http://httpbin-service/status/200 2>$null
        if ($LASTEXITCODE -eq 0) {
            return $true
        } else {
            return "No se pudo conectar al servicio"
        }
    }
    
    Write-TestSection "2.3 - Prueba a través de APIM"
    
    $aksApiPath = ($apis | Where-Object { $_.path -eq "aks" } | Select-Object -First 1).path
    
    if ($aksApiPath) {
        Invoke-Test "APIM - AKS httpbin Gateway" {
            $url = "$($apimInfo.gatewayUrl)/$aksApiPath/get"
            $result = Invoke-HttpTest $url
            if ($result.Success) {
                return $true
            } else {
                return "APIM Internal - Solo accesible desde VNet"
            }
        }
    } else {
        Skip-Test "APIM - AKS httpbin Gateway" "API /aks no configurada en APIM"
    }
    
    Write-TestSection "2.4 - Prueba a través de Application Gateway"
    
    if ($appGwIp -and $aksApiPath) {
        # Prueba SIN subscription key - debe fallar (401)
        Invoke-Test "AppGW - AKS httpbin /get SIN subscription key (debe rechazar)" {
            $url = "http://$appGwIp/$aksApiPath/get"
            $result = Invoke-HttpTest $url
            if (-not $result.Success -and $result.StatusCode -eq 401) {
                return $true  # Esperamos que falle con 401
            } elseif ($result.Success) {
                return "ERROR: Debería rechazar sin subscription key"
            } else {
                return "Error inesperado: $($result.StatusCode)"
            }
        }
        
        # Pruebas CON subscription key - deben funcionar
        if ($SubscriptionKey) {
            Invoke-Test "AppGW - AKS httpbin /get CON subscription key" {
                $url = "http://$appGwIp/$aksApiPath/get?subscription-key=$SubscriptionKey"
                $result = Invoke-HttpTest $url
                return $result.Success
            }
            
            Invoke-Test "AppGW - AKS httpbin /status/200 CON subscription key" {
                $url = "http://$appGwIp/$aksApiPath/status/200?subscription-key=$SubscriptionKey"
                $result = Invoke-HttpTest $url
                return $result.Success
            }
            
            Invoke-Test "AppGW - AKS httpbin /headers CON subscription key" {
                $url = "http://$appGwIp/$aksApiPath/headers?subscription-key=$SubscriptionKey"
                $result = Invoke-HttpTest $url
                if ($result.Success) {
                    $json = $result.Content | ConvertFrom-Json
                    return ($json.headers -ne $null)
                }
                return $false
            }
        } else {
            Skip-Test "AppGW - AKS httpbin tests CON key" "Subscription key no proporcionada"
        }
    } else {
        Skip-Test "AppGW - AKS httpbin tests" "AppGW o path /aks no configurado"
    }
    
} else {
    Skip-Test "AKS Tests" "AKS no disponible o SkipAKS activado"
}

# ============================================================================
# FASE 3: PRUEBAS DE MOCK APIs
# ============================================================================

Write-TestHeader "FASE 3: MOCK APIs (EXTERNAL/INTERNAL)"

Write-TestSection "3.1 - External API (Mock)"

$externalApiPath = ($apis | Where-Object { $_.path -eq "external" } | Select-Object -First 1).path

if ($externalApiPath) {
    if ($appGwIp -and $SubscriptionKey) {
        Invoke-Test "AppGW - External API /users" {
            $url = "http://$appGwIp/$externalApiPath/users?subscription-key=$SubscriptionKey"
            $result = Invoke-HttpTest $url
            return $result.Success
        }
        
        Invoke-Test "AppGW - External API /products" {
            $url = "http://$appGwIp/$externalApiPath/products?subscription-key=$SubscriptionKey"
            $result = Invoke-HttpTest $url
            return $result.Success
        }
    } elseif (-not $SubscriptionKey) {
        Skip-Test "External API tests" "Subscription key no disponible"
    } else {
        Skip-Test "External API tests" "AppGW no disponible"
    }
} else {
    Skip-Test "External API tests" "API /external no configurada"
}

Write-TestSection "3.2 - Internal API (Mock)"

$internalApiPath = ($apis | Where-Object { $_.path -eq "internal" } | Select-Object -First 1).path

if ($internalApiPath) {
    if ($appGwIp -and $SubscriptionKey) {
        Invoke-Test "AppGW - Internal API /orders" {
            $url = "http://$appGwIp/$internalApiPath/orders?subscription-key=$SubscriptionKey"
            $result = Invoke-HttpTest $url
            return $result.Success
        }
        
        Invoke-Test "AppGW - Internal API /inventory" {
            $url = "http://$appGwIp/$internalApiPath/inventory?subscription-key=$SubscriptionKey"
            $result = Invoke-HttpTest $url
            return $result.Success
        }
    } elseif (-not $SubscriptionKey) {
        Skip-Test "Internal API tests" "Subscription key no disponible"
    } else {
        Skip-Test "Internal API tests" "AppGW no disponible"
    }
} else {
    Skip-Test "Internal API tests" "API /internal no configurada"
}

# ============================================================================
# RESUMEN FINAL
# ============================================================================

Write-Host ""
Write-Host "╔════════════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║                       📊 RESUMEN DE PRUEBAS                        ║" -ForegroundColor Cyan
Write-Host "╚════════════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
Write-Host ""

$passRate = if ($script:totalTests -gt 0) { [math]::Round(($script:passedTests / $script:totalTests) * 100, 1) } else { 0 }

Write-Host "  Total de pruebas:     $($script:totalTests)" -ForegroundColor White
Write-Host "  ✅ Exitosas:          $($script:passedTests)" -ForegroundColor Green
Write-Host "  ❌ Fallidas:          $($script:failedTests)" -ForegroundColor Red
Write-Host "  ⏭️  Omitidas:          $($script:skippedTests)" -ForegroundColor Yellow
Write-Host "  📈 Tasa de éxito:     $passRate%" -ForegroundColor $(if ($passRate -ge 80) { "Green" } elseif ($passRate -ge 60) { "Yellow" } else { "Red" })
Write-Host ""

if ($script:failedTests -eq 0 -and $script:passedTests -gt 0) {
    Write-Host "🎉 ¡TODAS LAS PRUEBAS PASARON EXITOSAMENTE!" -ForegroundColor Green
} elseif ($script:failedTests -gt 0) {
    Write-Host "⚠️  Algunas pruebas fallaron. Revisa los detalles arriba." -ForegroundColor Yellow
} else {
    Write-Host "ℹ️  No se ejecutaron pruebas o todas fueron omitidas." -ForegroundColor Gray
}

Write-Host ""
Write-Host "╔════════════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║                     🔗 URLS DE PRUEBA MANUAL                      ║" -ForegroundColor Cyan
Write-Host "╚════════════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
Write-Host ""

if ($appGwIp) {
    Write-Host "📍 Application Gateway (Público):" -ForegroundColor Yellow
    Write-Host "   Base URL: http://$appGwIp" -ForegroundColor White
    Write-Host ""
    
    if ($mathApiPath) {
        Write-Host "   🔢 Math API:" -ForegroundColor Cyan
        Write-Host "      curl `"http://$appGwIp/$mathApiPath/api/add?a=5&b=3`"" -ForegroundColor Gray
    }
    
    if ($aksApiPath) {
        Write-Host ""
        Write-Host "   🐳 AKS httpbin:" -ForegroundColor Cyan
        Write-Host "      curl `"http://$appGwIp/$aksApiPath/get`"" -ForegroundColor Gray
        Write-Host "      curl `"http://$appGwIp/$aksApiPath/status/200`"" -ForegroundColor Gray
    }
    
    if ($externalApiPath) {
        Write-Host ""
        Write-Host "   🌐 External API:" -ForegroundColor Cyan
        Write-Host "      curl `"http://$appGwIp/$externalApiPath/users`"" -ForegroundColor Gray
    }
}

Write-Host ""
Write-Host "✅ Suite de pruebas completada!" -ForegroundColor Green
Write-Host ""

# Retornar código de salida basado en resultados
if ($script:failedTests -eq 0 -and $script:passedTests -gt 0) {
    exit 0
} else {
    exit 1
}
