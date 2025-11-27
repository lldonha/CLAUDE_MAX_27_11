# COSMICA DREAD

> Sistema automatizado de producao de videos curtos de terror usando IA

## Visao Geral

Pipeline completo para transformar historias de terror (Two Sentence Horror) em videos de 60 segundos com:
- **Direcao criativa multilingual** (PT-BR, EN-US, ES-ES)
- **Geracao de imagens** com Flux via ComfyUI
- **Narracao com emocoes** (F5-TTS com 8 vetores emocionais)
- **Composicao de video** automatizada

## Arquitetura

```
Historia (input)
       |
       v
+------------------+
|   n8n Pipeline   |
+------------------+
       |
       v
+------------------+     +------------------+
| Ollama (Qwen2.5) | --> | Story Director   |
| Direcao Criativa |     | 3 idiomas + TTS  |
+------------------+     +------------------+
       |
       v
+------------------+     +------------------+
| Ollama (Qwen2.5) | --> | Image Prompts    |
| Prompts Visuais  |     | 4 cenas/video    |
+------------------+     +------------------+
       |
       v
+------------------+     +------------------+
| ComfyUI + Flux   | --> | Imagens Geradas  |
| RTX 4070 12GB    |     | 1024x576 16:9    |
+------------------+     +------------------+
       |
       v
+------------------+
|  F5-TTS + Video  |
|  Output Final    |
+------------------+
```

## Stack Tecnologica

| Componente | Tecnologia | Porta |
|------------|------------|-------|
| Orquestracao | n8n | 5678 |
| LLM | Ollama (Qwen2.5 14B) | 11434 |
| Imagens | ComfyUI + Flux Dev fp8 | 8188 |
| ComfyUI API | Wrapper FastAPI | 8002 |
| TTS | F5-TTS | 8001 |
| Database | PostgreSQL | 5432 |

## Quick Start

### Pre-requisitos

- Windows 11 com Docker Desktop
- GPU NVIDIA RTX 4070 12GB (ou superior)
- Ollama instalado nativamente
- ComfyUI instalado nativamente com Flux Dev fp8

### 1. Clonar e configurar

```bash
git clone https://github.com/lldonha/cosmica-dread.git
cd cosmica-dread
cp .env.example .env
```

### 2. Editar .env com seus caminhos

```env
COMFYUI_MODELS_PATH=E:/ComfyUI/models
WEBHOOK_URL=http://localhost:5678/
```

### 3. Iniciar servicos

```bash
# Iniciar Ollama (nativo)
ollama serve

# Iniciar ComfyUI (nativo)
cd E:/ComfyUI && python main.py --listen 0.0.0.0

# Iniciar stack Docker
docker-compose up -d
```

### 4. Importar workflows no n8n

1. Acesse http://localhost:5678
2. Import workflows de `/workflows/`
3. Ative os workflows (toggle ON)

### 5. Testar

```powershell
# Testar ComfyUI API
.\scripts\test-comfyui.ps1

# Testar pipeline completo
.\scripts\test-pipeline.ps1
```

## Endpoints

### Pipeline Principal
```
POST http://localhost:5678/webhook/cosmica-pipeline-v2
{
  "story": "Sua historia de terror...",
  "generate_images": true
}
```

### Gerar Imagens Direto
```
POST http://localhost:8002/generate-from-pipeline
{
  "pipeline_id": "test_001",
  "image_prompts": [
    {"scene": "0-15s", "image_prompt": "...", "negative_prompt": "..."}
  ]
}
```

## Estrutura do Projeto

```
cosmica-dread/
├── docker-compose.yml          # Stack principal
├── .env.example                # Variaveis de ambiente
├── workflows/
│   ├── pipeline-principal.json # Pipeline basico
│   ├── pipeline-completo.json  # Pipeline com imagens
│   └── comfyui-image-generator.json
├── comfyui/
│   ├── flux-horror-scene.json  # Workflow ComfyUI
│   └── api-wrapper/
│       ├── comfyui_client.py   # API FastAPI
│       └── Dockerfile
├── scripts/
│   ├── test-pipeline.ps1
│   ├── test-comfyui.ps1
│   └── reactivate-webhooks.ps1
├── sql/
│   └── schema.sql              # Schema PostgreSQL
└── docs/
    ├── SETUP.md
    ├── API.md
    └── WEBHOOKS-TROUBLESHOOTING.md
```

## Troubleshooting

### Webhooks retornam 404

Webhooks de producao precisam do workflow ATIVO:
1. Acesse n8n UI
2. Ative o workflow (toggle ON)
3. Reinicie: `docker restart n8n`

Veja: [docs/WEBHOOKS-TROUBLESHOOTING.md](docs/WEBHOOKS-TROUBLESHOOTING.md)

### ComfyUI nao conecta

Verifique se ComfyUI esta rodando:
```bash
curl http://localhost:8188/system_stats
```

### Ollama timeout

Aumente o timeout nos workflows ou use modelo menor:
```bash
ollama pull qwen2.5:7b-instruct-q4_K_M
```

## Estetica Visual

Conceito **"Visual Descent"**:

| Cena | Estilo | Cores |
|------|--------|-------|
| Abertura (0-15s) | warm_opening | Ambar, sepia, acolhedor |
| Build-up (15-45s) | cold_tension | Azul frio, sombras duras |
| Twist (45-60s) | twist_reveal | Dessaturado, alto contraste |

## License

MIT License

## Autor

**Lucas Donha** - [@lldonha](https://github.com/lldonha)
