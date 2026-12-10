# Inventario de Activos Tecnológicos Institucionales

**Versión:** 1.0  
**Fecha:** 2026-12-07  
**Clasificación:** Uso Interno — Confidencial  
**Responsable de mantenimiento:** [PENDIENTE: Área de Infraestructura TI]  
**Aprobado por:** [PENDIENTE: CIO / Gerencia de Tecnología]

---

## Objeto y Alcance

Este documento establece el **Inventario Unificado de Activos Tecnológicos** de la institución. Su propósito es:

- Identificar, catalogar y clasificar todos los recursos tecnológicos (hardware, software, datos, servicios, integraciones).
- Proveer trazabilidad de responsable, criticidad, estado y ciclo de vida.
- Servir como fuente única para gestión de cambios, continuidad del negocio, auditoría y cumplimiento normativo.
- Estructurar la información para carga directa en **Excel** (hojas por dominio) o **PostgreSQL** (esquema relacional normalizado).

> **Convención de códigos únicos:** `DOM-XXX` (Dominios), `SRV-XXX` (Servidores), `APP-XXX` (Aplicaciones), `DB-XXX` (Bases de Datos), `SVC-XXX` (Servicios/Integraciones), `SEC-XXX` (Seguridad), `RES-XXX` (Responsables).

> **Estados:** `ACTIVO` | `EN_PRODUCCION` | `EN_PRUEBAS` | `DEPRECADO` | `BAJA_PLANIFICADA` | `FUERA_SERVICIO`.

> **Criticidad (según ISO 27001 / NIST):** `CRITICA` (negocio se detiene) | `ALTA` (impacto mayor) | `MEDIA` (impacto moderado) | `BAJA` (sin impacto directo en operación).

> **Campos obligatorios en negrita.** Campos con `PENDIENTE` requieren completarse antes de poner en producción el inventario.

---

## 1. Dominios y URLs

| Código | **Dominio / Subdominio** | **URL Completa** | **Proveedor DNS** | **Registrar** | **Fecha Vencimiento Dominio** | **Certificado SSL (Emisor / Vencimiento)** | **Tipo de Registro** | **IP Destino / CNAME** | **Entorno** | **Estado** | **Criticidad** | **Responsable (Código)** | **Observaciones** |
|--------|---------------------------|------------------|-------------------|---------------|-------------------------------|--------------------------------------------|----------------------|------------------------|-------------|------------|----------------|--------------------------|-------------------|
| DOM-001 | sinagersat.defensacivil.gob.bo | https://sinagersat.defensacivil.gob.bo | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE: Let's Encrypt / DigiCert / etc.] | A / CNAME | [PENDIENTE] | PRODUCCION | ACTIVO | CRITICA | RES-001 | Portal principal SINAGER-SAT |
| DOM-002 | api.climbat.net | https://api.climbat.net/api/v2 | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | A / CNAME | [PENDIENTE] | PRUEBAS | ACTIVO | ALTA | RES-001 | API de pruebas / capacitación |
| DOM-003 | sci-supporting-vienna-skins.trycloudflare.com | https://sci-supporting-vienna-skins.trycloudflare.com | Cloudflare Tunnel | Cloudflare | N/A (túnel dinámico) | Cloudflare (auto-renovado) | CNAME (túnel) | Dinámico | PRUEBAS/IA | ACTIVO | ALTA | RES-002 | Motor IA (RAG) — túnel efímero |
| DOM-004 | [PENDIENTE: dominio correos] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | MX / TXT / SPF / DKIM / DMARC | [PENDIENTE] | PRODUCCION | [PENDIENTE] | ALTA | RES-003 | Correo institucional |
| DOM-005 | [PENDIENTE: dominio almacenamiento] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | A / CNAME | [PENDIENTE] | PRODUCCION | [PENDIENTE] | MEDIA | RES-004 | Bucket / CDN / Storage |

> **Nota:** Agregar fila por cada subdominio (www, api, admin, staging, cdn, etc.). Incluir certificados wildcard y SAN.

---

## 2. Servidores

