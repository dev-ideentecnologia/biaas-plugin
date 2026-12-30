---
name: biaas-instalar
description: Configura o BIaaS Agentes neste computador depois que o plugin foi instalado - testa a ligação com o painel, libera as ferramentas e cria a tarefa agendada que atende a fila. Use quando pedirem "instalar o BIaaS", "configurar o BIaaS Agentes", "ligar o Claude ao BIaaS" ou quando a ligação com o painel parar de funcionar.
---

# Instalar o BIaaS Agentes neste computador

Esta instalação é feita uma vez, com uma pessoa do escritório (ou da implantação) acompanhando. O objetivo é sair daqui com três coisas prontas: a ligação com o painel funcionando, as ferramentas liberadas para rodarem sem pergunta, e uma tarefa agendada que confere a fila sozinha.

Faça um passo por vez e diga à pessoa o que aconteceu em cada um. Antes de alterar qualquer arquivo de configuração, mostre o que vai mudar e espere o "pode".

## 1. Testar a ligação

Chame a ferramenta `verificar` do servidor `biaas`, informando o nome deste computador em `computador`.

- Respondeu com o nome do escritório: ligação certa. Confirme o nome com a pessoa. Se for o escritório errado, pare: o token é de outro lugar.
- "Token inválido, revogado ou módulo desligado": o token digitado na instalação do plugin está errado, foi revogado, ou o módulo Agentes não está ligado para este escritório. Peça à pessoa um token novo no painel (Agentes > Instalações > Nova instalação) e que o informe na configuração do plugin. Você não pede o token na conversa nem o grava em arquivo.
- A ferramenta `verificar` não existe: o plugin não carregou o servidor. Confira se o plugin `biaas-agentes` está habilitado e se os dois campos da configuração dele (token e endereço) estão preenchidos.

## 2. Liberar as ferramentas

Numa tarefa agendada não há ninguém para clicar em "permitir". Se uma ferramenta pedir aprovação, a execução fica parada até alguém aparecer. Por isso as ferramentas do servidor `biaas` precisam estar liberadas nas configurações do usuário.

Abra `~/.claude/settings.json` (no Windows, `C:\Users\<usuário>\.claude\settings.json`). Em `permissions.allow`, acrescente a regra abaixo, sem tirar o que já existe. Se o arquivo não existir, crie com este conteúdo.

```json
{
  "permissions": {
    "allow": ["mcp__plugin_biaas-agentes_biaas"]
  }
}
```

Essa regra libera só as ferramentas do servidor `biaas` deste plugin (ver fila, pegar pedido, responder, anexar). Ela não libera terminal, arquivos nem tela.

Não acrescente outras liberações por conta própria. Se um tipo de pedido precisar de mais alguma ferramenta, quem decide é o administrador do escritório, sabendo o que está liberando.

## 3. Criar a tarefa agendada

Crie uma tarefa agendada local chamada `biaas-fila`, com estas características:

- **Instruções:** `Use a skill biaas-atender para atender a fila de pedidos do BIaaS.`
- **Frequência:** pergunte à pessoa. O padrão é a cada 5 minutos, de segunda a sexta, das 8h às 18h (`*/5 8-17 * * 1-5`). Intervalo menor responde mais rápido e gasta mais do plano; em escritório com poucos pedidos por dia, 10 ou 15 minutos basta.
- **Onde roda:** só neste computador ("Only on this computer"). Tarefa na nuvem não enxerga os sistemas daqui.
- **Pasta de trabalho:** uma pasta própria, por exemplo `C:\BIaaS\agente`. Crie se não existir.

Só existe **uma** tarefa. Os diferentes agentes do BIaaS não são tarefas separadas: as instruções de cada tipo de pedido chegam junto com o pedido. Se já houver uma `biaas-fila`, ajuste a existente em vez de criar outra.

## 4. Primeira execução acompanhada

Peça à pessoa para abrir a tarefa e clicar em "Run now", com você, e para escolher "always allow" em qualquer pergunta de permissão que aparecer. É essa execução que revela o que ainda travaria uma rodada sem ninguém olhando.

Depois peça para ela conferir no painel, em Agentes > Instalações, se esta instalação aparece como "Ativa".

## 5. O que dizer para quem fica com o computador

- O Claude Desktop precisa ficar aberto, e o computador ligado e sem suspender. Fechou o app ou o computador dormiu, a fila para; os pedidos esperam e nada se perde.
- No painel, a instalação fica "Sem sinal" depois de 30 minutos sem conferir a fila em horário de trabalho.
- Para desligar: desative a tarefa `biaas-fila`. Para cortar o acesso de vez: revogue a instalação no painel.
- Pedido que precisa da tela (por exemplo, mapear um caminho no sistema) só anda numa conversa aberta, com alguém acompanhando.
