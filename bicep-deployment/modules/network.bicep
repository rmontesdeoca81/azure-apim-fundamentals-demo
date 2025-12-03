// ============================================================================
// MÓDULO: VIRTUAL NETWORK Y SUBNETS
// Despliega la red virtual con todas las subnets necesarias para la arquitectura
// ============================================================================

@description('Ubicación de los recursos')
param location string

@description('Nombre de la Virtual Network')
param vnetName string

@description('Prefijo de dirección de la VNet')
param vnetAddressPrefix string

// Parámetros de Subnets
@description('Nombre de la subnet de API Management')
param apimSubnetName string

@description('Prefijo de la subnet de API Management')
param apimSubnetPrefix string

@description('Nombre de la subnet de Application Gateway')
param appGwSubnetName string

@description('Prefijo de la subnet de Application Gateway')
param appGwSubnetPrefix string

@description('Nombre de la subnet de App Service Environment')
param aseSubnetName string

@description('Prefijo de la subnet de App Service Environment')
param aseSubnetPrefix string

@description('Nombre de la subnet de AKS')
param aksSubnetName string

@description('Prefijo de la subnet de AKS')
param aksSubnetPrefix string

@description('Nombre de la subnet de SQL Managed Instance')
param sqlMiSubnetName string

@description('Prefijo de la subnet de SQL Managed Instance')
param sqlMiSubnetPrefix string

@description('Habilitar DDoS Protection')
param enableDDoSProtection bool

@description('Habilitar subnet ASE')
param enableASE bool

@description('Habilitar subnet SQL MI')
param enableSqlMI bool

@description('Habilitar subnet AKS')
param enableAKS bool

@description('Tags para los recursos')
param tags object

// ============================================================================
// RECURSOS: NSGs
// ============================================================================

// NSG para API Management
resource apimNsg 'Microsoft.Network/networkSecurityGroups@2024-05-01' = {
  name: '${apimSubnetName}-nsg'
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'AllowAppGatewayToAPIM'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: appGwSubnetPrefix
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 100
          direction: 'Inbound'
        }
      }
      {
        name: 'AllowAPIMManagement'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '3443'
          sourceAddressPrefix: 'ApiManagement'
          destinationAddressPrefix: 'VirtualNetwork'
          access: 'Allow'
          priority: 110
          direction: 'Inbound'
        }
      }
      {
        name: 'AllowLoadBalancer'
        properties: {
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '6390'
          sourceAddressPrefix: 'AzureLoadBalancer'
          destinationAddressPrefix: 'VirtualNetwork'
          access: 'Allow'
          priority: 120
          direction: 'Inbound'
        }
      }
      {
        name: 'AllowAPIMToStorage'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: 'VirtualNetwork'
          destinationAddressPrefix: 'Storage'
          access: 'Allow'
          priority: 100
          direction: 'Outbound'
        }
      }
      {
        name: 'AllowAPIMToSQL'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '1433'
          sourceAddressPrefix: 'VirtualNetwork'
          destinationAddressPrefix: 'Sql'
          access: 'Allow'
          priority: 110
          direction: 'Outbound'
        }
      }
      {
        name: 'AllowAPIMToKeyVault'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: 'VirtualNetwork'
          destinationAddressPrefix: 'AzureKeyVault'
          access: 'Allow'
          priority: 120
          direction: 'Outbound'
        }
      }
    ]
  }
}

// NSG para Application Gateway
resource appGwNsg 'Microsoft.Network/networkSecurityGroups@2024-05-01' = {
  name: '${appGwSubnetName}-nsg'
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'AllowHTTPS'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 100
          direction: 'Inbound'
        }
      }
      {
        name: 'AllowHTTP'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '80'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 110
          direction: 'Inbound'
        }
      }
      {
        name: 'AllowGatewayManager'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '65200-65535'
          sourceAddressPrefix: 'GatewayManager'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 120
          direction: 'Inbound'
        }
      }
      {
        name: 'AllowAzureLoadBalancer'
        properties: {
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: 'AzureLoadBalancer'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 130
          direction: 'Inbound'
        }
      }
    ]
  }
}

