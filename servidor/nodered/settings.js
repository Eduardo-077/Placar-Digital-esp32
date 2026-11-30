// Configuração do Node-RED do placar (montada em /data/settings.js pelo
// docker-compose.yml). Só muda o que precisa; o resto fica no padrão do Node-RED.
//
// Login do EDITOR (http://IP_DO_SERVIDOR:1880): usuário e senha vêm do .env
// (NODERED_USUARIO / NODERED_SENHA), então nenhuma senha vai para o GitHub.
// Sem NODERED_SENHA no .env, o Node-RED NÃO sobe (para não ficar aberto sem querer).

const crypto = require("crypto");

const USUARIO = process.env.NODERED_USUARIO || "admin";
const SENHA = process.env.NODERED_SENHA || "";

if (SENHA.length < 8) {
  throw new Error("Coloque NODERED_SENHA (8 caracteres ou mais) no servidor/.env " +
                  "e rode: docker compose up -d");
}

// Compara sem vazar pelo tempo de resposta quantas letras estão certas
function igual(a, b) {
  const x = crypto.createHash("sha256").update(String(a)).digest();
  const y = crypto.createHash("sha256").update(String(b)).digest();
  return crypto.timingSafeEqual(x, y);
}

module.exports = {
  flowFile: "flows.json",
  uiPort: process.env.PORT || 1880,

  adminAuth: {
    type: "credentials",
    sessionExpiryTime: 7 * 24 * 3600,     // login vale 7 dias
    users: function (usuario) {
      return Promise.resolve(usuario === USUARIO ? { username: USUARIO, permissions: "*" } : null);
    },
    authenticate: function (usuario, senha) {
      const ok = igual(usuario, USUARIO) && igual(senha, SENHA);
      return Promise.resolve(ok ? { username: USUARIO, permissions: "*" } : null);
    }
  },

  // O resto é igual ao settings.js padrão da imagem nodered/node-red:4.0
  flowFilePretty: true,
  diagnostics: { enabled: true, ui: true },
  runtimeState: { enabled: false, ui: false },
  logging: { console: { level: "info", metrics: false, audit: false } },
  exportGlobalContextKeys: false,
  externalModules: {},
  editorTheme: {
    palette: {},
    projects: { enabled: false, workflow: { mode: "manual" } },
    codeEditor: { lib: "monaco", options: {} },
    markdownEditor: { mermaid: { enabled: true } },
    multiplayer: { enabled: false }
  },
  functionExternalModules: true,
  functionTimeout: 0,
  functionGlobalContext: {},
  debugMaxLength: 1000,
  mqttReconnectTime: 15000,
  serialReconnectTime: 15000
};
