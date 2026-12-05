# Acceliance Graph-RAG — deployment kit

[![Maintained by Acceliance](https://img.shields.io/badge/maintained%20by-Acceliance-0072C6)](https://github.com/acceliance)
[![License: Apache-2.0](https://img.shields.io/badge/license-Apache--2.0-success)](LICENSE)
[![Last commit](https://img.shields.io/github/last-commit/acceliance/Graph-Rag-Deploy?label=last%20commit)](https://github.com/acceliance/Graph-Rag-Deploy/commits/main)
[![Docker Hub](https://img.shields.io/badge/images-Docker%20Hub-2496ED?logo=docker&logoColor=white)](https://hub.docker.com/u/acceliance)

Turn a folder of PDFs into a **typed knowledge graph** you can question. You declare a data
model once (classes, attributes, relations, enumerations); the product extracts matching data
from every PDF into **Neo4j**, keeps the evidence (chunks and pages) in **Qdrant**, and answers
questions with both — through a web agent, a REST API and an **MCP** endpoint for external AI
hosts. Works with Claude, OpenAI, or an **on-premises** OpenAI-compatible server (Ollama,
vLLM, Open WebUI…).

This repository is the **deployment kit only**: a Compose file, an environment template, start
and backup scripts, reverse-proxy examples and samples. It builds nothing; it pulls the
published images. **Free to deploy**: the kit is open source (Apache 2.0) and the product
images are **free of use and free of charge** under their own licence — see *Licence* at the
end, and *Licensing* (§9a) for how to let Acceliance know you're a customer.

> **Status.** The product images referenced in `.env.example` (`acceliance/graphrag-api`,
> `acceliance/graphrag-web`) are published with the first release, on the Acceliance Docker Hub
> organisation: [hub.docker.com/u/acceliance](https://hub.docker.com/u/acceliance). Until that
> release is published, `docker compose pull` will fail on those two images — the kit itself is
> final.

---

## 1. Prerequisites

- Docker Engine 24+ with the Compose v2 plugin (Linux), or Docker Desktop (Windows, macOS),
  or — on Windows without Docker Desktop — **WSL 3.0.1 or later** and its built-in container
  CLI `wslc` (see [§2a](#2a-windows-without-docker-desktop-wsl-containers-wslc)).
- 4 vCPU / 16 GB RAM for the v1 target corpus (10 000 documents); 2 vCPU / 8 GB is enough
  to try it. See *Sizing*.
- Network access to Docker Hub (the four images) and to your AI provider — or none at all if
  every model runs on-premises.
- An AI provider for three roles: **chat** (agent), **extraction** (structured output) and
  **embeddings**. Anthropic serves no embedding model, so embeddings come from OpenAI or an
  on-premises server. Keys are entered in the application after start-up, never in a file.
  Not sure which models to pick? See the [AI model recommendations](docs/ai-model-recommendations.md):
  OpenAI and Anthropic models benchmarked on this product for quality and token cost (as of
  October 2026: `gpt-5.6-luna` for extraction, `claude-haiku-5-5` for chat).

## 2. Quick start

```bash
git clone https://github.com/acceliance/Graph-Rag-Deploy.git
cd Graph-Rag-Deploy
scripts/up.sh
```

```powershell
git clone https://github.com/acceliance/Graph-Rag-Deploy.git
cd Graph-Rag-Deploy
.\scripts\up.ps1
```

The script checks Docker, creates `.env` from `.env.example` with **generated secrets**,
creates `./data`, pulls the pinned images, starts the stack and waits until the web edge is
healthy. Then open **http://localhost:8080**.

Doing it by hand instead:

```bash
cp .env.example .env        # set NEO4J_PASSWORD and QDRANT_API_KEY (both required)
docker compose pull
docker compose up -d
docker compose ps
```

Never run `docker compose up --build` here: there is no source tree and no `build:` section.

## 2a. Windows without Docker Desktop: WSL containers (`wslc`)

Since **WSL 3.0.1**, Windows ships its own Linux container runtime and CLI, `wslc` (alias
`container`). It pulls and runs the same Docker Hub images, with no Docker Desktop and no
separate engine to install. **Compose is not supported by `wslc` yet**, so `docker-compose.yaml`
and `scripts/up.ps1` do not apply. [`scripts/wslc.ps1`](scripts/wslc.ps1) starts the four
containers one by one instead, and reproduces the Compose file: same images, same variables,
same `./data` folders. The commands it runs are also given below, to run by hand.

> Written from Microsoft's WSL 3.0.1 documentation. Only `-d`, `--name`, `-p`, `-v` and
> `wslc network create` appear in it; `-e`, `--network` and `wslc container rm` are used as
> in the Docker CLI, which `wslc` mirrors. If a command is refused, check it with
> `wslc <command> --help`.

### Installation (WSL 3.0.1 minimum)

1. Install or update WSL from an **administrator** PowerShell:

   ```powershell
   wsl --install          # first installation only (reboot when asked)
   wsl --update           # brings WSL to the latest release (3.0.1 or later)
   wsl --shutdown         # restarts WSL so the new version is used
   ```

   Without the Microsoft Store, use `wsl --update --web-download`, or install
   `wsl.3.0.1.0.x64.msi` (`arm64` on ARM) from the
   [WSL 3.0.1 release](https://github.com/microsoft/WSL/releases/tag/3.0.1).
2. Check the versions — `WSL version` must read **3.0.1.0 or higher**:

   ```powershell
   wsl --version
   wslc version
   ```
3. Check that containers run (pulls a test image from Docker Hub):

   ```powershell
   wslc run --rm hello-world
   ```

`wslc` keeps its images and containers in its own session, separate from Docker Desktop. Both
can be installed side by side, but run the stack with only one of them at a time: they share
port `8080` and the `./data` folder. Behind an authenticating proxy, `wslc` 3.0.1 cannot pull
images (no proxy setting yet); pull them elsewhere as `.tar` files and load them with
`wslc image load -i <file>.tar`.

### Start, stop and update with `scripts/wslc.ps1`

From the repository root, in PowerShell:

```powershell
.\scripts\wslc.ps1
```

Starts the server. Like `up.ps1`, it creates `.env` with generated secrets when it is missing,
creates `./data` and the private network, and (re)creates the containers in order. It waits for
Neo4j, then for the web edge, and prints the URL. Run it again after editing `.env`. For a pilot
over plain `http://localhost:8080`, set `AUTH_COOKIE_SECURE=false` in `.env` first.

```powershell
.\scripts\wslc.ps1 Stop
```

Stops the server (web edge first, databases last). `./data` is kept.

```powershell
.\scripts\wslc.ps1 Update
```

Pulls the latest version of the four images named in `.env`, including moving tags such as
`:latest`, then recreates the containers. Afterwards, `wslc image prune` frees the old layers.

```powershell
.\scripts\wslc.ps1 Status
```

Lists the containers.

```powershell
.\scripts\wslc.ps1 Logs -Service api
```

Shows a container's logs. `-Service` takes `web`, `api`, `neo4j` or `qdrant`.

If Windows refuses to run the script (execution policy), start it with
`powershell -ExecutionPolicy Bypass -File .\scripts\wslc.ps1`.

### Starting the server with `wslc` by hand

Run from the repository root, in PowerShell. First create `.env` (the generator commands are in
its comments). For a pilot reached over plain `http://localhost:8080`, also set
`AUTH_COOKIE_SECURE=false`:

```powershell
Copy-Item .env.example .env
notepad .env                  # set NEO4J_PASSWORD and QDRANT_API_KEY
```

Then load `.env`, create the data folders and the network, and start the four containers in
order — Qdrant and Neo4j first, then the API, then the web edge:

```powershell
# 1. Read .env and create ./data
$e = @{}
Get-Content .env | Where-Object { $_ -match '^\s*([A-Za-z_]\w*)\s*=\s*(.*)$' } | ForEach-Object { $e[$Matches[1]] = $Matches[2].Trim() }
'data\api','data\qdrant','data\neo4j\data','data\neo4j\logs','data\neo4j\import' | ForEach-Object { New-Item -ItemType Directory -Force $_ | Out-Null }
$data = (Resolve-Path data).Path

# 2. Private network (containers reach each other by container name)
wslc network create graphrag-net

# 3. Qdrant — evidence store (no published port)
wslc run -d --name graphrag-qdrant --network graphrag-net `
  -e "QDRANT__SERVICE__API_KEY=$($e.QDRANT_API_KEY)" -e "QDRANT__TELEMETRY_DISABLED=true" `
  -v "$data\qdrant:/qdrant/storage" `
  "qdrant/qdrant:$($e.QDRANT_TAG)"

# 4. Neo4j — facts store (no published port)
wslc run -d --name graphrag-neo4j --network graphrag-net `
  -e "NEO4J_AUTH=neo4j/$($e.NEO4J_PASSWORD)" `
  -e "NEO4J_server_memory_heap_initial__size=$($e.NEO4J_HEAP_INITIAL)" `
  -e "NEO4J_server_memory_heap_max__size=$($e.NEO4J_HEAP_MAX)" `
  -e "NEO4J_server_memory_pagecache_size=$($e.NEO4J_PAGECACHE)" `
  -e "NEO4J_server_config_strict__validation_enabled=false" -e "NEO4J_dbms_usage__report_enabled=false" `
  -v "$data\neo4j\data:/data" -v "$data\neo4j\logs:/logs" -v "$data\neo4j\import:/var/lib/neo4j/import" `
  "neo4j:$($e.NEO4J_TAG)"

# 5. Wait for Neo4j (up to 3 min)
for ($i = 0; $i -lt 36 -and -not ((wslc container logs graphrag-neo4j) -match 'Started\.'); $i++) { Start-Sleep 5 }

# 6. graphrag-api — internal only; database hosts are the container names above
wslc run -d --name graphrag-api --network graphrag-net `
  -e "NEO4J_URI=bolt://graphrag-neo4j:7687" -e "NEO4J_USER=neo4j" -e "NEO4J_PASSWORD=$($e.NEO4J_PASSWORD)" `
  -e "QDRANT_URL=http://graphrag-qdrant:6333" -e "QDRANT_API_KEY=$($e.QDRANT_API_KEY)" `
  -e "QDRANT_ON_DISK_VECTORS=$($e.QDRANT_ON_DISK_VECTORS)" `
  -e "GRAPHRAG_ALLOW_UNSECURED_QDRANT=$($e.GRAPHRAG_ALLOW_UNSECURED_QDRANT)" `
  -e "GRAPHRAG_DATA_DIR=/data" `
  -e "GRAPHRAG_MAX_UPLOAD_MB=$($e.GRAPHRAG_MAX_UPLOAD_MB)" -e "GRAPHRAG_MAX_PAGES=$($e.GRAPHRAG_MAX_PAGES)" `
  -e "GRAPHRAG_OCR_LANGS=$($e.GRAPHRAG_OCR_LANGS)" -e "GRAPHRAG_RETENTION_DAYS=$($e.GRAPHRAG_RETENTION_DAYS)" `
  -e "GRAPHRAG_URL_IMPORT_ENABLED=$($e.GRAPHRAG_URL_IMPORT_ENABLED)" -e "GRAPHRAG_URL_IMPORT_HOSTS=$($e.GRAPHRAG_URL_IMPORT_HOSTS)" `
  -e "GRAPHRAG_URL_IMPORT_USER_AGENT=$($e.GRAPHRAG_URL_IMPORT_USER_AGENT)" -e "GRAPHRAG_URL_IMPORT_TIMEOUT_S=$($e.GRAPHRAG_URL_IMPORT_TIMEOUT_S)" `
  -e "AGENT_MAX_ITERS=$($e.AGENT_MAX_ITERS)" -e "AGENT_MAX_TOKENS=$($e.AGENT_MAX_TOKENS)" `
  -e "AUTH_COOKIE_SECURE=$($e.AUTH_COOKIE_SECURE)" -e "AUTH_SESSION_TTL_SECONDS=$($e.AUTH_SESSION_TTL_SECONDS)" `
  -e "MCP_ENABLED=$($e.MCP_ENABLED)" -e "MCP_ALLOWED_HOSTS=$($e.MCP_ALLOWED_HOSTS)" `
  -e "MCP_ALLOWED_ORIGINS=$($e.MCP_ALLOWED_ORIGINS)" -e "TZ=$($e.TZ)" `
  -v "$data\api:/data" `
  $e.GRAPHRAG_API_IMAGE

# 7. graphrag-web — the only published port
wslc run -d --name graphrag-web --network graphrag-net `
  -p "$($e.GRAPHRAG_HTTP_BIND):$($e.GRAPHRAG_HTTP_PORT):80" `
  -e "GRAPHRAG_API_UPSTREAM=http://graphrag-api:8000" -e "AUTH_MODE=standalone" `
  $e.GRAPHRAG_WEB_IMAGE

wslc container list
```

The first run pulls the four images from Docker Hub, so it takes a few minutes. Then open
**http://localhost:8080** and continue with [§3](#3-first-start-step-by-step).

`wslc` publishes ports on `127.0.0.1` by default, so the server is reachable from this PC only.
To serve other machines, set `session.defaultBindingAddress` in
`%USERPROFILE%\AppData\Local\wslc\settings.yaml`, or better, put a reverse proxy in front
([§5](#5-network-tls-and-reverse-proxy)). The `wslc` session has half the PC's RAM by default.
Raise `session.memorySize` in the same file if Neo4j's heap and page cache need more.

### Stopping the server with `wslc` by hand

```powershell
wslc container stop graphrag-web graphrag-api graphrag-neo4j graphrag-qdrant
```

The order (web edge first, databases last) lets the API finish writing before the stores go
away. `./data` is never touched. Logs of any container:
`wslc container logs graphrag-api` (or `graphrag-web`, `graphrag-neo4j`, `graphrag-qdrant`).

To start the stopped stack again, remove the four containers, then run steps 1 and 3–7 of the
start commands (the network already exists):

```powershell
wslc container rm graphrag-web graphrag-api graphrag-neo4j graphrag-qdrant
```

### Updating the Docker images with `wslc` by hand

`wslc run` pulls an image only when it is missing locally, so a moving tag such as `:latest`
needs an explicit pull. Pull the four images named in `.env`, then recreate the containers:

```powershell
# 1. Read .env (pinned tags, or :latest for the product images)
$e = @{}
Get-Content .env | Where-Object { $_ -match '^\s*([A-Za-z_]\w*)\s*=\s*(.*)$' } | ForEach-Object { $e[$Matches[1]] = $Matches[2].Trim() }

# 2. Pull the latest version of each image
wslc image pull $e.GRAPHRAG_API_IMAGE
wslc image pull $e.GRAPHRAG_WEB_IMAGE
wslc image pull "neo4j:$($e.NEO4J_TAG)"
wslc image pull "qdrant/qdrant:$($e.QDRANT_TAG)"

# 3. Stop and remove the old containers (./data is kept)
wslc container stop graphrag-web graphrag-api graphrag-neo4j graphrag-qdrant
wslc container rm graphrag-web graphrag-api graphrag-neo4j graphrag-qdrant

# 4. Start again: steps 1 and 3–7 of the start commands above

# 5. Optional: delete the previous, now unused image layers
wslc image prune
```

If your `wslc` build has no `image pull` (Microsoft's documentation only shows the implicit pull
on `run`), remove the old image instead (`wslc image rm <image>`) before step 4, and `run` pulls
the current one. To move to a new release, set `GRAPHRAG_API_IMAGE` and `GRAPHRAG_WEB_IMAGE` in
`.env` to the new tag first, and update both together. As with Docker, the API migrates its data
layout at start-up and refuses data written by a newer version ([§7](#7-day-2-operations)).

Everything mutable is under `./data`, so backup, restore and rebuild ([§7](#7-day-2-operations))
work the same way. `scripts/backup.ps1` calls Docker, so with `wslc` stop the containers and copy
`./data` and `.env` yourself.

## 3. First start, step by step

1. **Administrator.** The first visit shows the bootstrap screen: create the first account.
   There is no seeded account and nothing is reachable anonymously.
2. **AI settings** (*Admin ▸ AI settings*). Choose a provider and a model for each of the
   three slots, enter the key or the on-premises URL, press *Test*. For an on-premises server
   also set the context window the model was loaded with. Keys are stored under `./data/api`
   and re-read on every request — no restart. The
   [AI model recommendations](docs/ai-model-recommendations.md) list which models suit each
   slot, what they cost per page and per question, and which ones to avoid.
3. **Model** (*Model*). Upload a model JSON, or click *Load the sample* (billing model). Check
   its Graph-RAG settings: which attributes identify an instance of each class, how to
   normalise them, which classes drive the relevance gate. They are GraphRag stereotypes inside
   the model, so a ModelioUtils export annotated with the GraphRag module arrives filled in;
   what you change in the editor is written back into the model. *Initialise*. The model is
   projected into Neo4j as a metamodel and rendered as a Mermaid diagram. No model yet? Design
   it in Modelio and export it with its stereotypes ([§3a](#3a-designing-the-model-in-modelio)),
   or draft one with an AI assistant from the schema and the sample
   ([`schemas/README.md`](schemas/README.md)). Relevance-gate thresholds are set per model version afterwards
   (*AI settings*).
4. **Documents.** Drop PDFs. Each one is parsed (OCR for scanned pages), checked for relevance
   against the model (a cooking recipe against a billing model is rejected with a reason),
   extracted, written to the graph and indexed. Try `samples/pdf/` — see
   [`samples/README.md`](samples/README.md) for what to expect.
5. **Agent.** Ask. Every factual sentence carries a citation `[document p.N]` that opens the
   page. Pick a **profile** (*financial analyst*, *enterprise architect*, or your own) to change
   the agent's role and persona; import the two samples from *Admin ▸ Profiles*. To write your
   own profile, draft its prompt with the Acceliance prompt generator at
   <https://masterprompter.acceliance.fr>, then transcribe the generated fields into the
   profile's front-matter (see [`schemas/README.md`](schemas/README.md)).

## 3a. Designing the model in Modelio

Instead of writing the model JSON by hand, design it as a UML class model in
[Modelio](https://www.modelio.org/) 5.4 and let two Modelio modules generate the file: the
**GraphRag** module declares the Graph-RAG stereotypes, and **ModelioUtils** exports the model,
stereotypes included, in the exact format the *Model* screen uploads
([`schemas/schema_uml_model.json`](schemas/schema_uml_model.json)).

**Once per Modelio installation**

1. Pull the public repository
   [acceliance/ModelioForDataGovernance](https://github.com/acceliance/ModelioForDataGovernance),
   which ships **ModelioUtils** 5.4.01 prebuilt (GraphRag requires it):

   ```bash
   git clone https://github.com/acceliance/ModelioForDataGovernance.git
   ```

   Add `ModelioForDataGovernance/modules/ModelioUtils_5.4.01.jmdac` to the catalog:
   *Configuration ▸ Modules catalog ▸ Add a module to the catalog…*.
2. Add [`modelio/GraphRag_5.4.01.jmdac`](modelio/) to the catalog the same way.

**Once per Modelio project**

3. In the **Modules** view, deploy ModelioUtils, then GraphRag.
4. Still in the **Modules** view, select ModelioUtils and set its parameter **Enable Model
   Export** to true (it is off by default, and also enables the import).

**Designing the model**

5. Model the domain in one package: classes (with a `domain`), attributes, relations and
   enumerations. Describe each of them: the descriptions are exported and help the extraction.
6. Apply the stereotypes and fill their tagged values in the element's properties:
   - `GraphRagIdentity` on each attribute that identifies an instance (with
     `graphRagNormalise`, and `graphRagIdentityOrder` for a composite key);
   - `GraphRagEntity` on a class for its matching, anchor, extraction hints and extraction
     group;
   - `GraphRagEmbed` on a long String attribute to index on its own (applied once on the class
     that declares it, subclasses inherit it).

   [`schemas/README.md`](schemas/README.md) lists every tagged value and its allowed values;
   [`samples/model/billing-model-stereotyped.json`](samples/model/billing-model-stereotyped.json)
   shows a complete example.

**Generating the model file**

7. Right-click the package ▸ **Export Model** (ModelioUtils), choose the output folder,
   *Export*. The JSON file holds the model and every GraphRag stereotype applied to it.
8. Upload that file on the *Model* screen. The settings editor opens already filled in from the
   stereotypes; *Validate*, then *Initialise* (or *Upgrade* for a new version of a model in use).

**The way back.** A setting changed in the Graph-RAG editor is written into the model as a
stereotype. *Model ▸ Settings ▸ Download the model* returns the file; right-click the package ▸
**Import Model** (ModelioUtils) brings the changes back into Modelio, so the Modelio project
stays the reference. The import needs the GraphRag module deployed in the project, since it
checks each stereotype property's name and type against it.

## 4. Configuration reference

All variables live in [`.env.example`](.env.example), with comments. The ones that matter:

| Variable | Required | Default | Purpose |
|---|---|---|---|
| `NEO4J_PASSWORD` | **yes** | none | Neo4j auth. No fallback: the stack refuses to start without it |
| `QDRANT_API_KEY` | **yes** | none | Qdrant auth on the internal network |
| `GRAPHRAG_API_IMAGE`, `GRAPHRAG_WEB_IMAGE` | yes | pinned `vX.Y.Z` | Product images; update both together |
| `GRAPHRAG_HTTP_BIND`, `GRAPHRAG_HTTP_PORT` | no | `0.0.0.0`, `8080` | The only published port; bind `127.0.0.1` behind a reverse proxy |
| `AUTH_COOKIE_SECURE` | no | `true` | Requires HTTPS; `false` only for an HTTP pilot |
| `NEO4J_HEAP_MAX`, `NEO4J_PAGECACHE`, `QDRANT_ON_DISK_VECTORS` | no | `2G`, `1G`, `false` | Sizing |
| `GRAPHRAG_MAX_UPLOAD_MB`, `GRAPHRAG_MAX_PAGES` | no | `50`, `500` | Upload limits |
| `GRAPHRAG_OCR_LANGS` | no | `fra+eng` | OCR languages (packs shipped: French, English) |
| `GRAPHRAG_RETENTION_DAYS` | no | `0` | Auto-purge documents older than N days |
| `GRAPHRAG_URL_IMPORT_ENABLED` | no | `false` | Lets administrators import PDFs by URL (the API downloads them: https, port 443, public addresses only, size cap, PDF check, optional SHA-256) |
| `GRAPHRAG_URL_IMPORT_HOSTS` | no | empty (any public host) | Allow-list for import by URL; `*.example.com` covers subdomains |
| `GRAPHRAG_URL_IMPORT_USER_AGENT`, `GRAPHRAG_URL_IMPORT_TIMEOUT_S` | no | neutral, `240` | User-Agent of the download (sec.gov wants a contact address) and its overall time limit |
| `MCP_ENABLED`, `MCP_ALLOWED_HOSTS` | when MCP is used | unset | See *MCP* |
| `AUTH_MODE` | no | `standalone` | `standalone`, `office365`, `google`, `keycloak` or `azure`; see *Signing in with your organisation* |
| `COMPOSE_PROFILES` | `office365`, `google`, `keycloak` | unset | `federated` starts the `oauth2-proxy` sign-in sidecar; `federated,keycloak` also starts Keycloak and its database |
| `OAUTH2_PROVIDER`, `OAUTH2_OIDC_ISSUER_URL`, `OAUTH2_CLIENT_ID`, `OAUTH2_CLIENT_SECRET`, `OAUTH2_COOKIE_SECRET`, `OAUTH2_REDIRECT_URL` | `office365`, `google`, `keycloak` | none | The identity provider and the web application registered on it |
| `GRAPHRAG_PUBLIC_URL` | `keycloak` | none | The address people type (`https://graphrag.example.com`): Keycloak's pages are under `/auth` |
| `KEYCLOAK_ADMIN`, `KEYCLOAK_ADMIN_PASSWORD`, `KEYCLOAK_DB_PASSWORD`, `KEYCLOAK_ADMIN_PORT` | `keycloak` | `admin`, generated, generated, `8180` | Keycloak's first administrator (first start only), its database password, its admin console port on 127.0.0.1 |
| `KEYCLOAK_AIA_MAX_AGE` | `keycloak` | `43200` | Seconds after signing in during which people set up or reset their own authenticator (*My security ▸ Manage my authenticator*) without signing in again (Keycloak's default: 300); set on the first start |
| `KEYCLOAK_SERVICE_SECRET` | `keycloak` | generated | Secret of Keycloak's service account `graphrag-admin` (created, and its secret realigned, on a start with `KEYCLOAK_ADMIN_PASSWORD`): MFA is then decided in Graph-RAG (*Administration ▸ MFA*, *My security*) and enforced by Keycloak. Empty: MFA stays managed in Keycloak. `KEYCLOAK_MFA` is removed: `up.ps1` / `up.sh` refuse it |
| `OAUTH2_SKIP_OIDC_DISCOVERY`, `OAUTH2_LOGIN_URL`, `OAUTH2_REDEEM_URL`, `OAUTH2_OIDC_JWKS_URL` | `keycloak` | `false`, empty | Sign-in at the public URL, token and keys inside the network; values in `.env.example` |
| `OAUTH2_EMAIL_DOMAIN`, `OAUTH2_COOKIE_DOMAIN`, `OAUTH2_COOKIE_EXPIRE`, `OAUTH2_SCOPE` | no | `*`, empty, `12h`, `openid email profile` | Allowed e-mail domain, cookie domain, sign-in lifetime, requested scopes |
| `MCP_OAUTH_ISSUER`, `MCP_OAUTH_AUDIENCE`, `MCP_OAUTH_RESOURCE`, `MCP_OAUTH_SCOPES` | no | empty (keys only) | OAuth access tokens on MCP, A2A and the public query API; see *MCP* |
| `MCP_OAUTH_JWKS_URL`, `MCP_OAUTH_EMAIL_CLAIMS`, `MCP_OAUTH_AUTHORIZATION_SERVERS` | no | discovered, `email,preferred_username,upn`, the issuer | Rarely needed |
| `MCP_OAUTH_CLIENT_ID`, `MCP_OAUTH_CLIENT_SECRET` | no | empty | Connector client shown to each person in *My security ▸ Connect an agent* (the secret only on request, logged) |
| `MCP_OAUTH_FACADE`, `MCP_OAUTH_REDIRECT_URIS` | no | `false`, Claude and ChatGPT callbacks | Authorization-server facade for Entra ID: connectors need the MCP URL only; see *MCP* |
| `A2A_OAUTH_RESOURCE`, `PUBLIC_API_OAUTH_RESOURCE` | no | `MCP_OAUTH_RESOURCE` with `/mcp` → `/a2a`, `/public` | Only when the MCP URL does not end in `/mcp` |

**Not in `.env`, on purpose:** AI provider keys, on-premises URLs and model names. They are
entered from the application and stored under `./data/api`. The only secrets `.env` holds are the
two database secrets and, in `office365` / `google` / `keycloak` mode, the sign-in client secret
and cookie secret (plus, for `keycloak`, its database and first-administrator passwords;
`scripts/up.sh` / `up.ps1` generate them).

### Signing in with your organisation

The authentication modes and OAuth tokens need product images that include them (see the
release notes); an older `graphrag-web` image stops at start-up in any mode but `standalone`.

| `AUTH_MODE` | Who signs people in | What to set |
|---|---|---|
| `standalone` (default) | The application: e-mail and password | nothing |
| `office365` | Microsoft Entra ID | an Entra app registration (platform *Web*, redirect URI `https://<host>/oauth2/callback`), `COMPOSE_PROFILES=federated`, `OAUTH2_PROVIDER=oidc`, `OAUTH2_OIDC_ISSUER_URL`, `OAUTH2_CLIENT_ID`, `OAUTH2_CLIENT_SECRET`, `OAUTH2_COOKIE_SECRET`, `OAUTH2_REDIRECT_URL` |
| `google` | Google Workspace | an OAuth client *Web application* with the same redirect URI, `COMPOSE_PROFILES=federated`, `OAUTH2_PROVIDER=google`, the same `OAUTH2_*` lines without the issuer |
| `keycloak` | Keycloak, run by this stack: no Microsoft or Google tenant needed | the `keycloak` block of `.env.example` (`COMPOSE_PROFILES=federated,keycloak`, `GRAPHRAG_PUBLIC_URL`, the `OAUTH2_*` lines), then people created in Keycloak; see below |
| `azure` | Azure Container Apps *Easy Auth* in front of `graphrag-web` | Authentication on the Container App (Entra ID, *redirect to login*) with the machine paths listed in `.env.example` as excluded paths |

Accounts and roles still live in *Administration ▸ Accounts*: the identity provider says who signs in, the
application what they may do. A person the provider lets in but who has no active account sees
"account not provisioned" instead of the application. On an empty account store, the first
person to sign in becomes administrator. MCP, A2A and the public query API are never behind the
sign-in page. `scripts/wslc.ps1` runs `standalone` only; use `scripts/up.ps1` for the other
modes.

#### Keycloak (`AUTH_MODE=keycloak`)

For organisations without a Microsoft 365 or Google Workspace tenant. Keycloak and its Postgres
run next to Graph-RAG (`graphrag-keycloak`, `graphrag-keycloak-db`, state in
`./data/keycloak-db`, included in the backups); people sign in on Keycloak's pages, served by
the same site under `https://<host>/auth`.

1. In `.env`, uncomment the `keycloak` block of `.env.example` and replace
   `https://graphrag.example.com` with your address everywhere. `scripts/up.sh` (or `up.ps1`)
   generates the empty secrets and starts the stack.
2. Open the admin console from the server itself, `http://127.0.0.1:8180/auth/admin` (from your
   workstation, through an SSH tunnel on the same port: `ssh -N -L 8180:127.0.0.1:8180 root@<your-server>`;
   another port, e.g. when 8180 is busy on your machine: [docs/users-and-mfa.md](docs/users-and-mfa.md#opening-the-console-from-your-workstation-ssh-tunnel)), as `KEYCLOAK_ADMIN` with the generated
   `KEYCLOAK_ADMIN_PASSWORD`. Create a permanent administrator in the *master* realm, then empty
   `KEYCLOAK_ADMIN_PASSWORD` in `.env`. The admin console is never served on the public address.
3. Realm *graphrag* ▸ *Users*: create each person with the e-mail of their *Administration ▸ Accounts*
   account (tick *Email verified*, set a password under *Credentials*). On an empty account
   store the first person to sign in becomes the Graph-RAG administrator.
4. MFA is decided in Graph-RAG and enforced by Keycloak (`KEYCLOAK_SERVICE_SECRET`, generated by
   `up.ps1` / `up.sh`). Optional by default: each person turns it on in *My security* and Keycloak
   asks them to set up an authenticator app (Microsoft Authenticator, Google Authenticator…) at
   their next sign-in. *Administration ▸ MFA* makes it mandatory for everyone (Keycloak's
   *browser-mfa* flow), for some roles or for named accounts, and resets a lost phone. MFA changes
   made in the Keycloak console are undone within 5 minutes. Details:
   [docs/users-and-mfa.md](docs/users-and-mfa.md). **Upgrading** an installation that has no
   `KEYCLOAK_SERVICE_SECRET` yet: add it to `.env` and start Keycloak once with
   `KEYCLOAK_ADMIN_PASSWORD` set, otherwise *Administration ▸ MFA* shows no switch
   ([procedure and checks](docs/users-and-mfa.md#setting-keycloak_service_secret)).

The realm (`keycloak/realm-graphrag.json`) is imported on the first start only: it locks an
account for a while after 5 failed passwords, asks for 12 characters at least, and has two
clients, `graphrag-web` (this site) and `graphrag-mcp` (MCP clients, see *MCP*). Later changes
are made in the admin console. Signing out of Graph-RAG also ends the Keycloak session.

Adding people, resetting passwords and handling MFA with Keycloak, Microsoft or Google:
[docs/users-and-mfa.md](docs/users-and-mfa.md).

## 5. Network, TLS and reverse proxy

The stack publishes **one** plain-HTTP port. Neo4j and Qdrant are never reachable from the
network. For anything beyond a pilot on a trusted LAN:

1. Set `GRAPHRAG_HTTP_BIND=127.0.0.1` in `.env` and restart (`scripts/up.sh`).
2. Put a TLS-terminating reverse proxy in front: [`reverse-proxy/nginx.conf.example`](reverse-proxy/nginx.conf.example)
   or [`reverse-proxy/apache.conf.example`](reverse-proxy/apache.conf.example). Both keep the
   `Host` header with its port (needed by the MCP allow-list), forward `X-Forwarded-Proto`, allow
   uploads of at least `GRAPHRAG_MAX_UPLOAD_MB`, and wait 300 s for the agent.
3. Keep `AUTH_COOKIE_SECURE=true`.

## 6. MCP — connecting an external AI host

The graph and its evidence can be queried by Claude Desktop, Claude Code, Copilot Studio or
your own agents through the Model Context Protocol, **read-only**, **off by default**, and
**key-gated** (without a key, nothing is served).

1. *Admin ▸ MCP*: switch on, issue a key (shown once), set the result cap.
2. In `.env`, set `MCP_ALLOWED_HOSTS` to the host and port your clients use
   (`graphrag.example.com:*`) and restart. Without it, every non-localhost client gets `421`.
3. Endpoint `https://<host>/api/mcp`, transport *streamable HTTP*, header
   `Authorization: Bearer <key>`. Have the host read `graphrag://schema/model` first.
4. *Admin ▸ MCP ▸ Last connections* shows who called what.

**Without a key (OAuth).** Set `MCP_OAUTH_ISSUER`, `MCP_OAUTH_AUDIENCE`, `MCP_OAUTH_RESOURCE`
(`https://<host>/api/mcp`) and `MCP_OAUTH_SCOPES` in `.env` (an Entra example and the app
registration steps are in `.env.example`; with `AUTH_MODE=keycloak`, the four `MCP_OAUTH_*`
lines of its `keycloak` block), then restart. With Keycloak, give MCP clients the client ID
`graphrag-mcp` (public client, no secret) in their advanced OAuth settings. MCP clients such as Claude then open
your organisation's sign-in page and act as that person, with their Graph-RAG role: an analyst
cannot add documents. The person's e-mail must be an active account in *Administration ▸ Accounts*. The key
keeps working for scripts. The same tokens are accepted by A2A and by the public query API
(published queries; free GraphQL for administrators). *Admin ▸ MCP*, *A2A* and *API keys* show
the settings in use and any configuration error. Each person finds the MCP URL and the OAuth
settings to type in their connector in *My security ▸ Connect an agent*.

**Entra ID with ChatGPT or Claude (facade).** Entra ID offers neither dynamic client registration
nor advertised PKCE: ChatGPT cannot connect, and Claude wants the client ID and secret typed in.
Set `MCP_OAUTH_FACADE=true` with `MCP_OAUTH_CLIENT_ID` and `MCP_OAUTH_CLIENT_SECRET` of the Entra
app, and register `https://<host>/api/mcp/oauth/callback` as a *Web* redirect URI of that app.
Graph-RAG then advertises its own authorization server (`/.well-known/oauth-authorization-server`:
registration, PKCE S256) and relays sign-in and token exchange to Entra, adding the secret
server-side: it never leaves the instance and the connector needs the MCP URL only. Only the
callbacks of `MCP_OAUTH_REDIRECT_URIS` are accepted (default: Claude and ChatGPT). With Keycloak
the facade is not needed: its dynamic registration (`KEYCLOAK_DCR_TRUSTED_HOSTS`) serves ChatGPT.

`MCP_ENABLED=false` in `.env` locks the feature for the whole deployment.

## 7. Day-2 operations

### Updating the product

```bash
# edit GRAPHRAG_API_IMAGE / GRAPHRAG_WEB_IMAGE in .env to the new release tag, then
scripts/up.sh          # pulls and restarts; ./data is never touched by an image
```

The API migrates its own data layout at start-up when needed and refuses to start on data
written by a newer version (downgrade guard). A release that needs a re-index says so in its
notes and registers a job you start from *Jobs*.

**Knowing that an update exists.** With `GRAPHRAG_UPDATE_CHECK=true` (the default in
`.env.example`), graphrag-api reads the public tag list of `acceliance/graphrag-api` and
`acceliance/graphrag-web` on Docker Hub once a day, and every signed-in user sees a soft green
ribbon at the top of the application when either image has:

- a **new version**: a higher `X.Y.Z` tag than the running version (About screen), or
- a **new build**: `:latest` points at a more recent image than the build that runs.

Each user can hide the ribbon with its ✕; it comes back only for a later release or build.
Nothing else leaves the server, and an unreachable Docker Hub simply means no ribbon. Set
`GRAPHRAG_UPDATE_CHECK=false` on a site that must make no outbound call.

### Upgrading the data model

*Model ▸ Upgrade* shows a diff (added, removed, renamed classes and attributes, identity-key
changes) and the cost of re-indexing before you apply. The previous version stays queryable
until the re-index completes; *Abandon* returns to it at any time. With Modelio
([§3a](#3a-designing-the-model-in-modelio)), change the model there, export it again and
upload the new file in *Model ▸ Upgrade*.

### Backup and restore

Cold backup, consistent by construction (stops the containers for the duration):

```bash
scripts/backup.sh            # → backups/graphrag-<UTC stamp>.tar.gz  (data/ + .env)
```

```powershell
.\scripts\backup.ps1         # → backups\graphrag-<UTC stamp>.zip
```

Restore: `docker compose down`, replace `./data` (and `.env`) from the archive, `scripts/up.sh`.
On start the API reconciles its ledgers against both stores and reports any orphan on *About*.

### Duplicates and false positives

When several documents describe the same landscape, the same system, site or project is
extracted several times, and the graph must decide whether two extractions are one node.
Two things go wrong: **duplicates** (one artefact, two nodes) and **false positives** (two
different artefacts proposed for a merge on the *Review* screen, or merged automatically).

**How a name is matched.** Exact first: the identity attributes of the class, trimmed and
case-folded, are hashed; same hash, same node. For a class whose model setting is `fuzzy`, a
name that matches nothing exactly is then compared with the graph's entities of the class
(stubs included), with the other entities of the same document, and with the names that
relations refer to. The comparison is word by word and weighs each word by how rare it is
among the names of the class: two names that only share a frequent word ("Lead Management" and
"Credit Management", "Microsoft SQL Server" and "Microsoft Azure") score low. Accents, case,
punctuation, link words and a trailing word that repeats the class ("Horizon O2C project" for
a project) are ignored; a word holding a digit (a version, a host number) must be equal.

| Score | Outcome |
|---|---|
| At or above the class's *Merge threshold* (default 0.92) | Same entity. The graph keeps its own spelling; the other one is stored as an alias |
| At or above the *Review band* (default 0.75), or one name is the beginning of the other ("Adyen" in "Adyen Payments") | Two nodes and a pair on *Review* |
| Below | Two nodes, no suggestion |

**Tuning, from the cheapest to the most expensive:**

1. **Dismiss, do not ignore.** A dismissed pair is never proposed again; a pair left in the queue
   hides the next real one.
2. **Choose `exact` or `fuzzy` per class** (Modelio, `GraphRagEntity`, or *Model*). Use `exact`
   for codes and names that differ by a number (hosts, network zones, interface identifiers),
   `fuzzy` for names people write in several ways (organisations, systems, sites, projects).
3. **Move the two thresholds per class.** Too many wrong pairs on *Review*: raise the *Review
   band* (0.85 keeps only near-identical names). Wrong automatic merges: raise the *Merge
   threshold*. Real duplicates never proposed: lower the review band.
4. **Tell the extractor how to name things** (`GraphRagExtractionHints`). Most duplicates start
   as two spellings of one name, or one table row extracted as one name for three servers. A
   hint such as "use the full name printed in the catalogue, identifier included" or "one node
   per host name, never a list" removes them at the source.
5. **Give the identity a normalisation rule** (`casefold` for names, `digits` for numbers
   printed with separators, `date` for dates).
6. **Use a stronger extraction model** (*Admin ▸ AI settings*, slot *Extraction*) when the noise
   is misclassification (an exchange stored as a business capability) rather than spelling.
   The chat and embedding slots play no part in matching.

Check the effect with *About* (entities, stubs, candidates) and the *Referenced but missing*
tab of *Documents*: a stub next to a described entity of nearly the same name is a duplicate
that a hint or the `fuzzy` setting of the class should remove.

**Applying a change to documents already ingested.** Matching runs when a document is
projected: nothing already in the graph is touched. Thresholds and hints are model settings,
so upload the model with *Model ▸ Upgrade*, which re-indexes every document. A new product
version is applied with *About ▸ Rebuild* with *reuse extraction* (no LLM call), which wipes
the graph first: merges and dismissals made on *Review* are lost.

**Limits.** The last document written wins on an attribute two documents disagree on. Word
weights come from the names known at that moment, so on an empty graph the first document has
only its own names to tell frequent words from rare ones. The matching rules are described in
more detail in the README of the application repository.

### Rebuild from originals

`./data/api` alone (PDFs, ledgers, model, prompts, users) is enough to rebuild both stores:
*About ▸ Rebuild* replays every document. With *reuse extraction* it costs no LLM call.

### Sizing

| Corpus (20-page PDFs) | Host | Notes |
|---|---|---|
| 1 000 documents | 2 vCPU / 8 GB | defaults are fine |
| 10 000 documents | 4 vCPU / 16 GB | set `QDRANT_ON_DISK_VECTORS=true` under 16 GB |
| OCR-heavy corpora | +1 vCPU during ingestion | OCR renditions double the size of originals |

Ingestion speed is bound by the extraction model, not by the stores.

## 8. Troubleshooting

| Symptom | Cause and fix |
|---|---|
| `required variable NEO4J_PASSWORD is missing a value` | `.env` missing or the line empty. Run `scripts/up.sh`, or set both secrets by hand |
| `graphrag-api` restarts, log says `/data` not writable | Linux bind-mount ownership: `sudo chown -R 10001:10001 data/api` |
| `docker compose pull` fails on `acceliance/graphrag-*` | The release is not published yet, or the tag in `.env` does not exist. Check the tag on [Docker Hub](https://hub.docker.com/u/acceliance) |
| `toomanyrequests` from Docker Hub | Anonymous limit (100 pulls / 6 h per IP). `docker login` with a free account raises it |
| Login page never appears, cookie warnings in the browser | Serving over plain HTTP with `AUTH_COOKIE_SECURE=true`. Use HTTPS, or set it to `false` for a pilot |
| MCP client gets `421` | `MCP_ALLOWED_HOSTS` does not include the host:port used by the client |
| MCP client gets `404` | MCP is off, or no key has been issued — by design indistinguishable |
| Port `8080` already in use | Change `GRAPHRAG_HTTP_PORT` in `.env` |
| *Review* holds many pairs of different things, or the same artefact appears twice | See [Duplicates and false positives](#duplicates-and-false-positives): thresholds and extraction hints per class |
| A document is `REJECTED` | The relevance gate found none of the model's anchor classes; read the reason on the row. An admin can *Force* it |

Logs: `docker compose logs -f graphrag-api graphrag-web`. Application logs are also in
*Admin ▸ Logs*.

## 9. Security notes

- One published port; databases on the internal network only; Qdrant behind an API key;
  Neo4j password required.
- Accounts managed by the application, first-administrator bootstrap, session cookie
  `HttpOnly` / `SameSite=Lax` / `Secure`.
- MCP off by default, key hashed at rest, host allow-list.
- Optional sign-in through Microsoft Entra ID, Google Workspace or Azure Easy Auth; optional
  OAuth tokens on MCP, A2A and the public API, checked for issuer, audience, expiry and scope
  and tied to an active account.
- The product images are compiled and constant-hidden; they contain no customer data and no
  secret. Everything mutable is under `./data`, which you own.
- Chunks and extracted values are sent to the AI providers you configure. For sensitive
  corpora, configure an on-premises provider for all three slots: nothing then leaves your
  network.

## 9a. Licensing

Graph-RAG is **free to use and free of charge**. There is no paid tier, no seat limit, no
feature you need to unlock. A licence, if you get one, does not change what the product does —
it only tells Acceliance that you are running it.

- **Request a free-of-charge licence by e-mail at contact@acceliance.fr.** Acceliance wants to
  keep track of which customers use its free-of-use tools; that is the only reason to ask.
- The licence file you receive contains **nothing but your organisation's name** — no
  expiry, no seat count, no limitation of use of any kind.
- **Without a licence, ingestion is capped at 50 PDF documents.** Drop the `.lic` file
  Acceliance sends you at `./data/api/licence.lic` — no restart needed — and the cap lifts.
- Check the current state any time: `curl http://localhost:8080/api/licence` reports whether a
  licence is installed and for whom.

## 10. Layout of this repository

```
USER-MANUAL.md               user manual: every screen, profiles and prompt overrides
docker-compose.yaml          the stack (pull only, no build)
.env.example                 every variable, commented
scripts/up.sh · up.ps1       preflight, secrets, pull, start, wait
scripts/backup.sh · .ps1     cold backup of ./data + .env
scripts/wslc.ps1             start / stop / update with WSL containers, no Docker (§2a)
reverse-proxy/               nginx and Apache TLS front-door examples
keycloak/                    realm and start-up script of the bundled Keycloak (AUTH_MODE=keycloak)
docs/                        AI model recommendations · users and MFA per sign-in mode
schemas/                     JSON Schema for the model, ledger and prompt files — see schemas/README.md
samples/model/               billing model (Graph-RAG settings as GraphRag stereotypes)
samples/pdf/                 two invoices (one references a missing contract) + one recipe
samples/profiles/            financial-analyst.md · enterprise-architect.md
modelio/                     GraphRag_<version>.jmdac, the Modelio module of the GraphRag stereotypes (§3a)
data/                        created at first start, never committed
```

Specifications of the product live in the private application repository. Issues and
questions: open an issue on this repository.

## 11. Licence

Two licences apply, on purpose, to two different things:

| What | Licence | In short |
|---|---|---|
| The files of this repository: Compose file, `.env.example`, scripts, reverse-proxy examples, samples (model, PDFs, profiles) | [Apache License 2.0](LICENSE) | Use, modify, redistribute freely, including in your own deployment tooling |
| The product images `acceliance/graphrag-api` and `acceliance/graphrag-web` | [Acceliance Graph-RAG Image Licence](LICENSE-IMAGES.md) | Free of charge to pull, mirror privately and run, for internal or commercial use; no reverse-engineering, no redistribution, no derivative images. Your data under `./data` is yours |
| Neo4j Community, Qdrant and the open-source components inside the images | Their own licences (GPL v3, Apache 2.0, …) | Unchanged by either licence above |

A free `.lic` licence file (see *Licensing*, §9a) is provided upon asking by e-mail at
contact@acceliance.fr. Without it, ingestion is limited to 50 PDF documents; installing the
free licence unlocks the limit.
