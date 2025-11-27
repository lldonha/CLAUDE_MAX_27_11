# ===========================================
# COSMICA DREAD - Test ComfyUI API
# PowerShell script para testar geracao de imagens
# ===========================================

param(
    [string]$ComfyUIApiUrl = "http://localhost:8002",
    [string]$ComfyUIUrl = "http://localhost:8188",
    [string]$PipelineId = "test_$(Get-Date -Format 'yyyyMMddHHmmss')",
    [switch]$SkipHealthCheck
)

Write-Host "COSMICA DREAD - ComfyUI API Test" -ForegroundColor Magenta
Write-Host "=================================" -ForegroundColor Magenta
Write-Host ""

# Health check do ComfyUI nativo
if (-not $SkipHealthCheck) {
    Write-Host "1. Verificando ComfyUI nativo ($ComfyUIUrl)..." -ForegroundColor Yellow
    try {
        $comfyHealth = Invoke-RestMethod -Uri "$ComfyUIUrl/system_stats" -Method GET -TimeoutSec 5
        Write-Host "   ComfyUI nativo: OK" -ForegroundColor Green
    } catch {
        Write-Host "   ComfyUI nativo: NAO ACESSIVEL" -ForegroundColor Red
        Write-Host "   Verifique se o ComfyUI esta rodando em $ComfyUIUrl" -ForegroundColor Yellow
        Write-Host ""
        exit 1
    }
    Write-Host ""
}

# Health check do API Wrapper
Write-Host "2. Verificando ComfyUI API Wrapper ($ComfyUIApiUrl)..." -ForegroundColor Yellow
try {
    $apiHealth = Invoke-RestMethod -Uri "$ComfyUIApiUrl/health" -Method GET -TimeoutSec 5
    Write-Host "   API Wrapper: $($apiHealth.status)" -ForegroundColor Green
    Write-Host "   ComfyUI Host: $($apiHealth.comfyui_host)" -ForegroundColor White
    Write-Host "   Connected: $($apiHealth.comfyui_connected)" -ForegroundColor White
} catch {
    Write-Host "   API Wrapper: NAO ACESSIVEL" -ForegroundColor Red
    Write-Host "   Verifique se o container comfyui_api esta rodando" -ForegroundColor Yellow
    Write-Host "   Execute: docker-compose up -d comfyui-api" -ForegroundColor Yellow
    Write-Host ""
    exit 1
}
Write-Host ""

# Testar geracao de uma unica cena
Write-Host "3. Testando geracao de uma cena..." -ForegroundColor Yellow
$singleSceneBody = @{
    positive_prompt = "A dimly lit bedroom at night, single bed with rumpled sheets, window casting pale moonlight shadows across the floor, dust particles floating in the air, old wooden furniture, atmospheric horror scene, cinematic lighting"
    negative_prompt = "bright colors, cheerful, cartoon, anime, daylight, modern furniture"
    scene_type = "cold_tension"
    seed = 123456
    pipeline_id = $PipelineId
    scene_index = 0
} | ConvertTo-Json

$stopwatch = [System.Diagnostics.Stopwatch]::StartNew()

