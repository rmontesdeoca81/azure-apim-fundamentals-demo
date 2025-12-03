# Changelog

Todos los cambios notables en este proyecto serán documentados en este archivo.

El formato está basado en [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
y este proyecto adhiere a [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [2.0.0] - 2025-12-03

### 🎉 Implementación Completa de IaC

Este release marca la transformación completa del proyecto a Infrastructure as Code (IaC) usando Bicep.

### Added

- **Módulos Bicep Completos**:
  - `apim-configuration.bicep`: Configuración completa de APIM (APIs, backends, operations, policies)
  - `app-gateway-complete.bicep`: Application Gateway con WAF completo (policies, rules, probes)
  - `aks-httpbin-deployment.bicep`: Deployment automatizado de httpbin en AKS usando deployment scripts

- **Scripts de Deployment**:
  - `deploy-complete.ps1`: Script completo de deployment automatizado con validaciones
  - Soporte para `--what-if` y `--validate-only`
  - Deployment automático de Function App code
  - Configuración automática de Function Key en APIM

- **Documentación**:
  - `README.md` principal con guía completa de uso
  - `DEMO-GUIDE.md` para demostración a clientes
  - `CHANGELOG.md` para tracking de cambios
  - Arquitectura actualizada con diagramas ASCII

- **Configuración**:
  - `main.parameters.json`: Archivo de parámetros completo y documentado
  - `.gitignore`: Configuración para excluir archivos sensibles
  - `cleanup-obsolete-files.ps1`: Script para limpiar archivos antiguos

### Changed

- **Módulo de AKS**: Agregado role assignment automático para Network Contributor
- **Módulo de APIM**: 
  - Separado lógica de infraestructura (apim.bicep) de configuración (apim-configuration.bicep)
  - Agregadas todas las APIs, operations y policies necesarias
  - Configurados backends para Function App y AKS
- **Main template**: 
  - Integración completa de todos los módulos
  - Outputs expandidos con subscription key y URLs de acceso
  - Instrucciones de uso en outputs

### Fixed

- Corregidos dependsOn innecesarios en main.bicep
- Corregido output `aksClusterName` en módulo AKS (antes era `clusterName`)
- Corregida configuración de health probe en Application Gateway
- Corregidas path rules para todas las APIs (/math/*, /aks/*, /echo/*)

### Removed

- Archivos de documentación duplicados (ARCHITECTURE.md, DEMO_PLAN.md, etc.)
- Scripts obsoletos (deploy.ps1, test-architecture.ps1, cleanup.ps1)
- Archivo main.bicepparam (reemplazado por main.parameters.json)

## [1.0.0] - 2025-12-02

### Initial Release

- Deployment básico de APIM con VNet interno
- Application Gateway con WAF
- Azure Function con Math API
- AKS con httpbin (deployment manual)
- Scripts de testing (`test-all-backends.ps1`)
- Documentación básica

### Features

- Subscription key validation
- WAF con OWASP 3.2
- Rate limiting en APIM
- Diagnostic settings
- Log Analytics integration

## [Unreleased]

### Planned

- [ ] GitHub Actions workflow para CI/CD
- [ ] Terraform equivalent templates
- [ ] Multi-region deployment
- [ ] Custom domain con certificado SSL
- [ ] Azure Front Door integration
- [ ] Integración con Azure AD para autenticación
- [ ] Bicep registry modules
- [ ] Container Apps como alternativa a AKS
