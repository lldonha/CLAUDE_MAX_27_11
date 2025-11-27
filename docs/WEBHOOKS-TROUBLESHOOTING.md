# Webhooks n8n - Troubleshooting Guide

## O Problema

Webhooks de produção no n8n (`/webhook/...`) retornam 404 após restart do container, enquanto webhooks de teste (`/webhook-test/...`) funcionam normalmente.

## Por que isso acontece?

1. **Webhooks de teste** (`/webhook-test/...`)
   - Funcionam sempre que o canvas do workflow está aberto
   - Não precisam do workflow ativo
   - São registrados dinamicamente quando você abre o workflow

2. **Webhooks de produção** (`/webhook/...`)
   - Precisam do workflow ATIVO (toggle ON)
   - São registrados quando o n8n inicia E o workflow está ativo
   - Se o workflow estava inativo no momento do restart, o webhook não é registrado

## Solução Definitiva

### 1. Configuração do docker-compose.yml

```yaml
n8n:
  environment:
    # URL base para webhooks - OBRIGATÓRIO
    - WEBHOOK_URL=http://localhost:5678/

    # Evitar desregistrar webhooks ao desligar
    - N8N_SKIP_WEBHOOK_DEREGISTRATION_SHUTDOWN=true

    # Modo de execução regular
    - EXECUTIONS_MODE=regular
```

### 2. Ativar workflows ANTES do restart

```bash
# 1. Acesse o n8n UI
# 2. Para CADA workflow com webhook:
#    - Verifique se está ATIVO (toggle verde)
#    - Se não estiver, ative-o

# 3. Reinicie o n8n
docker restart n8n

# 4. Aguarde ~30 segundos para startup completo
```

### 3. Verificar se webhooks estão registrados

```powershell
# PowerShell
Invoke-RestMethod -Uri "http://localhost:5678/webhook/cosmica-pipeline" -Method POST -ContentType "application/json" -Body '{}'

# Se retornar 404: webhook não registrado
# Se retornar erro 400/500: webhook registrado (erro é do body vazio)
```

## Checklist de Debug

- [ ] Container n8n está rodando? (`docker ps | grep n8n`)
- [ ] Workflow está ATIVO no UI? (toggle verde)
- [ ] `WEBHOOK_URL` está configurado no docker-compose?
- [ ] Reiniciou o n8n após ativar workflows?
- [ ] Esperou 30s após restart?

## Fluxo de Trabalho Recomendado

### Para Desenvolvimento
Use webhooks de teste:
```
POST http://localhost:5678/webhook-test/cosmica-pipeline
```
- Mantenha o canvas do workflow aberto
- Não precisa do workflow ativo

### Para Produção
Use webhooks de produção:
```
POST http://localhost:5678/webhook/cosmica-pipeline
```
- Mantenha o workflow SEMPRE ativo
- Após qualquer restart, verifique se workflows estão ativos

## Script de Diagnóstico

Execute para verificar status:
```powershell
.\scripts\reactivate-webhooks.ps1
```

## Alternativa: Webhook via Cloudflare Tunnel

Se estiver usando Cloudflare Tunnel, configure:
```yaml
environment:
  - WEBHOOK_URL=https://seu-dominio.trycloudflare.com/
```

Isso garante que a URL externa seja usada para webhooks.

## FAQ

**P: Por que o webhook-test funciona mas o webhook não?**
R: webhook-test é registrado quando o canvas está aberto. webhook de produção precisa do workflow ativo.

**P: Preciso reiniciar toda vez que modifico um workflow?**
R: Não. Apenas após criar NOVOS webhooks ou após restart do container.

**P: Posso usar webhook-test em produção?**
R: Não recomendado. Requer canvas aberto e não é confiável para automações.

**P: Como saber quais webhooks estão registrados?**
R: Não há endpoint direto. Teste cada endpoint ou verifique os logs do n8n.
