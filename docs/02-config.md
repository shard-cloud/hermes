## Pré-requisitos

- Uma **conta na ShardCloud**
- Uma **chave de API de um provedor de modelo** (OpenRouter, OpenAI,
  Anthropic, Google…) ou uma conta do **Nous Portal**. O template não vem
  amarrado a nenhum provedor: você escolhe depois, pela interface.

## 1. Deploy do template

Nenhum banco de dados é anexado — o Hermes guarda tudo em arquivos no volume
do app (`/app/.hermes`). Antes de iniciar o app pela primeira vez, preencha:

| Variável                              | Descrição                                                                 |
| ------------------------------------- | -------------------------------------------------------------------------- |
| `HERMES_DASHBOARD_BASIC_AUTH_USERNAME` | Usuário do login do workspace web                                         |
| `HERMES_DASHBOARD_BASIC_AUTH_PASSWORD` | Senha do login — **troque o valor padrão, trate como senha de root**      |
| `HERMES_DASHBOARD_BASIC_AUTH_SECRET`   | Segredo que assina as sessões de login: mínimo 16 caracteres aleatórios (por exemplo, a saída de `openssl rand -base64 32`). Com ele, os logins sobrevivem a reinícios do app. Com menos de 16 caracteres ele é ignorado (há um aviso nos logs) e os logins acabam a cada reinício |
| `PUBLIC_ORIGIN`                        | Já vem como `{DOMAIN}` — preenchido automaticamente com a URL pública do app. Usado nos links de login do workspace |

O app **não inicia** se o usuário ou a senha estiverem vazios (ou só com
espaços): o workspace web só abre protegido por login.

## 2. Primeira inicialização

No primeiro start, o app baixa e instala o Hermes Agent **v0.23.6** (com o
próprio Python e Node dele). Isso leva vários minutos e só acontece uma vez;
reinicializações seguintes vão direto para o gateway. Acompanhe os logs até o
gateway subir.

A interface web vem pronta no template (`webapp-dist.tar.gz`), na mesma
versão do Hermes. Compilá-la dentro do app exigiria mais memória do que o
plano deste template oferece, por isso a versão é fixa: **não rode
`hermes update`** dentro do app, porque ele atualizaria o Hermes e deixaria a
interface na versão antiga. Novas versões chegam como novas versões do
template.

## 3. Entrar e escolher o modelo

1. Abra a URL pública do app e entre com o usuário e a senha definidos acima
2. Na primeira vez, o workspace abre uma tela de configuração pedindo um
   provedor de modelo: entre com o **Nous Portal**, escolha outro provedor ou
   use **I have an API key** e cole a chave
3. Para trocar depois, use **Settings → Providers** (conta ou chave de API) e
   **Settings → Model** (provedor e modelo padrão, com **Apply**)
4. Converse com o agente pelo próprio workspace para testar

## 4. Conectar seus canais

Canais de mensagem (Telegram, Discord, Slack, WhatsApp…) não são configurados
automaticamente — cada um exige um passo seu (token de bot, QR Code, etc.).
Use a seção **Messaging** do workspace e siga o guia de cada plataforma.

Como só a porta 80 chega ao app, use canais em que o Hermes conecta de dentro
para fora (Telegram, Discord, Slack em Socket Mode, WhatsApp pela bridge
Baileys, Matrix). Veja as limitações na [introdução](01-intro.md).

## 5. Comandos no terminal do app

O terminal do painel reconhece `hermes` e `claude` (o Claude Code CLI, instalado
na primeira inicialização: cerca de 410 MB a mais no disco). Ele roda cada
comando isolado, sem terminal interativo (TTY) nem entrada de teclado, então:

- use `claude -p "sua pergunta"`: o `claude` interativo e o
  `claude setup-token` não funcionam ali;
- para usar sua conta Claude, gere um token no seu computador com
  `claude setup-token`, coloque-o na variável `CLAUDE_CODE_OAUTH_TOKEN` do app e
  reinicie. Uma chave de API também funciona, sem prompt:
  `hermes auth add anthropic --type api-key --api-key sk-ant-...`.

## Referências

- [Documentação oficial do Hermes Agent](https://hermes-agent.nousresearch.com/docs/)
- [Repositório original](https://github.com/NousResearch/hermes-agent)
