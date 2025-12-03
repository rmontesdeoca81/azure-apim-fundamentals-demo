// ============================================================================
// MÓDULO: SQL MANAGED INSTANCE
// Despliega una instancia administrada de SQL Server
// NOTA: Este recurso tarda ~4 horas en desplegarse y tiene alto costo
// ============================================================================

@description('Ubicación de los recursos')
param location string

@description('Nombre del SQL Managed Instance')
param managedInstanceName string

@description('ID de la subnet de SQL MI')
param subnetId string

@description('Usuario administrador')
param administratorLogin string

@description('Contraseña del administrador')
@secure()
param administratorLoginPassword string

@description('Tags para los recursos')
param tags object

// ============================================================================
// RECURSO: SQL MANAGED INSTANCE
// ============================================================================

resource sqlMI 'Microsoft.Sql/managedInstances@2023-08-01-preview' = {
  name: managedInstanceName
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  sku: {
    name: 'GP_Gen5'
    tier: 'GeneralPurpose'
    family: 'Gen5'
    capacity: 4
  }
  properties: {
    administratorLogin: administratorLogin
    administratorLoginPassword: administratorLoginPassword
    subnetId: subnetId
    storageSizeInGB: 256
    vCores: 4
    licenseType: 'LicenseIncluded'
    publicDataEndpointEnabled: false
    minimalTlsVersion: '1.2'
    proxyOverride: 'Proxy'
    timezoneId: 'UTC'
  }
}

// ============================================================================
// OUTPUTS
// ============================================================================

@description('Nombre del SQL MI')
output sqlMIName string = sqlMI.name

@description('ID del SQL MI')
output sqlMIId string = sqlMI.id

@description('FQDN del SQL MI')
output sqlMIFqdn string = sqlMI.properties.fullyQualifiedDomainName

@description('ID del principal de la identidad del sistema')
output principalId string = sqlMI.identity.principalId
