# Issue — Stock Previsto no fecho do ndos=65 feito no PHC

| Campo | Valor |
| --- | --- |
| **Estado** | **A VER** (adiado de propósito) |
| **Data** | 2026-11-27 |
| **Área** | Stock Previsto / Alocado / fecho expedição |
| **Prioridade** | Média (só afecta fechos **fora** do Portal) |

## Problema

O consumo de **Stock Previsto** e a libertação de **Alocado** no fim do ciclo estão implementados na SP Portal:

- `sp_HCA_fechar_expedicao_dossier` (`110`) — `QuantidadePrevista -= u_qtdaut` (Ref+Cor) e `BI2.u_prevId = ''`
- `sp_HCA_reabrir_expedicao_dossier` — operação inversa

Se o dossier `ndos=65` for fechado (ou reaberto) **directamente no PHC** (Desktop, Syslog, outro processo) **sem** passar por estas SPs, o Stock Previsto **não** é actualizado: o Previsto não baixa e o `u_prevId` pode ficar ligado.

## Comportamento actual (aceite para já)

| Caminho | Previsto / Alocado |
| --- | --- |
| UI/API Portal → Fechar expedição | Consome Previsto + limpa `u_prevId` |
| UI/API Portal → Reabrir | Repõe |
| Fecho/reabrir `65` só no PHC | **Sem efeito** no livro contínuo |

## Direcção futura (quando retomar)

Extrair lógica para SPs partilhadas (`sp_HCA_prev_consumir_fecho_65` / `repor`) e disparar também via **trigger em `BO`** (ou IDU Framework) quando `ndos=65` e `fechada` muda `0↔1`.

Ver discussão em chat 2026-11-27; scripts `107`–`111`.

## Referências

- [`sql/110_alter_prev_consumir_no_fecho_65.sql`](../sql/110_alter_prev_consumir_no_fecho_65.sql)
- [`business-flows.md`](./business-flows.md) — Quantidade Autorizada / fecho 65
- [`PROJECT-STATE.md`](./PROJECT-STATE.md) — Trabalho pendente
