# EDAN Sync API - Test on Local Server
# Testing against the fallback local server to compare behavior

$ErrorActionPreference = "Stop"

$BaseUrl = "http://10.10.0.24:8000"
$LoginEndpoint = "/api/v1/auth/login"
$SyncEndpoint = "/api/v1/edan/localidades/sync"

$TestUser = "7051296"
$TestPassword = "12345678"

$Timestamp = Get-Date -Format "yyyyMMddHHmmss"

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "TEST ON LOCAL SERVER" -ForegroundColor Cyan
Write-Host "URL: $BaseUrl" -ForegroundColor Yellow
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Login
$loginUrl = "$BaseUrl$LoginEndpoint"
$loginBody = @{
    usuario = $TestUser
    contrasena = $TestPassword
} | ConvertTo-Json

Write-Host "Logging in..." -ForegroundColor Gray
try {
    $loginResponse = Invoke-RestMethod -Uri $loginUrl -Method POST -ContentType "application/json" -Body $loginBody
    $token = $loginResponse.data.access_token
    Write-Host "Token obtained" -ForegroundColor Green
} catch {
    Write-Host "Login FAILED: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
Write-Host ""

$headers = @{
    "Authorization" = "Bearer $token"
    "Content-Type" = "application/json"
}

# Test 1: Minimal CREATE
Write-Host "TEST 1: Minimal CREATE" -ForegroundColor Cyan
$testId1 = "test-local-minimal-$Timestamp"
$payload1 = @{
    localidades = @(
        @{
            id_local = $testId1
            id_tipo_evento = 5
            id_departamento = 7
            id_provincia = 701
            id_municipio = 70101
            localidad = "Test Local Minimal $Timestamp"
        }
    )
} | ConvertTo-Json -Depth 5

try {
    $response = Invoke-RestMethod -Uri "$BaseUrl$SyncEndpoint" -Method POST -Headers $headers -Body $payload1
    $result = $response.data[0]
    if ($result.aplicado) {
        Write-Host "  SUCCESS: id_edan_localidad = $($result.id_edan_localidad)" -ForegroundColor Green
    } else {
        Write-Host "  FAILED: $($result.error)" -ForegroundColor Red
    }
} catch {
    Write-Host "  EXCEPTION: $($_.ErrorDetails.Message)" -ForegroundColor Red
}
Write-Host ""

# Test 2: CREATE with impacto_poblacion
Write-Host "TEST 2: CREATE with impacto_poblacion" -ForegroundColor Cyan
$testId2 = "test-local-impacto-$Timestamp"
$payload2 = @{
    localidades = @(
        @{
            id_local = $testId2
            id_tipo_evento = 5
            id_departamento = 7
            id_provincia = 701
            id_municipio = 70101
            localidad = "Test Local Impacto $Timestamp"
            imp_poblacion = $true
            impacto_poblacion = @(
                @{
                    id_seccion = "0000000000001-0000000000001"
                    rango = "0-5"
                    fallecidos = 0
                    heridos = 2
                    desaparecidos = 0
                }
            )
        }
    )
} | ConvertTo-Json -Depth 10

try {
    $response = Invoke-RestMethod -Uri "$BaseUrl$SyncEndpoint" -Method POST -Headers $headers -Body $payload2
    $result = $response.data[0]
    if ($result.aplicado) {
        Write-Host "  SUCCESS: id_edan_localidad = $($result.id_edan_localidad)" -ForegroundColor Green
        if ($result.data.impacto_poblacion) {
            Write-Host "  impacto_poblacion created: $($result.data.impacto_poblacion.Count) items" -ForegroundColor Green
        }
    } else {
        Write-Host "  FAILED: $($result.error)" -ForegroundColor Red
    }
} catch {
    Write-Host "  EXCEPTION: $($_.ErrorDetails.Message)" -ForegroundColor Red
}
Write-Host ""

# Test 3: CREATE with servicios_basicos
Write-Host "TEST 3: CREATE with servicios_basicos" -ForegroundColor Cyan
$testId3 = "test-local-servicios-$Timestamp"
$payload3 = @{
    localidades = @(
        @{
            id_local = $testId3
            id_tipo_evento = 5
            id_departamento = 7
            id_provincia = 701
            id_municipio = 70101
            localidad = "Test Local Servicios $Timestamp"
            imp_servicios = $true
            servicios_basicos = @(
                @{
                    id_seccion = "0000000000002-0000000000002"
                    tipo = "energia_electrica"
                    dano_parcial = $true
                    dano_total = $false
                    observaciones = "Postes caidos en el area"
                }
            )
        }
    )
} | ConvertTo-Json -Depth 10

try {
    $response = Invoke-RestMethod -Uri "$BaseUrl$SyncEndpoint" -Method POST -Headers $headers -Body $payload3
    $result = $response.data[0]
    if ($result.aplicado) {
        Write-Host "  SUCCESS: id_edan_localidad = $($result.id_edan_localidad)" -ForegroundColor Green
        if ($result.data.servicios_basicos) {
            Write-Host "  servicios_basicos created: $($result.data.servicios_basicos.Count) items" -ForegroundColor Green
        }
    } else {
        Write-Host "  FAILED: $($result.error)" -ForegroundColor Red
    }
} catch {
    Write-Host "  EXCEPTION: $($_.ErrorDetails.Message)" -ForegroundColor Red
}
Write-Host ""

Write-Host "Test completed." -ForegroundColor Cyan
