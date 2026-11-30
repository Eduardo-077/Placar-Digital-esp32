# Placar Digital ESP32 (CYD)

Placar esportivo feito com a placa **ESP32-2432S028R ("CYD" - Cheap Yellow Display)**, que já tem uma tela touch de 2,8" (320x240).
Ele marca **futebol (com acréscimos e faltas), basquete, vôlei, tênis, padel e jiu-jitsu**, recebe a partida (esporte e nomes dos times)
pelo celular e manda cada lance para a nuvem, onde aparece **ao vivo** numa página web e em **gráficos no Grafana**.
O firmware pode ser atualizado sem fio (**ElegantOTA**) e os eventos ficam numa fila offline quando a internet cai.

Projeto Integrador em Engenharia de Computação II (UFSM00278), UFSM, 2026.

---

## Arquitetura

```mermaid
flowchart LR
    cel["Celular<br>placar.html / ao_vivo.html"] -- "envia partida (PIN)" --> sb[("Supabase<br>partidas · eventos · telemetria")]
    sb -- "lê o placar ao vivo" --> cel
    esp["ESP32 CYD<br>placar_CYD.ino"] -- "lê partida a cada 3 s" --> sb
    esp -- "eventos do jogo + telemetria (token)" --> sb
    nr["Node-RED"] -- "busca eventos a cada 5 s" --> sb
    nr --> influx[("InfluxDB")] --> graf["Grafana"]
    pc["Notebooks do grupo"] -. "ZeroTier" .-> graf
    navegador["Navegador na mesma rede"] -. "OTA: /update" .-> esp
```

- O **ESP32 fala só com o Supabase** (HTTPS): lê a partida configurada, envia os eventos do jogo e manda telemetria a cada 60 s. Por isso funciona em qualquer rede Wi-Fi.
- A rede roda numa tarefa separada (núcleo 0): o placar nunca trava esperando a internet.
  Sem internet, uma fila guarda até **60 eventos** e envia tudo sozinha quando a rede volta.
- O **jogo fica salvo na memória (NVS)** do ESP32: voltar ao menu, desligar ou atualizar pela OTA não perde o placar.
- O **Node-RED** consulta o Supabase (eventos a cada 5 s, telemetria a cada 30 s) e grava o histórico no InfluxDB (bucket `placar`), que alimenta o dashboard **Placar Digital** no Grafana.
- O servidor (Node-RED + InfluxDB + Grafana) roda em Docker; o grupo acessa de fora pelo **ZeroTier**.

---

## Ferramentas da disciplina

| Ferramenta | Como foi usada |
|---|---|
| Git / GitHub | Versionamento, branches por integrante e registro da contribuição de cada um |
| Ubuntu Server | Trocado por **Docker Desktop** num PC Windows (mesmo `docker-compose.yml` roda no Ubuntu) |
| ElegantOTA | Atualização do firmware pelo navegador, sem abrir a carcaça: `http://IP_DO_PLACAR/update` |
| Grafana | Dashboard "Placar Digital": online/offline, partida atual, evolução do placar, eventos, partidas encerradas |
| InfluxDB | Séries temporais dos eventos do jogo e da telemetria (bucket `placar`) |
| Node-RED | Copia eventos e telemetria do Supabase para o InfluxDB |
| ZeroTier | Rede virtual para o grupo abrir o Grafana/Node-RED de qualquer lugar |
| Tinkercad / Wokwi | Carcaça 3D (`Modelos 3d/`) e circuito (`circuito/diagram.json`, no Wokwi, que tem ESP32) |

---

## Pastas

