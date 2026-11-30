# Placar Digital ESP32 (CYD)

Projeto desenvolvido para a disciplina **UFSM00278 - Projeto Integrador II**. Trata-se de um placar esportivo digital baseado em **ESP32 (Cheap Yellow Display - CYD)** com suporte a **6 esportes** (incluindo futebol com acréscimos e faltas, tênis, padel e jiu-jitsu), configuração via página web, atualização de firmware sem fio (**ElegantOTA**), fila offline de eventos e painel de telemetria/estatísticas em tempo real (**Node-RED + InfluxDB + Grafana**).

---

## Arquitetura do Sistema

```text
[Celular / HTML] --config--> [Supabase] <--lê config / envia eventos-- [ESP32 (CYD)]
                                 |                                          ^
                                 | Node-RED busca eventos a cada 5 s        | OTA (ElegantOTA)
                                 v                                          | pela rede local
              [Servidor Docker: Node-RED -> InfluxDB -> Grafana]
                                 ^
                                 | ZeroTier: acesso remoto do grupo
                                 | de qualquer rede
```

- **ESP32 ↔ Supabase:** O ESP32 se comunica exclusivamente com o Supabase via HTTPS (lê a partida configurada, envia eventos do jogo e envia telemetria a cada 60 s). Se a internet cair, uma fila interna guarda até **60 eventos** e sincroniza automaticamente quando a conexão voltar.
- **Servidor Docker (Node-RED → InfluxDB → Grafana):** O Node-RED consulta o Supabase periodicamente (eventos a cada 5 s, telemetria a cada 30 s) e grava o histórico no InfluxDB (bucket `placar`), que alimenta o dashboard **Placar Digital** no Grafana.
- **ZeroTier:** Cria uma rede privada virtual entre o servidor Docker e os notebooks/celulares do grupo, permitindo acessar o Grafana remotamente sem depender da mesma rede Wi-Fi.

---

## Estrutura do Repositório

```text
Placar-Digital-esp32/
├── placar.html                     # Interface web para configurar e iniciar partidas
├── ao_vivo.html                    # Visualização do placar ao vivo via Supabase
├── placar_CYD/
│   ├── placar_CYD.ino              # Firmware principal do ESP32 (CYD)
│   ├── segredos_exemplo.h          # Modelo de credenciais (copiar para segredos.h)
│   └── referencia_bibliotecas.txt  # Bibliotecas necessárias para compilação
├── supabase/
│   ├── etapa1_criar_banco.sql      # Criação das tabelas iniciais
│   ├── etapa1_testes.sql           # Queries de teste
│   ├── etapa2_substituir.sql       # Atualização/substituição de partida
│   ├── etapa3_eventos.sql          # Tabelas eventos/telemetria e RPCs com token
│   └── etapa4_ao_vivo.sql          # Suporte à leitura ao vivo
├── servidor/
│   ├── docker-compose.yml          # Stack Node-RED + InfluxDB + Grafana
│   ├── .env.exemplo                # Modelo de variáveis de ambiente
│   ├── nodered/flows.json          # Fluxo exportado do Node-RED
│   ├── grafana/                    # Provisioning de datasource e dashboard placar.json
│   ├── roteiro_servidor_windows.txt
│   └── roteiro_nodered.txt
└── Modelos 3d/                     # Arquivos .stl da carcaça do placar
```

---

## Como Compilar e Gravar o Firmware (ESP32)

### 1. Pré-requisitos
- **Arduino IDE** com o pacote de placas **ESP32** instalado.
- Bibliotecas listadas em `placar_CYD/referencia_bibliotecas.txt` (incluindo **ElegantOTA** de `ayushsharma82`).

### 2. Configurar o `segredos.h`
1. Na pasta `placar_CYD/`, duplique o arquivo `segredos_exemplo.h` e renomeie a cópia para **`segredos.h`** (esse arquivo está no `.gitignore` para não expor senhas no GitHub).
2. Preencha suas credenciais no `segredos.h`:
   - `WIFI_SSID` e `WIFI_SENHA`
   - URL e chave do **Supabase**
   - `PLACAR_TOKEN` (token cadastrado na tabela `segredos` do Supabase)
   - `OTA_USUARIO` e `OTA_SENHA` (login para atualização sem fio)

