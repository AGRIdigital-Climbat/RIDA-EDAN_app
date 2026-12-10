# EDAN SYNC API - TEST SIMPLE con 1:N secciones
# Ejecutar: powershell -ExecutionPolicy Bypass -File test_sync_simple.ps1

$ErrorActionPreference = 'SilentlyContinue'

# Login
Write-Host "=== LOGIN ==="
$loginBody = '{"usuario":"7051296","contrasena":"12345678"}'
$loginResp = Invoke-RestMethod -Uri "https://api.climbat.net/api/v1/auth/login" -Method POST -ContentType "application/json" -Body $loginBody
$token = $loginResp.data.access_token
Write-Host "Token: $token"

# Test ID
$testId = "test-$(Get-Date -Format 'yyyyMMddHHmmss')"

# Payload con secciones 1:N
Write-Host "`n=== CREATING TEST LOCALIDAD ==="
$payload = @{
    localidades = @(
        @{
            id_local = $testId
            id_tipo_localidad = 2
            id_tipo_evento = 5
            id_departamento = 7
            id_provincia = 701
            id_municipio = 70101
            localidad = "Test API $(Get-Date -Format 'yyyy-MM-dd')"
            fecha_llenado = Get-Date -Format 'yyyy-MM-dd'
            fecha_evento = Get-Date -Format 'yyyy-MM-dd'
            hora_evento = "14:30:00"
            
            # SECCIONES 1:N (las que estamos probando)
            impacto_poblacion = @(
                @{
                    id_seccion = "1a035f7g9h2-659d33de4f8i6"
                    rango = "Niño (a) 0-5 años"
                    fallecidos = 2
                    heridos = 5
                    desaparecidos = 0
                    observaciones = "Test impacto"
                }
            )
            
            servicios_basicos = @(
                @{
                    id_seccion = "1a035a2b4cd-659d1a8f9c3d1"
                    tipo = "energia_electrica"
                    dano_parcial = $true
                    dano_total = $false
                    necesidades_inmediatas = "Postes caidos"
                    observaciones = "3 postes en calle principal"
                    fotografia = $null
                    coordenada_lat = -16.5045
                    coordenada_lon = -68.1532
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
                    grupo = @{ id = 1; codigo = "adultos_mayores"; nombre = "Adultos mayores"; orden = 5 }
                    mujeres = 15
                    hombres = 12
                    total = 27
                    apoyo_psicologico = $true
                    reposicion_documentos = $false
                    observaciones = "Requieren medicamentos"
                }
            )
        }
    )
} | ConvertTo-Json -Depth 10

# Guardar payload en archivo
$payload | Out-File -FilePath "test_payload.json" -Encoding UTF8
Write-Host "Payload guardado en test_payload.json"

# Enviar a API
try {
    $response = Invoke-RestMethod -Uri "https://api.climbat.net/api/v1/edan/localidades/sync" `
        -Method POST `
        -Headers @{
            "Authorization" = "Bearer $token"
            "Content-Type" = "application/json"
        } `
        -Body $payload
    
    # Guardar respuesta
    $response | ConvertTo-Json -Depth 10 | Out-File -FilePath "test_response.json" -Encoding UTF8
    Write-Host "Response guardado en test_response.json"
    
    # Mostrar resumen
    Write-Host "`n=== RESULTADO ==="
    Write-Host "Success: $($response.success)"
    Write-Host "Message: $($response.message)"
    
    if ($response.data -and $response.data.Count -gt 0) {
        $item = $response.data[0]
        Write-Host "`nItem 1:"
        Write-Host "  id_local: $($item.id_local)"
        Write-Host "  id_edan_localidad: $($item.id_edan_localidad)"
        Write-Host "  aplicado: $($item.aplicado)"
        Write-Host "  conflicto: $($item.conflicto)"
        
        if ($item.data) {
            $data = $item.data
            Write-Host "`n  Secciones en servidor:"
            Write-Host "    impacto_poblacion: $($data.impacto_poblacion.Count) items"
            Write-Host "    servicios_basicos: $($data.servicios_basicos.Count) items"
            Write-Host "    danos_pecuarios: $($data.danos_pecuarios.Count) items"
            Write-Host "    proteccion: $($data.proteccion.Count) items"
            
            if ($data.impacto_poblacion.Count -gt 0) {
                Write-Host "`n  impacto_poblacion[0]:"
                Write-Host "    id_seccion: $($data.impacto_poblacion[0].id_seccion)"
                Write-Host "    rango: $($data.impacto_poblacion[0].rango)"
                Write-Host "    fallecidos: $($data.impacto_poblacion[0].fallecidos)"
            }
            
            if ($data.servicios_basicos.Count -gt 0) {
                Write-Host "`n  servicios_basicos[0]:"
                Write-Host "    id_seccion: $($data.servicios_basicos[0].id_seccion)"
                Write-Host "    tipo: $($data.servicios_basicos[0].tipo)"
                Write-Host "    observaciones: $($data.servicios_basicos[0].observaciones)"
            }
            
            if ($data.danos_pecuarios.Count -gt 0) {
                Write-Host "`n  danos_pecuarios[0]:"
                Write-Host "    id_seccion: $($data.danos_pecuarios[0].id_seccion)"
                Write-Host "    especie: $($data.danos_pecuarios[0].especie)"
            }
            
            if ($data.proteccion.Count -gt 0) {
                Write-Host "`n  proteccion[0]:"
                Write-Host "    id_seccion: $($data.proteccion[0].id_seccion)"
                Write-Host "    id_grupo_vulnerable_catalogo: $($data.proteccion[0].id_grupo_vulnerable_catalogo)"
                Write-Host "    grupo: $($data.proteccion[0].grupo.nombre)"
            }
        }
    }
} catch {
    Write-Host "ERROR: $_"
}
