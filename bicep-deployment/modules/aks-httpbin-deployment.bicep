// ============================================================================
// MÓDULO: DEPLOYMENT SCRIPT PARA AKS
// Despliega httpbin en AKS usando deployment script
// ============================================================================

@description('Ubicación de los recursos')
param location string

@description('Nombre del cluster AKS')
param aksClusterName string

@description('Resource group del cluster AKS')
param aksResourceGroup string

@description('Tags para los recursos')
param tags object

@description('Versión de kubectl a usar')
param kubectlVersion string = '1.28.0'

// ============================================================================
// IDENTIDAD GESTIONADA PARA DEPLOYMENT SCRIPT
// ============================================================================

resource deploymentIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'aks-deployment-identity'
  location: location
  tags: tags
}

// Asignar rol Contributor en AKS
resource aksContributorRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(aksClusterName, deploymentIdentity.id, 'Contributor')
  scope: resourceGroup()
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'b24988ac-6180-42a0-ab88-20f7382dd24c')
    principalId: deploymentIdentity.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

// ============================================================================
// DEPLOYMENT SCRIPT: DEPLOY HTTPBIN
// ============================================================================

resource deployHttpbin 'Microsoft.Resources/deploymentScripts@2023-08-01' = {
  name: 'deploy-httpbin-to-aks'
  location: location
  tags: tags
  kind: 'AzureCLI'
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${deploymentIdentity.id}': {}
    }
  }
  properties: {
    azCliVersion: '2.50.0'
    retentionInterval: 'P1D'
    timeout: 'PT30M'
    cleanupPreference: 'OnSuccess'
    scriptContent: '''
      #!/bin/bash
      set -e
      
      # Install kubectl
      az aks install-cli --client-version $KUBECTL_VERSION --install-location /usr/local/bin/kubectl
      
      # Get AKS credentials
      az aks get-credentials --resource-group $AKS_RESOURCE_GROUP --name $AKS_CLUSTER_NAME --overwrite-existing
      
      # Create httpbin deployment
      cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: httpbin
  labels:
    app: httpbin
spec:
  replicas: 2
  selector:
    matchLabels:
      app: httpbin
  template:
    metadata:
      labels:
        app: httpbin
    spec:
      containers:
      - name: httpbin
        image: kennethreitz/httpbin:latest
        ports:
        - containerPort: 80
          name: http
        resources:
          requests:
            memory: "64Mi"
            cpu: "100m"
          limits:
            memory: "128Mi"
            cpu: "200m"
        livenessProbe:
          httpGet:
            path: /get
            port: 80
          initialDelaySeconds: 10
          periodSeconds: 10
        readinessProbe:
          httpGet:
            path: /get
            port: 80
          initialDelaySeconds: 5
          periodSeconds: 5
---
apiVersion: v1
kind: Service
metadata:
  name: httpbin
  annotations:
    service.beta.kubernetes.io/azure-load-balancer-internal: "true"
spec:
  type: LoadBalancer
  selector:
    app: httpbin
  ports:
    - name: http
      protocol: TCP
      port: 80
      targetPort: 80
EOF
      
      # Wait for LoadBalancer IP
      echo "Waiting for LoadBalancer IP..."
      COUNTER=0
      MAX_ATTEMPTS=60
      while [ $COUNTER -lt $MAX_ATTEMPTS ]; do
        LB_IP=$(kubectl get svc httpbin -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null || echo "")
        if [ ! -z "$LB_IP" ]; then
          echo "LoadBalancer IP assigned: $LB_IP"
          echo "{\"loadBalancerIP\": \"$LB_IP\"}" > $AZ_SCRIPTS_OUTPUT_PATH
          exit 0
        fi
        echo "Attempt $COUNTER/$MAX_ATTEMPTS: Waiting for LoadBalancer IP..."
        sleep 5
        ((COUNTER++))
      done
      
      echo "ERROR: LoadBalancer IP not assigned after $MAX_ATTEMPTS attempts"
      exit 1
    '''
    environmentVariables: [
      {
        name: 'KUBECTL_VERSION'
        value: kubectlVersion
      }
      {
        name: 'AKS_RESOURCE_GROUP'
        value: aksResourceGroup
      }
      {
        name: 'AKS_CLUSTER_NAME'
        value: aksClusterName
      }
    ]
  }
  dependsOn: [
    aksContributorRole
  ]
}

// ============================================================================
// OUTPUTS
// ============================================================================

output httpbinLoadBalancerIP string = deployHttpbin.properties.outputs.loadBalancerIP
output deploymentStatus string = deployHttpbin.properties.provisioningState