| Código | **Nombre / Hostname** | **IP Pública** | **IP Privada / VPC** | **Ubicación / Región / AZ** | **Proveedor / Hipervisor** | **Sistema Operativo** | **Versión SO** | **CPU (vCPU / Modelo)** | **RAM (GB)** | **Almacenamiento (GB / Tipo)** | **Servicios Alojados (Códigos APP/DB/SVC)** | **Entorno** | **Estado** | **Criticidad** | **Responsable (Código)** | **Backup / Snapshot** | **Monitoreo** | **Observaciones** |
|--------|------------------------|----------------|----------------------|-----------------------------|----------------------------|------------------------|----------------|-------------------------|--------------|-------------------------------|--------------------------------------------|-------------|------------|----------------|--------------------------|----------------------|--------------|-------------------|
| SRV-001 | [PENDIENTE: srv-prod-app] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE: DC / AWS us-east-1 / Azure] | [PENDIENTE: VMware / KVM / EC2 / VM Scale Set] | Ubuntu Server / Windows Server / RHEL | [PENDIENTE: 22.04 LTS / 2019 / 9] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE: SSD / NVMe / gp3] | APP-001, APP-002, SVC-001 | PRODUCCION | ACTIVO | CRITICA | RES-001 | Diario incremental / Semanal full | [PENDIENTE: Zabbix / Datadog / Prometheus] | [PENDIENTE] |
| SRV-002 | [PENDIENTE: srv-prod-db] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | Ubuntu Server / RHEL | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE: SSD + réplica] | DB-001, DB-002 | PRODUCCION | ACTIVO | CRITICA | RES-001 | Diario + PITR / Replica streaming | [PENDIENTE] | [PENDIENTE] |
| SRV-003 | [PENDIENTE: srv-test-app] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | Ubuntu Server | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | APP-001 (rama test) | PRUEBAS | ACTIVO | MEDIA | RES-002 | Semanal | [PENDIENTE] | [PENDIENTE] |
| SRV-004 | [PENDIENTE: srv-ia-rag] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE: GPU instance / Cloud Run / K8s] | Ubuntu Server / Container OS | [PENDIENTE] | [PENDIENTE: GPU A100 / T4] | [PENDIENTE] | [PENDIENTE: NVMe] | SVC-003 (RAG) | PRUEBAS/IA | ACTIVO | ALTA | RES-002 | Bajo demanda | [PENDIENTE] | Túnel Cloudflare dinámico |
| SRV-005 | [PENDIENTE: srv-correo] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE: Microsoft 365 / Google Workspace / On-prem Exchange] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | SVC-004 (SMTP/IMAP/ActiveSync) | PRODUCCION | ACTIVO | ALTA | RES-003 | Proveedor gestionado | Proveedor | [PENDIENTE] |

> **Nota:** Incluir balanceadores de carga (LB), firewalls de red, bastion hosts, jump servers, servidores de monitoreo/logs (ELK, Graylog, Loki), servidores de CI/CD (GitLab Runner, Jenkins, GitHub Actions self-hosted).

---

## 3. Aplicaciones

| Código | **Nombre** | **Descripción Funcional** | **Tecnologías (Framework / Lenguaje)** | **Frontend** | **Backend / API** | **URL Acceso** | **Repositorio (Git)** | **Rama / Tag Prod** | **Pipeline CI/CD** | **Entorno** | **Estado** | **Criticidad** | **Responsable Técnico (Código)** | **Responsable Funcional (Área)** | **Licencia / Costo** | **Observaciones** |
|--------|------------|----------------------------|----------------------------------------|--------------|-------------------|----------------|----------------------|---------------------|--------------------|-------------|------------|----------------|-------------------------------|----------------------------------|----------------------|-------------------|
| APP-001 | SINAGER-SAT (EDAN/RIDA) | Sistema de Reporte de Eventos Adversos — Evaluación de Daños y Análisis de Necesidades / Registro de Información de Daños | Flutter 3.50 / Dart 3.14 / Provider / sqflite / geolocator / flutter_map | Flutter (Android, iOS, Windows) | REST API v2 (PHP/Laravel o Node/Express o Python/FastAPI — [PENDIENTE]) | https://sinagersat.defensacivil.gob.bo / https://api.climbat.net/api/v2 | https://github.com/AGRIdigital-Climbat/RIDA-EDAN_app | v1.0.1 (tag) | GitHub Actions / Flutter build + Inno Setup | PRODUCCION / PRUEBAS | EN_PRODUCCION | CRITICA | RES-001 | VIDECI / UGR / RESP | Propietario (VIDECI) | Multiplataforma; instalador Windows .exe + APK Android |
| APP-002 | [PENDIENTE: Portal Web SINAGER-SAT] | Portal informativo y de gestión documental | [PENDIENTE: Astro / Next.js / Vue / React] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | PRODUCCION | [PENDIENTE] | ALTA | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] |
| APP-003 | [PENDIENTE: Motor IA / Asistente Jurídico] | RAG + LLM para consultas normativas | Python / FastAPI / LangChain / Vector DB | [PENDIENTE: Web / Flutter] | FastAPI + Groq / TryCloudflare tunnel | https://sci-supporting-vienna-skins.trycloudflare.com | [PENDIENTE: repo privado] | [PENDIENTE] | [PENDIENTE] | PRUEBAS/IA | ACTIVO | ALTA | RES-002 | Asesoría Jurídica | [PENDIENTE: Groq API + túnel] | Túnel efímero; requiere rebuild periódico |
| APP-004 | [PENDIENTE: Sistema de Gestión Documental / Repositorio] | Almacenamiento y versionado de PDFs, actas, reportes | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | PRODUCCION | [PENDIENTE] | MEDIA | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] |

> **Nota:** Separar por entorno (PROD / TEST / DEV) si comparten código base. Incluir apps móviles nativas/híbridas, portales web, microservicios, workers, jobs programados, bots.

---

## 4. Bases de Datos

