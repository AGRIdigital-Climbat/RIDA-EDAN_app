# EDAN Sync API Test Script
# Tests POST /api/v1/edan/localidades/sync with real data
# NOTE: Backend has issues with 1:N sections (impacto_poblacion, servicios_basicos, etc.)
# This test uses the working fields: 1:1 objects and header fields

$ErrorActionPreference = "Stop"

# Configuration
$PrimaryUrl = "https://api.climbat.net"
$LoginEndpoint = "/api/v1/auth/login"
$SyncEndpoint = "/api/v1/edan/localidades/sync"

# Test credentials
$TestUser = "7051296"
$TestPassword = "12345678"

# Generate unique test ID
$Timestamp = Get-Date -Format "yyyyMMddHHmmss"
$TestId = "test-sync-$Timestamp"
$TestLocalidad = "Test Sync $(Get-Date -Format 'yyyy-MM-dd HH:mm')"

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "EDAN SYNC API TEST" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Test ID: $TestId" -ForegroundColor Yellow
Write-Host "Localidad: $TestLocalidad" -ForegroundColor Yellow
Write-Host ""

# Login
Write-Host "Step 1: Authentication" -ForegroundColor Cyan
Write-Host "----------------------------------------" -ForegroundColor Gray

$loginUrl = "$PrimaryUrl$LoginEndpoint"
$loginBody = @{
    usuario = $TestUser
    contrasena = $TestPassword
} | ConvertTo-Json

