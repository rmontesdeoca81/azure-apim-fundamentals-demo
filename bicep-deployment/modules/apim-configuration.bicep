// ============================================================================
// MÓDULO: CONFIGURACIÓN COMPLETA DE API MANAGEMENT
// Configura APIs, Operations, Backends, Policies y Subscriptions
// ============================================================================

@description('Nombre de API Management existente')
param apimName string

@description('Nombre de la Function App para Math API')
param functionAppName string

@description('Hostname de la Function App')
param functionAppHostName string

@description('IP del LoadBalancer interno de AKS')
param aksLoadBalancerIP string = '10.0.4.39'

@description('Habilitar configuración de AKS')
param enableAKS bool = true

// ============================================================================
// RECURSO EXISTENTE: API MANAGEMENT
// ============================================================================

resource apim 'Microsoft.ApiManagement/service@2023-09-01-preview' existing = {
  name: apimName
}

// ============================================================================
// BACKEND: AZURE FUNCTION (Math API)
// ============================================================================

resource mathFunctionBackend 'Microsoft.ApiManagement/service/backends@2023-09-01-preview' = {
  parent: apim
  name: 'math-function-backend'
  properties: {
    description: 'Azure Function - Math Operations API'
    url: 'https://${functionAppHostName}/api'
    protocol: 'http'
    resourceId: 'https://management.azure.com${resourceId('Microsoft.Web/sites', functionAppName)}'
    credentials: {
      header: {
        'x-functions-key': [
          '{{math-function-key}}'
        ]
      }
    }
  }
}

// ============================================================================
// BACKEND: AKS httpbin (Internal LoadBalancer)
// ============================================================================

resource aksHttpbinBackend 'Microsoft.ApiManagement/service/backends@2023-09-01-preview' = if (enableAKS) {
  parent: apim
  name: 'aks-httpbin-backend'
  properties: {
    description: 'AKS httpbin service - Internal LoadBalancer'
    url: 'http://${aksLoadBalancerIP}'
    protocol: 'http'
  }
}

// ============================================================================
// API: MATH FUNCTIONS
// ============================================================================

resource mathApi 'Microsoft.ApiManagement/service/apis@2023-09-01-preview' = {
  parent: apim
  name: 'math-api'
  properties: {
    displayName: 'Math Functions API'
    description: 'API para operaciones matemáticas básicas (suma, resta, etc.)'
    path: 'math'
    protocols: [
      'https'
    ]
    subscriptionRequired: true
    type: 'http'
    subscriptionKeyParameterNames: {
      header: 'Ocp-Apim-Subscription-Key'
      query: 'subscription-key'
    }
  }
}

// Operation: Addition (GET)
resource mathApiAddGet 'Microsoft.ApiManagement/service/apis/operations@2023-09-01-preview' = {
  parent: mathApi
  name: 'add-get'
  properties: {
    displayName: 'Add Two Numbers (GET)'
    method: 'GET'
    urlTemplate: '/add'
    description: 'Suma dos números usando query parameters'
    request: {
      queryParameters: [
        {
          name: 'a'
          description: 'Primer número'
          type: 'number'
          required: true
        }
        {
          name: 'b'
          description: 'Segundo número'
          type: 'number'
          required: true
        }
      ]
    }
    responses: [
      {
        statusCode: 200
        description: 'Resultado de la suma'
        representations: [
          {
            contentType: 'application/json'
          }
        ]
      }
    ]
  }
}

// Operation: Addition (POST)
resource mathApiAddPost 'Microsoft.ApiManagement/service/apis/operations@2023-09-01-preview' = {
  parent: mathApi
  name: 'add-post'
  properties: {
    displayName: 'Add Two Numbers (POST)'
    method: 'POST'
    urlTemplate: '/add'
    description: 'Suma dos números usando JSON body'
    request: {
      representations: [
        {
          contentType: 'application/json'
          sample: '{"a": 5, "b": 3}'
        }
      ]
    }
    responses: [
      {
        statusCode: 200
        description: 'Resultado de la suma'
        representations: [
          {
            contentType: 'application/json'
          }
        ]
      }
    ]
  }
}

// Policy para Math API: Backend routing
resource mathApiPolicy 'Microsoft.ApiManagement/service/apis/policies@2023-09-01-preview' = {
  parent: mathApi
  name: 'policy'
  properties: {
    value: '''
<policies>
  <inbound>
    <base />
    <set-backend-service backend-id="math-function-backend" />
    <rate-limit calls="100" renewal-period="60" />
  </inbound>
  <backend>
    <base />
  </backend>
  <outbound>
    <base />
  </outbound>
  <on-error>
    <base />
  </on-error>
</policies>
'''
    format: 'xml'
  }
}

// ============================================================================
// API: AKS httpbin
// ============================================================================

resource aksHttpbinApi 'Microsoft.ApiManagement/service/apis@2023-09-01-preview' = if (enableAKS) {
  parent: apim
  name: 'aks-httpbin-api'
  properties: {
    displayName: 'AKS httpbin API'
    description: 'HTTP testing service running in AKS'
    path: 'aks'
    protocols: [
      'https'
    ]
    subscriptionRequired: true
    type: 'http'
    subscriptionKeyParameterNames: {
      header: 'Ocp-Apim-Subscription-Key'
      query: 'subscription-key'
    }
  }
}

// Operation: GET endpoint
resource aksHttpbinGetOp 'Microsoft.ApiManagement/service/apis/operations@2023-09-01-preview' = if (enableAKS) {
  parent: aksHttpbinApi
  name: 'get-endpoint'
  properties: {
    displayName: 'GET /get'
    method: 'GET'
    urlTemplate: '/get'
    description: 'Returns GET request data'
  }
}

