// ============================================================================
// Azure Function App Module
// ============================================================================
// Creates Function App with Managed Identity for Storage Account access
// No storage keys used - complies with Azure Policy restrictions

@description('The name prefix for the Function App resources')
param functionAppName string

@description('Azure region for all resources')
param location string = resourceGroup().location

@description('Tags to apply to all resources')
param tags object = {}

@description('Storage Account name for Function App')
param storageAccountName string

@description('Application Insights Connection String')
param appInsightsConnectionString string = ''

@description('Subnet ID for VNet integration')
param subnetId string = ''

@description('Enable VNet integration')
param enableVnetIntegration bool = false

// ============================================================================
// Variables
// ============================================================================

var functionAppNameUnique = '${functionAppName}-${uniqueString(resourceGroup().id)}'
var appServicePlanName = '${functionAppName}-plan'

// ============================================================================
// App Service Plan (Elastic Premium EP1)
// ============================================================================
// Changed from Consumption to Premium to support Managed Identity for storage

resource appServicePlan 'Microsoft.Web/serverfarms@2023-01-01' = {
  name: appServicePlanName
  location: location
  tags: tags
  sku: {
    name: 'EP1'
    tier: 'ElasticPremium'
    size: 'EP1'
    family: 'EP'
  }
  kind: 'functionapp'
  properties: {
    reserved: true // Required for Linux
  }
}

// ============================================================================
// Function App with Managed Identity
// ============================================================================

resource functionApp 'Microsoft.Web/sites@2023-01-01' = {
  name: functionAppNameUnique
  location: location
  tags: tags
  kind: 'functionapp,linux'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    serverFarmId: appServicePlan.id
    reserved: true
    httpsOnly: true
    virtualNetworkSubnetId: enableVnetIntegration ? subnetId : null
    siteConfig: {
      linuxFxVersion: 'Python|3.11'
      appSettings: [
        // Storage Account - Managed Identity (no keys)
        {
          name: 'AzureWebJobsStorage__accountName'
          value: storageAccountName
        }
        {
          name: 'AzureWebJobsStorage__credential'
          value: 'managedidentity'
        }
        {
          name: 'AzureWebJobsStorage__blobServiceUri'
          value: 'https://${storageAccountName}.blob.${environment().suffixes.storage}'
        }
        {
          name: 'AzureWebJobsStorage__queueServiceUri'
          value: 'https://${storageAccountName}.queue.${environment().suffixes.storage}'
        }
        {
          name: 'AzureWebJobsStorage__tableServiceUri'
          value: 'https://${storageAccountName}.table.${environment().suffixes.storage}'
        }
        // Content storage - Using Run-From-Package (no content share needed)
        {
          name: 'WEBSITE_RUN_FROM_PACKAGE'
          value: '1'
        }
        {
          name: 'AzureWebJobsStorage__fileServiceUri'
          value: 'https://${storageAccountName}.file.${environment().suffixes.storage}'
        }
        // Function Runtime
        {
          name: 'FUNCTIONS_EXTENSION_VERSION'
          value: '~4'
        }
        {
          name: 'FUNCTIONS_WORKER_RUNTIME'
          value: 'python'
        }
        // Application Insights - Connection String (Microsoft managed, not user data)
        {
          name: 'APPLICATIONINSIGHTS_CONNECTION_STRING'
          value: !empty(appInsightsConnectionString) ? appInsightsConnectionString : ''
        }
        {
          name: 'AzureWebJobsFeatureFlags'
          value: 'EnableWorkerIndexing'
        }
      ]
      cors: {
        allowedOrigins: [
          '*'
        ]
      }
      ftpsState: 'Disabled'
      minTlsVersion: '1.2'
      http20Enabled: true
      functionAppScaleLimit: 200
      minimumElasticInstanceCount: 0
    }
  }
}

// ============================================================================
// Role Assignment: Storage Blob Data Owner
// ============================================================================

// Required for Function App to access Storage Account with Managed Identity
var storageBlobDataOwnerRoleId = 'b7e6dc6d-f1e8-4753-8033-0f276bb0955b'
var storageFileDataPrivilegedContributorRoleId = '69566ab7-960f-475b-8e7c-b3118f30c6bd'

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' existing = {
  name: storageAccountName
}

resource storageBlobRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(storageAccount.id, functionApp.id, storageBlobDataOwnerRoleId)
  scope: storageAccount
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', storageBlobDataOwnerRoleId)
    principalId: functionApp.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

resource storageFileRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(storageAccount.id, functionApp.id, storageFileDataPrivilegedContributorRoleId)
  scope: storageAccount
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', storageFileDataPrivilegedContributorRoleId)
    principalId: functionApp.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

// ============================================================================
// Outputs
// ============================================================================

@description('The name of the Function App')
output functionAppName string = functionApp.name

@description('The default hostname of the Function App')
output functionAppHostName string = functionApp.properties.defaultHostName

@description('The Function App URL')
output functionAppUrl string = 'https://${functionApp.properties.defaultHostName}'

@description('The Function App principal ID (Managed Identity)')
output functionAppPrincipalId string = functionApp.identity.principalId

@description('The App Service Plan ID')
output appServicePlanId string = appServicePlan.id

@description('The Function App resource ID')
output functionAppId string = functionApp.id
