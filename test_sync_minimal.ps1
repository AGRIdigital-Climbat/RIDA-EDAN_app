# EDAN Sync API - Minimal Test Script
# Tests with minimal payload to isolate errors

$ErrorActionPreference = "Stop"

$PrimaryUrl = "https://api.climbat.net"
$LoginEndpoint = "/api/v1/auth/login"
$SyncEndpoint = "/api/v1/edan/localidades/sync"

$TestUser = "7051296"
$TestPassword = "12345678"

$Timestamp = Get-Date -Format "yyyyMMddHHmmss"
$TestId = "test-minimal-$Timestamp"

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "MINIMAL EDAN SYNC TEST" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Test ID: $TestId" -ForegroundColor Yellow
Write-Host ""

# Login
$loginUrl = "$PrimaryUrl$LoginEndpoint"
$loginBody = @{
    usuario = $TestUser
    contrasena = $TestPassword
} | ConvertTo-Json

Write-Host "Logging in..." -ForegroundColor Gray
$loginResponse = Invoke-RestMethod -Uri $loginUrl -Method POST -ContentType "application/json" -Body $loginBody
$token = $loginResponse.data.access_token
Write-Host "Token obtained: $($token.Substring(0, 20))..." -ForegroundColor Green
Write-Host ""

# Test 1: Minimal payload (only required fields)
Write-Host "TEST 1: Minimal Payload (only required fields)" -ForegroundColor Cyan
Write-Host "----------------------------------------" -ForegroundColor Gray

$minimalPayload = @{
    localidades = @(
        @{
            id_local = $TestId
            id_tipo_evento = 5
            id_departamento = 7
            id_provincia = 701
            id_municipio = 70101
            localidad = "Test Minimal $Timestamp"
        }
    )
}

$jsonMinimal = $minimalPayload | ConvertTo-Json -Depth 5
Write-Host "Payload: $jsonMinimal" -ForegroundColor Gray

$headers = @{
    "Authorization" = "Bearer $token"
    "Content-Type" = "application/json"
}

try {
    $response = Invoke-RestMethod -Uri "$PrimaryUrl$SyncEndpoint" -Method POST -Headers $headers -Body $jsonMinimal
    Write-Host "Result: SUCCESS" -ForegroundColor Green
    Write-Host ($response | ConvertTo-Json -Depth 5) -ForegroundColor White
} catch {
    Write-Host "Result: FAILED" -ForegroundColor Red
    if ($_.ErrorDetails.Message) {
        Write-Host $_.ErrorDetails.Message -ForegroundColor Red
    }
}

Write-Host ""

# Test 2: With impacto_poblacion
$TestId2 = "test-impacto-$Timestamp"
Write-Host "TEST 2: With impacto_poblacion" -ForegroundColor Cyan
Write-Host "----------------------------------------" -ForegroundColor Gray

$impactoPayload = @{
    localidades = @(
        @{
            id_local = $TestId2
            id_tipo_evento = 5
            id_departamento = 7
            id_provincia = 701
            id_municipio = 70101
            localidad = "Test Impacto $Timestamp"
            imp_poblacion = $true
            impacto_poblacion = @(
                @{
                    id_seccion = "test-sect-001"
                    rango = "0-5"
                    fallecidos = 0
                    heridos = 2
                    desaparecidos = 0
                    observaciones = "Test observaciones"
                }
            )
        }
    )
}

$jsonImpacto = $impactoPayload | ConvertTo-Json -Depth 5
Write-Host "Payload: $jsonImpacto" -ForegroundColor Gray

try {
    $response = Invoke-RestMethod -Uri "$PrimaryUrl$SyncEndpoint" -Method POST -Headers $headers -Body $jsonImpacto
    Write-Host "Result: SUCCESS" -ForegroundColor Green
    Write-Host ($response | ConvertTo-Json -Depth 5) -ForegroundColor White
} catch {
    Write-Host "Result: FAILED" -ForegroundColor Red
    if ($_.ErrorDetails.Message) {
        Write-Host $_.ErrorDetails.Message -ForegroundColor Red
    }
}

Write-Host ""

# Test 3: With servicios_basicos
$TestId3 = "test-servicios-$Timestamp"
Write-Host "TEST 3: With servicios_basicos" -ForegroundColor Cyan
Write-Host "----------------------------------------" -ForegroundColor Gray

