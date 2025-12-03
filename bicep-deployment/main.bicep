// ============================================================================
// Main Bicep Template - Azure API Protection Architecture
// Demo para Azure Fundamentals - Arquitectura completa APIM + App Gateway
// ============================================================================

targetScope = 'resourceGroup'

// ============================================================================
// PARÁMETROS
// ============================================================================

@description('Nombre del proyecto (usado como prefijo para recursos)')
@minLength(3)
@maxLength(10)
param projectName string

@description('Ambiente de despliegue')
@allowed([
  'dev'
  'test'
  'prod'
])
param environment string = 'dev'

@description('Región de Azure para los recursos')
param location string = resourceGroup().location

@description('Dirección IP pública que tendrá acceso (tu IP para testing)')
param allowedSourceIP string = '*'

@description('Email del administrador de API Management')
param apimPublisherEmail string

@description('Nombre de la organización para API Management')
param apimPublisherName string

@description('SKU de API Management')
@allowed([
  'Developer'
  'Premium'
])
param apimSku string = 'Developer'

@description('Nombre de usuario admin SQL')
@secure()
param sqlAdminUsername string

@description('Contraseña admin SQL')
@secure()
param sqlAdminPassword string

@description('Habilitar Azure DDoS Protection Plan (costo adicional)')
param enableDDoSProtection bool = false

@description('Habilitar SQL Managed Instance (alto costo, tarda ~4 horas)')
param enableSqlMI bool = false

@description('Habilitar App Service Environment (alto costo)')
param enableASE bool = false

@description('Habilitar Azure Kubernetes Service')
param enableAKS bool = true

@description('Tags comunes para todos los recursos')
param tags object = {
  Environment: environment
  Project: projectName
  ManagedBy: 'Bicep'
  Purpose: 'Azure Fundamentals Demo'
}

// ============================================================================
// VARIABLES
// ============================================================================

var namingPrefix = '${projectName}-${environment}'
var vnetName = '${namingPrefix}-vnet'
var apimSubnetName = 'apim-subnet'
var appGwSubnetName = 'ag-subnet'
var aseSubnetName = 'ase-subnet'
var aksSubnetName = 'aks-subnet'
var sqlMiSubnetName = 'sqlmi-subnet'

// ============================================================================
// MÓDULO: RED VIRTUAL Y SUBNETS
// ============================================================================

module network 'modules/network.bicep' = {
  name: 'network-deployment'
  params: {
    location: location
    vnetName: vnetName
    vnetAddressPrefix: '10.0.0.0/16'
    apimSubnetName: apimSubnetName
    apimSubnetPrefix: '10.0.1.0/24'
    appGwSubnetName: appGwSubnetName
    appGwSubnetPrefix: '10.0.2.0/24'
    aseSubnetName: aseSubnetName
    aseSubnetPrefix: '10.0.3.0/24'
    aksSubnetName: aksSubnetName
    aksSubnetPrefix: '10.0.4.0/23'
    sqlMiSubnetName: sqlMiSubnetName
    sqlMiSubnetPrefix: '10.0.6.0/24'
    enableDDoSProtection: enableDDoSProtection
    enableASE: enableASE
    enableSqlMI: enableSqlMI
    enableAKS: enableAKS
    tags: tags
  }
}

// ============================================================================
// MÓDULO: API MANAGEMENT
// ============================================================================

module apim 'modules/apim.bicep' = {
  name: 'apim-deployment'
  params: {
    location: location
    apimName: '${namingPrefix}-apim'
    publisherEmail: apimPublisherEmail
    publisherName: apimPublisherName
    sku: apimSku
    subnetId: network.outputs.apimSubnetId
    tags: tags
  }
  dependsOn: [
    network
  ]
}

// ============================================================================
// MÓDULO: APPLICATION GATEWAY + WAF (Configuración completa)
// ============================================================================

module appGateway 'modules/app-gateway-complete.bicep' = {
  name: 'appgw-deployment'
  params: {
    location: location
    appGatewayName: '${namingPrefix}-appgw'
    subnetId: network.outputs.appGwSubnetId
    apimPrivateIP: apim.outputs.apimPrivateIP
    allowedSourceIP: allowedSourceIP
    skuName: 'WAF_v2'
    skuTier: 'WAF_v2'
    minCapacity: 1
    maxCapacity: 3
    tags: tags
  }
  dependsOn: [
    network
    apim
  ]
}

// ============================================================================
// MÓDULO: AZURE KUBERNETES SERVICE (Opcional)
// ============================================================================

module aks 'modules/aks.bicep' = if (enableAKS) {
  name: 'aks-deployment'
  params: {
    location: location
    clusterName: '${namingPrefix}-aks'
    subnetId: network.outputs.aksSubnetId
    nodeCount: 2
    vmSize: 'Standard_D2s_v3'
    tags: tags
  }
  dependsOn: [
    network
  ]
}

// ============================================================================
// MÓDULO: APP SERVICE ENVIRONMENT (Opcional - Alto costo)
// ============================================================================

module ase 'modules/ase.bicep' = if (enableASE) {
  name: 'ase-deployment'
  params: {
    location: location
    aseName: '${namingPrefix}-ase'
    subnetId: network.outputs.aseSubnetId
    tags: tags
  }
  dependsOn: [
    network
  ]
}

// ============================================================================
// MÓDULO: SQL MANAGED INSTANCE (Opcional - Alto costo y tiempo)
// ============================================================================

module sqlMI 'modules/sql-mi.bicep' = if (enableSqlMI) {
  name: 'sqlmi-deployment'
  params: {
    location: location
    managedInstanceName: '${namingPrefix}-sqlmi'
    subnetId: network.outputs.sqlMiSubnetId
    administratorLogin: sqlAdminUsername
    administratorLoginPassword: sqlAdminPassword
    tags: tags
  }
  dependsOn: [
    network
  ]
}

