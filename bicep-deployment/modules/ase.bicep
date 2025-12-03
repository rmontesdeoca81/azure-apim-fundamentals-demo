// ============================================================================
// MÓDULO: APP SERVICE ENVIRONMENT v3
// Despliega un App Service Environment para aplicaciones aisladas
// ============================================================================

@description('Ubicación de los recursos')
param location string

@description('Nombre del App Service Environment')
param aseName string

@description('ID de la subnet del ASE')
param subnetId string

@description('Tags para los recursos')
param tags object

// ============================================================================
// RECURSO: APP SERVICE ENVIRONMENT v3
// ============================================================================

resource ase 'Microsoft.Web/hostingEnvironments@2024-04-01' = {
  name: aseName
  location: location
  tags: tags
  kind: 'ASEV3'
  properties: {
    virtualNetwork: {
      id: subnetId
    }
    internalLoadBalancingMode: 'Web, Publishing'
    zoneRedundant: false
  }
}

// App Service Plan en el ASE
resource appServicePlan 'Microsoft.Web/serverfarms@2024-04-01' = {
  name: '${aseName}-plan'
  location: location
  tags: tags
  sku: {
    name: 'I1v2'
    tier: 'IsolatedV2'
    capacity: 1
  }
  properties: {
    hostingEnvironmentProfile: {
      id: ase.id
    }
  }
}

// ============================================================================
// OUTPUTS
// ============================================================================

@description('Nombre del ASE')
output aseName string = ase.name

@description('ID del ASE')
output aseId string = ase.id

@description('ID del App Service Plan')
output appServicePlanId string = appServicePlan.id