| Código | **Nombre Lógico / Esquema** | **Motor** | **Versión** | **Servidor (Código SRV)** | **Puerto** | **Ubicación Física / Nube** | **Tamaño Actual (GB)** | **Crecimiento Estimado (GB/mes)** | **Política de Respaldos** | **Retención** | **Réplica / HA** | **Cifrado en Reposo** | **Cifrado en Tránsito** | **Entorno** | **Estado** | **Criticidad** | **Responsable (Código)** | **Observaciones** |
|--------|------------------------------|-----------|-------------|---------------------------|------------|-----------------------------|------------------------|-----------------------------------|---------------------------|---------------|------------------|------------------------|--------------------------|-------------|------------|----------------|--------------------------|-------------------|
| DB-001 | sinagersat_prod | PostgreSQL / MySQL / SQL Server | [PENDIENTE: 15 / 8.0 / 2019] | SRV-002 | 5432 / 3306 / 1433 | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | Diario full + WAL / binlog continuo (PITR) | 90 días full / 1 año incrementales | Streaming replica (1 standby) | Sí (LUKS / TDE / Transparent Data Encryption) | Sí (TLS 1.2+) | PRODUCCION | ACTIVO | CRITICA | RES-001 | Datos de formularios EDAN, usuarios, catálogos, auditoría |
| DB-002 | sinagersat_test | PostgreSQL / MySQL | [PENDIENTE] | SRV-003 | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | Diario full | 30 días | No | Sí | Sí | PRUEBAS | ACTIVO | MEDIA | RES-002 | Datos sintéticos / anonimizados para capacitación |
| DB-003 | rea_database (SQLite local) | SQLite 3 | 3.45+ | Local (dispositivo) | N/A (archivo) | Dispositivo usuario | ~50–500 MB | Variable | No aplica (offline-first; sync a servidor) | N/A | No | No (archivo local) | No (sync HTTPS) | PRODUCCION / PRUEBAS | ACTIVO | ALTA | RES-001 | BD local en app Flutter (sqflite); una por entorno (rea_database.db / rea_database_principal.db) |
| DB-004 | [PENDIENTE: Vector DB / IA] | Pinecone / Weaviate / Qdrant / pgvector | [PENDIENTE] | SRV-004 | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | Snapshot diario | 30 días | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | PRUEBAS/IA | ACTIVO | ALTA | RES-002 | Embeddings para RAG jurídico |

> **Nota:** Documentar users/roles, privilegios, extensiones (PostGIS, uuid-ossp, pg_trgm), particionamiento, índices críticos, vacuum/analyze schedule.

---

## 5. Servicios e Integraciones

| Código | **Nombre del Servicio** | **Tipo** | **Proveedor / Origen** | **Endpoint / URL** | **Autenticación** | **Protocolo** | **Frecuencia / Trigger** | **Datos Intercambiados** | **Aplicaciones Consumidoras (Códigos APP)** | **Entorno** | **Estado** | **Criticidad** | **Responsable (Código)** | **SLA / Disponibilidad** | **Coste Mensual / Anual** | **Observaciones** |
|--------|--------------------------|----------|------------------------|--------------------|-------------------|---------------|--------------------------|--------------------------|--------------------------------------------|-------------|------------|----------------|--------------------------|---------------------------|---------------------------|-------------------|
| SVC-001 | API SINAGER-SAT Oficial | REST API | Interno (VIDECI) | https://sinagersat.defensacivil.gob.bo/api/v2 | Bearer JWT | HTTPS/JSON | On-demand (app → server) | Usuarios, formularios, catálogos, fotos, sync, firmas | APP-001 | PRODUCCION | ACTIVO | CRITICA | RES-001 | 99.5% / 24x7 | Interno | Endpoints: /auth, /edan, /repositorio, /firma-digital, /shared |
| SVC-002 | API SINAGER-SAT Pruebas | REST API | Externo (Climbat) | https://api.climbat.net/api/v2 | Bearer JWT | HTTPS/JSON | On-demand | Mismos que oficial (datos de prueba) | APP-001 | PRUEBAS | ACTIVO | ALTA | RES-001 | 99% / horario laboral | [PENDIENTE] | Switch en app: Pruebas/Oficial cambia BD local y endpoint |
| SVC-003 | Motor IA (RAG Jurídico) | HTTP / WebSocket | Externo (TryCloudflare tunnel) | https://sci-supporting-vienna-skins.trycloudflare.com | API Key (header) + túnel | HTTPS/JSON | On-demand (usuario pregunta) | Consultas legales, embeddings, respuestas generadas | APP-003 | PRUEBAS/IA | ACTIVO | ALTA | RES-002 | Best-effort (túnel dinámico) | Groq API + túnel | Túnel cambia cada reinicio; requiere actualización de URL en build |
| SVC-004 | Asistente Llenado IA (Groq) | REST API | Externo (Groq) | https://api.groq.com/openai/v1 | Bearer (GROQ_API_KEY) | HTTPS/JSON | On-demand (voz/texto) | Completado automático de campos EDAN | APP-001 | PRODUCCION / PRUEBAS | ACTIVO | MEDIA | RES-001 | Según plan Groq | [PENDIENTE: tokens/mes] | Build-time `--dart-define=GROQ_API_KEY=...` |
| SVC-005 | Correo Institucional | SMTP / IMAP / Exchange / Graph API | [PENDIENTE: Microsoft 365 / Google Workspace] | [PENDIENTE: smtp.office365.com / imap.gmail.com] | OAuth2 / App Password | SMTP/IMAP/HTTPS | Event-driven (notificaciones, recupero clave) | Credenciales, alertas, reportes | APP-001, APP-002 | PRODUCCION | ACTIVO | ALTA | RES-003 | 99.9% | Licencia M365/GW | Plantillas HTML, DKIM/SPF/DMARC configurados |
| SVC-006 | Almacenamiento Objetos / CDN | S3-compatible / Blob Storage / CDN | [PENDIENTE: AWS S3 / Azure Blob / MinIO / Cloudflare R2] | [PENDIENTE] | Access Key + Secret / SAS Token / OIDC | HTTPS/S3 API | On-demand (subida/bajada fotos, PDFs) | Fotos evidencia, documentos repositorio, backups | APP-001, APP-002, APP-004 | PRODUCCION | [PENDIENTE] | ALTA | RES-004 | 99.9% | [PENDIENTE] | Versionado, lifecycle (IA/Glacier), CORS configurado |
| SVC-007 | Autenticación / SSO | OIDC / SAML / LDAP | [PENDIENTE: Azure AD / Keycloak / Auth0 / Google] | [PENDIENTE] | Client ID + Secret / Certificate | HTTPS/OIDC | Login, token refresh | Identity tokens, roles, permisos | APP-001, APP-002 | PRODUCCION | [PENDIENTE] | CRITICA | RES-001 | 99.9% | [PENDIENTE] | Mapeo roles: 6=UGR, 7=RESP, full_access=admin |
| SVC-008 | Monitoreo / Logs / APM | SaaS / On-prem | [PENDIENTE: Datadog / New Relic / Grafana Cloud / ELK / Loki] | [PENDIENTE] | API Key / Agent | HTTPS / Syslog / OTLP | Continuo (streams) | Métricas, trazas, logs, alertas | Todos | PRODUCCION | [PENDIENTE] | ALTA | RES-001 | 99.9% | [PENDIENTE] | Dashboards por app/servidor; alertas PagerDuty/Slack/Email |
| SVC-009 | CI/CD | SaaS / Self-hosted | GitHub Actions / GitLab CI / Jenkins | [PENDIENTE] | Token / SSH Key | HTTPS/SSH | Push / PR / Schedule / Manual | Artefactos (APK, .exe, Docker images), test reports | APP-001, APP-002, APP-003 | PRODUCCION / PRUEBAS | ACTIVO | ALTA | RES-001 | 99.5% | Minutos GitHub Actions | Secrets: RAG_API_KEY, GROQ_API_KEY, keystore passwords |

