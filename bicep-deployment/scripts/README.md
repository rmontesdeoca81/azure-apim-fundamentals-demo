# 🛠️ Scripts de Automatización

Esta carpeta contiene scripts para automatizar el despliegue, configuración, testing y demostración de la arquitectura.

---

## 📜 Scripts Disponibles

### 1️⃣ **pre-flight-check.ps1**
Verifica que todos los prerrequisitos estén cumplidos antes del despliegue.

**Uso:**
```powershell
# Verificación básica
.\scripts\pre-flight-check.ps1

# Con intento de corrección automática
.\scripts\pre-flight-check.ps1 -Fix
```

**Verifica:**
- PowerShell 7+
- Azure CLI instalado y actualizado
- Azure login activo
- Subscription habilitada
- Bicep CLI instalado
- Archivos requeridos presentes
- Email configurado en main.bicepparam
- Providers registrados
- Cuotas disponibles
- Espacio en disco
- Conectividad a Azure

**Tiempo:** ~2 minutos

---

### 2️⃣ **configure-apim-mocks.ps1**
Configura mock responses realistas en API Management para demostración sin backends reales.

**Uso:**
```powershell
.\scripts\configure-apim-mocks.ps1 -ResourceGroupName 'rg-apim-demo'

# Con nombre personalizado de APIM
.\scripts\configure-apim-mocks.ps1 -ResourceGroupName 'rg-apim-demo' -ApimServiceName 'mi-apim'
```

**Configura:**
- GET /api/users → Lista de 5 usuarios mock
- POST /api/orders → Crear orden mock con response 201
- GET /internal/api/data → Datos internos mock
- Rate limiting por operation
- CORS headers
- Response headers personalizados

**Tiempo:** ~5 minutos

---

### 3️⃣ **configure-aks-backend.ps1**
Despliega y configura AKS como backend de APIM (httpbin o Math API containerizada).

**Uso:**
```powershell
# Opción 1: httpbin (recomendado - más rápido)
.\scripts\configure-aks-backend.ps1 `
    -ResourceGroupName 'rg-apim-demo' `
    -Backend 'httpbin'

# Opción 2: Math API containerizada (requiere Docker + ACR)
.\scripts\configure-aks-backend.ps1 `
    -ResourceGroupName 'rg-apim-demo' `
    -Backend 'math-api'
```

**Funcionalidad:**
- Conecta al cluster AKS
- Despliega aplicación seleccionada (httpbin o math-api)
- Crea servicio ClusterIP
- Configura API en APIM apuntando a AKS
- Valida conectividad end-to-end

**Tiempo:** ~3 minutos (httpbin) | ~10 minutos (math-api con build)

---

### 4️⃣ **test-all-backends.ps1** ⭐
Suite completa de pruebas para TODOS los backends configurados en APIM.

**Uso:**
```powershell
# Prueba completa de todos los backends
.\scripts\test-all-backends.ps1 -ResourceGroupName 'rg-apim-demo'

# Omitir pruebas de AKS si no está desplegado
.\scripts\test-all-backends.ps1 `
    -ResourceGroupName 'rg-apim-demo' `
    -SkipAKS
```

**Prueba 3 niveles por cada backend:**

**Backend 1: Azure Function (Math API)**
- ✅ Directo a Function App
- ✅ A través de APIM
- ✅ A través de Application Gateway

**Backend 2: AKS (httpbin)**
- ✅ Pods en estado Running
- ✅ Servicio ClusterIP existe
- ✅ Conectividad interna (desde cluster)
- ✅ A través de APIM
- ✅ A través de Application Gateway
- ✅ Múltiples endpoints: /get, /status/200, /headers

**Backend 3: Mock APIs**
- ✅ External API: /users, /products
- ✅ Internal API: /orders, /inventory

**Reportes:**
- Total de pruebas ejecutadas
- ✅ Exitosas / ❌ Fallidas / ⏭️ Omitidas
- Tasa de éxito (%)
- URLs para pruebas manuales

**Tiempo:** ~5-8 minutos

---

### 5️⃣ **demo-presentation.ps1**
Script interactivo para ejecutar una demo guiada de la arquitectura ante clientes.

