## O que é este template?

**Hermes Agent** é um agente de IA da Nous Research que lembra do que
aprendeu: guarda memória entre conversas, cria e melhora as próprias
"skills" com o uso e roda tarefas agendadas. Este template implanta o Hermes
na ShardCloud como um app **Python**, sem banco de dados anexado, com o
workspace web e o gateway de mensagens no ar.

## O que o Hermes faz?

- Mantém memória persistente e skills que o próprio agente escreve e refina
- Agenda tarefas em linguagem natural (cron)
- Responde pelos canais que você já usa — Telegram, Discord, Slack, WhatsApp,
  Signal, e-mail, Matrix e outros — com o mesmo agente e a mesma memória
- Funciona com Nous Portal, OpenRouter, OpenAI, Anthropic, Google ou qualquer
  endpoint compatível com a API da OpenAI
- Oferece um workspace no navegador: conversas, perfis, mensagens, tarefas
  agendadas, arquivos e terminal

### Fluxo básico de uso

```
Deploy do template → Instalação automática na primeira inicialização
                                                        ↓
                      Workspace web no ar, protegido por usuário e senha
                                                        ↓
        Entra, escolhe o provedor de modelo e conecta os canais pela interface
```

## Importante: exposição pública

Este template expõe o workspace publicamente, protegido apenas por usuário e
senha (`HERMES_DASHBOARD_BASIC_AUTH_*`). Quem entra age como dono do agente:
mesmas conversas, mesma memória, mesmas ferramentas e o mesmo terminal do
container. Trate a senha como uma credencial de root, não como uma senha
qualquer. Sem usuário e senha definidos, o app nem inicia.

## Limitações

- **Só a porta 80 é roteada para o app.** Canais em que o Hermes conecta de
  dentro para fora funcionam (Telegram em long polling, Discord, Slack em
  Socket Mode, WhatsApp pela bridge Baileys, Matrix). Canais que dependem de
  um webhook recebido numa porta própria — WhatsApp Business Cloud API, SMS
  (Twilio), LINE, o servidor de API — não funcionam neste template.
- **O Chromium local não é instalado** (nem o driver de computer-use): são
  grandes e não servem a um container sem tela. As demais ferramentas do
  agente funcionam normalmente.

## Estrutura do projeto

```
hermes/
├── start.sh              ← Instala o Hermes (1ª vez), configura e inicia o gateway
├── webapp-dist.tar.gz    ← Interface web já compilada (mesma versão do Hermes)
├── .shardcloud           ← Config de deploy da ShardCloud
└── docs/
    ├── _manifest.json
    ├── 01-intro.md       ← Esta página
    └── 02-config.md      ← Configuração
```

## Próximos passos

1. **[Configurar o app](02-config.md)** — variáveis de ambiente obrigatórias,
   primeira inicialização e como escolher o modelo e conectar seus canais
