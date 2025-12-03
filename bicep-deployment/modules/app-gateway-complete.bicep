// ============================================================================
// MÓDULO: CONFIGURACIÓN COMPLETA DE APPLICATION GATEWAY
// Incluye WAF Policy, Backend Pools, HTTP Settings, Listeners y Routing Rules
// ============================================================================

@description('Ubicación de los recursos')
param location string

@description('Nombre del Application Gateway')
param appGatewayName string

@description('ID de la subnet para Application Gateway')
param subnetId string

@description('IP privada de APIM')
param apimPrivateIP string

@description('IP permitida para acceso (opcional, usar * para permitir todo)')
param allowedSourceIP string = '*'

@description('Tags para los recursos')
param tags object

@description('SKU del Application Gateway')
param skuName string = 'WAF_v2'

@description('Tier del Application Gateway')
param skuTier string = 'WAF_v2'

@description('Capacidad mínima (autoscaling)')
param minCapacity int = 1

@description('Capacidad máxima (autoscaling)')
param maxCapacity int = 3

// ============================================================================
// RECURSO: IP PÚBLICA
// ============================================================================

resource publicIP 'Microsoft.Network/publicIPAddresses@2023-09-01' = {
  name: '${appGatewayName}-pip'
  location: location
  tags: tags
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
    publicIPAddressVersion: 'IPv4'
    dnsSettings: {
      domainNameLabel: toLower('${appGatewayName}-${uniqueString(resourceGroup().id)}')
    }
  }
}

// ============================================================================
// RECURSO: WAF POLICY
// ============================================================================

resource wafPolicy 'Microsoft.Network/ApplicationGatewayWebApplicationFirewallPolicies@2023-09-01' = {
  name: '${appGatewayName}-wafpolicy'
  location: location
  tags: tags
  properties: {
    policySettings: {
      mode: 'Detection'
      state: 'Enabled'
      maxRequestBodySizeInKb: 128
      fileUploadLimitInMb: 100
      requestBodyCheck: true
    }
    managedRules: {
      managedRuleSets: [
        {
          ruleSetType: 'OWASP'
          ruleSetVersion: '3.2'
        }
        {
          ruleSetType: 'Microsoft_BotManagerRuleSet'
          ruleSetVersion: '1.0'
        }
      ]
    }
    customRules: [
      {
        name: 'BlockInvalidPaths'
        priority: 100
        ruleType: 'MatchRule'
        action: 'Block'
        matchConditions: [
          {
            matchVariables: [
              {
                variableName: 'RequestUri'
              }
            ]
            operator: 'Contains'
            matchValues: [
              '../'
              '/..'
              '%2e%2e'
            ]
            transforms: [
              'UrlDecode'
              'Lowercase'
            ]
            negationConditon: false
          }
        ]
      }
      {
        name: 'RateLimitRule'
        priority: 200
        ruleType: 'RateLimitRule'
        action: 'Block'
        rateLimitDuration: 'OneMin'
        rateLimitThreshold: 100
        matchConditions: [
          {
            matchVariables: [
              {
                variableName: 'RemoteAddr'
              }
            ]
            operator: 'IPMatch'
            matchValues: [
              '0.0.0.0/0'
              '::/0'
            ]
            negationConditon: false
          }
        ]
      }
    ]
  }
}

// ============================================================================
// RECURSO: APPLICATION GATEWAY
// ============================================================================