// NSG para AKS
resource aksNsg 'Microsoft.Network/networkSecurityGroups@2024-05-01' = if (enableAKS) {
  name: '${aksSubnetName}-nsg'
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'AllowAPIMToAKS'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRanges: [
            '80'
            '443'
          ]
          sourceAddressPrefix: apimSubnetPrefix
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 100
          direction: 'Inbound'
        }
      }
    ]
  }
}

// NSG para ASE
resource aseNsg 'Microsoft.Network/networkSecurityGroups@2024-05-01' = if (enableASE) {
  name: '${aseSubnetName}-nsg'
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'AllowAPIMToASE'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRanges: [
            '80'
            '443'
          ]
          sourceAddressPrefix: apimSubnetPrefix
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 100
          direction: 'Inbound'
        }
      }
    ]
  }
}

// ============================================================================
// RECURSO: VIRTUAL NETWORK
// ============================================================================

resource vnet 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: vnetName
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [
        vnetAddressPrefix
      ]
    }
    enableDdosProtection: enableDDoSProtection
    subnets: [
      {
        name: apimSubnetName
        properties: {
          addressPrefix: apimSubnetPrefix
          networkSecurityGroup: {
            id: apimNsg.id
          }
          serviceEndpoints: [
            {
              service: 'Microsoft.Storage'
            }
            {
              service: 'Microsoft.Sql'
            }
            {
              service: 'Microsoft.KeyVault'
            }
          ]
          delegations: []
        }
      }
      {
        name: appGwSubnetName
        properties: {
          addressPrefix: appGwSubnetPrefix
          networkSecurityGroup: {
            id: appGwNsg.id
          }
          privateEndpointNetworkPolicies: 'Disabled'
          privateLinkServiceNetworkPolicies: 'Disabled'
        }
      }
      {
        name: aksSubnetName
        properties: {
          addressPrefix: aksSubnetPrefix
          networkSecurityGroup: enableAKS ? {
            id: aksNsg.id
          } : null
          serviceEndpoints: [
            {
              service: 'Microsoft.Storage'
            }
            {
              service: 'Microsoft.Sql'
            }
          ]
        }
      }
      {
        name: aseSubnetName
        properties: {
          addressPrefix: aseSubnetPrefix
          networkSecurityGroup: enableASE ? {
            id: aseNsg.id
          } : null
          delegations: enableASE ? [
            {
              name: 'Microsoft.Web/hostingEnvironments'
              properties: {
                serviceName: 'Microsoft.Web/hostingEnvironments'
              }
            }
          ] : []
        }
      }
      {
        name: sqlMiSubnetName
        properties: {
          addressPrefix: sqlMiSubnetPrefix
          delegations: enableSqlMI ? [
            {
              name: 'Microsoft.Sql/managedInstances'
              properties: {
                serviceName: 'Microsoft.Sql/managedInstances'
              }
            }
          ] : []
        }
      }
    ]
  }
}

// ============================================================================
// OUTPUTS
// ============================================================================

@description('ID de la Virtual Network')
output vnetId string = vnet.id

@description('Nombre de la Virtual Network')
output vnetName string = vnet.name

@description('ID de la subnet de API Management')
output apimSubnetId string = vnet.properties.subnets[0].id

@description('ID de la subnet de Application Gateway')
output appGwSubnetId string = vnet.properties.subnets[1].id

@description('ID de la subnet de AKS')
output aksSubnetId string = vnet.properties.subnets[2].id

@description('ID de la subnet de ASE')
output aseSubnetId string = vnet.properties.subnets[3].id

@description('ID de la subnet de SQL MI')
output sqlMiSubnetId string = vnet.properties.subnets[4].id
