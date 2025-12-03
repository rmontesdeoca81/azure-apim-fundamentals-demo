# Configure APIM Mock Responses
# Configura responses mock realistas en API Management

param(
    [Parameter(Mandatory=$true)]
    [string]$ResourceGroupName,
    
    [Parameter(Mandatory=$false)]
    [string]$ApimServiceName = "apidemo-dev-apim"
)

Write-Host "🔧 Configurando Mock Responses en APIM..." -ForegroundColor Cyan
Write-Host ""

# Función para crear/actualizar política
function Set-ApimPolicy {
    param(
        [string]$ResourceGroup,
        [string]$ServiceName,
        [string]$ApiId,
        [string]$OperationId,
        [string]$PolicyContent
    )
    
    $tempJsonFile = [System.IO.Path]::Combine([System.IO.Path]::GetTempPath(), "apim-policy-$(Get-Random).json")
    
    try {
        $subscriptionId = az account show --query id -o tsv
        
        if ($OperationId) {
            $url = "https://management.azure.com/subscriptions/$subscriptionId/resourceGroups/$ResourceGroup/providers/Microsoft.ApiManagement/service/$ServiceName/apis/$ApiId/operations/$OperationId/policies/policy?api-version=2021-08-01"
        } else {
            $url = "https://management.azure.com/subscriptions/$subscriptionId/resourceGroups/$ResourceGroup/providers/Microsoft.ApiManagement/service/$ServiceName/apis/$ApiId/policies/policy?api-version=2021-08-01"
        }
        
        # Escapar manualmente el XML para JSON
        $policyEscaped = $PolicyContent -replace '\\', '\\' -replace "`r`n", '\n' -replace "`n", '\n' -replace "`t", '\t' -replace '"', '\"'
        
        # Crear JSON manualmente sin usar ConvertTo-Json (que agrega BOM)
        $jsonContent = "{""properties"":{""value"":""$policyEscaped"",""format"":""rawxml""}}"
        
        # Guardar con UTF-8 sin BOM
        $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        [System.IO.File]::WriteAllText($tempJsonFile, $jsonContent, $utf8NoBom)
        
        $result = az rest --method put --url $url --body "@$tempJsonFile" --headers "Content-Type=application/json" 2>&1
        
        if ($LASTEXITCODE -ne 0) {
            Write-Host "   ⚠️  Error: $result" -ForegroundColor Yellow
            return $false
        }
        return $true
    } catch {
        Write-Host "   ⚠️  Excepción: $($_.Exception.Message)" -ForegroundColor Yellow
        return $false
    } finally {
        if (Test-Path $tempJsonFile) {
            Remove-Item $tempJsonFile -Force -ErrorAction SilentlyContinue
        }
    }
}

# 1. Verificar que APIM existe
Write-Host "[1/6] Verificando API Management..." -ForegroundColor Yellow
$apim = az apim show --resource-group $ResourceGroupName --name $ApimServiceName 2>$null
if (-not $apim) {
    Write-Host "❌ API Management '$ApimServiceName' no encontrado en '$ResourceGroupName'" -ForegroundColor Red
    exit 1
}
Write-Host "✅ APIM encontrado" -ForegroundColor Green

# 2. Verificar APIs
Write-Host ""
Write-Host "[2/6] Verificando APIs..." -ForegroundColor Yellow
$apis = az apim api list --resource-group $ResourceGroupName --service-name $ApimServiceName --query "[].{id:name,displayName:displayName}" -o json | ConvertFrom-Json

if ($apis.Count -eq 0) {
    Write-Host "⚠️  No se encontraron APIs. Se crearán durante el despliegue." -ForegroundColor Yellow
} else {
    Write-Host "✅ APIs encontradas: $($apis.Count)" -ForegroundColor Green
    foreach ($api in $apis) {
        Write-Host "   • $($api.displayName) [$($api.id)]" -ForegroundColor Gray
    }
}

# 3. Configurar política mock para external-api (nivel API)
Write-Host ""
Write-Host "[3/6] Configurando mock para external-api..." -ForegroundColor Yellow

$externalApiPolicy = @'
<policies>
    <inbound>
        <base />
        <cors>
            <allowed-origins>
                <origin>*</origin>
            </allowed-origins>
            <allowed-methods>
                <method>GET</method>
                <method>POST</method>
                <method>PUT</method>
                <method>DELETE</method>
                <method>OPTIONS</method>
            </allowed-methods>
            <allowed-headers>
                <header>*</header>
            </allowed-headers>
        </cors>
        <choose>
            <when condition="@(context.Request.Method == &quot;GET&quot; &amp;&amp; context.Request.Url.Path.Contains(&quot;/hello&quot;))">
                <return-response>
                    <set-status code="200" reason="OK" />
                    <set-header name="Content-Type" exists-action="override">
                        <value>application/json</value>
                    </set-header>
                    <set-header name="X-Mock-Response" exists-action="override">
                        <value>true</value>
                    </set-header>
                    <set-body><![CDATA[{
  "status": "success",
  "message": "Hello from External API (MOCK)",
  "timestamp": "2024-11-29T00:00:00Z",
  "mockData": true
}]]></set-body>
                </return-response>
            </when>
        </choose>
    </inbound>
    <backend>
        <base />
    </backend>
    <outbound>
        <base />
        <set-header name="X-Powered-By" exists-action="override">
            <value>Azure APIM Demo</value>
        </set-header>
    </outbound>
    <on-error>
        <base />
    </on-error>