### 3. Configurações da Placa na Arduino IDE
- **Partition Scheme:** `Minimal SPIFFS (1.9MB APP with OTA)` *(obrigatório para o ElegantOTA)*.
- **Upload Speed:** `115200` (ajuda a evitar erro `Invalid head of packet`).
- **Serial Monitor:** `115200 baud`.

> **Dica de gravação na CYD:** Se aparecer `Wrong boot mode`, segure o botão **BOOT**, aperte e solte **RST**, e solte **BOOT** assim que aparecer `Writing at...`. Mantenha o Serial Monitor fechado durante o upload.

### 4. Atualização Sem Fio (ElegantOTA)
Com o placar fechado na carcaça 3D:
1. Na Arduino IDE, gere o binário em **Sketch → Export Compiled Binary**.
2. Confira o IP exibido no canto da tela inicial do placar e acesse `http://IP_DO_PLACAR/update` (ou `http://placar.local/update`).
3. Faça login com `OTA_USUARIO` / `OTA_SENHA` e envie o arquivo `.bin`.

---

## Configuração do Banco de Dados (Supabase)

Execute os scripts SQL da pasta `supabase/` no **SQL Editor** do painel do Supabase, na ordem:
1. `etapa1_criar_banco.sql`
2. `etapa2_substituir.sql`
3. `etapa3_eventos.sql`
4. `etapa4_ao_vivo.sql`

> **Atenção:** Projetos no plano gratuito do Supabase pausam após ~7 dias de inatividade. Abra o painel antes de apresentações ou testes.

---

## Como Subir o Servidor (Docker + ZeroTier)

O servidor foi configurado para rodar em **Docker Desktop (Windows)** (também compatível com Ubuntu Server). O passo a passo detalhado está em `servidor/roteiro_servidor_windows.txt`.

1. Entre na pasta `servidor/`, copie `.env.exemplo` para **`.env`** e preencha as senhas/tokens (InfluxDB, Grafana e chaves do Supabase).
2. Suba os containers:
   ```bash
   docker compose up -d
   ```
3. Importe o fluxo `servidor/nodered/flows.json` no editor do Node-RED (conforme `servidor/roteiro_nodered.txt`).
4. **Acesso local:**
   - **Grafana:** `http://localhost:3000` (o dashboard *Placar Digital* já sobe provisionado)
   - **Node-RED:** `http://localhost:1880`
   - **InfluxDB:** `http://localhost:8086`
5. **Acesso remoto (ZeroTier):** Instale o ZeroTier no servidor e nos dispositivos do grupo, entre na rede usando o **Network ID** e autorize os dispositivos no painel. Acesse os serviços substituindo `localhost` pelo **ZT IP** do servidor.

---

## Ferramentas da Disciplina Utilizadas

| Ferramenta | Uso no Projeto |
| :--- | :--- |
| **Git / GitHub** | Versionamento do código, branches por integrante e controle de entregas. |
| **Docker (Windows)** | Substituiu o Ubuntu Server mantendo o mesmo `docker-compose.yml` para subir toda a stack. |
| **ElegantOTA** | Atualização do firmware do ESP32 pelo navegador sem precisar abrir a carcaça. |
| **Node-RED** | Ponte automática entre Supabase (eventos/telemetria) e InfluxDB. |
| **InfluxDB** | Banco de séries temporais (bucket `placar`) para histórico de eventos e saúde do ESP32. |
| **Grafana** | Dashboard *Placar Digital* com status ONLINE/OFFLINE, placar atual e gráficos. |
| **ZeroTier** | Rede virtual privada para acesso remoto ao Grafana e Node-RED. |
| **Tinkercad / 3D** | Modelagem da carcaça em `.stl` (`Modelos 3d/`) e documentação do circuito. |

---

## Roteiro de Testes (Apresentação)

1. Configurar e enviar uma partida pelo celular (`placar.html`) e verificar a mudança na tela do ESP32.
2. Marcar pontos pelos botões e acompanhar a atualização no dashboard do Grafana em poucos segundos.
3. Desligar o roteador durante a partida, continuar pontuando e confirmar o envio automático da fila ao reconectar.
4. Realizar uma atualização de firmware via navegador (**ElegantOTA**).
5. Acessar o Grafana remotamente de outra rede utilizando o **ZeroTier**.