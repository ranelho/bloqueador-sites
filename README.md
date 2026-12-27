# Bloqueador de sites

Bloqueia WhatsApp Web e redes sociais no Chrome e no Edge, por uma lista central que você controla.
O aplicativo do WhatsApp instalado no Windows continua liberado.

## Como funciona

Um agente em PowerShell roda como SYSTEM em cada PC. A cada 5 minutos ele baixa a `lista.json` e grava
as regras nas políticas oficiais do Chrome e do Edge. A cada 5 segundos ele fecha os programas proibidos.
Sem internet, ou com a lista quebrada, vale a última lista boa.

## 1. Lista central

Os PCs leem a `lista.json` da branch `main` deste repositório:

`https://raw.githubusercontent.com/ranelho/bloqueador-sites/main/lista.json`

O repositório precisa continuar público, então não coloque aqui nada sigiloso, como nome do cliente ou senhas.
Proteja a conta do GitHub com verificação em duas etapas: quem altera a lista altera todos os PCs.

## 2. Instalar em cada PC

1. Deixe o funcionário em uma conta **Padrão** do Windows, com a senha de administrador só com você e o dono.
   Sem isso ele consegue desfazer o bloqueio.
2. Copie a pasta para o PC e abra `INSTALAR.cmd`. Crie a senha do bloqueador
   (mínimo 8 caracteres). Ela não aparece na tela enquanto você digita. Use uma senha diferente da do Windows.
3. No final, responda **S** para fechar o Chrome e o Edge, ou reinicie o PC. Página já aberta só é bloqueada depois disso.
4. Abra `chrome://policy` e `edge://policy`. `URLBlocklist` e `ProxySettings` devem aparecer sem erro.

Para atualizar o agente, rode `INSTALAR.cmd` de novo.
Para remover tudo, rode `DESINSTALAR.cmd`. Os dois pedem a senha do bloqueador.

A senha é uma segunda barreira. Quem tem a senha de administrador do Windows ainda consegue remover à mão,
então a conta Padrão do passo 1 continua obrigatória.

## 3. Mudar as regras

Edite a `lista.json` no GitHub. Os PCs costumam pegar a mudança em até 10 minutos.

| Campo | O que faz | Exemplo |
|---|---|---|
| `sites` | Bloqueia o site e os subdomínios | `"instagram.com"` |
| `palavras` | Bloqueia endereços cujo domínio contém a palavra (mínimo 3 letras, sem acento) | `"tiktok"` |
| `liberados` | Exceção, vale mais que as duas acima | `"business.facebook.com"` |
| `programas` | Fecha o programa pelo nome, sem `.exe` | `"telegram"` |

Cuidado com palavra curta: `"bet"` também bloqueia `alphabet.com`.

Firefox, Opera, Brave e Vivaldi estão em `programas` porque não recebem as regras.
**Se algum PC usa um deles no trabalho, mude para Chrome ou Edge antes de instalar**, pois ele será fechado.

## Teste do piloto (faça em um PC antes dos outros)

- [ ] `web.whatsapp.com`, `instagram.com` e `web.telegram.org` bloqueados no Chrome e no Edge, também na janela anônima
- [ ] WhatsApp instalado abre, envia e recebe mensagem, foto e áudio
- [ ] Sistemas do dia a dia funcionam: banco, nota fiscal, e-mail, certificado digital
- [ ] Site novo na `lista.json` é bloqueado em até 10 minutos
- [ ] Telegram instalado fecha sozinho
- [ ] Depois de reiniciar o PC, o bloqueio continua
- [ ] `DESINSTALAR.cmd` recusa senha errada, não altera nada, e remove com a senha certa
- [ ] Na conta do funcionário, não dá para remover o bloqueio

## O que ele não faz

- Não bloqueia o celular do funcionário.
- Não impede que alguém conecte um número pessoal no aplicativo do WhatsApp.
- Não lê o conteúdo das páginas nem o que foi pesquisado: `palavras` olha só o domínio.
- Um programa proibido renomeado não é reconhecido.
- Se a empresa usa proxy próprio, `palavras` o substitui no navegador. Nesse caso deixe `"palavras": []`.
- Não registra a navegação. O `agente.log` guarda só mudanças de regra, erros e programas fechados.

Registro: `C:\Program Files\BloqueadorSites\agente.log`

Algo não bloqueou? Rode `DIAGNOSTICO.cmd`: ele só lê, e salva o resultado em `diagnostico.txt`.
