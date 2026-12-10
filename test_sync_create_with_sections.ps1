# EDAN Sync API - Test CREATE with sections using proper id_seccion format
# The id_seccion format should be: 13 chars + dash + 13 chars (like "1a0357323cb-659d0c9c3d415")

$ErrorActionPreference = "Stop"

$PrimaryUrl = "https://api.climbat.net"
$LoginEndpoint = "/api/v1/auth/login"
$SyncEndpoint = "/api/v1/edan/localidades/sync"

$TestUser = "7051296"
$TestPassword = "12345678"

$Timestamp = Get-Date -Format "yyyyMMddHHmmss"

function New-SectionId {
    # Generate id_seccion in format: 13hex-13hex
    $part1 = [System.Guid]::NewGuid().ToString("N").Substring(0, 13)
    $part2 = [System.Guid]::NewGuid().ToString("N").Substring(0, 13)
    return "$part1-$part2"
}

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "CREATE with Sections - Proper id_seccion Format" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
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
Write-Host "Token obtained" -ForegroundColor Green
Write-Host ""

$TestId = "test-create-sect-$Timestamp"
$secId1 = New-SectionId
$secId2 = New-SectionId
$secId3 = New-SectionId

Write-Host "Generated section IDs:" -ForegroundColor Gray
Write-Host "  impacto_poblacion: $secId1" -ForegroundColor Gray
Write-Host "  servicios_basicos: $secId2" -ForegroundColor Gray
Write-Host "  proteccion: $secId3" -ForegroundColor Gray
Write-Host ""

# CREATE with all sections in one request
$createPayload = @{
    localidades = @(
        @{
            id_local = $TestId
            id_tipo_evento = 5
            id_departamento = 7
            id_provincia = 701
            id_municipio = 70101
            localidad = "Test Create With Sections $Timestamp"
            fecha_llenado = Get-Date -Format "yyyy-MM-dd"
            fecha_evento = Get-Date -Format "yyyy-MM-dd"
            hora_evento = "14:30:00"
            total_poblacion_afectada = 100
            total_familias_afectadas = 20
            total_familias_damnificadas = 5
            
            imp_poblacion = $true
            imp_servicios = $true
            imp_proteccion = $true
            
            # Section 1: impacto_poblacion
            impacto_poblacion = @(
                @{
                    id_seccion = $secId1
                    rango = "0-5"
                    fallecidos = 0
                    heridos = 3
                    desaparecidos = 0
                    observaciones = "Ninos con lesiones menores"
                }
            )
            
            # Section 2: servicios_basicos
            servicios_basicos = @(
                @{
                    id_seccion = $secId2
                    tipo = "energia_electrica"
                    dano_parcial = $true
                    dano_total = $false
                    observaciones = "Postes caidos"
                }
            )
            
            # Section 3: proteccion
            proteccion = @(
                @{
                    id_seccion = $secId3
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
                    apoyo_psicologico = $true
                    reposicion_documentos = $false
                    observaciones = "Seguimiento prenatal"
                }
            )
        }
    )
}

$headers = @{
    "Authorization" = "Bearer $token"
    "Content-Type" = "application/json"
}

$jsonPayload = $createPayload | ConvertTo-Json -Depth 10
Write-Host "Payload (abridged):" -ForegroundColor Gray
Write-Host "  id_local: $TestId" -ForegroundColor Gray
Write-Host "  sections: impacto_poblacion, servicios_basicos, proteccion" -ForegroundColor Gray
Write-Host ""

try {
    $response = Invoke-RestMethod -Uri "$PrimaryUrl$SyncEndpoint" -Method POST -Headers $headers -Body $jsonPayload
    Write-Host "Result: SUCCESS" -ForegroundColor Green
    $result = $response.data[0]
    Write-Host "  aplicado: $($result.aplicado)" -ForegroundColor Cyan
    Write-Host "  conflicto: $($result.conflicto)" -ForegroundColor Cyan
    Write-Host "  id_edan_localidad: $($result.id_edan_localidad)" -ForegroundColor Cyan
    
    if ($result.error) {
        Write-Host "  error: $($result.error)" -ForegroundColor Red
    }
    
    if ($result.data -and $result.data.impacto_poblacion) {
        Write-Host "  impacto_poblacion count: $($result.data.impacto_poblacion.Count)" -ForegroundColor Green
    }
    if ($result.data -and $result.data.servicios_basicos) {
        Write-Host "  servicios_basicos count: $($result.data.servicios_basicos.Count)" -ForegroundColor Green
    }
    if ($result.data -and $result.data.proteccion) {
        Write-Host "  proteccion count: $($result.data.proteccion.Count)" -ForegroundColor Green
    }
    
} catch {
    Write-Host "Result: FAILED" -ForegroundColor Red
    if ($_.ErrorDetails.Message) {
        $err = $_.ErrorDetails.Message | ConvertFrom-Json
        Write-Host ($err | ConvertTo-Json -Depth 10) -ForegroundColor Red
    }
}

Write-Host ""
Write-Host "Test completed." -ForegroundColor Cyan
