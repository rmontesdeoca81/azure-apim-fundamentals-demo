// ============================================================================
// Storage Account Module
// ============================================================================
// Creates Storage Account with Managed Identity support (no keys)

@description('The name prefix for the storage account')
param storageAccountName string

@description('Azure region for all resources')
param location string = resourceGroup().location

@description('Tags to apply to all resources')
param tags object = {}

@description('Storage Account SKU')
@allowed([
  'Standard_LRS'
  'Standard_GRS'
  'Standard_RAGRS'
  'Standard_ZRS'
  'Premium_LRS'
])
param sku string = 'Standard_LRS'

@description('Enable hierarchical namespace (Data Lake Gen2)')
param enableHierarchicalNamespace bool = false

@description('Subnet ID for private endpoint')
param subnetId string = ''

@description('Enable private endpoint')
param enablePrivateEndpoint bool = false

@description('Allow shared key access (needed for Function App content share)')
param allowSharedKeyAccess bool = true

// ============================================================================
// Variables
// ============================================================================

var storageAccountNameUnique = '${toLower(replace(storageAccountName, '-', ''))}${uniqueString(resourceGroup().id)}'

// ============================================================================
// Storage Account
// ============================================================================

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: take(storageAccountNameUnique, 24)
  location: location
  tags: tags
  sku: {
    name: sku
  }
  kind: 'StorageV2'
  properties: {
    accessTier: 'Hot'
    supportsHttpsTrafficOnly: true
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
    allowSharedKeyAccess: allowSharedKeyAccess // Allow key access for Function App content share
    isHnsEnabled: enableHierarchicalNamespace
    networkAcls: {
      defaultAction: 'Allow'
      bypass: 'AzureServices'
    }
  }
}

// ============================================================================
// Blob Service
// ============================================================================

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' = {
  parent: storageAccount
  name: 'default'
  properties: {
    deleteRetentionPolicy: {
      enabled: true
      days: 7
    }
    containerDeleteRetentionPolicy: {
      enabled: true
      days: 7
    }
  }
}

// ============================================================================
// File Service for Function App Content Share
// ============================================================================

resource fileService 'Microsoft.Storage/storageAccounts/fileServices@2023-01-01' = {
  parent: storageAccount
  name: 'default'
  properties: {
    shareDeleteRetentionPolicy: {
      enabled: true
      days: 7
    }
  }
}

// ============================================================================
// Outputs
// ============================================================================

@description('The name of the storage account')
output storageAccountName string = storageAccount.name

@description('The resource ID of the storage account')
output storageAccountId string = storageAccount.id

@description('The primary endpoints of the storage account')
output storageAccountPrimaryEndpoints object = storageAccount.properties.primaryEndpoints

@description('The blob endpoint')
output blobEndpoint string = storageAccount.properties.primaryEndpoints.blob

@description('The file endpoint')
output fileEndpoint string = storageAccount.properties.primaryEndpoints.file