try {
    Write-Host "   Enviando request..." -ForegroundColor Gray
    $singleResult = Invoke-RestMethod -Uri "$ComfyUIApiUrl/generate-scene" -Method POST -ContentType "application/json" -Body $singleSceneBody -TimeoutSec 300

    $stopwatch.Stop()
    $elapsed = $stopwatch.Elapsed

    if ($singleResult.success) {
        Write-Host "   Geracao concluida em $($elapsed.Minutes)m $($elapsed.Seconds)s" -ForegroundColor Green
        Write-Host "   Prompt ID: $($singleResult.prompt_id)" -ForegroundColor White
        Write-Host "   Seed usado: $($singleResult.seed_used)" -ForegroundColor White
        Write-Host "   Resolucao: $($singleResult.resolution)" -ForegroundColor White
        if ($singleResult.download_urls.Count -gt 0) {
            Write-Host "   Download URL: $($singleResult.download_urls[0])" -ForegroundColor Cyan
        }
    } else {
        Write-Host "   FALHA: $($singleResult.error)" -ForegroundColor Red
    }
} catch {
    $stopwatch.Stop()
    Write-Host "   ERRO: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
Write-Host ""

# Testar geracao em batch (multiplas cenas)
Write-Host "4. Testando geracao em batch (4 cenas)..." -ForegroundColor Yellow
$batchBody = @{
    pipeline_id = "${PipelineId}_batch"
    image_prompts = @(
        @{
            scene = "0-15s"
            image_prompt = "Wide shot of an old Victorian house at dusk, warm amber light spilling from windows, autumn leaves scattered on pathway, nostalgic and inviting atmosphere but with subtle ominous undertones"
            negative_prompt = "modern building, daylight, winter, snow"
        },
        @{
            scene = "15-30s"
            image_prompt = "Interior hallway of old house, cold blue moonlight filtering through dusty windows, long shadows stretching across wooden floor, empty picture frames on walls, unsettling silence"
            negative_prompt = "bright lighting, people, modern decor"
        },
        @{
            scene = "30-45s"
            image_prompt = "Close-up of a child's bedroom door slightly ajar, darkness beyond, small handprint visible on door frame, toys scattered on floor, tension building"
            negative_prompt = "open door, bright room, happy scene"
        },
        @{
            scene = "45-60s"
            image_prompt = "Extreme close-up of wide terrified eyes reflecting something unseen, face partially in shadow, desaturated colors, dramatic horror reveal moment, high contrast"
            negative_prompt = "full face visible, calm expression, colorful"
        }
    )
} | ConvertTo-Json -Depth 10

$stopwatch = [System.Diagnostics.Stopwatch]::StartNew()

try {
    Write-Host "   Enviando batch de 4 cenas..." -ForegroundColor Gray
    Write-Host "   (Isso pode levar 2-4 minutos)" -ForegroundColor Gray
    $batchResult = Invoke-RestMethod -Uri "$ComfyUIApiUrl/generate-from-pipeline" -Method POST -ContentType "application/json" -Body $batchBody -TimeoutSec 600

    $stopwatch.Stop()
    $elapsed = $stopwatch.Elapsed

    Write-Host ""
    Write-Host "   Batch concluido em $($elapsed.Minutes)m $($elapsed.Seconds)s" -ForegroundColor Green
    Write-Host "   Total: $($batchResult.total_scenes) cenas" -ForegroundColor White
    Write-Host "   Sucesso: $($batchResult.successful)" -ForegroundColor $(if ($batchResult.successful -eq $batchResult.total_scenes) { "Green" } else { "Yellow" })
    Write-Host "   Falhas: $($batchResult.failed)" -ForegroundColor $(if ($batchResult.failed -eq 0) { "Green" } else { "Red" })
    Write-Host "   Tempo total: $($batchResult.total_time_seconds)s" -ForegroundColor White

    Write-Host ""
    Write-Host "   Imagens geradas:" -ForegroundColor Cyan
    foreach ($img in $batchResult.images) {
        $status = if ($img.success) { "[OK]" } else { "[ERRO]" }
        $color = if ($img.success) { "Green" } else { "Red" }
        Write-Host "     $status $($img.original_scene)" -ForegroundColor $color
        if ($img.success -and $img.download_urls.Count -gt 0) {
            Write-Host "         URL: $($img.download_urls[0])" -ForegroundColor Gray
        }
    }
} catch {
    $stopwatch.Stop()
    Write-Host "   ERRO: $($_.Exception.Message)" -ForegroundColor Red
}
Write-Host ""

# Listar imagens geradas
Write-Host "5. Listando imagens geradas para este teste..." -ForegroundColor Yellow
try {
    $images = Invoke-RestMethod -Uri "$ComfyUIApiUrl/list-images?pipeline_id=$PipelineId" -Method GET -TimeoutSec 10
    if ($images.images.Count -gt 0) {
        Write-Host "   Encontradas $($images.images.Count) imagens:" -ForegroundColor Green
        foreach ($img in $images.images) {
            Write-Host "     - $($img.filename) ($([math]::Round($img.size_bytes/1024))KB)" -ForegroundColor White
        }
    } else {
        Write-Host "   Nenhuma imagem encontrada (podem estar no output do ComfyUI nativo)" -ForegroundColor Yellow
    }
} catch {
    Write-Host "   Erro ao listar imagens: $($_.Exception.Message)" -ForegroundColor Red
}

Write-Host ""
Write-Host "Teste concluido!" -ForegroundColor Green
Write-Host ""
Write-Host "Proximos passos:" -ForegroundColor Cyan
Write-Host "  1. Verifique as imagens no ComfyUI: $ComfyUIUrl" -ForegroundColor White
Write-Host "  2. Ou baixe via API: $ComfyUIApiUrl/view/<filename>" -ForegroundColor White
Write-Host ""
