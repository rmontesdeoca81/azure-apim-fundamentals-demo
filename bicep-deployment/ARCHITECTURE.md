# Arquitectura de Referencia - Protección de APIs

## Diagrama de la Arquitectura

```mermaid
graph TB
    subgraph Internet
        EXT[Clientes Externos]
        INT[Clientes Internos]
    end
    
    subgraph "Azure Virtual Network (10.0.0.0/16)"
        subgraph "AG Subnet (10.0.2.0/24)"
            AGW[Application Gateway<br/>+ WAF v2<br/>Port 80/443]
            PIP[Public IP]
        end
        
        subgraph "APIM Subnet (10.0.1.0/24)"
            APIM[API Management<br/>Internal Mode<br/>Developer/Premium]
            APIM_PIP[Private IP]
        end
        
        subgraph "AKS Subnet (10.0.4.0/23)"
            AKS[Azure Kubernetes Service<br/>Backend Services]
        end
        
        subgraph "ASE Subnet (10.0.3.0/24)"
            ASE[App Service Environment<br/>IsolatedV2]
        end
        
        subgraph "SQL MI Subnet (10.0.6.0/24)"
            SQLMI[SQL Managed Instance<br/>Private Endpoint]
        end
    end
    
    subgraph "Seguridad"
        WAF[WAF Policy<br/>OWASP 3.2<br/>Bot Protection]
        NSG1[NSG - App Gateway]
        NSG2[NSG - APIM]
        NSG3[NSG - AKS]
        DDOS[DDoS Protection<br/>Opcional]
    end
    
    subgraph "Identidad y Acceso"
        MI1[Managed Identity<br/>APIM]
        MI2[Managed Identity<br/>AKS]
        KV[Key Vault<br/>Certificados]
    end
    
    subgraph "Monitoreo"
        LAWS[Log Analytics]
        APPINS[Application Insights]
        MON[Azure Monitor]
    end
    
    %% Conexiones Externas
    EXT -->|HTTPS| PIP
    PIP --> AGW
    INT -.->|Internal API| APIM
    
    %% Flujo de Application Gateway
    AGW -->|WAF Check| WAF
    WAF -->|/external/*| APIM
    WAF -->|/internal/*| APIM
    WAF -.->|Blocked| SINK[Sink Pool<br/>Dead End]
    
    %% Conexiones de APIM a Backends
    APIM -->|Backend Calls| AKS
    APIM -->|Backend Calls| ASE
    APIM -.->|Query| SQLMI
    
    %% Seguridad
    AGW -.->|Protected by| NSG1
    APIM -.->|Protected by| NSG2
    AKS -.->|Protected by| NSG3
    AGW -.->|Protected by| DDOS
    
    %% Identidad
    APIM -.->|Uses| MI1
    AKS -.->|Uses| MI2
    APIM -.->|Cert Storage| KV
    AGW -.->|Cert Storage| KV
    
    %% Monitoreo
    APIM -->|Logs| LAWS
    AGW -->|Logs| LAWS
    AKS -->|Logs| LAWS
    APIM -->|Metrics| APPINS
    LAWS --> MON
    
    %% Estilos
    classDef azure fill:#0078D4,stroke:#0078D4,color:#fff
    classDef security fill:#FF6B6B,stroke:#C92A2A,color:#fff
    classDef backend fill:#51CF66,stroke:#37B24D,color:#fff
    classDef monitor fill:#FFA94D,stroke:#F76707,color:#fff
    
    class AGW,APIM,AKS,ASE,SQLMI azure
    class WAF,NSG1,NSG2,NSG3,DDOS,KV security
    class MI1,MI2 backend
    class LAWS,APPINS,MON monitor
```

## Flujo de Tráfico

### 1. Tráfico Externo (Internet → APIs)
```mermaid
sequenceDiagram
    participant Client as Cliente Externo
    participant AG as Application Gateway
    participant WAF as Web Application Firewall
    participant APIM as API Management
    participant Backend as Backend Service (AKS/ASE)
    
    Client->>AG: HTTPS Request (api.domain.com/external/*)
    AG->>WAF: Security Check
    
    alt Request is Valid
        WAF->>APIM: Forward to APIM (Private IP)
        APIM->>APIM: Apply Policies (Auth, Rate Limit, etc.)
        APIM->>Backend: Call Backend Service
        Backend-->>APIM: Response
        APIM-->>AG: Response
        AG-->>Client: HTTPS Response
    else Request is Malicious
        WAF-->>Client: 403 Forbidden
    end
```