// ============================================================================
// MÓDULO: APPLICATION INSIGHTS
// ============================================================================

module appInsights 'modules/app-insights.bicep' = {
  name: 'appinsights-deployment'
  params: {
    location: location
    appInsightsName: '${namingPrefix}-ai'
    applicationType: 'web'
    tags: tags
  }
}

// ============================================================================
// MÓDULO: STORAGE ACCOUNT (para Function App)
// ============================================================================

module storageAccount 'modules/storage-account.bicep' = {
  name: 'storage-deployment'
  params: {
    location: location
    storageAccountName: '${namingPrefix}-func'
    sku: 'Standard_LRS'
    allowSharedKeyAccess: true
    tags: tags
  }
}

// ============================================================================
// MÓDULO: FUNCTION APP
// ============================================================================

module functionApp 'modules/function-app.bicep' = {
  name: 'functionapp-deployment'
  params: {
    location: location
    functionAppName: '${namingPrefix}-func'
    storageAccountName: storageAccount.outputs.storageAccountName
    appInsightsInstrumentationKey: appInsights.outputs.instrumentationKey
    appInsightsConnectionString: appInsights.outputs.connectionString
    subnetId: network.outputs.apimSubnetId
    enableVnetIntegration: false
    tags: tags
  }
}

// ============================================================================
// MÓDULO: DEPLOY HTTPBIN TO AKS (si AKS está habilitado)
// ============================================================================

module aksHttpbinDeployment 'modules/aks-httpbin-deployment.bicep' = if (enableAKS) {
  name: 'aks-httpbin-deployment'
  params: {
    location: location
    aksClusterName: enableAKS ? aks.outputs.aksClusterName : ''
    aksResourceGroup: resourceGroup().name
    tags: tags
  }
  dependsOn: [
    aks
  ]
}

// ============================================================================
// MÓDULO: CONFIGURACIÓN DE APIM (APIs, Backends, Policies)
// ============================================================================

module apimConfiguration 'modules/apim-configuration.bicep' = {
  name: 'apim-configuration'
  params: {
    apimName: apim.outputs.apimName
    functionAppName: functionApp.outputs.functionAppName
    functionAppHostName: functionApp.outputs.functionAppHostName
    aksLoadBalancerIP: enableAKS ? aksHttpbinDeployment.outputs.httpbinLoadBalancerIP : '10.0.4.39'
    enableAKS: enableAKS
  }
  dependsOn: [
    apim
    functionApp
    aksHttpbinDeployment
  ]
}

// ============================================================================
// OUTPUTS
// ============================================================================

@description('ID de la Virtual Network')
output vnetId string = network.outputs.vnetId

@description('Nombre del API Management')
output apimName string = apim.outputs.apimName

@description('URL del Gateway de API Management')
output apimGatewayUrl string = apim.outputs.apimGatewayUrl

@description('IP pública del Application Gateway')
output appGatewayPublicIP string = appGateway.outputs.publicIPAddress

@description('FQDN del Application Gateway')
output appGatewayFQDN string = appGateway.outputs.publicIPFQDN

@description('Nombre de la Function App')
output functionAppName string = functionApp.outputs.functionAppName

@description('URL de la Function App')
output functionAppUrl string = functionApp.outputs.functionAppUrl

@description('Hostname de la Function App')
output functionAppHostName string = functionApp.outputs.functionAppHostName

@description('IP del LoadBalancer de AKS (httpbin)')
output aksHttpbinIP string = enableAKS ? aksHttpbinDeployment.outputs.httpbinLoadBalancerIP : 'N/A'

@description('Subscription Key de APIM')
output apimSubscriptionKey string = apimConfiguration.outputs.subscriptionPrimaryKey

@description('Instrucciones de acceso')
output accessInstructions string = '''
🎯 ARQUITECTURA DESPLEGADA EXITOSAMENTE

📋 URLs de Acceso:
   - Application Gateway (Público): http://${appGateway.outputs.publicIPFQDN}
   - APIM Gateway URL: ${apim.outputs.apimGatewayUrl}
   - APIM Portal: ${apim.outputs.apimPortalUrl}
   - Function App: ${functionApp.outputs.functionAppUrl}

🔐 Seguridad:
   - WAF habilitado en Application Gateway (Detection mode)
   - APIM en modo VNET interno
   - NSGs configurados en todas las subnets
   - Subscription Key requerida para todas las APIs

📡 APIs Disponibles:
   - Math API: http://${appGateway.outputs.publicIPFQDN}/math/add?a=5&b=3&subscription-key=YOUR_KEY
   - AKS httpbin: http://${appGateway.outputs.publicIPFQDN}/aks/get?subscription-key=YOUR_KEY
   - Echo API: http://${appGateway.outputs.publicIPFQDN}/echo/hello?subscription-key=YOUR_KEY

🔑 Subscription Key: ${apimConfiguration.outputs.subscriptionPrimaryKey}

📊 Para gestionar los servicios:
   az apim show --name ${apim.outputs.apimName} --resource-group ${resourceGroup().name}
   az functionapp show --name ${functionApp.outputs.functionAppName} --resource-group ${resourceGroup().name}
   ${enableAKS ? 'az aks get-credentials --name ${aks.outputs.aksClusterName} --resource-group ${resourceGroup().name}' : ''}

🧪 Para probar la arquitectura:
   cd bicep-deployment/scripts
   .\\test-all-backends.ps1 -ResourceGroupName '${resourceGroup().name}' -SubscriptionKey '${apimConfiguration.outputs.subscriptionPrimaryKey}'
'''
