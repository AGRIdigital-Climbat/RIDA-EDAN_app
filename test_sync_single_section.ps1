# Test single section update to isolate backend issue

$ErrorActionPreference = "Stop"

$BaseUrl = "https://api.climbat.net"
$token = (Invoke-RestMethod -Uri "$BaseUrl/api/v1/auth/login" -Method POST -ContentType "application/json" -Body (@{usuario="7051296";contrasena="12345678"} | ConvertTo-Json)).data.access_token
$headers = @{"Authorization"="Bearer $token";"Content-Type"="application/json"}

$ts = Get-Date -Format "yyyyMMddHHmmss"
$id = "test-single-$ts"
$future = (Get-Date).AddHours(24).ToString("yyyy-MM-ddTHH:mm:ss")

Write-Host "Creating base localidad..." -ForegroundColor Cyan
$create = @{localidades=@(@{id_local=$id;id_tipo_evento=5;id_departamento=7;id_provincia=701;id_municipio=70101;localidad="Test $ts"})} | ConvertTo-Json
$r = Invoke-RestMethod -Uri "$BaseUrl/api/v1/edan/localidades/sync" -Method POST -Headers $headers -Body $create
Write-Host "Created: id=$($r.data[0].id_edan_localidad)" -ForegroundColor Green

Write-Host "`nTest 1: Update with SINGLE impacto_poblacion item (minimal)" -ForegroundColor Cyan
$update1 = @{
    localidades = @(
        @{
            id_local = $id
            fecha_modificacion = $future
            impacto_poblacion = @(
                @{
                    id_seccion = "0000000000001-0000000000001"
                    rango = "0-5"
                    fallecidos = 0
                    heridos = 1
                    desaparecidos = 0
                }
            )
        }
    )
} | ConvertTo-Json -Depth 5

$r1 = Invoke-RestMethod -Uri "$BaseUrl/api/v1/edan/localidades/sync" -Method POST -Headers $headers -Body $update1
$result1 = $r1.data[0]
Write-Host "aplicado=$($result1.aplicado) conflicto=$($result1.conflicto)" -ForegroundColor $(if($result1.aplicado){"Green"}else{"Red"})
if($result1.error){Write-Host "error: $($result1.error)" -ForegroundColor Red}
if($result1.data.impacto_poblacion){Write-Host "impacto_poblacion count: $($result1.data.impacto_poblacion.Count)" -ForegroundColor Green}

Write-Host "`nTest 2: Update with SINGLE servicios_basicos item" -ForegroundColor Cyan
$id2 = "test-serv-$ts"
$create2 = @{localidades=@(@{id_local=$id2;id_tipo_evento=5;id_departamento=7;id_provincia=701;id_municipio=70101;localidad="Test serv $ts"})} | ConvertTo-Json
$r2create = Invoke-RestMethod -Uri "$BaseUrl/api/v1/edan/localidades/sync" -Method POST -Headers $headers -Body $create2
Write-Host "Created: id=$($r2create.data[0].id_edan_localidad)" -ForegroundColor Green

$update2 = @{
    localidades = @(
        @{
            id_local = $id2
            fecha_modificacion = $future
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
} | ConvertTo-Json -Depth 5

$r2 = Invoke-RestMethod -Uri "$BaseUrl/api/v1/edan/localidades/sync" -Method POST -Headers $headers -Body $update2
$result2 = $r2.data[0]
Write-Host "aplicado=$($result2.aplicado) conflicto=$($result2.conflicto)" -ForegroundColor $(if($result2.aplicado){"Green"}else{"Red"})
if($result2.error){Write-Host "error: $($result2.error)" -ForegroundColor Red}
if($result2.data.servicios_basicos){Write-Host "servicios_basicos count: $($result2.data.servicios_basicos.Count)" -ForegroundColor Green}

Write-Host "`nTest 3: Update with necesidad_humanitaria (1:1 object)" -ForegroundColor Cyan
$id3 = "test-need-$ts"
$create3 = @{localidades=@(@{id_local=$id3;id_tipo_evento=5;id_departamento=7;id_provincia=701;id_municipio=70101;localidad="Test need $ts"})} | ConvertTo-Json
$r3create = Invoke-RestMethod -Uri "$BaseUrl/api/v1/edan/localidades/sync" -Method POST -Headers $headers -Body $create3
Write-Host "Created: id=$($r3create.data[0].id_edan_localidad)" -ForegroundColor Green

$update3 = @{
    localidades = @(
        @{
            id_local = $id3
            fecha_modificacion = $future
            imp_necesidades = $true
            necesidad_humanitaria = @{
                alimentos = $true
                refugio_vivienda = $false
                ropa_cama = $false
                articulos_higiene = $true
                articulos_cocina = $false
                prendas_vestir = $false
                herramientas = $false
                almacenamiento_agua = $false
                banos = $false
                obs_alimentos = "Test alimentos"
            }
        }
    )
} | ConvertTo-Json -Depth 5

$r3 = Invoke-RestMethod -Uri "$BaseUrl/api/v1/edan/localidades/sync" -Method POST -Headers $headers -Body $update3
$result3 = $r3.data[0]
Write-Host "aplicado=$($result3.aplicado) conflicto=$($result3.conflicto)" -ForegroundColor $(if($result3.aplicado){"Green"}else{"Red"})
if($result3.error){Write-Host "error: $($result3.error)" -ForegroundColor Red}

Write-Host "`nDone." -ForegroundColor Cyan
