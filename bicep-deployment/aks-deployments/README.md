# 🚀 AKS Backend Configuration

Esta carpeta contiene los manifiestos de Kubernetes para desplegar aplicaciones en AKS como backends de APIM.

## 📦 Deployments Disponibles

### 1. httpbin (Recomendado para Demo)

**Archivo:** `httpbin-deployment.yaml`

**Qué despliega:**
- 2 réplicas de httpbin
- Service ClusterIP en puerto 80
- Health checks configurados
- Recursos limitados (128Mi RAM, 200m CPU)

**Endpoints disponibles:**
- `/get` - Echo GET request
- `/post` - Echo POST request
- `/status/{code}` - Retorna status code específico
- `/headers` - Muestra headers recibidos
- `/delay/{n}` - Simula latencia
- `/anything` - Echo de todo

**Ventajas:**
- ✅ Deploy inmediato (sin build)
- ✅ Múltiples endpoints para testing
- ✅ Perfecto para demos de WAF
- ✅ Sin dependencias externas

**Deploy:**
```powershell
kubectl apply -f httpbin-deployment.yaml
```

---

### 2. Math API Containerizada

**Archivo:** `math-api-deployment.yaml`

**Qué despliega:**
- 2 réplicas de Math API (Flask)
- Service ClusterIP en puerto 80
- Health endpoint `/health`
- Recursos: 256Mi RAM, 500m CPU

**Endpoints disponibles:**
- `/api/add?a=5&b=3` - Suma de dos números
- `/health` - Health check

**Ventajas:**
- ✅ Reutiliza tu código de Azure Function
- ✅ Mismo comportamiento que Function App
- ✅ Demuestra portabilidad de código

**Requisitos previos:**
1. Construir la imagen Docker
2. Subirla a Azure Container Registry (ACR)
3. Conectar AKS con ACR

**Build y Push:**
```powershell
# Desde la carpeta functions/
cd ..\functions

# Login a ACR
az acr login --name <TU_ACR_NAME>

# Build
docker build -t <TU_ACR_NAME>.azurecr.io/math-api:latest .

# Push
docker push <TU_ACR_NAME>.azurecr.io/math-api:latest

# Deploy
kubectl apply -f ..\bicep-deployment\aks-deployments\math-api-deployment.yaml
```

---

## 🚀 Quickstart - Deploy Automático

### Opción 1: httpbin (Más Rápido)

```powershell
# Desde la carpeta bicep-deployment/scripts/
.\configure-aks-backend.ps1 `
    -ResourceGroupName 'rg-apim-demo' `
    -Backend 'httpbin'
```

**Tiempo estimado:** 3 minutos

**Qué hace el script:**
1. ✅ Verifica que AKS existe
2. ✅ Obtiene credenciales kubectl
3. ✅ Despliega httpbin (2 pods)
4. ✅ Crea servicio ClusterIP
5. ✅ Configura API en APIM
6. ✅ Valida conectividad

---

### Opción 2: Math API (Requiere Docker)

```powershell
# 1. Build de la imagen (desde functions/)
cd ..\functions
docker build -t <ACR_NAME>.azurecr.io/math-api:latest -f Dockerfile .

# 2. Push a ACR
az acr login --name <ACR_NAME>
docker push <ACR_NAME>.azurecr.io/math-api:latest

# 3. Actualizar deployment YAML con tu ACR
# Edita: aks-deployments/math-api-deployment.yaml
# Línea 25: image: <TU_ACR_NAME>.azurecr.io/math-api:latest

# 4. Deploy automatizado
cd ..\bicep-deployment\scripts
.\configure-aks-backend.ps1 `
    -ResourceGroupName 'rg-apim-demo' `
    -Backend 'math-api'
```

**Tiempo estimado:** 10 minutos (incluyendo build)

---

## 🧪 Validación y Testing

### 1. Verificar pods desplegados

```powershell
# Ver pods
kubectl get pods -l app=httpbin

# Ver logs
kubectl logs -l app=httpbin --tail=50

# Describir pod
kubectl describe pod <POD_NAME>
```

### 2. Test directo al servicio (desde dentro del cluster)

```powershell
# Crear pod temporal con curl
kubectl run -it --rm debug --image=curlimages/curl --restart=Never -- sh

# Dentro del pod:
curl http://httpbin-service/get
curl http://httpbin-service/status/200
```

### 3. Test a través de APIM

```powershell
# Obtener APIM Gateway URL
$apimUrl = az apim show -g 'rg-apim-demo' -n 'apidemo-dev-apim' --query 'gatewayUrl' -o tsv

# Probar (requiere que APIM esté en la misma VNet que AKS)
curl "$apimUrl/aks/get"
curl "$apimUrl/aks/status/200"
```

