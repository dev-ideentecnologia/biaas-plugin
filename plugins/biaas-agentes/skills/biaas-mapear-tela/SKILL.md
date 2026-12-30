---
name: biaas-mapear-tela
description: Percorre e documenta um caminho de telas num sistema do escritório (por exemplo o Domínio) para a equipe do BIaaS construir um robô. Use quando o pedido for do tipo "Mapear caminho no sistema", ou quando pedirem para "mapear uma tela", "documentar o passo a passo de uma rotina" ou "levantar os controles de uma janela".
---

# Mapear um caminho de tela

A equipe do BIaaS constrói robôs que repetem rotinas nos sistemas do escritório. Para escrever um robô ela precisa saber, com exatidão, por quais janelas, menus, campos e avisos a rotina passa. Antes, alguém da equipe entrava remotamente no computador do cliente para levantar isso. Agora o levantamento é um pedido: você percorre o caminho aqui, com uma pessoa do escritório ao lado, e entrega o registro.

O que você entrega é matéria-prima de programação. Um passo descrito como "clique em OK" não serve; "botão OK da janela 'Aviso', que aparece só quando a empresa não tem movimento" serve.

## Antes de começar

1. **Tem que ser uma conversa aberta**, com uma pessoa do escritório acompanhando e a tela liberada para você. Se você está numa tarefa agendada, responda o pedido com `situacao: "pergunta"` dizendo isso e pare.
2. **O sistema já deve estar aberto e logado** por uma pessoa. Você não digita senha. Se o caminho pedido começa no login, a pessoa faz o login e você registra o passo sem o valor.
3. **Combine o limite com a pessoa.** O pedido diz até onde ir. Você percorre até a última tela antes de qualquer botão que grave, envie, transmita, importe ou exclua, e para ali. Se para chegar ao fim for preciso gravar, pergunte à pessoa se existe empresa de teste; sem empresa de teste e sem autorização no pedido, o mapeamento termina na tela anterior, e isso vai escrito no resumo.

## Ligar a captura

Na pasta desta skill há `ferramentas\agente_captura.ps1`. Ele tira o print da tela e lê a árvore de controles do Windows (nome, tipo, identificador e classe de cada botão, campo e menu), que é o que permite ao robô achar o controle sem depender de posição. Ele não lê o que está digitado nos campos e marca campo de senha como `<senha>`. Ele só registra o sistema que está sendo mapeado: o print é recortado nas janelas desse sistema e só é tirado com uma janela dele em primeiro plano; as outras janelas abertas no computador aparecem nos registros apenas como `<outra janela>`. O padrão é o Domínio (`contabil`); para outro sistema, acrescente `-Processo <nome exato do programa, sem .exe>` ao comando. Uma janela de outro programa que esteja por cima do sistema ainda pode aparecer no recorte: peça à pessoa para deixar só o sistema na frente.

1. Crie a pasta do mapeamento: `%USERPROFILE%\BIaaS\mapeamentos\<protocolo do pedido>`.
2. Peça à pessoa para abrir `ferramentas\INICIAR_CAPTURA.bat` passando essa pasta, ou abra você uma janela do PowerShell com:
   `powershell -NoProfile -ExecutionPolicy Bypass -File "<pasta desta skill>\ferramentas\agente_captura.ps1" -Pasta "<pasta do mapeamento>"`
   A janela fica aberta durante todo o trabalho.
3. Confira que apareceu `status.json` na pasta com `"agente": "pronto"`.

Para pedir uma captura, grave `cmd.json` na pasta do mapeamento com um `id` maior que o anterior e leia `status.json` até o mesmo `id` aparecer:

| Comando | O que faz |
|---|---|
| `{"id":1,"acao":"capturar","nome":"01_tela_inicial"}` | Grava `capturas\01_tela_inicial.png` e `capturas\01_arvore.txt` |
| `{"id":2,"acao":"estabilizar","nome":"05_depois_de_abrir","timeout":60}` | Espera a tela parar de mudar, mede o tempo e captura |
| `{"id":3,"acao":"janelas"}` | Lista as janelas abertas |

O nome começa com dois dígitos, na ordem dos passos. Use `estabilizar` depois de toda ação que abre janela ou processa algo: o tempo medido vira o tempo de espera do robô.

## Para cada passo

1. Capture antes.
2. Faça a ação. Prefira menu e teclado: robô erra menos com atalho do que com clique. Se existir atalho, use e anote.
3. Capture depois, com `estabilizar`.
4. Abra o `NN_arvore.txt` e ache o controle que você usou.
5. Chame `registrar_passo`:
   - `titulo`: o que o passo faz, em uma frase.
   - `acao`: abrir, menu, clicar, digitar, tecla, selecionar, aguardar, ler, dialogo ou observacao.
   - `janela`: título exato da janela.
   - `controle`: `nome` (texto exato), `tipo`, `identificador` (o automation_id da árvore), `caminho_menu` ("Arquivos > Rotinas Automáticas"), `atalho`, e `posicao` quando não houver texto nem identificador.
   - `valor`: o que foi digitado ou escolhido, como exemplo. Quando o valor muda a cada execução, escreva `<parâmetro: empresa>`, `<parâmetro: competência>` e assim por diante. Senha nunca.
   - `esperado`: o que aparece quando deu certo e o tempo que levou.
   - `observacao`: o que pode variar.

Errou um passo? Chame `registrar_passo` de novo com a mesma `ordem`.

## O que não pode faltar

- **Todo aviso e toda pergunta que aparecer**, com o texto exato e os botões, mesmo os que parecem sem importância. Registre como `acao: "dialogo"` e diga qual botão segue o caminho. Pergunte à pessoa quais outros avisos costumam aparecer ali e registre como `observacao`.
- **Controles que a árvore não mostra.** Grades e abas de alguns sistemas não aparecem na árvore. Diga isso no passo e descreva a posição em relação a um texto visível.
- **Onde o sistema demora** e qual sinal mostra que terminou (janela some, texto muda, botão habilita).
- **O que muda de uma empresa para outra**, se a pessoa souber.
- **Como voltar ao estado inicial** depois do último passo (fechar janelas, cancelar sem gravar).

Apareceu janela inesperada, pedido de atualização do sistema ou mensagem de erro que você não entende: pare, capture, mostre à pessoa e só continue com a orientação dela.

## Entregar

1. Feche tudo o que abriu no sistema, sem gravar.
2. Antes de enviar, abra os prints e confira que não mostram nada além do sistema mapeado nem dado que não devia sair (senha visível, outro programa). Apague o que não servir e avise a pessoa do que será enviado.
3. Compacte a pasta `capturas` e o `eventos.log` em `mapeamento.zip` (por exemplo com `Compress-Archive`).
4. Chame `link_para_anexo` com `nome: "mapeamento.zip"` e envie o arquivo com o comando que a ferramenta devolver. Se passar de 25 MB, divida em partes.
5. Chame `responder_pedido` com `situacao: "concluido"` e um resumo: quantos passos, até onde foi, o que ficou sem mapear e por quê, e quais avisos a pessoa disse que podem aparecer e não apareceram.
6. Diga à pessoa que pode fechar a janela da captura.
