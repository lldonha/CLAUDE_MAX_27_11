# 📡 CÓSMICA DREAD - API Reference

## Pipeline Principal

### POST /webhook/cosmica-pipeline

Processa uma história de terror e gera todo o material para produção de vídeo.

#### Request

```json
{
  "story": "Eu o colocava para dormir quando ele pediu: Papai, veja se ha monstros debaixo da minha cama."
}
```

#### Response

```json
{
  "success": true,
  "pipeline_id": "pipeline_1764254863676",
  "duration_seconds": 92.92,
  "job_uuid": "23c87957-4420-4726-a39e-f34ab53e0ce6",
  "stories": {
    "pt-BR": {
      "title": "O Monstro Sob a Cama",
      "hook": "À noite, um pai entra em seu quarto escuro.",
      "scenes": [
        {
          "time": "0-15s",
          "visual": "Um quarto noturno...",
          "narration": "Papai, por favor..."
        }
      ],
      "cta": "Assista novamente..."
    },
    "en-US": { ... },
    "es-ES": { ... }
  },
  "media": {
    "image_prompts": [
      {
        "scene": "0-15s",
        "image_prompt": "A dimly lit bedroom...",
        "negative_prompt": "bright lighting, cheerful"
      }
    ],
    "tts_payload": {
      "batch_id": "horror_23c87957",
      "client_id": "n8n_horror_13",
      "segments": [
        {
          "segment_number": 1,
          "scene_type": "opening",
          "text": "Every night, the same routine...",
          "voice": "voices_examples/combined.wav",
          "emotions": {
            "Afraid": 0.5,
            "Melancholic": 0.3,
            "Calm": 0.4
          }
        }
      ]
    }
  },
  "timestamps": {
    "started_at": "2025-11-27T14:47:43.676Z",
    "ended_at": "2025-11-27T14:49:16.596Z"
  }
}
```

---

## Supervisor Multilingual

### POST /webhook/supervisor-v2

Gera direção criativa em 3 idiomas.

#### Request

```json
{
  "story": "História original em qualquer idioma"
}
```

#### Response

```json
{
  "success": true,
  "job_uuid": "abc123...",
  "stories": {
    "pt-BR": { ... },
    "en-US": { ... },
    "es-ES": { ... }
  },
  "tts_payload": { ... }
}
```

---

## ComfyUI API Wrapper

### POST /generate-scene

Gera uma imagem de cena individual.

#### Request

```json
{
  "positive_prompt": "A dimly lit bedroom with shadows",
  "negative_prompt": "bright, cheerful",
  "scene_type": "cold_tension",
  "seed": -1
}
```

#### Response

```json
{
  "success": true,
  "prompt_id": "abc123",
  "images": [
    {
      "filename": "cosmica_horror_00001_.png",
      "subfolder": "",
      "type": "output"
    }
  ],
  "seed_used": 123456789
}
```

### POST /generate-batch

Gera múltiplas cenas em sequência.

#### Request

```json
{
  "scenes": [
    {
      "positive_prompt": "Scene 1 description",
      "scene_type": "warm_opening"
    },
    {
      "positive_prompt": "Scene 2 description",
      "scene_type": "cold_tension"
    }
  ]
}
```

---

## Scene Types

| Type | Descrição | Estilo Visual |
|------|-----------|---------------|
| `warm_opening` | Cena de abertura | Tons âmbar, sepia, acolhedor |
| `cold_tension` | Build-up de tensão | Azul frio, alto contraste |
| `twist_reveal` | Revelação final | Dessaturado, dramático |

---

## Emotion Vectors (TTS)

Emoções disponíveis para F5-TTS:

| Emoção | Range | Uso típico |
|--------|-------|------------|
| `Afraid` | 0.0-1.0 | Medo, tensão |
| `Angry` | 0.0-1.0 | Raiva |
| `Calm` | 0.0-1.0 | Tranquilidade |
| `Happy` | 0.0-1.0 | Alegria |
| `Melancholic` | 0.0-1.0 | Tristeza |
| `Neutral` | 0.0-1.0 | Neutro |
| `Sad` | 0.0-1.0 | Triste |
| `Surprised` | 0.0-1.0 | Surpresa |

---

## Códigos de Status

| Código | Descrição |
|--------|-----------|
| 200 | Sucesso |
| 400 | Request inválido |
| 404 | Webhook não registrado |
| 408 | Timeout (pipeline > 5min) |
| 500 | Erro interno |

---

## Rate Limits

- Pipeline Principal: 1 request por vez (sequencial)
- Supervisor: 3 requests paralelos max
- ComfyUI: Depende da VRAM disponível

---

## Exemplos cURL

### Pipeline completo
```bash
curl -X POST http://localhost:5678/webhook-test/cosmica-pipeline \
  -H "Content-Type: application/json" \
  -d '{"story": "Minha história de terror..."}'
```

### Apenas direção criativa
```bash
curl -X POST http://localhost:5678/webhook/supervisor-v2 \
  -H "Content-Type: application/json" \
  -d '{"story": "Minha história..."}'
```