### 4. Test a través de Application Gateway (público)

```powershell
# Obtener AppGW IP
$appGwIp = az network public-ip show `
    --name 'apidemo-dev-appgw-pip' `
    --resource-group 'rg-apim-demo' `
    --query 'ipAddress' -o tsv

# Probar (requiere configurar path rule en AppGW)
curl "http://$appGwIp/aks/get"
```

---

## 🏗️ Arquitectura de Red

Para que APIM pueda comunicarse con AKS, ambos deben estar en la misma VNet:

```
┌─────────────────────────────────────────────────────────┐
│ Virtual Network (10.0.0.0/16)                           │
│                                                         │
│  ┌──────────────────┐         ┌──────────────────┐    │
│  │ APIM Subnet      │────────▶│ AKS Subnet       │    │
│  │ 10.0.1.0/24      │         │ 10.0.2.0/24      │    │
│  │                  │         │                  │    │
│  │ APIM (Internal)  │         │ httpbin pods     │    │
│  │ 10.0.1.4         │         │ ClusterIP        │    │
│  └──────────────────┘         └──────────────────┘    │
│                                                         │
└─────────────────────────────────────────────────────────┘
```

**Verificar configuración:**

```powershell
# Ver subnets de la VNet
az network vnet subnet list `
    --resource-group 'rg-apim-demo' `
    --vnet-name 'apidemo-dev-vnet' `
    --query '[].{name:name, prefix:addressPrefix, delegations:delegations[].serviceName}' `
    -o table
```

---

## 🚨 Troubleshooting

### Problema: Pods no inician

```powershell
# Ver eventos del pod
kubectl describe pod <POD_NAME>

# Ver logs
kubectl logs <POD_NAME>

# Ver todos los eventos del namespace
kubectl get events --sort-by='.lastTimestamp'
```

### Problema: APIM no alcanza AKS

**Causas comunes:**
1. ❌ APIM y AKS en VNets diferentes
2. ❌ NSG bloqueando tráfico
3. ❌ APIM en modo External (necesita Internal)
4. ❌ Service name incorrecto en APIM backend

**Solución:**
```powershell
# Verificar que APIM está en Internal mode
az apim show -g 'rg-apim-demo' -n 'apidemo-dev-apim' `
    --query '{name:name, virtualNetworkType:virtualNetworkType, privateIPAddresses:privateIPAddresses}'

# Debe ser: virtualNetworkType: "Internal"

# Verificar NSG rules
az network nsg rule list `
    --resource-group 'rg-apim-demo' `
    --nsg-name 'apidemo-dev-nsg' `
    -o table
```

### Problema: Image pull error (Math API)

```powershell
# Verificar que AKS tiene acceso a ACR
az aks check-acr `
    --resource-group 'rg-apim-demo' `
    --name 'apidemo-dev-aks' `
    --acr '<ACR_NAME>.azurecr.io'

# Si falla, conectar AKS con ACR
az aks update `
    --resource-group 'rg-apim-demo' `
    --name 'apidemo-dev-aks' `
    --attach-acr '<ACR_NAME>'
```

---

## 📋 Checklist Pre-Demo

Antes de la demo, verifica:

- [ ] AKS cluster desplegado y running
- [ ] kubectl configurado y conectado
- [ ] Pods desplegados y en estado "Running"
- [ ] Service creado con ClusterIP
- [ ] APIM en modo Internal VNet
- [ ] APIM y AKS en la misma VNet
- [ ] API configurada en APIM
- [ ] Test directo al servicio funciona
- [ ] Test a través de APIM funciona (opcional si están en misma VNet)

---

## 💡 Tips para Demo

### Demo Simple (httpbin)
1. Mostrar pods en AKS portal
2. Hacer curl directo al servicio
3. Mostrar request/response en httpbin
4. Probar diferentes endpoints (/get, /post, /headers)
5. Demostrar health checks

### Demo Avanzada (Math API + Function)
1. Mostrar código Python (mismo en Function y AKS)
2. Probar Math API en Function App
3. Probar Math API en AKS
4. Comparar responses (misma estructura)
5. Demostrar portabilidad de código

---

## 📚 Referencias

- [Azure AKS Documentation](https://learn.microsoft.com/azure/aks/)
- [APIM + AKS Integration](https://learn.microsoft.com/azure/api-management/how-to-deploy-self-hosted-gateway-kubernetes)
- [httpbin Documentation](https://httpbin.org/)
- [Kubernetes Services](https://kubernetes.io/docs/concepts/services-networking/service/)

---

**✅ Configuración lista para demo!**

Para empezar:
```powershell
.\scripts\configure-aks-backend.ps1 -ResourceGroupName 'rg-apim-demo' -Backend 'httpbin'
```
