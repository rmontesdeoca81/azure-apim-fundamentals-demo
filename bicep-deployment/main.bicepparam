// ============================================================================
// Archivo de Parámetros para el Despliegue
// ============================================================================

using './main.bicep'

// ============================================================================
// PARÁMETROS REQUERIDOS - MODIFICA ESTOS VALORES
// ============================================================================

// Nombre del proyecto (3-10 caracteres, sin espacios)
param projectName = 'apidemo'

// Ambiente (dev/test/prod) - Usa 'dev' para demos
param environment = 'dev'

// ⚠️ IMPORTANTE: Email del administrador de APIM (REQUERIDO - CAMBIA ESTO)
param apimPublisherEmail = 'reynaldom@microsoft.com'  // ← EDITA AQUÍ

// Nombre de la organización
param apimPublisherName = 'Demo Organization'

// Credenciales SQL (solo si habilitas SQL MI en Fase 2)
param sqlAdminUsername = 'sqladmin'
param sqlAdminPassword = 'P@ssw0rd1234!Complex' // ⚠️ Cambiar en producción

// ============================================================================
// CONFIGURACIÓN DE COMPONENTES
// ============================================================================

// SKU de API Management
// 'Developer' = ~$50/mes (sin SLA, para dev/test)
// 'Premium' = ~$2,900/mes (producción, multi-region, VNet)
param apimSku = 'Developer'

// IP permitida para acceso (tu IP pública o '*' para todas)
// Obtén tu IP en: https://whatismyipaddress.com/
param allowedSourceIP = '*'

// ============================================================================
// COMPONENTES OPCIONALES (ALTO COSTO/TIEMPO)
// ============================================================================

// DDoS Protection Plan (~$2,944/mes) - NO recomendado para demo
param enableDDoSProtection = false

// SQL Managed Instance (~$700/mes, tarda ~4 horas en desplegar)
param enableSqlMI = false

// App Service Environment (~$1,000/mes)
param enableASE = false

// Azure Kubernetes Service (costo variable, ~$150-300/mes para demo)
param enableAKS = true

// ============================================================================
// TAGS
// ============================================================================

param tags = {
  Environment: 'Development'
  Project: 'Azure Fundamentals Demo'
  Owner: 'TU_NOMBRE'
  CostCenter: 'IT-Training'
  ExpirationDate: '2025-12-31'
}
