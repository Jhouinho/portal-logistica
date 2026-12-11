# Cópia Separação (ndos=65) → Pedido (ndos=10)

| | |
| --- | --- |
| Actualizado | 2026-12-11 |
| Ambiente | UAT `LillianaSerodioPhc` |

## Regra de negócio

Ao passar para Pedido, **o ciclo termina no portal**: a Separação/expedição (`ndos=65`) é fechada e passa a **Concluídas**.

Dois caminhos equivalentes:

| Caminho | Efeito |
| --- | --- |
| Portal — botão **Criar pedido** em Em Expedição | Cria Pedido 10 + fecha origem 65 |
| PHC — Cópia de Dossier 65→10 | Preferir opção «fechar origem»; o portal **reconcilia** 65 abertos já ligados a um Pedido 10 (`BI.obistamp`) e fecha-os |

Facturar vs deixar em aberto continua a editar-se no **Pedido** no PHC.

## Contrato SP Portal

`sp_HCA_copiar_expedicao_para_pedido` (`120`):

1. Cria `BO`/`BI` `ndos=10` (cópia integral das linhas do 65).
2. `BI.obistamp` = bistamp da linha 65.
3. Chama `sp_HCA_fechar_expedicao_dossier` na origem (Concluídas + consumo Stock Previsto se `110` activo).
4. Idempotente: se Pedido já existe, devolve-o e **garante** fecho da origem.

`sp_HCA_reconciliar_expedicao_apos_pedido` (`121`):

- Corre no ciclo realtime do portal; fecha 65 abertos com Pedido 10 já ligado.

## Config PHC

Na Cópia de Dossier Desktop, activar fecho da origem quando o destino for Pedido (`ndos=10`), para o caso em que a cópia não grave `obistamp` (amostras históricas de Pedidos sem `obistamp`).