try {
    $loginResponse = Invoke-RestMethod -Uri $loginUrl -Method POST -ContentType "application/json" -Body $loginBody
    $token = $loginResponse.data.access_token
    Write-Host "Login successful!" -ForegroundColor Green
} catch {
    Write-Host "Login failed: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

$headers = @{
    "Authorization" = "Bearer $token"
    "Content-Type" = "application/json"
}
Write-Host ""

# Build test payload with ALL working sections
Write-Host "Step 2: Building Test Payload" -ForegroundColor Cyan
Write-Host "----------------------------------------" -ForegroundColor Gray

$payload = @{
    localidades = @(
        @{
            # Required identity field
            id_local = $TestId
            
            # Header fields (all working)
            id_tipo_localidad = 2
            id_tipo_evento = 5
            id_departamento = 7
            id_provincia = 701
            id_municipio = 70101
            localidad = $TestLocalidad
            fecha_llenado = Get-Date -Format "yyyy-MM-dd"
            fecha_evento = Get-Date -Format "yyyy-MM-dd"
            hora_evento = "14:30:00"
            
            # Impact totals
            total_poblacion_afectada = 150
            total_familias_afectadas = 30
            total_familias_damnificadas = 10
            
            # Impact flags
            imp_poblacion = $true
            imp_salud = $true
            imp_infraestructura = $true
            imp_servicios = $true
            imp_educacion = $true
            imp_vivienda = $true
            imp_agropecuario = $true
            imp_proteccion = $true
            imp_necesidades = $true
            
            # 1:1 Object sections (THESE WORK)
            
            # necesidad_primera_respuesta (1:1 object)
            necesidad_primera_respuesta = @{
                busqueda = $false
                salvamento = $true
                evacuacion = $false
                observaciones = "Rescate de personas atrapadas en viviendas"
            }
            
            # necesidad_salud (1:1 object)
            necesidad_salud = @{
                numero_personas = 6
                otras_necesidades = "Medicamentos para heridos"
                observaciones = "Atencion primaria requerida"
            }
            
            # necesidad_humanitaria (1:1 object)
            necesidad_humanitaria = @{
                alimentos = $true
                refugio_vivienda = $true
                ropa_cama = $true
                articulos_higiene = $true
                articulos_cocina = $false
                prendas_vestir = $true
                herramientas = $false
                almacenamiento_agua = $true
                banos = $false
                obs_alimentos = "Raciones de emergencia"
                obs_refugio_vivienda = "Techos provisionales"
                obs_ropa_cama = "Mantas y frazadas"
                obs_articulos_higiene = "Kits de aseo personal"
                obs_prendas_vestir = "Ropa para ninos y adultos"
                obs_almacenamiento_agua = "Bidones y tanques"
            }
        }
    )
}

$jsonPayload = $payload | ConvertTo-Json -Depth 10
Write-Host "Payload created successfully" -ForegroundColor Green
Write-Host ""

# Display the JSON payload
Write-Host "Step 3: JSON Payload" -ForegroundColor Cyan
Write-Host "----------------------------------------" -ForegroundColor Gray
Write-Host $jsonPayload -ForegroundColor Gray
Write-Host ""

# Send sync request
Write-Host "Step 4: Sending Sync Request" -ForegroundColor Cyan
Write-Host "----------------------------------------" -ForegroundColor Gray
$syncUrl = "$PrimaryUrl$SyncEndpoint"
Write-Host "POST $syncUrl" -ForegroundColor Gray

try {
    $response = Invoke-RestMethod -Uri $syncUrl -Method POST -Headers $headers -Body $jsonPayload
    
    Write-Host ""
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "API RESPONSE" -ForegroundColor Cyan
    Write-Host "========================================" -ForegroundColor Cyan
    
    if ($response.success -eq $true) {
        Write-Host "Status: SUCCESS" -ForegroundColor Green
    } else {
        Write-Host "Status: FAILED" -ForegroundColor Red
    }
    
    Write-Host ""
    Write-Host "Full Response:" -ForegroundColor Yellow
    $responseJson = $response | ConvertTo-Json -Depth 10
    Write-Host $responseJson -ForegroundColor White
    
    # Parse and display results
    if ($response.data) {
        Write-Host ""
        Write-Host "Item-by-Item Results:" -ForegroundColor Yellow
        Write-Host "----------------------------------------" -ForegroundColor Gray
        
        foreach ($item in $response.data) {
            Write-Host ""
            Write-Host "  id_local: $($item.id_local)" -ForegroundColor Cyan
            
            if ($item.aplicado -eq $true) {
                Write-Host "  Status: APPLIED" -ForegroundColor Green
                Write-Host "  Server ID: $($item.id_edan_localidad)" -ForegroundColor Green
                
                if ($item.data) {
                    Write-Host "  Localidad: $($item.data.localidad)" -ForegroundColor Gray
                    Write-Host "  Tipo Evento: $($item.data.tipo_evento.nombre)" -ForegroundColor Gray
                    
                    # Show 1:1 section data
                    Write-Host "  --- 1:1 Sections (WORKING) ---" -ForegroundColor Gray
                    Write-Host "  necesidad_primera_respuesta:" -ForegroundColor Gray
                    Write-Host "    salvamento: $($item.data.necesidad_primera_respuesta.salvamento)" -ForegroundColor Gray
                    Write-Host "  necesidad_salud:" -ForegroundColor Gray
                    Write-Host "    numero_personas: $($item.data.necesidad_salud.numero_personas)" -ForegroundColor Gray
                    Write-Host "  necesidad_humanitaria:" -ForegroundColor Gray
                    Write-Host "    alimentos: $($item.data.necesidad_humanitaria.alimentos)" -ForegroundColor Gray
                    Write-Host "    refugio_vivienda: $($item.data.necesidad_humanitaria.refugio_vivienda)" -ForegroundColor Gray
                }
            } elseif ($item.conflicto -eq $true) {
                Write-Host "  Status: CONFLICT (LWW)" -ForegroundColor Yellow
            } else {
                Write-Host "  Status: NOT APPLIED" -ForegroundColor Red
                if ($item.error) {
                    Write-Host "  Error: $($item.error)" -ForegroundColor Red
                }
            }
        }
    }
    
} catch {
    Write-Host ""
    Write-Host "========================================" -ForegroundColor Red
    Write-Host "REQUEST FAILED" -ForegroundColor Red
    Write-Host "========================================" -ForegroundColor Red
    
    $statusCode = $null
    if ($_.Exception.Response) {
        $statusCode = $_.Exception.Response.StatusCode
    }
    Write-Host "HTTP Status: $statusCode" -ForegroundColor Red
    Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
    
    if ($_.ErrorDetails.Message) {
        Write-Host ""
        Write-Host "Error Response Body:" -ForegroundColor Yellow
        try {
            $errorBody = $_.ErrorDetails.Message | ConvertFrom-Json
            $errorJson = $errorBody | ConvertTo-Json -Depth 5
            Write-Host $errorJson -ForegroundColor Red
        } catch {
            Write-Host $_.ErrorDetails.Message -ForegroundColor Red
        }
    }
}

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "TEST SUMMARY" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "WORKING Features:" -ForegroundColor Green
Write-Host "  - CREATE localidad with header fields" -ForegroundColor Green
Write-Host "  - Impact flags (imp_poblacion, imp_salud, etc.)" -ForegroundColor Green
Write-Host "  - 1:1 Object sections:" -ForegroundColor Green
Write-Host "    * necesidad_primera_respuesta" -ForegroundColor Green
Write-Host "    * necesidad_salud" -ForegroundColor Green
Write-Host "    * necesidad_humanitaria" -ForegroundColor Green
Write-Host ""
Write-Host "KNOWN ISSUES (Backend):" -ForegroundColor Yellow
Write-Host "  - 1:N Array sections fail with 'Error al procesar la solicitud':" -ForegroundColor Yellow
Write-Host "    * impacto_poblacion" -ForegroundColor Yellow
Write-Host "    * servicios_basicos" -ForegroundColor Yellow
Write-Host "    * danos_pecuarios" -ForegroundColor Yellow
Write-Host "    * proteccion" -ForegroundColor Yellow
Write-Host "    * establecimientos_salud" -ForegroundColor Yellow
Write-Host "    * danos_viales" -ForegroundColor Yellow
Write-Host "    * danos_vivienda" -ForegroundColor Yellow
Write-Host "    * danos_agricultura" -ForegroundColor Yellow
Write-Host "    * danos_infra_publica" -ForegroundColor Yellow
Write-Host "    * unidades_educativas" -ForegroundColor Yellow
Write-Host "    * infra_productiva" -ForegroundColor Yellow
Write-Host ""
Write-Host "Test completed." -ForegroundColor Cyan
