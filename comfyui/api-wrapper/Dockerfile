FROM python:3.11-slim

WORKDIR /app

# Instalar dependências
RUN pip install --no-cache-dir \
    fastapi==0.115.0 \
    uvicorn[standard]==0.30.6 \
    requests==2.32.3 \
    pydantic==2.9.0

# Copiar código e workflow
COPY comfyui_client.py .
COPY flux-horror-scene.json .

# Criar diretório para output
RUN mkdir -p /app/output

# Variáveis de ambiente
ENV COMFYUI_HOST=http://host.docker.internal:8188
ENV OUTPUT_DIR=/app/output
ENV PORT=8002

# Expor porta
EXPOSE 8002

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD python -c "import requests; requests.get('http://localhost:8002/health')" || exit 1

# Executar
CMD ["python", "comfyui_client.py"]
