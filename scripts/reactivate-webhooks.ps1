# ===========================================
# COSMICA DREAD - Reactivate Webhooks Script
# PowerShell script para reativar webhooks apos restart do n8n
# ===========================================

param(
    [string]$BaseUrl = "http://localhost:5678",
    [switch]$Force
)

Write-Host "COSMICA DREAD - Webhook Reactivation" -ForegroundColor Magenta
Write-Host "=====================================" -ForegroundColor Magenta
Write-Host ""

# Verificar se n8n esta acessivel
Write-Host "Verificando conexao com n8n..." -ForegroundColor Yellow
try {
    $health = Invoke-RestMethod -Uri "$BaseUrl/healthz" -Method GET -TimeoutSec 5
    Write-Host "n8n esta online!" -ForegroundColor Green
} catch {
    Write-Host "ERRO: n8n nao esta acessivel em $BaseUrl" -ForegroundColor Red
    Write-Host "Verifique se o container esta rodando: docker ps | grep n8n" -ForegroundColor Yellow
    exit 1
}

Write-Host ""
Write-Host "IMPORTANTE: Webhooks de producao no n8n" -ForegroundColor Cyan
Write-Host ""
Write-Host "O problema de webhooks nao registrarem apos restart acontece porque:" -ForegroundColor White
Write-Host "  1. Workflows precisam estar ATIVOS (toggle ON)" -ForegroundColor White
Write-Host "  2. O n8n precisa reiniciar apos ativar workflows" -ForegroundColor White
Write-Host "  3. WEBHOOK_URL precisa estar configurado corretamente" -ForegroundColor White
Write-Host ""
Write-Host "SOLUCOES:" -ForegroundColor Yellow
Write-Host ""
Write-Host "1. Via UI (recomendado):" -ForegroundColor Cyan
Write-Host "   - Acesse $BaseUrl" -ForegroundColor White
Write-Host "   - Para cada workflow com webhook:" -ForegroundColor White
Write-Host "     a) Desative o workflow (toggle OFF)" -ForegroundColor White
Write-Host "     b) Espere 2 segundos" -ForegroundColor White
Write-Host "     c) Reative o workflow (toggle ON)" -ForegroundColor White
Write-Host ""
Write-Host "2. Via Docker restart:" -ForegroundColor Cyan
Write-Host "   docker restart n8n" -ForegroundColor White
Write-Host "   # Aguarde 30s para startup completo" -ForegroundColor Gray
Write-Host ""
Write-Host "3. Via API (se tiver credenciais configuradas):" -ForegroundColor Cyan
Write-Host "   # Listar workflows" -ForegroundColor Gray
Write-Host '   curl -X GET "$BaseUrl/api/v1/workflows"' -ForegroundColor White
Write-Host ""

# Testar endpoints comuns
Write-Host ""
Write-Host "Testando endpoints de webhook conhecidos..." -ForegroundColor Yellow

$endpoints = @(
    "/webhook/cosmica-pipeline",
    "/webhook/cosmica-pipeline-v2",
    "/webhook/supervisor-v2",
    "/webhook/generate-images"
)

foreach ($endpoint in $endpoints) {
    $url = "$BaseUrl$endpoint"
    try {
        # Usar OPTIONS ou HEAD para verificar se endpoint existe
        $response = Invoke-WebRequest -Uri $url -Method POST -ContentType "application/json" -Body '{}' -TimeoutSec 5 -ErrorAction SilentlyContinue
        Write-Host "  [OK] $endpoint" -ForegroundColor Green
    } catch {
        $statusCode = $_.Exception.Response.StatusCode.value__
        if ($statusCode -eq 404) {
            Write-Host "  [ERRO] $endpoint - Webhook nao registrado (404)" -ForegroundColor Red
        } elseif ($statusCode -eq 400 -or $statusCode -eq 500) {
            # 400/500 significa que o webhook existe, mas o body esta incorreto
            Write-Host "  [OK] $endpoint (webhook registrado)" -ForegroundColor Green
        } else {
            Write-Host "  [?] $endpoint - Status: $statusCode" -ForegroundColor Yellow
        }
    }
}

Write-Host ""
Write-Host "Para usar webhooks de TESTE (nao precisam estar ativos):" -ForegroundColor Cyan
Write-Host "  Use: /webhook-test/nome-do-workflow" -ForegroundColor White
Write-Host "  Requer: Canvas do workflow aberto no navegador" -ForegroundColor Gray
Write-Host ""
Write-Host "Para usar webhooks de PRODUCAO:" -ForegroundColor Cyan
Write-Host "  Use: /webhook/nome-do-workflow" -ForegroundColor White
Write-Host "  Requer: Workflow ativo (toggle ON)" -ForegroundColor Gray
Write-Host ""