$serviciosPayload = @{
    localidades = @(
        @{
            id_local = $TestId3
            id_tipo_evento = 5
            id_departamento = 7
            id_provincia = 701
            id_municipio = 70101
            localidad = "Test Servicios $Timestamp"
            imp_servicios = $true
            servicios_basicos = @(
                @{
                    id_seccion = "test-sect-002"
                    tipo = "energia_electrica"
                    dano_parcial = $true
                    dano_total = $false
                    observaciones = "Test servicios observaciones"
                }
            )
        }
    )
}

$jsonServicios = $serviciosPayload | ConvertTo-Json -Depth 5
Write-Host "Payload: $jsonServicios" -ForegroundColor Gray

try {
    $response = Invoke-RestMethod -Uri "$PrimaryUrl$SyncEndpoint" -Method POST -Headers $headers -Body $jsonServicios
    Write-Host "Result: SUCCESS" -ForegroundColor Green
    Write-Host ($response | ConvertTo-Json -Depth 5) -ForegroundColor White
} catch {
    Write-Host "Result: FAILED" -ForegroundColor Red
    if ($_.ErrorDetails.Message) {
        Write-Host $_.ErrorDetails.Message -ForegroundColor Red
    }
}

Write-Host ""

# Test 4: With proteccion (grupo vulnerable)
$TestId4 = "test-proteccion-$Timestamp"
Write-Host "TEST 4: With proteccion (grupo vulnerable)" -ForegroundColor Cyan
Write-Host "----------------------------------------" -ForegroundColor Gray

$proteccionPayload = @{
    localidades = @(
        @{
            id_local = $TestId4
            id_tipo_evento = 5
            id_departamento = 7
            id_provincia = 701
            id_municipio = 70101
            localidad = "Test Proteccion $Timestamp"
            imp_proteccion = $true
            proteccion = @(
                @{
                    id_seccion = "test-sect-003"
                    id_grupo_vulnerable_catalogo = 1
                    grupo = @{
                        id = 1
                        codigo = "MUE"
                        nombre = "Mujeres Embarazadas"
                        orden = 1
                    }
                    mujeres = 5
                    hombres = 0
                    total = 5
                    observaciones = "Test proteccion observaciones"
                }
            )
        }
    )
}

$jsonProteccion = $proteccionPayload | ConvertTo-Json -Depth 5
Write-Host "Payload: $jsonProteccion" -ForegroundColor Gray

try {
    $response = Invoke-RestMethod -Uri "$PrimaryUrl$SyncEndpoint" -Method POST -Headers $headers -Body $jsonProteccion
    Write-Host "Result: SUCCESS" -ForegroundColor Green
    Write-Host ($response | ConvertTo-Json -Depth 5) -ForegroundColor White
} catch {
    Write-Host "Result: FAILED" -ForegroundColor Red
    if ($_.ErrorDetails.Message) {
        Write-Host $_.ErrorDetails.Message -ForegroundColor Red
    }
}

Write-Host ""

# Test 5: With danos_pecuarios (NO observaciones field)
$TestId5 = "test-pecuario-$Timestamp"
Write-Host "TEST 5: With danos_pecuarios (without observaciones)" -ForegroundColor Cyan
Write-Host "----------------------------------------" -ForegroundColor Gray

$pecuarioPayload = @{
    localidades = @(
        @{
            id_local = $TestId5
            id_tipo_evento = 5
            id_departamento = 7
            id_provincia = 701
            id_municipio = 70101
            localidad = "Test Pecuario $Timestamp"
            imp_agropecuario = $true
            danos_pecuarios = @(
                @{
                    id_seccion = "test-sect-004"
                    especie = "Bovino"
                    id_especie = 1
                    raza = "Mestizo"
                    animales_afectados = 8
                    animales_muertos = 2
                    necesidades_inmediatas = "Atencion veterinaria"
                }
            )
        }
    )
}

$jsonPecuario = $pecuarioPayload | ConvertTo-Json -Depth 5
Write-Host "Payload: $jsonPecuario" -ForegroundColor Gray

try {
    $response = Invoke-RestMethod -Uri "$PrimaryUrl$SyncEndpoint" -Method POST -Headers $headers -Body $jsonPecuario
    Write-Host "Result: SUCCESS" -ForegroundColor Green
    Write-Host ($response | ConvertTo-Json -Depth 5) -ForegroundColor White
} catch {
    Write-Host "Result: FAILED" -ForegroundColor Red
    if ($_.ErrorDetails.Message) {
        Write-Host $_.ErrorDetails.Message -ForegroundColor Red
    }
}

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "ALL TESTS COMPLETED" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