**Uso:**
```powershell
.\scripts\demo-presentation.ps1 -ResourceGroupName 'rg-apim-demo'

# Con nombres personalizados
.\scripts\demo-presentation.ps1 `
    -ResourceGroupName 'rg-apim-demo' `
    -ApimServiceName 'mi-apim' `
    -AppGatewayName 'mi-appgw'
```

**Incluye:**
1. Banner de bienvenida
2. Información de arquitectura desplegada
3. Credenciales y URLs
4. Demostración de seguridad WAF:
   - Request normal (200 OK)
   - SQL Injection bloqueado (403)
   - Sin subscription key (401)
5. Demostración de múltiples APIs:
   - GET /external/api/users
   - GET /internal/api/data
   - POST /external/api/orders
6. Rate limiting en acción (15 requests)
7. Apertura de dashboards en Azure Portal
8. Resumen final con siguiente fase

**Tiempo:** ~15 minutos (interactivo)

---

## 🔄 Flujo Recomendado

### Para Demo Completa (Fase 1 + Azure Function + AKS):

```powershell
# Paso 1: Verificar prerrequisitos
.\scripts\pre-flight-check.ps1 -Fix

# Paso 2: Desplegar infraestructura (desde raíz)
.\deploy.ps1 -ResourceGroupName 'rg-apim-demo' -Location 'eastus'

# Paso 3: Configurar mocks (si no se hizo automáticamente)
.\scripts\configure-apim-mocks.ps1 -ResourceGroupName 'rg-apim-demo'

# Paso 4: Configurar AKS backend (httpbin)
.\scripts\configure-aks-backend.ps1 -ResourceGroupName 'rg-apim-demo' -Backend 'httpbin'

# Paso 5: Validar TODOS los backends
.\scripts\test-all-backends.ps1 -ResourceGroupName 'rg-apim-demo'

# Paso 6: Ejecutar demo interactiva (opcional)
.\scripts\demo-presentation.ps1 -ResourceGroupName 'rg-apim-demo'

# Paso 7: Cleanup cuando termines (desde raíz)
.\cleanup.ps1 -ResourceGroupName 'rg-apim-demo'
```

### Para Demo Solo con Mocks (Fase 1 - Más Rápida):

```powershell
# 1. Pre-check
.\scripts\pre-flight-check.ps1 -Fix

# 2. Deploy (esperar 60 min)
.\deploy.ps1 -ResourceGroupName 'rg-apim-demo' -Location 'eastus'

# 3. Configurar mocks
.\scripts\configure-apim-mocks.ps1 -ResourceGroupName 'rg-apim-demo'

# 4. Test básico
.\test-architecture.ps1 -ResourceGroupName 'rg-apim-demo'

# 5. Cleanup
.\cleanup.ps1 -ResourceGroupName 'rg-apim-demo'
```

---

## 📋 Parámetros Comunes

Todos los scripts soportan estos parámetros:

| Parámetro | Tipo | Requerido | Default | Descripción |
|-----------|------|-----------|---------|-------------|
| `-ResourceGroupName` | string | Sí | - | Nombre del resource group |
| `-ApimServiceName` | string | No | `apidemo-apim` | Nombre del servicio APIM |
| `-AppGatewayName` | string | No | `apidemo-appgw` | Nombre del Application Gateway |

---

## 🎯 Ejemplos de Uso

### Ejemplo 1: Setup completo para demo
```powershell
# Nombre personalizado
$rg = "rg-cliente-demo"
$location = "eastus"

# Pre-check
.\scripts\pre-flight-check.ps1 -Fix

# Deploy (esperar 60 min)
.\deploy.ps1 -ResourceGroupName $rg -Location $location -ProjectName "clientedemo"

# Configurar mocks
.\scripts\configure-apim-mocks.ps1 -ResourceGroupName $rg -ApimServiceName "clientedemo-apim"

# Demo
.\scripts\demo-presentation.ps1 -ResourceGroupName $rg -ApimServiceName "clientedemo-apim" -AppGatewayName "clientedemo-appgw"
```

### Ejemplo 2: Re-configurar mocks después de cambios
```powershell
# Si modificaste políticas y quieres revertir a mocks
.\scripts\configure-apim-mocks.ps1 -ResourceGroupName 'rg-apim-demo'
```

### Ejemplo 3: Ejecutar solo parte de la demo
```powershell
# El script demo-presentation.ps1 es interactivo
# Presiona teclas para avanzar paso a paso
# Ctrl+C para detener en cualquier momento
```

---

## 🚨 Troubleshooting

### Script falla con "Access Denied"
```powershell
# Ejecutar PowerShell como Administrador
# O cambiar política de ejecución:
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
```

### "Az command not found"
```powershell
# Instalar Azure CLI
winget install -e --id Microsoft.AzureCLI

