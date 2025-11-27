"""
CÓSMICA DREAD - ComfyUI API Wrapper
Wrapper para facilitar chamadas ao ComfyUI via HTTP
Integra com pipeline n8n para geração de imagens horror
"""

import json
import uuid
import time
import os
import logging
from datetime import datetime
from typing import Optional, Dict, Any, List
from pathlib import Path

import requests

# Configurar logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger("comfyui-wrapper")


class ComfyUIClient:
    """Cliente para interagir com ComfyUI API"""

    def __init__(self, host: str = None):
        self.host = (host or os.getenv("COMFYUI_HOST", "http://localhost:8188")).rstrip("/")
        self.client_id = str(uuid.uuid4())
        self.output_dir = Path(os.getenv("OUTPUT_DIR", "/app/output"))
        self.output_dir.mkdir(parents=True, exist_ok=True)
        logger.info(f"ComfyUI client initialized - host: {self.host}")

    def health_check(self) -> bool:
        """Verifica se ComfyUI está acessível"""
        try:
            response = requests.get(f"{self.host}/system_stats", timeout=5)
            return response.status_code == 200
        except:
            return False

    def queue_prompt(self, workflow: Dict[str, Any]) -> str:
        """Envia workflow para fila do ComfyUI"""
        payload = {
            "prompt": workflow,
            "client_id": self.client_id
        }

        response = requests.post(
            f"{self.host}/prompt",
            json=payload,
            timeout=30
        )
        response.raise_for_status()
        return response.json()["prompt_id"]

    def get_history(self, prompt_id: str) -> Optional[Dict]:
        """Busca resultado de um prompt"""
        try:
            response = requests.get(f"{self.host}/history/{prompt_id}", timeout=10)
            if response.status_code == 200:
                data = response.json()
                return data.get(prompt_id)
        except Exception as e:
            logger.warning(f"Error getting history for {prompt_id}: {e}")
        return None

    def wait_for_completion(self, prompt_id: str, timeout: int = 300, poll_interval: int = 2) -> Dict:
        """Aguarda conclusão de um prompt com melhor tratamento de status"""
        start = time.time()
        last_status = None

        while time.time() - start < timeout:
            history = self.get_history(prompt_id)

            if history:
                status = history.get("status", {})
                status_str = status.get("status_str", "unknown")

                if status_str != last_status:
                    logger.info(f"Prompt {prompt_id[:8]}... status: {status_str}")
                    last_status = status_str

                # Verificar se completou
                if status.get("completed", False):
                    return history

                # Verificar erro
                if "error" in status or status_str == "error":
                    raise RuntimeError(f"ComfyUI error: {status.get('error', 'Unknown error')}")

            time.sleep(poll_interval)

        raise TimeoutError(f"Prompt {prompt_id} não completou em {timeout}s")

    def download_image(self, image_info: Dict, output_filename: str) -> str:
        """Baixa imagem do ComfyUI e salva localmente"""
        filename = image_info.get("filename")
        subfolder = image_info.get("subfolder", "")
        img_type = image_info.get("type", "output")

        url = f"{self.host}/view?filename={filename}&subfolder={subfolder}&type={img_type}"

        response = requests.get(url, timeout=60)
        response.raise_for_status()

        output_path = self.output_dir / output_filename
        with open(output_path, 'wb') as f:
            f.write(response.content)

        logger.info(f"Image saved: {output_path}")
        return str(output_path)

    def generate_horror_scene(
        self,
        positive_prompt: str,
        negative_prompt: str = "",
        scene_type: str = "cold_tension",
        seed: int = -1,
        pipeline_id: str = None,
        scene_index: int = 0,
        width: int = 1024,
        height: int = 576
    ) -> Dict:
        """
        Gera uma cena de horror usando o workflow padrão

        Args:
            positive_prompt: Descrição da cena
            negative_prompt: O que evitar
            scene_type: warm_opening, cold_tension, ou twist_reveal
            seed: Seed para reprodutibilidade (-1 = random)
            pipeline_id: ID do pipeline para nomear arquivo
            scene_index: Índice da cena (0-based)
            width: Largura da imagem
            height: Altura da imagem
        """
        start_time = time.time()

        # Carregar workflow base
        workflow_path = Path(__file__).parent / "flux-horror-scene.json"
        if not workflow_path.exists():
            workflow_path = Path("/app/flux-horror-scene.json")

        with open(workflow_path) as f:
            config = json.load(f)

        # Aplicar estilo
        style = config["api_config"]["style_presets"].get(scene_type, {})

        # Construir prompt final
        base_prefix = config["api_config"]["base_prompt_prefix"]
        base_negative = config["api_config"]["base_negative"]

        final_positive = base_prefix + positive_prompt + style.get("prompt_suffix", "")
        final_negative = base_negative + ", " + negative_prompt + style.get("negative_suffix", "")

        logger.info(f"Generating scene {scene_index} - type: {scene_type}")
        logger.debug(f"Positive prompt: {final_positive[:100]}...")

        # Construir workflow com deep copy
        workflow = json.loads(json.dumps(config["nodes"]))
        workflow["7"]["inputs"]["text"] = final_positive
        workflow["8"]["inputs"]["text"] = final_negative

        # Configurar resolução
        workflow["5"]["inputs"]["width"] = width
        workflow["5"]["inputs"]["height"] = height

        # Configurar seed
        actual_seed = seed if seed != -1 else int(time.time() * 1000) % (2**32)
        workflow["6"]["inputs"]["seed"] = actual_seed

        # Configurar nome do arquivo de saída
        prefix = f"{pipeline_id or 'scene'}_{scene_index:02d}_{scene_type}"
        workflow["10"]["inputs"]["filename_prefix"] = prefix

        # Executar
        prompt_id = self.queue_prompt(workflow)
        result = self.wait_for_completion(prompt_id)

        generation_time = time.time() - start_time

        # Extrair informações da imagem
        outputs = result.get("outputs", {})
        for node_id, node_output in outputs.items():
            if "images" in node_output:
                images = node_output["images"]

                # Construir URLs de download
                download_urls = []
                local_paths = []

                for img in images:
                    filename = img.get("filename", "")
                    subfolder = img.get("subfolder", "")
                    img_type = img.get("type", "output")

                    download_url = f"{self.host}/view?filename={filename}&subfolder={subfolder}&type={img_type}"
                    download_urls.append(download_url)

                    # Salvar localmente se pipeline_id fornecido
                    if pipeline_id:
                        local_filename = f"{pipeline_id}_scene{scene_index:02d}_{scene_type}.png"
                        try:
                            local_path = self.download_image(img, local_filename)
                            local_paths.append(local_path)
                        except Exception as e:
                            logger.warning(f"Failed to save image locally: {e}")

                return {
                    "success": True,
                    "prompt_id": prompt_id,
                    "pipeline_id": pipeline_id,
                    "scene_index": scene_index,
                    "scene_type": scene_type,
                    "images": images,
                    "download_urls": download_urls,
                    "local_paths": local_paths,
                    "seed_used": actual_seed,
                    "generation_time_seconds": round(generation_time, 2),
                    "resolution": f"{width}x{height}",
                    "prompts": {
                        "positive": final_positive,
                        "negative": final_negative
                    }
                }

        return {
            "success": False,
            "prompt_id": prompt_id,
            "pipeline_id": pipeline_id,
            "scene_index": scene_index,
            "error": "No images in output",
            "generation_time_seconds": round(generation_time, 2)
        }


