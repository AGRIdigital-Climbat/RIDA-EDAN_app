# EDAN Sync API - Debug Section Insertion
# Test each section type individually to find the failing one

$ErrorActionPreference = "Stop"

$PrimaryUrl = "https://api.climbat.net"
$LoginEndpoint = "/api/v1/auth/login"
$SyncEndpoint = "/api/v1/edan/localidades/sync"

$TestUser = "7051296"
$TestPassword = "12345678"

$Timestamp = Get-Date -Format "yyyyMMddHHmmss"

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "DEBUG: Testing Individual Sections" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Login
$loginUrl = "$PrimaryUrl$LoginEndpoint"
$loginBody = @{
    usuario = $TestUser
    contrasena = $TestPassword
} | ConvertTo-Json

$loginResponse = Invoke-RestMethod -Uri $loginUrl -Method POST -ContentType "application/json" -Body $loginBody
$token = $loginResponse.data.access_token
Write-Host "Logged in successfully" -ForegroundColor Green
Write-Host ""

$headers = @{
    "Authorization" = "Bearer $token"
    "Content-Type" = "application/json"
}

$tests = @(
    @{
        name = "impacto_poblacion (no observaciones)"
        id = "test-sec-imp-$Timestamp"
        payload = @{
            localidades = @(
                @{
                    id_local = "test-sec-imp-$Timestamp"
                    id_tipo_evento = 5
                    id_departamento = 7
                    id_provincia = 701
                    id_municipio = 70101
                    localidad = "Test impacto $Timestamp"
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
        }
    },
    @{
        name = "servicios_basicos (minimal)"
        id = "test-sec-serv-$Timestamp"
        payload = @{
            localidades = @(
                @{
                    id_local = "test-sec-serv-$Timestamp"
                    id_tipo_evento = 5
                    id_departamento = 7
                    id_provincia = 701
                    id_municipio = 70101
                    localidad = "Test servicios $Timestamp"
                    imp_servicios = $true
                    servicios_basicos = @(
                        @{
                            id_seccion = "0000000000002-0000000000002"
                            tipo = "energia_electrica"
                            dano_parcial = $true
                            dano_total = $false
                        }
                    )
                }
            )
        }
    },
    @{
        name = "proteccion (sin grupo nested)"
        id = "test-sec-prot-$Timestamp"
        payload = @{
            localidades = @(
                @{
                    id_local = "test-sec-prot-$Timestamp"
                    id_tipo_evento = 5
                    id_departamento = 7
                    id_provincia = 701
                    id_municipio = 70101
                    localidad = "Test proteccion $Timestamp"
                    imp_proteccion = $true
                    proteccion = @(
                        @{
                            id_seccion = "0000000000003-0000000000003"
                            id_grupo_vulnerable_catalogo = 1
                            mujeres = 5
                            hombres = 0
                            total = 5
                        }
                    )
                }
            )
        }
    },
    @{
        name = "danos_pecuarios (sin observaciones)"
        id = "test-sec-pec-$Timestamp"
        payload = @{
            localidades = @(
                @{
                    id_local = "test-sec-pec-$Timestamp"
                    id_tipo_evento = 5
                    id_departamento = 7
                    id_provincia = 701
                    id_municipio = 70101
                    localidad = "Test pecuario $Timestamp"
                    imp_agropecuario = $true
                    danos_pecuarios = @(
                        @{
                            id_seccion = "0000000000004-0000000000004"
                            especie = "Bovino"
                            id_especie = 1
                            animales_afectados = 8
                            animales_muertos = 2
                        }
                    )
                }
            )
        }
    },
    @{
        name = "danos_vivienda (minimal)"
        id = "test-sec-viv-$Timestamp"
        payload = @{
            localidades = @(
                @{
                    id_local = "test-sec-viv-$Timestamp"
                    id_tipo_evento = 5
                    id_departamento = 7
                    id_provincia = 701
                    id_municipio = 70101
                    localidad = "Test vivienda $Timestamp"
                    imp_vivienda = $true
                    danos_vivienda = @(
                        @{
                            id_seccion = "0000000000005-0000000000005"
                            comunidad = "Test Comunidad"
                            dano_parcial = 10
                            dano_total = 2
                        }
                    )
                }
            )
        }
    }
)

foreach ($test in $tests) {
    Write-Host "TEST: $($test.name)" -ForegroundColor Cyan
    Write-Host "----------------------------------------" -ForegroundColor Gray
    
    $jsonPayload = $test.payload | ConvertTo-Json -Depth 10
    
    try {
        $response = Invoke-RestMethod -Uri "$PrimaryUrl$SyncEndpoint" -Method POST -Headers $headers -Body $jsonPayload
        
        $result = $response.data[0]
        if ($result.aplicado -eq $true) {
            Write-Host "  RESULT: SUCCESS (id_edan_localidad: $($result.id_edan_localidad))" -ForegroundColor Green
        } else {
            Write-Host "  RESULT: FAILED" -ForegroundColor Red
            if ($result.error) {
                Write-Host "  ERROR: $($result.error)" -ForegroundColor Red
            }
        }
    } catch {
        Write-Host "  RESULT: EXCEPTION" -ForegroundColor Red
        if ($_.ErrorDetails.Message) {
            Write-Host "  $($_.ErrorDetails.Message)" -ForegroundColor Red
        }
    }
    
    Write-Host ""
}

Write-Host "All tests completed." -ForegroundColor Cyan
