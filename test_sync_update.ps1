# EDAN SYNC API - TEST UPDATE con secciones 1:N
$ErrorActionPreference = 'Continue'

$testId = "test-update-$(Get-Date -Format 'yyyyMMddHHmmss')"
$serverId = $null

# ============ STEP 1: CREATE (minimal) ============
Write-Host "========================================"
Write-Host "STEP 1: CREATE localidad (minimal)"
Write-Host "========================================"

$createPayload = @{
    localidades = @(
        @{
            id_local = $testId
            id_tipo_localidad = 2
            id_tipo_evento = 5
            id_departamento = 7
            id_provincia = 701
            id_municipio = 70101
            localidad = "Test UPDATE $(Get-Date -Format 'yyyy-MM-dd')"
            fecha_llenado = Get-Date -Format 'yyyy-MM-dd'
            fecha_evento = Get-Date -Format 'yyyy-MM-dd'
            hora_evento = "14:30:00"
        }
    )
} | ConvertTo-Json -Depth 10

try {
    $response = Invoke-WebRequest -Uri "https://api.climbat.net/api/v1/edan/localidades/sync" `
        -Method POST `
        -Headers @{
            "Authorization" = "Bearer $env:EDAN_TOKEN"
            "Content-Type" = "application/json"
        } `
        -Body $createPayload `
        -ContentType "application/json"
    
    $result = $response.Content | ConvertFrom-Json
    $serverId = $result.data[0].id_edan_localidad
    Write-Host "✓ CREATE exitoso. Server ID: $serverId"
} catch {
    Write-Host "✗ CREATE fallido: $_"
    exit 1
}

# ============ STEP 2: UPDATE con secciones 1:N ============
Write-Host "`n========================================"
Write-Host "STEP 2: UPDATE con secciones 1:N"
Write-Host "========================================"

$updatePayload = @{
    localidades = @(
        @{
            id_local = $testId
            id_tipo_localidad = 2
            id_tipo_evento = 5
            id_departamento = 7
            id_provincia = 701
            id_municipio = 70101
            localidad = "Test UPDATE $(Get-Date -Format 'yyyy-MM-dd')"
            fecha_modificacion = (Get-Date).AddMinutes(1).ToString('yyyy-MM-ddTHH:mm:ss')
            
            # 1:N SECTIONS - Las que fallan en CREATE
            impacto_poblacion = @(
                @{
                    id_seccion = "1a035f7g9h2-659d33de4f8i6"
                    rango = "Niño (a) 0-5 años"
                    fallecidos = 2
                    heridos = 5
                    desaparecidos = 0
                    observaciones = ""
                },
                @{
                    id_seccion = "1a035g8h0i3-659d44ef5g9j7"
                    rango = "Adulto de 19-60 años"
                    fallecidos = 5
                    heridos = 15
                    desaparecidos = 2
                    observaciones = "Mayoria atrapados en edificios"
                }
            )
            
            servicios_basicos = @(
                @{
                    id_seccion = "1a035a2b4cd-659d1a8f9c3d1"
                    tipo = "energia_electrica"
                    dano_parcial = $true
                    dano_total = $false
                    necesidades_inmediatas = "Reparacion de postes"
                    observaciones = "3 postes caidos en calle principal"
                    fotografia = $null
                    coordenada_lat = -16.5045
                    coordenada_lon = -68.1532
                },
                @{
                    id_seccion = "1a035b3c5de-659d1f9a0b4e2"
                    tipo = "agua_potable"
                    dano_parcial = $true
                    dano_total = $false
                    necesidades_inmediatas = "Tuberia rota"
                    observaciones = "Fuga en kilometro 5"
                    fotografia = $null
                    coordenada_lat = -16.51
                    coordenada_lon = -68.16
                }
            )
            
            danos_pecuarios = @(
                @{
                    id_seccion = "1a035e6f8g1-659d2ecd3e7h5"
                    especie = "Bovino"
                    id_especie = 1
                    raza = "Holstein"
                    animales_afectados = 25
                    animales_muertos = 3
                    necesidades_inmediatas = "Vacunas"
                    fotografia = $null
                    coordenada_lat = -16.5
                    coordenada_lon = -68.1
                }
            )
            
            proteccion = @(
                @{
                    id_seccion = "1a0367eo5p6-659den5o6p7q8"
                    id_grupo_vulnerable_catalogo = 1
                    grupo = @{
                        id = 1
                        codigo = "adultos_mayores"
                        nombre = "Adultos mayores"
                        orden = 5
                    }
                    mujeres = 15
                    hombres = 12
                    total = 27
                    apoyo_psicologico = $true
                    reposicion_documentos = $false
                    observaciones = "Requieren medicamentos para presion"
                }
            )
        }
    )
} | ConvertTo-Json -Depth 10

Write-Host "Payload size: $($updatePayload.Length) characters"
Write-Host "Sections included:"
Write-Host "  - impacto_poblacion: $($updatePayload | ConvertFrom-Json).localidades[0].impacto_poblacion.Count items"
Write-Host "  - servicios_basicos: $($updatePayload | ConvertFrom-Json).localidades[0].servicios_basicos.Count items"
Write-Host "  - danos_pecuarios: $($updatePayload | ConvertFrom-Json).localidades[0].danos_pecuarios.Count items"
Write-Host "  - proteccion: $($updatePayload | ConvertFrom-Json).localidades[0].proteccion.Count items"

try {
    $response = Invoke-WebRequest -Uri "https://api.climbat.net/api/v1/edan/localidades/sync" `
        -Method POST `
        -Headers @{
            "Authorization" = "Bearer $env:EDAN_TOKEN"
            "Content-Type" = "application/json"
        } `
        -Body $updatePayload `
        -ContentType "application/json"
    
    $result = $response.Content | ConvertFrom-Json
    $data = $result.data[0]
    
    Write-Host "`n✓ UPDATE Response:"
    Write-Host "  aplicado: $($data.aplicado)"
    Write-Host "  conflicto: $($data.conflicto)"
    
    $sections = $data.data
    Write-Host "`n  Secciones recibidas por servidor:"
    Write-Host "    impacto_poblacion: $($sections.impacto_poblacion.Count) items"
    Write-Host "    servicios_basicos: $($sections.servicios_basicos.Count) items"
    Write-Host "    danos_pecuarios: $($sections.danos_pecuarios.Count) items"
    Write-Host "    proteccion: $($sections.proteccion.Count) items"
    
    if ($sections.impacto_poblacion.Count -gt 0) {
        Write-Host "`n  impacto_poblacion data:"
        $sections.impacto_poblacion | ForEach-Object {
            Write-Host "    - $($_.rango): fallecidos=$($_.fallecidos), heridos=$($_.heridos)"
        }
    }
    
    if ($sections.servicios_basicos.Count -gt 0) {
        Write-Host "`n  servicios_basicos data:"
        $sections.servicios_basicos | ForEach-Object {
            Write-Host "    - $($_.tipo): dano_parcial=$($_.dano_parcial), observaciones='$($_.observaciones)'"
        }
    }
    
} catch {
    Write-Host "✗ UPDATE fallido: $_"
    if ($_.Exception.Response) {
        $reader = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream())
        $reader.ReadToEnd()
    }
}
