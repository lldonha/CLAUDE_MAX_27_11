# 🛠️ CÓSMICA DREAD - Setup Guide

## Pré-requisitos

### Hardware
- **GPU**: NVIDIA RTX 4070 12GB ou superior
- **RAM**: 64GB recomendado (mínimo 32GB)
- **Storage**: 100GB+ para modelos

### Software
- Docker Desktop com suporte a GPU
- Ollama instalado nativamente
- Git

## Instalação Passo a Passo

### 1. Clonar Repositório

```bash
git clone https://github.com/lldonha/cosmica-dread.git
cd cosmica-dread
```

### 2. Configurar Ambiente

```bash
cp .env.example .env
```

Editar `.env` com seus caminhos:
```env
COMFYUI_MODELS_PATH=E:/ComfyUI/models
TTS_VOICES_PATH=E:/F5-TTS/voices
```

### 3. Baixar Modelos

#### Ollama
```bash
ollama pull qwen2.5:14b-instruct-q4_K_M
```

#### Flux (ComfyUI)
Baixar `flux1-dev-fp8.safetensors` e colocar em:
```
E:/ComfyUI/models/checkpoints/
```

### 4. Subir Stack

```bash
# Stack básica (sem tunnel)
docker-compose up -d

# Com Cloudflare Tunnel
docker-compose --profile tunnel up -d
```

### 5. Configurar n8n

1. Acesse http://localhost:5678
2. Crie uma conta
3. Importe os workflows de `/workflows/`
4. Configure credencial PostgreSQL:
   - Host: `pg` (ou `host.docker.internal`)
   - Port: `5432`
   - Database: `n8n_ai_agent`
   - User: `lucas`
   - Password: `1234`

### 6. Ativar Workflows

Ative (toggle ON) os workflows na ordem:
1. Supervisor Multilingual v2
2. Media Generator
3. Pipeline Principal

### 7. Testar

```powershell
.\scripts\test-pipeline.ps1
```

## Troubleshooting

### Webhook não registra (404)

Se receber "webhook not registered":
1. Desative e reative o workflow
2. Use `-test` URL temporariamente
3. Reinicie n8n: `docker restart n8n`

### Ollama timeout

Aumente timeout no workflow:
```javascript
options: { timeout: 300000 }  // 5 minutos
```

### ComfyUI sem GPU

Verificar se Docker tem acesso à GPU:
```bash
docker run --rm --gpus all nvidia/cuda:12.0-base nvidia-smi
```

### PostgreSQL conexão recusada

Verificar se container está rodando:
```bash
docker ps | grep pg
docker logs pg
```

## Arquitetura de Rede

```
┌─────────────────────────────────────────┐
│           Docker Network                │
│         (cosmica_network)               │
├─────────────────────────────────────────┤
│                                         │
│  ┌─────────┐  ┌──────┐  ┌─────────┐    │
│  │  n8n    │  │  pg  │  │ comfyui │    │
│  │ :5678   │  │:5432 │  │  :8188  │    │
│  └────┬────┘  └──────┘  └─────────┘    │
│       │                                 │
│       │ host.docker.internal            │
│       ▼                                 │
│  ┌─────────┐                            │
│  │ Ollama  │ (host nativo)              │
│  │ :11434  │                            │
│  └─────────┘                            │
│                                         │
└─────────────────────────────────────────┘
```

## Próximos Passos

Após setup básico funcionando:
1. Configurar F5-TTS para narração
2. Criar workflow de geração de imagens
3. Implementar video composer
4. Configurar monitoramento e alertas