resource appGateway 'Microsoft.Network/applicationGateways@2023-09-01' = {
  name: appGatewayName
  location: location
  tags: tags
  properties: {
    sku: {
      name: skuName
      tier: skuTier
    }
    autoscaleConfiguration: {
      minCapacity: minCapacity
      maxCapacity: maxCapacity
    }
    firewallPolicy: {
      id: wafPolicy.id
    }
    gatewayIPConfigurations: [
      {
        name: 'appGatewayIpConfig'
        properties: {
          subnet: {
            id: subnetId
          }
        }
      }
    ]
    frontendIPConfigurations: [
      {
        name: 'appGatewayFrontendIP'
        properties: {
          publicIPAddress: {
            id: publicIP.id
          }
        }
      }
    ]
    frontendPorts: [
      {
        name: 'port-80'
        properties: {
          port: 80
        }
      }
      {
        name: 'port-443'
        properties: {
          port: 443
        }
      }
    ]
    backendAddressPools: [
      {
        name: 'apim-backend-pool'
        properties: {
          backendAddresses: [
            {
              ipAddress: apimPrivateIP
            }
          ]
        }
      }
    ]
    backendHttpSettingsCollection: [
      {
        name: 'apim-backend-settings'
        properties: {
          port: 443
          protocol: 'Https'
          cookieBasedAffinity: 'Disabled'
          pickHostNameFromBackendAddress: false
          hostName: 'apidemo-dev-apim.azure-api.net'
          requestTimeout: 30
          probe: {
            id: resourceId('Microsoft.Network/applicationGateways/probes', appGatewayName, 'apim-health-probe')
          }
        }
      }
    ]
    httpListeners: [
      {
        name: 'appGatewayHttpListener'
        properties: {
          frontendIPConfiguration: {
            id: resourceId('Microsoft.Network/applicationGateways/frontendIPConfigurations', appGatewayName, 'appGatewayFrontendIP')
          }
          frontendPort: {
            id: resourceId('Microsoft.Network/applicationGateways/frontendPorts', appGatewayName, 'port-80')
          }
          protocol: 'Http'
        }
      }
    ]
    requestRoutingRules: [
      {
        name: 'apim-routing-rule'
        properties: {
          ruleType: 'PathBasedRouting'
          priority: 100
          httpListener: {
            id: resourceId('Microsoft.Network/applicationGateways/httpListeners', appGatewayName, 'appGatewayHttpListener')
          }
          urlPathMap: {
            id: resourceId('Microsoft.Network/applicationGateways/urlPathMaps', appGatewayName, 'api-path-map')
          }
        }
      }
    ]
    urlPathMaps: [
      {
        name: 'api-path-map'
        properties: {
          defaultBackendAddressPool: {
            id: resourceId('Microsoft.Network/applicationGateways/backendAddressPools', appGatewayName, 'apim-backend-pool')
          }
          defaultBackendHttpSettings: {
            id: resourceId('Microsoft.Network/applicationGateways/backendHttpSettingsCollection', appGatewayName, 'apim-backend-settings')
          }
          pathRules: [
            {
              name: 'math-path'
              properties: {
                paths: [
                  '/math/*'
                ]
                backendAddressPool: {
                  id: resourceId('Microsoft.Network/applicationGateways/backendAddressPools', appGatewayName, 'apim-backend-pool')
                }
                backendHttpSettings: {
                  id: resourceId('Microsoft.Network/applicationGateways/backendHttpSettingsCollection', appGatewayName, 'apim-backend-settings')
                }
              }
            }
            {
              name: 'aks-path'
              properties: {
                paths: [
                  '/aks/*'
                ]
                backendAddressPool: {
                  id: resourceId('Microsoft.Network/applicationGateways/backendAddressPools', appGatewayName, 'apim-backend-pool')
                }
                backendHttpSettings: {
                  id: resourceId('Microsoft.Network/applicationGateways/backendHttpSettingsCollection', appGatewayName, 'apim-backend-settings')
                }
              }
            }
            {
              name: 'echo-path'
              properties: {
                paths: [
                  '/echo/*'
                ]
                backendAddressPool: {
                  id: resourceId('Microsoft.Network/applicationGateways/backendAddressPools', appGatewayName, 'apim-backend-pool')
                }
                backendHttpSettings: {
                  id: resourceId('Microsoft.Network/applicationGateways/backendHttpSettingsCollection', appGatewayName, 'apim-backend-settings')
                }
              }
            }
          ]
        }
      }
    ]
    probes: [
      {
        name: 'apim-health-probe'
        properties: {
          protocol: 'Https'
          host: 'apidemo-dev-apim.azure-api.net'
          path: '/status-0123456789abcdef'
          interval: 30
          timeout: 30
          unhealthyThreshold: 3
          pickHostNameFromBackendHttpSettings: false
          minServers: 0
          match: {
            statusCodes: [
              '200-399'
            ]
          }
        }
      }
    ]
    enableHttp2: true
  }
}

// ============================================================================
// RECURSO: DIAGNOSTIC SETTINGS
// ============================================================================

resource diagnosticSettings 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: '${appGatewayName}-diagnostics'
  scope: appGateway
  properties: {
    logs: [
      {
        category: 'ApplicationGatewayAccessLog'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: 30
        }
      }
      {
        category: 'ApplicationGatewayPerformanceLog'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: 30
        }
      }
      {
        category: 'ApplicationGatewayFirewallLog'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: 30
        }
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
        retentionPolicy: {
          enabled: true
          days: 30
        }
      }
    ]
  }
}

// ============================================================================
// OUTPUTS
// ============================================================================

output publicIPAddress string = publicIP.properties.ipAddress
output publicIPFQDN string = publicIP.properties.dnsSettings.fqdn
output appGatewayId string = appGateway.id
output wafPolicyId string = wafPolicy.id