### 2. Tráfico Interno (VNET → APIs)
```mermaid
sequenceDiagram
    participant Internal as Cliente Interno (VNET)
    participant APIM as API Management
    participant Backend as Backend Service
    
    Internal->>APIM: Request (api.internal/internal/*)
    APIM->>APIM: Apply Internal Policies
    APIM->>Backend: Call Backend
    Backend-->>APIM: Response
    APIM-->>Internal: Response
```

### 3. Rutas Bloqueadas (Sink Pool)
```mermaid
sequenceDiagram
    participant Client as Cliente
    participant AG as Application Gateway
    participant Sink as Sink Pool (Dead End)
    
    Client->>AG: Request (api.domain.com/*)
    Note over AG: No coincide con /external/* ni /internal/*
    AG->>Sink: Route to Sink Pool
    Note over Sink: No backend configurado
    AG-->>Client: 502 Bad Gateway
```

## Componentes Clave

### 🌐 Virtual Network
- **Address Space**: 10.0.0.0/16
- **Subnets**:
  - Application Gateway: 10.0.2.0/24
  - API Management: 10.0.1.0/24
  - AKS: 10.0.4.0/23 (512 IPs para nodos)
  - ASE: 10.0.3.0/24
  - SQL MI: 10.0.6.0/24

### 🛡️ Application Gateway
- **SKU**: WAF_v2
- **Features**:
  - Web Application Firewall (OWASP 3.2)
  - Bot Protection
  - Geomatch Rules
  - Rate Limiting
  - URL Path-based Routing
  - Autoscaling (2-10 instances)

### 🔌 API Management
- **Mode**: Internal VNET
- **SKU**: Developer (demo) / Premium (producción)
- **Features**:
  - Virtual Network Integration
  - Private IP
  - API Versioning
  - Product Management
  - Subscription Keys
  - Policy Engine

### ☸️ Azure Kubernetes Service
- **Node Pool**: 2-5 nodes (autoscaling)
- **VM Size**: Standard_D2s_v3
- **Network**: Azure CNI
- **Features**:
  - Azure Policy Add-on
  - Key Vault Secrets Provider
  - Private Cluster Option

### 🔐 Seguridad

#### Network Security Groups
```
APIM NSG:
├── Inbound: AppGateway (443) ✅
├── Inbound: APIM Management (3443) ✅
├── Inbound: Load Balancer (6390) ✅
└── Outbound: Storage, SQL, KeyVault ✅

AppGW NSG:
├── Inbound: Internet (80, 443) ✅
├── Inbound: Gateway Manager (65200-65535) ✅
└── Inbound: Azure Load Balancer ✅

AKS NSG:
├── Inbound: APIM Subnet (80, 443) ✅
└── Outbound: Internet (for pulls) ✅
```

#### WAF Rules
- OWASP Core Rule Set 3.2
- Bot Protection (Good/Bad/Unknown bots)
- Custom Rules:
  - Block path traversal (../, ../../)
  - Rate limiting (100 req/min per IP)
  - Geolocation filtering

### 📊 Monitoreo y Observabilidad

```mermaid
graph LR
    APIM[API Management] -->|Logs| LAWS[Log Analytics]
    AGW[App Gateway] -->|Logs| LAWS
    AKS[AKS] -->|Logs| LAWS
    
    APIM -->|Metrics| APPINS[App Insights]
    AGW -->|Metrics| MON[Azure Monitor]
    
    LAWS --> ALERT[Alertas]
    MON --> ALERT
    
    LAWS --> DASH[Dashboards]
    
    classDef azure fill:#0078D4,stroke:#0078D4,color:#fff
    class APIM,AGW,AKS,LAWS,APPINS,MON azure
```

## Costos Mensuales Estimados

| Componente | SKU | Costo/Mes (USD) |
|------------|-----|-----------------|
| API Management | Developer | $50 |
| API Management | Premium | $2,900 |
| Application Gateway | WAF_v2 (2 inst) | $250 |
| AKS | 2x D2s_v3 | $150 |
| App Service Environment | IsolatedV2 | $1,000 |
| SQL Managed Instance | GP Gen5 4vCore | $700 |
| Virtual Network | Standard | $5 |
| DDoS Protection | Standard | $2,944 |
| **TOTAL (Demo)** | | **~$455** |
| **TOTAL (Full)** | | **~$7,944** |

## Referencias

- [Arquitectura de Referencia](https://learn.microsoft.com/azure/architecture/web-apps/api-management/architectures/protect-apis)
- [API Management VNet Integration](https://learn.microsoft.com/azure/api-management/api-management-using-with-vnet)
- [Application Gateway WAF](https://learn.microsoft.com/azure/web-application-firewall/ag/ag-overview)
- [AKS Network Concepts](https://learn.microsoft.com/azure/aks/concepts-network)
