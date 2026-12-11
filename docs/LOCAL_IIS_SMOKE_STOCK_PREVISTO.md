# Notas — deploy local IIS + gate para servidor cliente

| | |
| --- | --- |
| Data | 2026-12-11 |
| Código | `main` (Stock Previsto contínuo + autorizar lote) |
| Site | `PortalLocal` → `C:\inetpub\portal-local\api` |
| URLs | `https://localhost:8088` · `http://localhost:8090` · TV `/tv` |
| BD | `LillianaSerodioPhc` (`HCA-SQL` / `192.168.0.3`) |

## Portal Mobile cliente (fase consulta)

Em `appsettings.Production.json` (inetpub):

```json
"Portal": { "Cliente": { "CriacaoPedidosEnabled": false } }
```

Com `false`: `/cliente` só consulta artigos; staff `/pedidos-mobile` mantém-se. Ver [`portal-mobile-estados.md`](./portal-mobile-estados.md).

## Subfamília origem (Stock Previsto)

- Campo PHC: `STOBS.u_sfOrigem` (script `119` / Framework). Listagem: `tools/export-listagem-artigos-sf-origem.sql`.
- UI Admin → Stock Previsto: filtro select **Subfamília** (Todas + distinct nas linhas, ex. Holanda/Equador).
- Smoke local: SQL `119` aplicado; amostras Holanda/Equador/vazio em refs da previsão aberta; SPA `index-DmVce-5X.js` publicada.

## Feito neste PC

1. Backup + restore de `appsettings.Production.json` (não vai para o Git nem para o cliente).
2. `npm run build` + `dotnet publish` Release para inetpub + SPA em `wwwroot`.
3. `web.config`: `ASPNETCORE_ENVIRONMENT=Production`, remove WebDAV.
4. Health **PASS**; login SPA **PASS**; TV **PASS**.
5. Delta SQL `106`–`117`: objectos **já presentes** na BD UAT (validado via `sys.parameters` / `COL_LENGTH`). `portal_app` **não** é `db_ddladmin` — deploy DDL no cliente exige login DBA/`db_owner`.

## Bloqueio para o servidor do cliente

Completar **manualmente** em `http://localhost:8090` (ou `:8088` HTTPS) o smoke S1–S5 de [`PROJECT-STATE.md`](./PROJECT-STATE.md):

1. Login Admin/operador  
2. Stock Previsto: filtros + Actualizar (simular) → Guardar  
3. Em Aberto: multi-select → autorizar lote  
4. Fechar expedição **no Portal** e confirmar Previsto / `u_prevId`

**Não** copiar `appsettings.Production.json` local para o cliente.

## Quando S1–S5 UI = PASS

1. `.\tools\publish-release.ps1 -Zip` (pacote sem segredos).  
2. No servidor cliente: Hosting Bundle 8 + URL Rewrite se faltarem.  
3. SQL delta `106`–`117` **com conta DBA** (ordem numérica) ou pack `DEPLOY_CLIENTE_BI2_BO3.sql` se BD nova.  
4. Seguir [`PASSO_A_PASSO_PRODUCAO.md`](./PASSO_A_PASSO_PRODUCAO.md) — connection string / Identity só no servidor.  
5. Repetir smoke S1–S5 no URL de produção.
