# Test SOLO con impacto_poblacion
$ErrorActionPreference = 'SilentlyContinue'

$token = (Invoke-RestMethod -Uri "https://api.climbat.net/api/v1/auth/login" -Method POST -ContentType "application/json" -Body '{"usuario":"7051296","contrasena":"12345678"}').data.access_token

$testId = "solo-impacto-$(Get-Date -Format 'yyyyMMddHHmmss')"

# Payload MINIMAL solo con impacto_poblacion
$payload = @{
    localidades = @(
        @{
            id_local = $testId
            id_tipo_localidad = 2
            id_tipo_evento = 5
            id_departamento = 7
            id_provincia = 701
            id_municipio = 70101
            localidad = "Test Impacto Poblacion"
            fecha_llenado = Get-Date -Format 'yyyy-MM-dd'
            fecha_evento = Get-Date -Format 'yyyy-MM-dd'
            hora_evento = "14:30:00"
            
            # SOLO impacto_poblacion
            impacto_poblacion = @(
                @{
                    id_seccion = "1a035f7g9h2-659d33de4f8i6"
                    rango = "Nino (a) 0-5 anos"
                    fallecidos = 2
                    heridos = 5
                    desaparecidos = 0
                    observaciones = "Test desde PowerShell"
                }
            )
        }
    )
} | ConvertTo-Json -Depth 5

Write-Host "=== TEST: SOLO impactopoblacion ==="
Write-Host "Payload:"
Write-Host $payload

try {
    $response = Invoke-RestMethod -Uri "https://api.climbat.net/api/v1/edan/localidades/sync" `
        -Method POST `
        -Headers @{
            "Authorization" = "Bearer $token"
            "Content-Type" = "application/json"
        } `
        -Body $payload
    
    Write-Host "`n=== RESPONSE ==="
    $response | ConvertTo-Json -Depth 10
} catch {
    Write-Host "ERROR: $_"
}
