# 🖥️ CÓSMICA DREAD - Setup do Servidor

## 1. Acesso Remoto Seguro (Cloudflare Tunnel)

### Por que Cloudflare Tunnel?
- ✅ Zero portas abertas no roteador
- ✅ HTTPS automático
- ✅ Sem expor IP real
- ✅ Autenticação por email
- ✅ Grátis

### Instalar e Configurar

```powershell
# Instalar
winget install Cloudflare.cloudflared

# Login (abre browser)
cloudflared tunnel login

# Criar tunnel
cloudflared tunnel create cosmica-server
# Guarde o arquivo .json gerado!

# Criar config em C:\Users\SEU_USER\.cloudflared\config.yml
```

### config.yml
```yaml
tunnel: <SEU_TUNNEL_ID>
credentials-file: C:\Users\SEU_USER\.cloudflared\<TUNNEL_ID>.json

ingress:
  - hostname: n8n.seudominio.com
    service: http://localhost:5678
  - hostname: comfy.seudominio.com
    service: http://localhost:8188
  - service: http_status:404
```

### Registrar DNS e rodar como serviço
```powershell
cloudflared tunnel route dns cosmica-server n8n.seudominio.com
cloudflared service install
net start cloudflared
```

---

## 2. Email (Gmail App Password)

1. Acesse https://myaccount.google.com/security
2. Ative "Verificação em 2 etapas"
3. Vá em "Senhas de app"
4. Crie senha para "Email"
5. Use essa senha de 16 caracteres no n8n

### Configurar no n8n
- Settings → Credentials → Add → SMTP
- Host: smtp.gmail.com
- Port: 465
- SSL: true
- User: seu.email@gmail.com
- Password: (senha de 16 chars)

---

## 3. Persistência n8n

### IMPORTANTE: N8N_ENCRYPTION_KEY
```powershell
# Gerar chave
openssl rand -hex 32

# Salvar no .env
# BACKUP ESSA CHAVE EM LUGAR SEGURO!
```

### Estrutura de pastas
```
E:\COSMICA_DREAD\
├── n8n\data\           # Dados do n8n
├── postgres\data\      # Dados do PostgreSQL
├── audio_outputs\
├── image_outputs\
└── voices_examples\
```

---

## 4. Subir Stack

```powershell
cd E:\COSMICA_DREAD\cosmica-dread

# Copiar e editar .env
cp .env.example .env
notepad .env

# Subir containers
docker-compose -f docker-compose.production.yml up -d

# Com tunnel
docker-compose -f docker-compose.production.yml --profile tunnel up -d
```

---

## 5. Backup Automático

### Script backup.ps1
```powershell
$date = Get-Date -Format "yyyy-MM-dd_HH-mm"
$backupDir = "E:\COSMICA_DREAD\backups\$date"

New-Item -ItemType Directory -Force -Path $backupDir

# Backup n8n
Copy-Item -Recurse "E:\COSMICA_DREAD\n8n\data" "$backupDir\n8n"

# Backup PostgreSQL
docker exec cosmica-postgres pg_dump -U lucas n8n > "$backupDir\n8n_db.sql"
docker exec cosmica-postgres pg_dump -U lucas n8n_ai_agent > "$backupDir\agent_db.sql"

# Comprimir
Compress-Archive -Path $backupDir -DestinationPath "$backupDir.zip"
Remove-Item -Recurse $backupDir

Write-Host "✅ Backup: $backupDir.zip"
```

### Agendar diário
```powershell
$action = New-ScheduledTaskAction -Execute "PowerShell.exe" -Argument "-File E:\COSMICA_DREAD\scripts\backup.ps1"
$trigger = New-ScheduledTaskTrigger -Daily -At 3AM
Register-ScheduledTask -TaskName "COSMICA Backup" -Action $action -Trigger $trigger
```

---

## 📱 Acessando do Celular

1. Abra browser: `https://n8n.seudominio.com`
2. Login com email (Cloudflare Access)
3. Pronto!