# O descargar desde: https://aka.ms/installazurecliwindows
```

### "APIM no encontrado"
```powershell
# Verificar que el nombre es correcto
az apim list --resource-group rg-apim-demo --query "[].{name:name}" -o table

# Usar el nombre correcto
.\scripts\configure-apim-mocks.ps1 -ResourceGroupName 'rg-apim-demo' -ApimServiceName 'nombre-correcto'
```

### "Certificado SSL inválido"
```powershell
# Los scripts ya incluyen -SkipCertificateCheck
# Si falla manualmente, agregarlo:
Invoke-RestMethod -Uri $url -SkipCertificateCheck
```

---

## 🔧 Personalización

### Modificar mock responses

Edita `configure-apim-mocks.ps1` sección de políticas:

```powershell
# Línea ~50: Modificar response de GET /users
$getUsersPolicy = @'
<policies>
    ...
    <set-body>@{
        return new JObject(
            // Agregar más usuarios aquí
            new JProperty("id", 6),
            new JProperty("name", "Nuevo Usuario"),
            ...
        ).ToString();
    }</set-body>
    ...
</policies>
'@
```

### Agregar nuevas validaciones en pre-flight-check

```powershell
# Línea ~100: Agregar nuevo check
Test-Requirement -Name "Mi Verificación" -Test {
    # Tu lógica aquí
    return $true # o $false
} -ErrorMessage "Error personalizado"
```

### Personalizar banner de demo

Edita `demo-presentation.ps1` línea ~30:

```powershell
Write-Host @"
    
    ╔═══════════════════════════════════════════════════════════════╗
    ║         MI BANNER PERSONALIZADO                               ║
    ╚═══════════════════════════════════════════════════════════════╝

"@ -ForegroundColor Cyan
```

---

## 📊 Salidas de los Scripts

### pre-flight-check.ps1
```
Exit Code 0: Todos los checks pasaron
Exit Code 1: Uno o más checks fallaron
```

### configure-apim-mocks.ps1
```
Éxito: "✅ Configuración completada"
Warning: "⚠️ No se pudo configurar..."
Error: "❌ API Management no encontrado"
```

### demo-presentation.ps1
```
Interactivo: Espera teclas del usuario
No retorna exit code específico
```

---

## 🔒 Seguridad

### Subscription Keys
Los scripts manejan subscription keys automáticamente pero **no las guardan en archivos**.

```powershell
# Las keys se obtienen en runtime:
$key = az apim subscription list ... --query "[0].primaryKey" -o tsv

# Nunca commitear keys en Git
# Ya incluido en .gitignore:
*.key
*.secret
```

### Credenciales SQL
Las credenciales en `main.bicepparam` son ejemplos.

**⚠️ En producción:**
- Usar Azure Key Vault
- Managed Identities
- Secrets aleatorios fuertes

---

## 📚 Referencias

- **Documentación principal:** `../README.md`
- **Plan de demo:** `../DEMO_PLAN.md`
- **Quick start:** `../QUICKSTART_DEMO.md`
- **Flujo de datos:** `../DATA_FLOW_GUIDE.md`

---

## ✅ Checklist

Antes de ejecutar demo:
- [ ] `pre-flight-check.ps1` pasa todos los checks
- [ ] Email configurado en `main.bicepparam`
- [ ] Despliegue completado exitosamente
- [ ] Mocks configurados
- [ ] Test suite pasó
- [ ] PowerShell con execution policy correcta
- [ ] Internet estable

Durante la demo:
- [ ] `demo-presentation.ps1` ejecutándose sin errores
- [ ] Azure Portal abierto en tabs
- [ ] Backup WiFi disponible

Después de la demo:
- [ ] Ejecutar `cleanup.ps1` si no continúas
- [ ] Exportar métricas y screenshots
- [ ] Recopilar feedback del cliente

---

**💡 Tip:** Ejecuta todos los scripts al menos una vez antes de la demo real para familiarizarte con el flujo.

¡Éxito con tu demo! 🚀