> **Nota:** Incluir webhooks entrantes/salientes, colas de mensajes (RabbitMQ, Kafka, SQS), servicios de notificaciones push (FCM, APNs, OneSignal), DNS gestionado, WAF, DDoS protection.

---

## 6. Seguridad

| Código | **Activo / Control** | **Tipo** | **Descripción / Alcance** | **Proveedor / Herramienta** | **Estado** | **Criticidad** | **Responsable (Código)** | **Fecha Última Revisión** | **Próxima Revisión** | **Evidencia / Certificación** | **Observaciones** |
|--------|----------------------|----------|---------------------------|----------------------------|------------|----------------|--------------------------|---------------------------|----------------------|-------------------------------|-------------------|
| SEC-001 | Certificado SSL sinagersat.defensacivil.gob.bo | Certificado X.509 | Dominio principal producción | [PENDIENTE: DigiCert / Let's Encrypt / Sectigo] | ACTIVO | CRITICA | RES-001 | [PENDIENTE] | [PENDIENTE: 90 días (LE) / 1 año (pago)] | [PENDIENTE: CRT + Chain] | Renovación automática (certbot / ACME) |
| SEC-002 | Certificado SSL api.climbat.net | Certificado X.509 | API pruebas | [PENDIENTE] | ACTIVO | ALTA | RES-001 | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] |
| SEC-003 | Certificado SSL túnel Cloudflare (RAG) | Certificado X.509 | Motor IA | Cloudflare (auto) | ACTIVO | ALTA | RES-002 | N/A (gestionado por Cloudflare) | N/A | Cloudflare Dashboard | Expira con el túnel |
| SEC-004 | Firewall Perimetral / Security Groups | Red | Reglas ingress/egress por servidor/servicio | [PENDIENTE: AWS SG / Azure NSG / pfSense / FortiGate / iptables] | ACTIVO | CRITICA | RES-001 | [PENDIENTE] | Trimestral | [PENDIENTE: Export rules] | Deny-by-default; solo puertos 443, 22 (bastion), 5432 (réplica) |
| SEC-005 | WAF / DDoS Protection | Aplicación | Protección capa 7 | [PENDIENTE: Cloudflare / AWS Shield / Azure Front Door / ModSecurity] | [PENDIENTE] | ALTA | RES-001 | [PENDIENTE] | Semestral | [PENDIENTE] | Rate limiting en /auth/login, /api/* |
| SEC-006 | Gestión de Secretos | Vault / Secret Manager | API Keys, DB passwords, JWT secrets, keystore passwords | [PENDIENTE: HashiCorp Vault / AWS Secrets Manager / Azure Key Vault / GitHub Secrets / 1Password] | ACTIVO | CRITICA | RES-001 | [PENDIENTE] | Rotación 90 días | [PENDIENTE: Auditoria acceso] | No hardcodear en repositorio; build-time `--dart-define` |
| SEC-007 | Control de Acceso (RBAC / ABAC) | Identidad | Roles: 6=UGR, 7=RESP, admin=full_access; permisos por módulo | [PENDIENTE: Azure AD / Keycloak / Custom JWT claims] | ACTIVO | CRITICA | RES-001 | [PENDIENTE] | Semestral | [PENDIENTE: Matriz roles] | Revisar permisos `full_access` y módulos REA/EDAN/RIDA/SIN-B |
| SEC-008 | MFA / 2FA | Autenticación | Obligatorio para admin, ops, devops | [PENDIENTE: Azure AD MFA / Google Authenticator / Duo / TOTP] | ACTIVO | CRITICA | RES-001 | [PENDIENTE] | Anual | [PENDIENTE] | Excluir cuentas de servicio (usar certificados/managed identities) |
| SEC-009 | Auditoría / Logs de Seguridad | SIEM / Log Centralizado | Login fallidos, cambios de privilegio, acceso a BD, modificaciones DNS | [PENDIENTE: Splunk / Elastic SIEM / Wazuh / Microsoft Sentinel / Loki + Grafana] | [PENDIENTE] | ALTA | RES-001 | [PENDIENTE] | Mensual | [PENDIENTE: Retención 1 año] | Correlación alertas: brute force, privilege escalation, data exfiltration |
| SEC-010 | Escaneo de Vulnerabilidades | SAST / DAST / SCA / Container Scan | Código, dependencias, imágenes Docker, infraestructura (IaC) | [PENDIENTE: SonarQube / Snyk / Dependabot / Trivy / Checkov / GitHub CodeQL] | ACTIVO | ALTA | RES-001 | [PENDIENTE] | Cada PR + Semanal | [PENDIENTE: Reportes] | Bloquear merge en CRITICAL/HIGH sin justificación |
| SEC-011 | Plan de Respuesta a Incidentes | Proceso | Playbooks: credenciales comprometidas, ransomware, fuga de datos, caída de API | [PENDIENTE: Documento aparte] | [PENDIENTE] | CRITICA | RES-001 | [PENDIENTE] | Anual (simulacro) | [PENDIENTE] | Definir RTO/RPO por criticidad de activo |
| SEC-012 | Backup / Disaster Recovery | Proceso | RPO/RPO por activo; pruebas de restauración | [PENDIENTE: Veeam / Restic / Velero / pg_basebackup / snapshots cloud] | [PENDIENTE] | CRITICA | RES-001 | [PENDIENTE] | Trimestral (test restore) | [PENDIENTE: Actas de prueba] | Documentar procedimiento restore DB-001, DB-002, SRV-001 |

> **Nota:** Complementar con matriz de riesgos (ISO 27005), registro de tratamiento de riesgos, DPIA para datos personales, cláusulas contractuales con proveedores (DPA), certificación ISO 27001 si aplica.

---

## 7. Responsables

| Código | **Nombre Completo** | **Cargo / Rol** | **Área / Unidad Organizacional** | **Email Institucional** | **Teléfono / Extensión** | **Horario / Disponibilidad** | **Activos a Cargo (Códigos)** | **Suplente (Código RES)** | **Nivel de Acceso** | **Observaciones** |
|--------|---------------------|-----------------|----------------------------------|--------------------------|--------------------------|------------------------------|-------------------------------|---------------------------|---------------------|-------------------|
| RES-001 | [PENDIENTE: Nombre Admin TI Principal] | Administrador de Infraestructura / SysAdmin Senior | Dirección de Tecnología / Infraestructura | [PENDIENTE: admin.ti@institucion.gob.bo] | [PENDIENTE] | Lunes–Viernes 08:00–18:00 + guardia 24/7 | DOM-001, DOM-002, SRV-001, SRV-002, DB-001, DB-003, APP-001, SVC-001, SVC-002, SVC-004, SVC-006, SVC-007, SVC-008, SVC-009, SEC-001, SEC-002, SEC-004, SEC-005, SEC-006, SEC-007, SEC-008, SEC-009, SEC-010, SEC-011, SEC-012 | RES-002 | Root / Global Admin / Owner | Responsable técnico principal; firma cambios en producción |
| RES-002 | [PENDIENTE: Nombre DevOps / IA] | Ingeniero DevOps / Especialista IA | Dirección de Tecnología / Desarrollo | [PENDIENTE: devops@institucion.gob.bo] | [PENDIENTE] | Lunes–Viernes 08:00–18:00 | DOM-003, SRV-003, SRV-004, DB-002, DB-004, APP-003, SVC-003, SEC-003 | RES-001 | Admin en entornos test/IA; Developer en prod | Gestiona túnel Cloudflare, Groq API, vector DB, pipelines CI/CD |
| RES-003 | [PENDIENTE: Nombre Admin Correo/Colaboración] | Administrador de Mensajería y Colaboración | Dirección de Tecnología / Servicios Corporativos | [PENDIENTE: correo@institucion.gob.bo] | [PENDIENTE] | Lunes–Viernes 08:00–16:00 | DOM-004, SRV-005, SVC-005, SVC-007 (parcial) | RES-001 | Admin Exchange / M365 / Google Workspace | Gestión de buzones, listas, políticas DLP, MFA |
| RES-004 | [PENDIENTE: Nombre Admin Storage/CDN] | Administrador de Almacenamiento y CDN | Dirección de Tecnología / Infraestructura | [PENDIENTE: storage@institucion.gob.bo] | [PENDIENTE] | Lunes–Viernes 08:00–18:00 | DOM-005, SVC-006, SEC-006 (parcial) | RES-001 | Admin bucket / CDN / Backup | Políticas lifecycle, versionado, CORS, replicación cross-region |
| RES-005 | [PENDIENTE: Nombre CISO / Seguridad] | Jefe de Seguridad de la Información (CISO) | Dirección de Tecnología / Seguridad | [PENDIENTE: ciso@institucion.gob.bo] | [PENDIENTE] | Lunes–Viernes 08:00–18:00 + guardia | Todos (gobernanza) | RES-001 | Lectura global / Aprobación cambios seguridad | Define políticas, aprueba excepciones, reporta a dirección |
| RES-006 | [PENDIENTE: Nombre Responsable Funcional EDAN] | Jefe de Unidad EDAN / Analista Funcional | VIDECI / Dirección de Gestión de Riesgos | [PENDIENTE: edan@defensacivil.gob.bo] | [PENDIENTE] | Lunes–Viernes 08:00–16:00 | APP-001 (funcional), SVC-001 (validación) | [PENDIENTE] | Usuario avanzado / Validador | Define requerimientos, valida releases, gestiona usuarios finales |
| RES-007 | [PENDIENTE: Nombre Responsable Funcional RIDA] | Jefe de Unidad RIDA / Analista Funcional | VIDECI / Dirección de Gestión de Riesgos | [PENDIENTE: rida@defensacivil.gob.bo] | [PENDIENTE] | Lunes–Viernes 08:00–16:00 | APP-001 (funcional RIDA) | [PENDIENTE] | Usuario avanzado / Validador | Define requerimientos RIDA, valida releases |

> **Nota:** Mantener actualizada la matriz RACI (Responsable, Aprobado, Consultado, Informado) por cada activo y proceso crítico.

---

## Anexos y Referencias

| Documento | Ubicación / Enlace | Versión | Estado |
|-----------|-------------------|---------|--------|
| Política de Seguridad de la Información | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] |
| Procedimiento de Gestión de Cambios | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] |
| Plan de Continuidad del Negocio (BCP) | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] |
| Plan de Recuperación ante Desastres (DRP) | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] |
| Matriz de Riesgos (ISO 27005) | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] |
| Registro de Tratamiento de Riesgos | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] |
| DPIA (Evaluación de Impacto en Privacidad) | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] |
| Contratos / DPA con Proveedores | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] |
| Diagrama de Arquitectura (C4 / PlantUML / Draw.io) | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] |
| Diagrama de Red (VPC, Subnets, Security Groups, Peering) | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] |
| Inventario de Licencias (Software Asset Management) | [PENDIENTE] | [PENDIENTE] | [PENDIENTE] |

---

## Instrucciones de Carga (Excel / PostgreSQL)

### Para Excel
1. Crear un libro con **7 hojas** (una por dominio: `Dominios`, `Servidores`, `Aplicaciones`, `BasesDeDatos`, `ServiciosIntegraciones`, `Seguridad`, `Responsables`).
2. Copiar cada tabla a su hoja respectiva (incluir encabezados).
3. Formatear como **Tabla Excel** (`Ctrl+T`) para filtros y segmentación.
4. Aplicar **Validación de Datos** en columnas controladas:
   - `Estado`: `ACTIVO,EN_PRODUCCION,EN_PRUEBAS,DEPRECADO,BAJA_PLANIFICADA,FUERA_SERVICIO`
   - `Criticidad`: `CRITICA,ALTA,MEDIA,BAJA`
   - `Entorno`: `PRODUCCION,PRUEBAS,DESARROLLO,STAGING`
   - `Tipo` (según hoja): listas predefinidas.
5. Columna `Código` como **clave primaria** (único, no nulo).
6. Columnas `Responsable (Código)` → validar contra hoja `Responsables[Código]`.
7. Proteger hoja `Responsables` (solo edición por CISO / Admin TI).

### Para PostgreSQL (Esquema sugerido)

```sql
-- Esquema: inventario_ti
CREATE SCHEMA inventario_ti;

-- Dominios
CREATE TABLE inventario_ti.dominios (
  codigo            VARCHAR(20) PRIMARY KEY,
  dominio           VARCHAR(255) NOT NULL,
  url_completa      VARCHAR(500),
  proveedor_dns     VARCHAR(100),
  registrar         VARCHAR(100),
  vencimiento_dominio DATE,
  certificado_ssl   TEXT,           -- JSON: emisor, vencimiento, SANs
  tipo_registro     VARCHAR(20),    -- A, CNAME, MX, TXT, etc.
  ip_destino        VARCHAR(100),
  entorno           VARCHAR(20) NOT NULL CHECK (entorno IN ('PRODUCCION','PRUEBAS','DESARROLLO','STAGING')),
  estado            VARCHAR(30) NOT NULL CHECK (estado IN ('ACTIVO','EN_PRODUCCION','EN_PRUEBAS','DEPRECADO','BAJA_PLANIFICADA','FUERA_SERVICIO')),
  criticidad        VARCHAR(10) NOT NULL CHECK (criticidad IN ('CRITICA','ALTA','MEDIA','BAJA')),
  responsable_codigo VARCHAR(20) REFERENCES inventario_ti.responsables(codigo),
  observaciones     TEXT,
  creado_en         TIMESTAMPTZ DEFAULT now(),
  actualizado_en    TIMESTAMPTZ DEFAULT now()
);

-- Servidores
CREATE TABLE inventario_ti.servidores (
  codigo            VARCHAR(20) PRIMARY KEY,
  hostname          VARCHAR(100) NOT NULL,
  ip_publica        INET,
  ip_privada        INET,
  ubicacion         VARCHAR(200),
  proveedor         VARCHAR(100),
  so                VARCHAR(100),
  so_version        VARCHAR(50),
  cpu               VARCHAR(100),
  ram_gb            INTEGER,
  almacenamiento_gb INTEGER,
  almacenamiento_tipo VARCHAR(30),  -- SSD, NVMe, gp3, HDD
  servicios_alojados TEXT[],       -- array de códigos APP/DB/SVC
  entorno           VARCHAR(20) NOT NULL CHECK (entorno IN ('PRODUCCION','PRUEBAS','DESARROLLO','STAGING')),
  estado            VARCHAR(30) NOT NULL CHECK (estado IN ('ACTIVO','EN_PRODUCCION','EN_PRUEBAS','DEPRECADO','BAJA_PLANIFICADA','FUERA_SERVICIO')),
  criticidad        VARCHAR(10) NOT NULL CHECK (criticidad IN ('CRITICA','ALTA','MEDIA','BAJA')),
  responsable_codigo VARCHAR(20) REFERENCES inventario_ti.responsables(codigo),
  backup_politica   TEXT,
  monitoreo         VARCHAR(100),
  observaciones     TEXT,
  creado_en         TIMESTAMPTZ DEFAULT now(),
  actualizado_en    TIMESTAMPTZ DEFAULT now()
);

-- Aplicaciones
CREATE TABLE inventario_ti.aplicaciones (
  codigo                 VARCHAR(20) PRIMARY KEY,
  nombre                 VARCHAR(150) NOT NULL,
  descripcion            TEXT,
  tecnologias            TEXT,           -- JSON array o texto libre
  frontend               VARCHAR(100),
  backend                VARCHAR(100),
  url_acceso             VARCHAR(500),
  repositorio_git        VARCHAR(500),
  rama_tag_prod          VARCHAR(100),
  pipeline_ci_cd         VARCHAR(200),
  entorno                VARCHAR(20) NOT NULL CHECK (entorno IN ('PRODUCCION','PRUEBAS','DESARROLLO','STAGING')),
  estado                 VARCHAR(30) NOT NULL CHECK (estado IN ('ACTIVO','EN_PRODUCCION','EN_PRUEBAS','DEPRECADO','BAJA_PLANIFICADA','FUERA_SERVICIO')),
  criticidad             VARCHAR(10) NOT NULL CHECK (criticidad IN ('CRITICA','ALTA','MEDIA','BAJA')),
  responsable_tecnico_codigo VARCHAR(20) REFERENCES inventario_ti.responsables(codigo),
  responsable_funcional_area VARCHAR(150),
  licencia               VARCHAR(200),
  observaciones          TEXT,
  creado_en              TIMESTAMPTZ DEFAULT now(),
  actualizado_en         TIMESTAMPTZ DEFAULT now()
);

-- Bases de Datos
CREATE TABLE inventario_ti.bases_datos (
  codigo                 VARCHAR(20) PRIMARY KEY,
  nombre_logico          VARCHAR(150) NOT NULL,
  motor                  VARCHAR(50) NOT NULL,  -- PostgreSQL, MySQL, SQL Server, SQLite, pgvector, etc.
  version                VARCHAR(50),
  servidor_codigo        VARCHAR(20) REFERENCES inventario_ti.servidores(codigo),
  puerto                 INTEGER,
  ubicacion              VARCHAR(200),
  tamano_actual_gb       NUMERIC(12,2),
  crecimiento_mensual_gb NUMERIC(10,2),
  politica_respaldos     TEXT,
  retencion              VARCHAR(100),
  replica_ha             BOOLEAN DEFAULT false,
  cifrado_reposo         BOOLEAN DEFAULT false,
  cifrado_transito       BOOLEAN DEFAULT true,
  entorno                VARCHAR(20) NOT NULL CHECK (entorno IN ('PRODUCCION','PRUEBAS','DESARROLLO','STAGING')),
  estado                 VARCHAR(30) NOT NULL CHECK (estado IN ('ACTIVO','EN_PRODUCCION','EN_PRUEBAS','DEPRECADO','BAJA_PLANIFICADA','FUERA_SERVICIO')),
  criticidad             VARCHAR(10) NOT NULL CHECK (criticidad IN ('CRITICA','ALTA','MEDIA','BAJA')),
  responsable_codigo     VARCHAR(20) REFERENCES inventario_ti.responsables(codigo),
  observaciones          TEXT,
  creado_en              TIMESTAMPTZ DEFAULT now(),
  actualizado_en         TIMESTAMPTZ DEFAULT now()
);

-- Servicios e Integraciones
CREATE TABLE inventario_ti.servicios_integraciones (
  codigo                 VARCHAR(20) PRIMARY KEY,
  nombre                 VARCHAR(150) NOT NULL,
  tipo                   VARCHAR(50),   -- REST API, SMTP, S3, OIDC, Queue, Webhook, etc.
  proveedor              VARCHAR(150),
  endpoint               VARCHAR(500),
  autenticacion          VARCHAR(100),  -- Bearer JWT, OAuth2, API Key, mTLS, etc.
  protocolo              VARCHAR(50),   -- HTTPS/JSON, SMTP, S3 API, gRPC, etc.
  frecuencia             VARCHAR(100),  -- On-demand, Cron, Event-driven, Stream
  datos_intercambiados   TEXT,
  apps_consumidoras      TEXT[],        -- array de códigos APP
  entorno                VARCHAR(20) NOT NULL CHECK (entorno IN ('PRODUCCION','PRUEBAS','DESARROLLO','STAGING')),
  estado                 VARCHAR(30) NOT NULL CHECK (estado IN ('ACTIVO','EN_PRODUCCION','EN_PRUEBAS','DEPRECADO','BAJA_PLANIFICADA','FUERA_SERVICIO')),
  criticidad             VARCHAR(10) NOT NULL CHECK (criticidad IN ('CRITICA','ALTA','MEDIA','BAJA')),
  responsable_codigo     VARCHAR(20) REFERENCES inventario_ti.responsables(codigo),
  sla_disponibilidad     VARCHAR(50),
  coste_mensual          NUMERIC(12,2),
  observaciones          TEXT,
  creado_en              TIMESTAMPTZ DEFAULT now(),
  actualizado_en         TIMESTAMPTZ DEFAULT now()
);

-- Seguridad
CREATE TABLE inventario_ti.seguridad (
  codigo                 VARCHAR(20) PRIMARY KEY,
  activo_control         VARCHAR(200) NOT NULL,
  tipo                   VARCHAR(50),   -- Certificado, Firewall, WAF, Vault, RBAC, MFA, SIEM, Scanner, Plan, Backup
  descripcion            TEXT,
  proveedor_herramienta  VARCHAR(150),
  estado                 VARCHAR(30) NOT NULL CHECK (estado IN ('ACTIVO','EN_PRODUCCION','EN_PRUEBAS','DEPRECADO','BAJA_PLANIFICADA','FUERA_SERVICIO','PENDIENTE')),
  criticidad             VARCHAR(10) NOT NULL CHECK (criticidad IN ('CRITICA','ALTA','MEDIA','BAJA')),
  responsable_codigo     VARCHAR(20) REFERENCES inventario_ti.responsables(codigo),
  ultima_revision        DATE,
  proxima_revision       DATE,
  evidencia_certificacion TEXT,
  observaciones          TEXT,
  creado_en              TIMESTAMPTZ DEFAULT now(),
  actualizado_en         TIMESTAMPTZ DEFAULT now()
);

-- Responsables
CREATE TABLE inventario_ti.responsables (
  codigo                 VARCHAR(20) PRIMARY KEY,
  nombre_completo        VARCHAR(200) NOT NULL,
  cargo                  VARCHAR(150),
  area                   VARCHAR(150),
  email                  VARCHAR(255) UNIQUE,
  telefono               VARCHAR(50),
  horario_disponibilidad VARCHAR(100),
  activos_a_cargo        TEXT[],      -- array de códigos (DOM, SRV, APP, DB, SVC, SEC)
  suplente_codigo        VARCHAR(20) REFERENCES inventario_ti.responsables(codigo),
  nivel_acceso           VARCHAR(100), -- Root, Global Admin, Developer, User, Read-only
  observaciones          TEXT,
  creado_en              TIMESTAMPTZ DEFAULT now(),
  actualizado_en         TIMESTAMPTZ DEFAULT now()
);

-- Índices útiles
CREATE INDEX idx_dominios_entorno ON inventario_ti.dominios(entorno);
CREATE INDEX idx_servidores_entorno ON inventario_ti.servidores(entorno);
CREATE INDEX idx_aplicaciones_entorno ON inventario_ti.aplicaciones(entorno);
CREATE INDEX idx_bd_entorno ON inventario_ti.bases_datos(entorno);
CREATE INDEX idx_servicios_entorno ON inventario_ti.servicios_integraciones(entorno);
CREATE INDEX idx_seguridad_criticidad ON inventario_ti.seguridad(criticidad);
CREATE INDEX idx_responsables_area ON inventario_ti.responsables(area);

-- Trigger para actualizado_en
CREATE OR REPLACE FUNCTION inventario_ti.set_actualizado_en()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  NEW.actualizado_en = now();
  RETURN NEW;
END $$;

DO $$
DECLARE t TEXT;
BEGIN
  FOR t IN SELECT tablename FROM pg_tables WHERE schemaname='inventario_ti' LOOP
    EXECUTE format('CREATE TRIGGER trg_%s_actualizado BEFORE UPDATE ON inventario_ti.%s FOR EACH ROW EXECUTE FUNCTION inventario_ti.set_actualizado_en()', t, t);
  END LOOP;
END $$;
```

---

## Control de Cambios del Inventario

| Versión | Fecha | Autor | Descripción del Cambio | Aprobado Por |
|---------|-------|-------|------------------------|--------------|
| 1.0 | 2026-12-07 | [PENDIENTE: Especialista Infraestructura TI] | Creación inicial del inventario unificado (plantilla institucional) | [PENDIENTE: CIO] |

---

**Fin del Documento** — *Este inventario es un artefacto vivo: debe actualizarse en cada cambio de arquitectura, despliegue, proveedor o responsable. La versión en PostgreSQL es la fuente de verdad; el Excel es réplica operativa para filtros rápidos y auditoría.*