# FastAPI wrapper para usar com n8n
from fastapi import FastAPI, HTTPException, BackgroundTasks
from fastapi.responses import FileResponse, JSONResponse
from pydantic import BaseModel, Field
from contextlib import asynccontextmanager

client: ComfyUIClient = None


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Startup e shutdown da aplicação"""
    global client
    client = ComfyUIClient()

    # Verificar conexão com ComfyUI
    if not client.health_check():
        logger.warning("ComfyUI not reachable at startup - will retry on requests")
    else:
        logger.info("ComfyUI connection verified")

    yield
    logger.info("Shutting down ComfyUI wrapper")


app = FastAPI(
    title="CÓSMICA DREAD - ComfyUI API",
    description="API wrapper para geração de imagens horror com Flux",
    version="2.0.0",
    lifespan=lifespan
)


class SceneRequest(BaseModel):
    """Request para gerar uma única cena"""
    positive_prompt: str = Field(..., description="Descrição da cena")
    negative_prompt: str = Field(default="", description="O que evitar")
    scene_type: str = Field(default="cold_tension", description="warm_opening, cold_tension, twist_reveal")
    seed: int = Field(default=-1, description="Seed para reprodutibilidade")
    pipeline_id: str = Field(default=None, description="ID do pipeline para nomear arquivos")
    scene_index: int = Field(default=0, description="Índice da cena")
    width: int = Field(default=1024, description="Largura da imagem")
    height: int = Field(default=576, description="Altura da imagem")


class BatchSceneRequest(BaseModel):
    """Request para gerar múltiplas cenas"""
    pipeline_id: str = Field(..., description="ID do pipeline")
    scenes: List[dict] = Field(..., description="Lista de cenas com prompts")


class PipelineImageRequest(BaseModel):
    """Request compatível com output do pipeline n8n"""
    pipeline_id: str
    image_prompts: List[dict] = Field(..., description="Array de {scene, image_prompt, negative_prompt}")


@app.get("/health")
async def health():
    """Health check endpoint"""
    comfyui_ok = client.health_check() if client else False
    return {
        "status": "ok" if comfyui_ok else "degraded",
        "comfyui_host": client.host if client else None,
        "comfyui_connected": comfyui_ok,
        "timestamp": datetime.utcnow().isoformat()
    }


@app.post("/generate-scene")
async def generate_scene(request: SceneRequest):
    """Gera uma única cena de horror"""
    if not client:
        raise HTTPException(status_code=503, detail="Client not initialized")

    try:
        result = client.generate_horror_scene(
            positive_prompt=request.positive_prompt,
            negative_prompt=request.negative_prompt,
            scene_type=request.scene_type,
            seed=request.seed,
            pipeline_id=request.pipeline_id,
            scene_index=request.scene_index,
            width=request.width,
            height=request.height
        )
        return result
    except TimeoutError as e:
        raise HTTPException(status_code=408, detail=str(e))
    except Exception as e:
        logger.error(f"Error generating scene: {e}")
        raise HTTPException(status_code=500, detail=str(e))


@app.post("/generate-batch")
async def generate_batch(request: BatchSceneRequest):
    """Gera múltiplas cenas em sequência"""
    if not client:
        raise HTTPException(status_code=503, detail="Client not initialized")

    results = []
    total_time = 0

    for i, scene in enumerate(request.scenes):
        try:
            # Determinar scene_type baseado no índice
            if i == 0:
                default_type = "warm_opening"
            elif i == len(request.scenes) - 1:
                default_type = "twist_reveal"
            else:
                default_type = "cold_tension"

            result = client.generate_horror_scene(
                positive_prompt=scene.get("image_prompt", scene.get("positive_prompt", "")),
                negative_prompt=scene.get("negative_prompt", ""),
                scene_type=scene.get("scene_type", default_type),
                seed=scene.get("seed", -1),
                pipeline_id=request.pipeline_id,
                scene_index=i
            )
            total_time += result.get("generation_time_seconds", 0)
            results.append(result)

        except Exception as e:
            logger.error(f"Error generating scene {i}: {e}")
            results.append({
                "success": False,
                "scene_index": i,
                "error": str(e)
            })

    successful = sum(1 for r in results if r.get("success", False))

    return {
        "pipeline_id": request.pipeline_id,
        "total_scenes": len(request.scenes),
        "successful": successful,
        "failed": len(request.scenes) - successful,
        "total_time_seconds": round(total_time, 2),
        "results": results,
        "timestamp": datetime.utcnow().isoformat()
    }


@app.post("/generate-from-pipeline")
async def generate_from_pipeline(request: PipelineImageRequest):
    """
    Endpoint otimizado para receber output direto do pipeline n8n

    Espera formato:
    {
        "pipeline_id": "pipeline_123",
        "image_prompts": [
            {"scene": "0-15s", "image_prompt": "...", "negative_prompt": "..."},
            {"scene": "15-30s", "image_prompt": "...", "negative_prompt": "..."}
        ]
    }
    """
    if not client:
        raise HTTPException(status_code=503, detail="Client not initialized")

    results = []
    total_time = 0

    # Mapear scene time para tipo
    scene_type_map = {
        0: "warm_opening",
        1: "cold_tension",
        2: "cold_tension",
        3: "twist_reveal"
    }

    for i, prompt_data in enumerate(request.image_prompts):
        try:
            scene_type = scene_type_map.get(i, "cold_tension")

            result = client.generate_horror_scene(
                positive_prompt=prompt_data.get("image_prompt", ""),
                negative_prompt=prompt_data.get("negative_prompt", ""),
                scene_type=scene_type,
                seed=-1,
                pipeline_id=request.pipeline_id,
                scene_index=i
            )

            # Adicionar informação da cena original
            result["original_scene"] = prompt_data.get("scene", f"scene_{i}")

            total_time += result.get("generation_time_seconds", 0)
            results.append(result)

        except Exception as e:
            logger.error(f"Error generating scene {i}: {e}")
            results.append({
                "success": False,
                "scene_index": i,
                "original_scene": prompt_data.get("scene", f"scene_{i}"),
                "error": str(e)
            })

    successful = sum(1 for r in results if r.get("success", False))

    return {
        "success": successful == len(request.image_prompts),
        "pipeline_id": request.pipeline_id,
        "total_scenes": len(request.image_prompts),
        "successful": successful,
        "failed": len(request.image_prompts) - successful,
        "total_time_seconds": round(total_time, 2),
        "images": results,
        "timestamp": datetime.utcnow().isoformat()
    }


@app.get("/view/{filename}")
async def view_image(filename: str):
    """Serve uma imagem gerada"""
    if not client:
        raise HTTPException(status_code=503, detail="Client not initialized")

    file_path = client.output_dir / filename
    if file_path.exists():
        return FileResponse(file_path, media_type="image/png")

    raise HTTPException(status_code=404, detail="Image not found")


@app.get("/list-images")
async def list_images(pipeline_id: str = None):
    """Lista imagens geradas, opcionalmente filtradas por pipeline_id"""
    if not client:
        raise HTTPException(status_code=503, detail="Client not initialized")

    images = []
    for f in client.output_dir.glob("*.png"):
        if pipeline_id is None or f.name.startswith(pipeline_id):
            images.append({
                "filename": f.name,
                "path": str(f),
                "size_bytes": f.stat().st_size,
                "created": datetime.fromtimestamp(f.stat().st_ctime).isoformat()
            })

    return {"images": sorted(images, key=lambda x: x["created"], reverse=True)}


if __name__ == "__main__":
    import uvicorn
    port = int(os.getenv("PORT", "8002"))
    uvicorn.run(app, host="0.0.0.0", port=port)