| Pasta / arquivo | O que é |
|---|---|
| `placar_CYD/placar_CYD.ino` | Firmware do placar |
| `placar_CYD/segredos_exemplo.h` | Modelo do `segredos.h` (Wi-Fi, Supabase, OTA, token) |
| `placar_CYD/referencia_bibliotecas.txt` | Bibliotecas necessárias para compilar |
| `placar.html` | Página para **enviar** uma partida ao placar (pede o PIN) |
| `ao_vivo.html` | Página que **só mostra** as partidas em andamento, atualizando sozinha |
| `supabase/` | Scripts SQL do banco, em ordem (etapa 1 a 4) |
| `servidor/` | `docker-compose.yml`, `.env.exemplo`, fluxo do Node-RED, dashboard do Grafana e roteiros |
| `circuito/diagram.json` | Ligações do circuito para abrir no [Wokwi](https://wokwi.com) |
| `Modelos 3d/` | Carcaça em STL |

---

## Hardware e ligações

Placa: ESP32-2432S028R (tela ILI9341 + touch XPT2046 já ligados na própria placa).

| Ligação | Pino do ESP32 | Observação |
|---|---|---|
| Botão A (+1 ponto time A) | IO22 | Botão entre o pino e o GND (pull-up interno) |
| Botão B (+1 ponto time B) | IO27 | Botão entre o pino e o GND (pull-up interno) |
| Botão C (encerrar período / desfazer) | IO35 | Botão para o GND **e resistor de 10k do IO35 para o 3,3 V** (o IO35 não tem pull-up interno). Depois de ligar o resistor, trocar `BOTAO_C_LIGADO` para `1` no firmware |
| Botões D e E | toque na tela | IO21 é a luz da tela e IO16 é o LED RGB: não dá para usar como botão |
| Tela (já na placa) | MISO 12, MOSI 13, SCK 14, CS 15, DC 2, luz 21 | Configurado no `User_Setup.h` da TFT_eSPI |
| Touch (já na placa) | IRQ 36, MOSI 32, MISO 39, CLK 25, CS 33 | SPI separado (VSPI) |

Próximo passo do hardware: um **PCF8574** (I2C, SDA = IO22, SCL = IO27) para ter todos os botões físicos.
No firmware, basta mudar a função `apertou()`.

O `circuito/diagram.json` abre no Wokwi (novo projeto ESP32 → aba `diagram.json` → colar). O Wokwi não tem a CYD,
então lá a tela aparece como um ILI9341 separado e sem touch; os pinos são os mesmos.

---

## Como usar o placar

- **Menu:** toque no esporte. O esporte do jogo em andamento fica **verde**; tocar nele continua o jogo.
  **ENCERRAR** termina o jogo e libera o placar para outro.
- **MENU** (canto da tela de jogo) volta ao menu sem apagar o jogo (o relógio pausa).
- Toque no meio da tela: play/pausa do relógio (futebol, basquete, jiu-jitsu).

| Esporte | A / B | C | Toque D / E |
|---|---|---|---|
| Futebol | gol | fim do tempo (1º = intervalo, 2º = fim de jogo); tocar no intervalo prepara o 2º tempo | falta |
| Basquete | ponto | próximo quarto | falta (5 ou mais fica vermelho) |
| Vôlei | ponto | próximo set | -1 ponto (correção) |
| Tênis / Padel | ponto | desfazer | — |
| Jiu-jitsu | +2 | desfazer | botões +3, +4, vantagem e punição na tela |

---

## Como montar tudo

### 1. Supabase (banco)

No SQL Editor do Supabase, rodar **em ordem**:

1. `supabase/etapa1_criar_banco.sql`: tabelas `partidas` e `segredos` e a função `enviar_partida` (troque o PIN `1234`)
2. `supabase/etapa2_substituir.sql`: opção "substituir o jogo em andamento"
3. `supabase/etapa3_eventos.sql`: tabelas `eventos` e `telemetria` e o token do placar
4. `supabase/etapa4_ao_vivo.sql`: placar completo em cada evento (para o `ao_vivo.html`)

Depois da etapa 4, não rode a etapa 3 de novo (ela recria a função antiga).
Pegar o token do placar: `select placar_id, token from public.segredos;`

> **Atenção:** o Supabase grátis pausa depois de ~7 dias sem uso. Abra o painel antes de apresentar ou testar.

### 2. Firmware (Arduino IDE)

1. Placa: **ESP32 Dev Module** (pacote esp32 da Espressif).
   - Partition Scheme: **Minimal SPIFFS (1.9MB APP with OTA)** (obrigatório para o ElegantOTA).
   - Upload Speed: **115200**.
2. Bibliotecas (Library Manager, lista em `placar_CYD/referencia_bibliotecas.txt`): **TFT_eSPI** (configurar o
   `User_Setup.h` com os pinos da tabela acima e `ILI9341_2_DRIVER`), **XPT2046_Touchscreen**, **ArduinoJson** (7.x)
   e **ElegantOTA** (ayushsharma82).
3. Copiar `placar_CYD/segredos_exemplo.h` para `placar_CYD/segredos.h` e preencher:
   - `WIFI_SSID` e `WIFI_SENHA` (rede 2,4 GHz)
   - URL e chave **anon/publishable** do Supabase
   - `PLACAR_TOKEN` (token da tabela `segredos` do Supabase)
   - `OTA_USUARIO` e `OTA_SENHA` (login da atualização sem fio)

   O `segredos.h` está no `.gitignore` para não expor senhas no GitHub.
4. Gravar pelo USB. Dicas:
   - "Wrong boot mode": segurar BOOT, apertar e soltar RST, soltar BOOT quando aparecer "Writing at...".
   - "Invalid head of packet": Upload Speed 115200 e Serial Monitor fechado.
   - Serial Monitor em 115200 baud.

**Atualizar sem cabo (OTA):**
1. Na Arduino IDE: **Sketch → Export Compiled Binary**.
2. Abrir `http://IP_DO_PLACAR/update` (o IP aparece no canto do menu) ou `http://placar.local/update`.
3. Entrar com `OTA_USUARIO` / `OTA_SENHA` e enviar o `.bin`.

Só funciona na mesma rede do placar.

### 3. Páginas web

`placar.html` e `ao_vivo.html` são arquivos estáticos (sem servidor): abrir no navegador ou publicar
os dois juntos em qualquer hospedagem estática (ex.: GitHub Pages). Elas usam só a chave pública do
Supabase; quem protege o banco é o RLS + PIN (para enviar partida) e o token (para o ESP gravar eventos).

### 4. Servidor (Node-RED + InfluxDB + Grafana)

Roda em **Docker Desktop (Windows)**, também compatível com Ubuntu Server. Passo a passo em
`servidor/roteiro_servidor_windows.txt` e `servidor/roteiro_nodered.txt`. Resumo:

```powershell
cd servidor
copy .env.exemplo .env      # preencher as senhas, inclusive NODERED_SENHA
docker compose up -d
```

| Serviço | Endereço | Login |
|---|---|---|
| Grafana | `http://IP_DO_SERVIDOR:3000` | `GRAFANA_USUARIO` / `GRAFANA_SENHA` |
| Node-RED | `http://IP_DO_SERVIDOR:1880` | `NODERED_USUARIO` / `NODERED_SENHA` |
| InfluxDB | `http://IP_DO_SERVIDOR:8086` | `INFLUX_USUARIO` / `INFLUX_SENHA` |

No próprio PC do servidor, use `localhost` no lugar de `IP_DO_SERVIDOR`.

No Node-RED: Menu → Import → colar `servidor/nodered/flows.json` → Deploy.
O dashboard do Grafana e a conexão com o InfluxDB sobem sozinhos.

**Acesso de fora (ZeroTier):** instalar o ZeroTier no servidor e nos notebooks/celulares do grupo, entrar na rede
com o **Network ID** e autorizar os dispositivos no painel. Depois é só trocar `IP_DO_SERVIDOR` pelo **IP ZeroTier**
do servidor. Detalhes no passo 11 do `servidor/roteiro_servidor_windows.txt`.
O ESP32 não entra no ZeroTier; só o servidor e os notebooks do grupo.

---

## Roteiro de testes (apresentação)

1. Configurar e enviar uma partida pelo celular (`placar.html`) e ver a mudança na tela do ESP32.
2. Marcar pontos pelos botões e acompanhar a atualização no `ao_vivo.html` e no Grafana em poucos segundos.
3. Desligar o roteador durante a partida, continuar pontuando e confirmar o envio automático da fila ao reconectar.
4. Atualizar o firmware pelo navegador (**ElegantOTA**).
5. Abrir o Grafana de outra rede usando o **ZeroTier**.

---

## Integrantes

Conforme o histórico do Git: Eduardo Jacques Pereira, Gabriel Pivetta e João.