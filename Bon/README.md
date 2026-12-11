# Bon — API de WhatsApp da Runtime Sistemas

O Bon é a instalação da [Evolution API](https://github.com/evolution-foundation/evolution-api) que vai atender o Angus em `https://bon.runtimesistemas.com.br`. A Evolution é uma API REST, open source, que conecta números de WhatsApp. Cada número conectado é uma **instância**.

```
Angus (React) → Phill (Delphi) → Bon / Evolution API → WhatsApp
                    ↑                       │
                    └──── webhook ──────────┘   (mensagens recebidas, status da conexão)
```

O Angus nunca fala direto com a Evolution: a chave da API fica só no Phill.

## Arquivos

| Arquivo | Para quê |
|---|---|
| `docker-compose.yml` | Evolution API 2.3.8 + PostgreSQL 15 + Redis 7 |
| `.env.example` | Configuração. Copie para `.env` no servidor e troque os valores `TROCAR` |
| `nginx/bon.runtimesistemas.com.br.conf` | Proxy reverso para uma VPS com nginx próprio (o certbot acrescenta o HTTPS). No DirectAdmin, use o passo 4A. |

## Instalação

**Instalado em 2026-12-01** no servidor do `runtimesistemas.com.br`: AlmaLinux 8.6 em container OpenVZ/Virtuozzo 7 (kernel 3.10 vz7), DirectAdmin com Apache, sem CSF e sem SELinux, ~100 sites. Docker 26+ funcionou no OpenVZ (só o aviso `bridge-nf-call-iptables is disabled`, sem efeito). Os passos usados foram 1, 2A (com `dnf`), 3 e 4A.

Há dois caminhos: **A** no servidor atual (DirectAdmin) ou **B** numa VPS nova só para o Bon. Os passos 3, 5 e 6 são iguais nos dois.

### 1. Conferir o servidor

```bash
cat /etc/redhat-release          # versão do sistema
uname -r                         # kernel (vz7 = container OpenVZ/Virtuozzo)
nproc; free -h; df -h            # CPU, memória e disco livres
grep -E '^webserver' /usr/local/directadmin/custombuild/options.conf   # apache, nginx ou nginx_apache
csf -v                           # se o firewall CSF estiver instalado
systemctl is-active firewalld
ss -ltnp | grep ':8080 '         # a porta 8080 precisa estar livre
```

A Evolution + PostgreSQL + Redis usam perto de **1,5 GB de RAM** e alguns GB de disco (cresce com as mensagens).

### 2A. Servidor atual (AlmaLinux 8 + DirectAdmin)

- O DirectAdmin já usa as portas 80/443: **não instale outro nginx**. O HTTPS fica no próprio DirectAdmin (passo 4A).
- Em VPS OpenVZ/Virtuozzo, o Docker só funciona se o provedor liberar: teste com o `hello-world` abaixo.
- Se o servidor tiver **CSF**, ligue o suporte ao Docker: em `/etc/csf/csf.conf`, `DOCKER = "1"`, e depois `csf -r`. A porta 8080 **não** precisa ser liberada: ela só escuta no `127.0.0.1`.
- Se o `firewalld` estiver ativo, reiniciá-lo derruba a rede dos containers (não a dos sites): depois dele, `systemctl restart docker`.

```bash
dnf -y install dnf-plugins-core
dnf config-manager --add-repo https://download.docker.com/linux/centos/docker-ce.repo
dnf -y install docker-ce docker-ce-cli containerd.io docker-compose-plugin --allowerasing
systemctl enable --now docker
docker run --rm hello-world

# limita os logs dos containers (o disco e compartilhado com os sites)
cat > /etc/docker/daemon.json <<'EOF'
{
  "log-driver": "json-file",
  "log-opts": { "max-size": "10m", "max-file": "3" }
}
EOF
systemctl restart docker
```

### 2B. VPS nova (recomendado a médio prazo)

VPS Linux (Ubuntu 24.04 LTS), 2 vCPU, 4 GB de RAM. Fica isolada dos sites do DirectAdmin e com sistema suportado.

```bash
apt update && apt upgrade -y
ufw allow OpenSSH && ufw allow 80 && ufw allow 443 && ufw enable
curl -fsSL https://get.docker.com | sh
```

No DNS, o registro **A** `bon` aponta para o IP da VPS. Use o passo 4B.

### 3. Bon

Copie esta pasta para `/opt/bon` (scp, git ou WinSCP) e crie o `.env`:

```bash
cd /opt/bon
cp .env.example .env
openssl rand -hex 32   # use na AUTHENTICATION_API_KEY
openssl rand -hex 16   # use no POSTGRES_PASSWORD e dentro do DATABASE_CONNECTION_URI
nano .env
```

Suba os containers e confira o log:

```bash
docker compose up -d
docker compose ps
docker logs -f evolution_api      # Ctrl+C para sair
curl http://127.0.0.1:8080        # deve responder com a versão da API
```

### 4A. HTTPS pelo DirectAdmin (servidor atual)

1. No DirectAdmin, no usuário dono do `runtimesistemas.com.br`: **Subdomain Management** → crie `bon`.
2. **SSL Certificates** → Let's Encrypt incluindo `bon.runtimesistemas.com.br`.
3. Confira os módulos: `httpd -M | grep -E 'proxy_module|proxy_http|proxy_wstunnel|rewrite'` (os quatro).
4. Como admin: Server Manager → **Custom HTTPD Configurations** → `runtimesistemas.com.br` → httpd.conf. Acrescente no fim da caixa (sem apagar o que houver) — o `|*if SUB="bon"|` limita ao subdomínio, e o `/.well-known` fica fora do proxy para o Let's Encrypt renovar:
   ```apache
   |*if SUB="bon"|
   ProxyRequests Off
   ProxyPreserveHost On
   ProxyPass /.well-known !
   ProxyPass / http://127.0.0.1:8080/
   ProxyPassReverse / http://127.0.0.1:8080/
   RewriteEngine On
   RewriteCond %{HTTP:Upgrade} =websocket [NC]
   RewriteRule /(.*) ws://127.0.0.1:8080/$1 [P,L]
   |*endif|
   ```
   Se o manager montar links `http://` (o retorno da raiz mostra `"manager":"http://..."`), acrescente `RequestHeader set X-Forwarded-Proto "https"` depois do `ProxyPreserveHost On`.

   Com `webserver=nginx`, o equivalente é o bloco `location /` do arquivo `nginx/bon.runtimesistemas.com.br.conf` no `|CUSTOM4|`.
5. **Antes de recarregar**, teste a sintaxe (um erro aqui derruba todos os sites): `httpd -t` → `Syntax OK` → `systemctl reload httpd`.

Teste: `curl -s https://bon.runtimesistemas.com.br` responde com a versão, e `curl -sI https://runtimesistemas.com.br | head -1` continua 200.

### 4B. nginx + HTTPS (VPS nova)

```bash
apt install -y nginx
cp /opt/bon/nginx/bon.runtimesistemas.com.br.conf /etc/nginx/sites-available/
ln -s /etc/nginx/sites-available/bon.runtimesistemas.com.br.conf /etc/nginx/sites-enabled/
nginx -t && systemctl reload nginx

snap install --classic certbot
certbot --nginx -d bon.runtimesistemas.com.br
```

Teste: `https://bon.runtimesistemas.com.br` deve responder com a versão.

### 5. Ligar o Phill e conectar os números

1. No `Parametros.ini` do Phill, acrescente a seção (a chave é a `AUTHENTICATION_API_KEY` do `.env`):
   ```ini
   [BON]
   URL=https://bon.runtimesistemas.com.br
   APIKEY=...
   ```
2. Reinicie o Phill e libere as funções novas no controle de acessos (tela **WhatsApp**: conectar, desconectar, enviar mensagem, enviar boleto).
3. **Cada empresa conecta o próprio número** no Angus, na tela **WhatsApp** (`/whatsapp`): Conectar → ler o QR Code no celular (WhatsApp → Aparelhos conectados → Conectar aparelho). O Phill cria uma instância por empresa, com o nome `angus_<CNPJ da empresa, só os dígitos>`.
4. O celular precisa ficar ligado só para conectar; depois a sessão continua no servidor.

O manager da Evolution (`https://bon.runtimesistemas.com.br/manager`, entrando com a `AUTHENTICATION_API_KEY`) mostra todas as instâncias, para suporte.

Pelo terminal, um teste de envio (troque `INSTANCIA` pelo nome que aparece no manager):

```bash
curl -X POST https://bon.runtimesistemas.com.br/message/sendText/INSTANCIA \
  -H "apikey: SUA_CHAVE" -H "Content-Type: application/json" \
  -d '{"number":"5541999999999","text":"Teste da Evolution API"}'
```

### 6. Manutenção

```bash
docker compose pull && docker compose up -d     # atualizar (depois de mudar a tag no compose)
docker compose logs --tail 200 evolution-api     # ver erros
docker exec evolution_postgres pg_dump -U evolution evolution > backup_$(date +%F).sql   # backup do banco
```

Os volumes `evolution_instances` (sessões do WhatsApp) e `postgres_data` (mensagens, contatos) precisam de backup. Perder o `evolution_instances` obriga a ler o QR Code de novo.

## Cuidados

- **Versão fixa (2.3.8).** A 2.4.0 (ainda em RC) passa a exigir ativação de licença: sem ela, os endpoints devolvem 503 `LICENSE_REQUIRED`, e há migração de banco. Antes de subir a tag, leia as notas da release.
- **Licença.** Apache 2.0 com duas condições: não remover a logo/copyright do manager e **informar dentro do sistema que ele usa a Evolution API** (visível para os administradores, na documentação ou nas configurações). No Angus, isso vai na tela de configuração do WhatsApp.
- **Baileys não é a API oficial.** Ela usa o protocolo do WhatsApp Web. Funciona bem para atendimento e para mandar documentos a quem é cliente, mas disparo em massa para quem não conversa com a empresa pode **bloquear o número**. Use um número do WhatsApp Business e evite campanhas pela Evolution. Se um dia precisar de envio em massa, a Evolution também conecta pela **WhatsApp Cloud API** (oficial da Meta, paga por conversa e com modelos aprovados).
- **Chave global.** A `AUTHENTICATION_API_KEY` administra todas as instâncias. Ela fica no `.env` do servidor e no `Parametros.ini` do Phill, nunca no Angus.
