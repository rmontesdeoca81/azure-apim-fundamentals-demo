// ============================================================================
// MÓDULO: AZURE KUBERNETES SERVICE (AKS)
// Despliega un cluster de AKS para backend services
// ============================================================================

@description('Ubicación de los recursos')
param location string

@description('Nombre del cluster AKS')
param clusterName string

@description('ID de la subnet de AKS')
param subnetId string

@description('Número de nodos')
param nodeCount int = 2

@description('Tamaño de las VMs de los nodos')
param vmSize string = 'Standard_D2s_v3'

@description('Tags para los recursos')
param tags object

// ============================================================================
// RECURSO: AKS CLUSTER
// ============================================================================

resource aks 'Microsoft.ContainerService/managedClusters@2024-09-02-preview' = {
  name: clusterName
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    dnsPrefix: clusterName
    agentPoolProfiles: [
      {
        name: 'nodepool1'
        count: nodeCount
        vmSize: vmSize
        osType: 'Linux'
        mode: 'System'
        type: 'VirtualMachineScaleSets'
        vnetSubnetID: subnetId
        enableAutoScaling: true
        minCount: 1
        maxCount: 5
      }
    ]
    networkProfile: {
      networkPlugin: 'azure'
      networkPolicy: 'azure'
      serviceCidr: '10.10.0.0/16'
      dnsServiceIP: '10.10.0.10'
      loadBalancerSku: 'standard'
    }
    apiServerAccessProfile: {
      enablePrivateCluster: false
    }
    addonProfiles: {
      azurepolicy: {
        enabled: true
      }
      azureKeyvaultSecretsProvider: {
        enabled: true
      }
    }
  }
}

// ============================================================================
// ROLE ASSIGNMENT: Contributor en la VNet para el service principal
// ============================================================================

// Obtener la VNet desde el subnet ID
var vnetId = substring(subnetId, 0, lastIndexOf(subnetId, '/subnets/'))

resource contributorRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(aks.id, vnetId, 'NetworkContributor')
  scope: resourceGroup()
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '4d97b98b-1d4f-4787-a291-c67834d212e7')
    principalId: aks.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

// ============================================================================
// OUTPUTS
// ============================================================================

@description('Nombre del cluster AKS')
output aksClusterName string = aks.name

@description('ID del cluster AKS')
output clusterId string = aks.id

@description('FQDN del cluster')
output clusterFqdn string = aks.properties.fqdn

@description('ID del principal de la identidad del sistema')
output principalId string = aks.identity.principalId