// Operation: Status codes (wildcard)
resource aksHttpbinStatusOp 'Microsoft.ApiManagement/service/apis/operations@2023-09-01-preview' = if (enableAKS) {
  parent: aksHttpbinApi
  name: 'status-any'
  properties: {
    displayName: 'GET /status/*'
    method: 'GET'
    urlTemplate: '/status/*'
    description: 'Returns specified status code'
  }
}

// Operation: Headers
resource aksHttpbinHeadersOp 'Microsoft.ApiManagement/service/apis/operations@2023-09-01-preview' = if (enableAKS) {
  parent: aksHttpbinApi
  name: 'headers'
  properties: {
    displayName: 'GET /headers'
    method: 'GET'
    urlTemplate: '/headers'
    description: 'Returns request headers'
  }
}

// Policy para AKS API: Backend routing
resource aksHttpbinApiPolicy 'Microsoft.ApiManagement/service/apis/policies@2023-09-01-preview' = if (enableAKS) {
  parent: aksHttpbinApi
  name: 'policy'
  properties: {
    value: '''
<policies>
  <inbound>
    <base />
    <set-backend-service backend-id="aks-httpbin-backend" />
    <rate-limit calls="100" renewal-period="60" />
  </inbound>
  <backend>
    <base />
  </backend>
  <outbound>
    <base />
  </outbound>
  <on-error>
    <base />
  </on-error>
</policies>
'''
    format: 'xml'
  }
}

// ============================================================================
// API: ECHO API (Testing)
// ============================================================================

resource echoApi 'Microsoft.ApiManagement/service/apis@2023-09-01-preview' = {
  parent: apim
  name: 'echo-api'
  properties: {
    displayName: 'Echo API'
    description: 'Simple echo service for testing'
    path: 'echo'
    protocols: [
      'https'
    ]
    subscriptionRequired: true
    type: 'http'
  }
}

resource echoApiOperation 'Microsoft.ApiManagement/service/apis/operations@2023-09-01-preview' = {
  parent: echoApi
  name: 'echo-hello'
  properties: {
    displayName: 'Echo Hello'
    method: 'GET'
    urlTemplate: '/hello'
    description: 'Simple hello endpoint'
  }
}

resource echoApiPolicy 'Microsoft.ApiManagement/service/apis/policies@2023-09-01-preview' = {
  parent: echoApi
  name: 'policy'
  properties: {
    value: '''
<policies>
  <inbound>
    <base />
    <return-response>
      <set-status code="200" />
      <set-header name="Content-Type" exists-action="override">
        <value>application/json</value>
      </set-header>
      <set-body>@{
        return new JObject(
          new JProperty("message", "Hello from APIM!"),
          new JProperty("timestamp", DateTime.UtcNow.ToString("o")),
          new JProperty("path", context.Request.Url.Path)
        ).ToString();
      }</set-body>
    </return-response>
  </inbound>
  <backend>
    <base />
  </backend>
  <outbound>
    <base />
  </outbound>
  <on-error>
    <base />
  </on-error>
</policies>
'''
    format: 'xml'
  }
}

// ============================================================================
// PRODUCTO: All APIs
// ============================================================================

resource allApisProduct 'Microsoft.ApiManagement/service/products@2023-09-01-preview' = {
  parent: apim
  name: 'all-apis'
  properties: {
    displayName: 'All APIs'
    description: 'Product containing all demo APIs'
    subscriptionRequired: true
    approvalRequired: false
    state: 'published'
  }
}

// Asociar Math API al producto
resource mathApiProductLink 'Microsoft.ApiManagement/service/products/apiLinks@2023-09-01-preview' = {
  parent: allApisProduct
  name: 'math-api-link'
  properties: {
    apiId: mathApi.id
  }
}

// Asociar AKS API al producto
resource aksApiProductLink 'Microsoft.ApiManagement/service/products/apiLinks@2023-09-01-preview' = if (enableAKS) {
  parent: allApisProduct
  name: 'aks-api-link'
  properties: {
    apiId: aksHttpbinApi.id
  }
}

// Asociar Echo API al producto
resource echoApiProductLink 'Microsoft.ApiManagement/service/products/apiLinks@2023-09-01-preview' = {
  parent: allApisProduct
  name: 'echo-api-link'
  properties: {
    apiId: echoApi.id
  }
}

// ============================================================================
// SUSCRIPCIÓN: Built-in All-Access
// ============================================================================

resource builtinSubscription 'Microsoft.ApiManagement/service/subscriptions@2023-09-01-preview' = {
  parent: apim
  name: 'builtin-all-access'
  properties: {
    displayName: 'Built-in All-Access Subscription'
    scope: '/apis'
    state: 'active'
    allowTracing: true
  }
}

// ============================================================================
// NAMED VALUES: Para secrets
// ============================================================================

resource mathFunctionKeyValue 'Microsoft.ApiManagement/service/namedValues@2023-09-01-preview' = {
  parent: apim
  name: 'math-function-key'
  properties: {
    displayName: 'math-function-key'
    secret: true
    value: 'placeholder' // Se debe actualizar manualmente después del despliegue
  }
}

// ============================================================================
// OUTPUTS
// ============================================================================

output mathApiPath string = mathApi.properties.path
output aksApiPath string = enableAKS ? aksHttpbinApi.properties.path : ''
output echoApiPath string = echoApi.properties.path
output subscriptionId string = builtinSubscription.id
output subscriptionPrimaryKey string = builtinSubscription.properties.primaryKey
