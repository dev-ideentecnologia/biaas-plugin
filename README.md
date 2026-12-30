# BIaaS Agentes — plugin do Claude Desktop

Liga o Claude Desktop de um escritório contábil à fila de pedidos do painel BIaaS (tela Agentes). O analista abre o pedido no painel; o Claude do escritório busca, atende e responde.

Este repositório é um marketplace com um plugin, `biaas-agentes`.

## O que o plugin traz

| Parte | Para que serve |
|---|---|
| Servidor `biaas` (`.mcp.json`) | Ligação com o painel: ver a fila, pegar o próximo pedido, registrar andamento, responder, pedir autorização, anexar arquivo |
| Skill `biaas-instalar` | Configuração do computador: testa a ligação, libera as ferramentas e cria a tarefa agendada |
| Skill `biaas-atender` | O ciclo de atendimento que a tarefa agendada executa |
| Skill `biaas-mapear-tela` | Levantamento de um caminho de telas para a equipe construir um robô, com a ferramenta de captura |

As instruções de cada tipo de pedido não ficam no plugin. Elas são mantidas no painel (Agentes > Instruções) e chegam junto com o pedido. Mudar o comportamento de um agente não exige atualizar o plugin no cliente.

## Implantação num escritório

1. No painel, o módulo Agentes precisa estar ligado para o assinante (Assinantes > módulos).
2. Um administrador do escritório cria a instalação em Agentes > Instalações > Nova instalação e copia o token e o endereço. O token aparece uma vez só.
3. No Claude Desktop do escritório, aba Code, adicione este marketplace e instale o plugin `biaas-agentes`. Na instalação ele pede o token e o endereço.
4. Numa conversa, peça: "configure o BIaaS Agentes neste computador". A skill `biaas-instalar` conduz o resto.
5. Confira no painel se a instalação aparece como Ativa.

## Requisitos do computador

- Windows 10 (build 19041 ou mais novo) ou Windows 11, 64 bits.
- Claude Desktop 1.1.5368 ou mais novo, aberto, com o computador ligado e sem suspender.
- Os sistemas do escritório instalados e com acesso (por exemplo o Domínio).

## Limites conhecidos

- O token é pedido pelo plugin na instalação (`userConfig`). A aba Cowork não pede esses valores e ignora o servidor; use a aba Code.
- Tarefa agendada não opera tela. Pedido que precisa de tela é atendido numa conversa aberta, com uma pessoa acompanhando.
- O tempo de resposta é o intervalo da tarefa agendada. Cada conferência com a fila vazia consome o plano do Claude do escritório.
- O endereço padrão do servidor aponta direto para o projeto na nuvem. Trocar por um endereço próprio do BIaaS antes de distribuir em escala.

## Ainda não verificado

O plugin não foi instalado num Claude Desktop real nem validado com `claude plugin validate`: a máquina de desenvolvimento não tem a CLI. O servidor foi testado por HTTP (token, fila, reserva, resposta, autorização e envio de anexo).
