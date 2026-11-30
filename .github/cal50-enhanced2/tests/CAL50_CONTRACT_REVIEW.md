# Caliber 50 — regressões de controlos para Enhanced 2.1 / LLAPI 1.2

Este conjunto verifica o contrato específico de Caliber 50, contra os módulos reais da fonte efetiva. Não altera essa fonte. O runner regista os hashes dos inputs antes e depois e falha se houver alteração durante a execução.

## Decisões preservadas

- As quatro ações do jogo são **Shoot, Grenade, Turn Right e Turn Left**, nos bits `joy[4]`, `[5]`, `[6]` e `[7]`. A MRA mantém Y/B/R/L. O BTN4 **bruto LLAPI**, `buttons[3]`, é um auxiliar separado que repete exclusivamente Shoot; não é o B4/Turn Left do jogo.
- O novo programador SNAC usa **Shoot/Grenade opt-in, individualmente, após três toques completos em Start**. Ambos continuam manuais por defeito. Grenade continua a gerar Grenade, nunca Shoot. As rotações ficam sempre fora da máscara. Esta extensão segue o pedido de 24/11 às 20:13:59 para SNAC Start×3 e o precedente por botão de Pocket Gal/1944; foi aprovada explicitamente pelo root nesta continuação.
- Em MD3/PCE/NES, Start físico com esquerda/direita continua a produzir rotação. Um Start isolado só é emitido na libertação. A reserva do programador não pode impedir a rotação física nem produzir um Start residual.
- Up não é rotação. Se Up já estava presente, ou chega juntamente com Start, o gesto bloqueia programação mas conserva o Start legítimo na libertação. Se Shoot reservou Start primeiro e Up só aparece depois, esse Start já consumido não reaparece.
- Nos comandos não compactos, Start físico mantém-se disponível nos chords, exceto os atalhos Coin/OSD já existentes. Down+Start+Shoot conserva o OSD. DB15 Start+C conserva o seu OSD.
- Uma ação já programada fica manual durante Start+direção/rotação e retoma a cadência depois de largar Start.

## Testes e âmbito

| Bench | Verificações por execução | Cobertura |
|---|---:|---|
| `cal50_rotary_contract_tb.sv` | 89 | Módulo compacto real: ambas as ordens, ambos os sentidos, Shoot/Grenade mantidos, Start isolado na libertação, Coin/OSD/reset/mudança de modo, passthrough não compacto. |
| `cal50_llapi_map_contract_tb.sv` | 16 | Mapper real: SNES/generic/Saturn mistos por porta, Shoot/Grenade, L/R, Start/Coin independentes, BTN4 bruto separado de B4 do jogo, OSD, libertação e alocação USB. |
| `cal50_serial_contract_tb.sv` | 1889 | Integração serial/rotary/turbo: Shoot e Grenade SNAC opt-in, desligar pelo mesmo gesto, P1/P2 independentes, exclusão de rotação dedicada nos modos Saturn/MD6/DB15/SNES, MD3/PCE/NES compactos, Up com as duas semânticas, Start físico, retoma de cadência, OSD, Coin, reset e mudança real de protocolo; auxiliar LLAPI só Shoot. |

São três benches e 1994 verificações por configuração. As duas configurações geradas — normal e LIGHTGUN+CRT480I — repetem o mesmo contrato com as suas macros reais; não são 3988 funcionalidades diferentes.

**Limite deliberado da integração:** os samples SNAC são introduzidos após o CDC dos leitores; botões/tipos/validade LLAPI são introduzidos após o decoder de protocolo. Não são testes de pinos ou do transporte. Os readers antigos e os testes comuns do driver são executados separadamente pelo pipeline. Os dois clocks do bench partilham um clock artificial e os frames são sintéticos: estes resultados não demonstram CDC físico, frequências reais, Quartus, timing ou hardware. O bench não inclui `jtframe_mister_status`; a cobertura CRT/Sinden desse módulo pertence ao teste específico do pipeline.

## Execução

```sh
python3 run_cal50_regressions.py EFFECTIVE_ROOT \
  --quartus-definitions GENERATED/jtcal50.qsf --output RESULTS
```

Com `--quartus-definitions`, **só** as macros efetivas desse QSF são passadas ao Icarus; não são acrescentadas macros fictícias do runner. O parser segue o precedente estrito de Pocket Gal e exige quatro ações e as flags Cal50/Enhanced. Sem esse argumento, o runner usa as definições mínimas para a captura histórica; a seleção parcial `--cases rotary mapping` foi usada apenas na baseline 2.0. O CI deve executar os três casos por defeito, incluindo com o QSF real produzido depois do Quartus.

Icarus e vvp podem estar no PATH ou ser indicados por `--iverilog` e `--vvp`. Cada execução conserva logs, comandos, macros, hashes e `summary.json`.

## Negativos dirigidos

Em cópias locais isoladas, mantendo o effective original intacto:

1. Remover `right_sys` do bloqueio do gesto faz o bench rejeitar o Start capturado indevidamente no chord de rotação direita. Isto cobre o botão de rotação que não está em `pad[6:0]`.
2. Remover `turbo_consume` do inhibit do módulo rotary faz o bench rejeitar o Start residual na libertação de um toque de programação compacto.

Os dois mutants foram rejeitados por asserções funcionais, sem erro de compilação. Os resultados positivos usam a fonte íntegra, nunca estas cópias negativas.

## Proveniência

O patch Cal50 2.0 original é o da fonte `959f81c60e3d60f43186ee94fb95d12c5f956306`, SHA-256 `da452c90eb9ca52390eab3b906433ab004d11f964d0f3c9f700f9bfcd9d3d354`. Os dois módulos extraídos para a captura baseline constam de `baseline20-provenance.json` e passaram os 89/16 checks. O handoff final liga a fonte candidata, ambos os QSFs, os quatro ficheiros de execução e as provas positivas/negativas pelos hashes; nenhuma prova é apresentada como teste físico.