</policies>
'@

$result = Set-ApimPolicy -ResourceGroup $ResourceGroupName -ServiceName $ApimServiceName `
    -ApiId "external-api" -PolicyContent $externalApiPolicy

if ($result) {
    Write-Host "✅ Mock configurado para external-api" -ForegroundColor Green
} else {
    Write-Host "⚠️  No se pudo configurar" -ForegroundColor Yellow
}

# 4. Configurar operación GET /hello en external-api
Write-Host ""
Write-Host "[4/6] Configurando mock para operación get-hello..." -ForegroundColor Yellow

$getHelloPolicy = @'
<policies>
    <inbound>
        <base />
    </inbound>
    <backend>
        <return-response>
            <set-status code="200" reason="OK" />
            <set-header name="Content-Type" exists-action="override">
                <value>application/json</value>
            </set-header>
            <set-header name="X-Mock-Response" exists-action="override">
                <value>true</value>
            </set-header>
            <set-body><![CDATA[{
  "status": "success",
  "message": "Hello from External API (MOCK)",
  "data": {
    "service": "external-api",
    "version": "1.0",
    "timestamp": "2024-11-29T00:00:00Z"
  },
  "mockData": true
}]]></set-body>
        </return-response>
    </backend>
    <outbound>
        <base />
    </outbound>
    <on-error>
        <base />
    </on-error>
</policies>
'@

$result = Set-ApimPolicy -ResourceGroup $ResourceGroupName -ServiceName $ApimServiceName `
    -ApiId "external-api" -OperationId "get-hello" -PolicyContent $getHelloPolicy

if ($result) {
    Write-Host "✅ Mock configurado para GET /hello" -ForegroundColor Green
} else {
    Write-Host "⚠️  No se pudo configurar" -ForegroundColor Yellow
}

# 5. Configurar operación GET /status en internal-api
Write-Host ""
Write-Host "[5/6] Configurando mock para operación get-status..." -ForegroundColor Yellow

$getStatusPolicy = @'
<policies>
    <inbound>
        <base />
    </inbound>
    <backend>
        <return-response>
            <set-status code="200" reason="OK" />
            <set-header name="Content-Type" exists-action="override">
                <value>application/json</value>
            </set-header>
            <set-header name="X-Mock-Response" exists-action="override">
                <value>true</value>
            </set-header>
            <set-body><![CDATA[{
  "status": "healthy",
  "message": "Internal API is running (MOCK)",
  "data": {
    "service": "internal-api",
    "version": "1.0",
    "uptime": "99.9%",
    "totalUsers": 1247,
    "activeUsers": 893,
    "totalOrders": 5621,
    "revenue": 45230.50,
    "currency": "USD"
  },
  "mockData": true
}]]></set-body>
        </return-response>
    </backend>
    <outbound>
        <base />
    </outbound>
    <on-error>
        <base />
    </on-error>
</policies>
'@

$result = Set-ApimPolicy -ResourceGroup $ResourceGroupName -ServiceName $ApimServiceName `
    -ApiId "internal-api" -OperationId "get-status" -PolicyContent $getStatusPolicy

if ($result) {
    Write-Host "✅ Mock configurado para GET /status" -ForegroundColor Green
} else {
    Write-Host "⚠️  No se pudo configurar" -ForegroundColor Yellow
}

# 6. Resumen
Write-Host ""
Write-Host "[6/6] Verificación final..." -ForegroundColor Yellow

# Obtener subscription key
$subscriptions = az apim subscription list `
    --resource-group $ResourceGroupName `
    --service-name $ApimServiceName `
    --query "[0].{name:name,key:primaryKey}" -o json 2>$null | ConvertFrom-Json

if ($subscriptions) {
    Write-Host "✅ Subscription key obtenida" -ForegroundColor Green
    Write-Host ""
    Write-Host "═══════════════════════════════════════════════════════════" -ForegroundColor Cyan
    Write-Host "✅ CONFIGURACIÓN COMPLETADA" -ForegroundColor Green
    Write-Host "═══════════════════════════════════════════════════════════" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "🔑 Subscription Key:" -ForegroundColor Yellow
    Write-Host "   $($subscriptions.key)" -ForegroundColor White
    Write-Host ""
    Write-Host "🌐 Endpoints configurados con mock responses:" -ForegroundColor Cyan
    Write-Host "   GET  /external/hello   → Hello World mock (external-api)" -ForegroundColor Gray
    Write-Host "   GET  /internal/status  → Health Check mock (internal-api)" -ForegroundColor Gray
    Write-Host ""
    Write-Host "🧪 Para probar:" -ForegroundColor Cyan
    Write-Host "   .\test-architecture.ps1 -ResourceGroupName '$ResourceGroupName'" -ForegroundColor White
    Write-Host ""
} else {
    Write-Host "⚠️  No se pudo obtener subscription key" -ForegroundColor Yellow
}

Write-Host "✅ Proceso completado!" -ForegroundColor Green
