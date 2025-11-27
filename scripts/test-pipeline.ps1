# ===========================================
# CÓSMICA DREAD - Test Pipeline Script
# PowerShell script para testar o pipeline
# ===========================================

param(
    [string]$Story = "Eu o colocava para dormir quando ele pediu: Papai, veja se ha monstros debaixo da minha cama. Ao olhar, outro ele me encarava e sussurrava: Papai, tem alguem em cima da minha cama.",
    [string]$BaseUrl = "http://localhost:5678",
    [switch]$UseTestWebhook = $true,
    [switch]$Verbose
)

Write-Host "🎭 CÓSMICA DREAD - Pipeline Test" -ForegroundColor Magenta
Write-Host "=================================" -ForegroundColor Magenta
Write-Host ""

# Construir URL
$webhookPath = if ($UseTestWebhook) { "webhook-test" } else { "webhook" }
$url = "$BaseUrl/$webhookPath/cosmica-pipeline"

Write-Host "📡 URL: $url" -ForegroundColor Cyan
Write-Host "📝 Story: $($Story.Substring(0, [Math]::Min(50, $Story.Length)))..." -ForegroundColor Cyan
Write-Host ""

# Preparar body
$body = @{
    story = $Story
} | ConvertTo-Json

# Timer
$stopwatch = [System.Diagnostics.Stopwatch]::StartNew()

Write-Host "⏳ Iniciando pipeline..." -ForegroundColor Yellow

try {
    $response = Invoke-RestMethod -Uri $url -Method POST -ContentType "application/json" -Body $body -TimeoutSec 600
    
    $stopwatch.Stop()
    $elapsed = $stopwatch.Elapsed
    
    Write-Host ""
    Write-Host "✅ Pipeline concluído!" -ForegroundColor Green
    Write-Host "⏱️  Tempo total: $($elapsed.Minutes)m $($elapsed.Seconds)s" -ForegroundColor Green
    Write-Host ""
    
    # Mostrar resultado
    Write-Host "📊 Resultado:" -ForegroundColor Cyan
    Write-Host "   Pipeline ID: $($response.pipeline_id)" -ForegroundColor White
    Write-Host "   Job UUID: $($response.job_uuid)" -ForegroundColor White
    Write-Host "   Duration: $($response.duration_seconds)s" -ForegroundColor White
    Write-Host ""
    
    # Stories
    Write-Host "📚 Stories geradas:" -ForegroundColor Cyan
    foreach ($lang in @("pt-BR", "en-US", "es-ES")) {
        $story = $response.stories.$lang
        if ($story) {
            Write-Host "   [$lang] $($story.title)" -ForegroundColor White
        }
    }
    Write-Host ""
    
    # Image Prompts
    $prompts = $response.media.image_prompts
    Write-Host "🎨 Image Prompts: $($prompts.Count) cenas" -ForegroundColor Cyan
    if ($Verbose -and $prompts) {
        foreach ($p in $prompts) {
            Write-Host "   [$($p.scene)] $($p.image_prompt.Substring(0, [Math]::Min(60, $p.image_prompt.Length)))..." -ForegroundColor Gray
        }
    }
    Write-Host ""
    
    # TTS
    $tts = $response.media.tts_payload
    Write-Host "🎙️  TTS Segments: $($tts.segments.Count) áudios" -ForegroundColor Cyan
    Write-Host "   Batch ID: $($tts.batch_id)" -ForegroundColor White
    Write-Host ""
    
    # Salvar resultado
    $outputPath = "pipeline-result-$(Get-Date -Format 'yyyyMMdd-HHmmss').json"
    $response | ConvertTo-Json -Depth 10 | Out-File -FilePath $outputPath -Encoding UTF8
    Write-Host "💾 Resultado salvo em: $outputPath" -ForegroundColor Green
    
    return $response
}
catch {
    $stopwatch.Stop()
    Write-Host ""
    Write-Host "❌ Erro no pipeline!" -ForegroundColor Red
    Write-Host "   $($_.Exception.Message)" -ForegroundColor Red
    
    if ($_.Exception.Response) {
        $reader = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream())
        $errorBody = $reader.ReadToEnd()
        Write-Host "   Response: $errorBody" -ForegroundColor Red
    }
    
    throw
}
