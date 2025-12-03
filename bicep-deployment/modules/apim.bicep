// ============================================================================
// MÓDULO: API MANAGEMENT
// Despliega API Management en modo VNET interno
// ============================================================================

@description('Ubicación de los recursos')
param location string

@description('Nombre de API Management')
param apimName string

@description('Email del publicador')
param publisherEmail string

@description('Nombre del publicador')
param publisherName string

@description('SKU de API Management')
@allowed([
  'Developer'
  'Premium'
])
param sku string

@description('ID de la subnet de API Management')
param subnetId string

@description('Tags para los recursos')
param tags object

// ============================================================================
// RECURSO: API MANAGEMENT
// ============================================================================

resource apim 'Microsoft.ApiManagement/service@2023-09-01-preview' = {
  name: apimName
  location: location
  tags: tags
  sku: {
    name: sku
    capacity: 1
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    publisherEmail: publisherEmail
    publisherName: publisherName
    virtualNetworkType: 'Internal'
    virtualNetworkConfiguration: {
      subnetResourceId: subnetId
    }
    customProperties: {
      'Microsoft.WindowsAzure.ApiManagement.Gateway.Security.Protocols.Tls10': 'False'
      'Microsoft.WindowsAzure.ApiManagement.Gateway.Security.Protocols.Tls11': 'False'
      'Microsoft.WindowsAzure.ApiManagement.Gateway.Security.Protocols.Ssl30': 'False'
      'Microsoft.WindowsAzure.ApiManagement.Gateway.Security.Backend.Protocols.Tls10': 'False'
      'Microsoft.WindowsAzure.ApiManagement.Gateway.Security.Backend.Protocols.Tls11': 'False'
      'Microsoft.WindowsAzure.ApiManagement.Gateway.Security.Backend.Protocols.Ssl30': 'False'
      'Microsoft.WindowsAzure.ApiManagement.Gateway.Protocols.Server.Http2': 'True'
    }
    apiVersionConstraint: {
      minApiVersion: '2021-08-01'
    }
  }
}

// ============================================================================
// RECURSOS: APIs DE EJEMPLO
// ============================================================================

// API externa de ejemplo
resource externalApi 'Microsoft.ApiManagement/service/apis@2023-09-01-preview' = {
  parent: apim
  name: 'external-api'
  properties: {
    displayName: 'External API (Demo)'
    path: 'external'
    protocols: [
      'https'
    ]
    subscriptionRequired: true
    type: 'http'
    format: 'openapi+json'
    value: '''
{
  "openapi": "3.0.1",
  "info": {
    "title": "External API",
    "version": "1.0"
  },
  "paths": {
    "/hello": {
      "get": {
        "summary": "Hello World",
        "responses": {
          "200": {
            "description": "Success"
          }
        }
      }
    }
  }
}
'''
  }
}

// API interna de ejemplo
resource internalApi 'Microsoft.ApiManagement/service/apis@2023-09-01-preview' = {
  parent: apim
  name: 'internal-api'
  properties: {
    displayName: 'Internal API (Demo)'
    path: 'internal'
    protocols: [
      'https'
    ]
    subscriptionRequired: true
    type: 'http'
    format: 'openapi+json'
    value: '''
{
  "openapi": "3.0.1",
  "info": {
    "title": "Internal API",
    "version": "1.0"
  },
  "paths": {
    "/status": {
      "get": {
        "summary": "Health Check",
        "responses": {
          "200": {
            "description": "Success"
          }
        }
      }
    }
  }
}
'''
  }
}

// ============================================================================
// RECURSOS: PRODUCTOS Y SUSCRIPCIONES
// ============================================================================

resource externalProduct 'Microsoft.ApiManagement/service/products@2023-09-01-preview' = {
  parent: apim
  name: 'external-product'
  properties: {
    displayName: 'External Product'
    description: 'Producto para APIs externas accesibles desde Internet'
    subscriptionRequired: true
    approvalRequired: false
    state: 'published'
  }
}

resource internalProduct 'Microsoft.ApiManagement/service/products@2023-09-01-preview' = {
  parent: apim
  name: 'internal-product'
  properties: {
    displayName: 'Internal Product'
    description: 'Producto para APIs internas solo accesibles desde la VNET'
    subscriptionRequired: true
    approvalRequired: true
    state: 'published'
  }
}

// Asociar APIs con productos
resource externalProductApi 'Microsoft.ApiManagement/service/products/apiLinks@2023-09-01-preview' = {
  parent: externalProduct
  name: 'external-api-link'
  properties: {
    apiId: externalApi.id
  }
}

resource internalProductApi 'Microsoft.ApiManagement/service/products/apiLinks@2023-09-01-preview' = {
  parent: internalProduct
  name: 'internal-api-link'
  properties: {
    apiId: internalApi.id
  }
}

// ============================================================================
// RECURSOS: POLÍTICAS GLOBALES
// ============================================================================

resource globalPolicy 'Microsoft.ApiManagement/service/policies@2023-09-01-preview' = {
  parent: apim
  name: 'policy'
  properties: {
    value: '''
<policies>
  <inbound>
    <cors allow-credentials="false">
      <allowed-origins>
        <origin>*</origin>
      </allowed-origins>
      <allowed-methods>
        <method>GET</method>
        <method>POST</method>
      </allowed-methods>
    </cors>
    <set-header name="X-Forwarded-For" exists-action="override">
      <value>@(context.Request.IpAddress)</value>
    </set-header>
  </inbound>
  <backend>
    <forward-request />
  </backend>
  <outbound>
    <set-header name="X-Powered-By" exists-action="delete" />
    <set-header name="X-AspNet-Version" exists-action="delete" />
  </outbound>
  <on-error>
    <set-header name="ErrorSource" exists-action="override">
      <value>APIM</value>
    </set-header>
  </on-error>
</policies>
'''
    format: 'xml'
  }
}

// ============================================================================
// OUTPUTS
// ============================================================================

@description('Nombre del API Management')
output apimName string = apim.name

@description('ID del API Management')
output apimId string = apim.id

@description('IP privada del API Management')
output apimPrivateIP string = apim.properties.privateIPAddresses[0]

@description('URL del Gateway de API Management')
output apimGatewayUrl string = 'https://${apim.properties.gatewayUrl}'

@description('URL del Portal de desarrolladores')
output apimPortalUrl string = 'https://${apim.properties.portalUrl}'

@description('URL del Management endpoint')
output apimManagementUrl string = 'https://${apim.properties.managementApiUrl}'

@description('ID de la identidad administrada del sistema')
output apimPrincipalId string = apim.identity.principalId
