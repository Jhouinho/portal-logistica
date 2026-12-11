/* ============================================================
   DEPLOY CLIENTE -- COMPLETO (historico - inclui legado BI/BO)
   Gerado por tools/gen_sql_cliente_md.py
   Pre-requisito: campos U_* em BI2/BO3/BO2/US/STOBS.
   1) Correr 000_criar_login_portal_app.sql (ajustar BD/password)
   2) Correr este ficheiro
   NAO inclui 090 seed de testes.
   AVISO: pack historico inclui scripts pre-041 (BI/BO).
   Em cliente com campos em BI2/BO3 usar DEPLOY_CLIENTE_BI2_BO3.sql
   ============================================================ */
SET NOCOUNT ON;
GO


/* ========== 01 / 000_criar_login_portal_app.sql ========== */
-- =============================================================================
-- Criar login/user SQL da aplicação (correr ANTES dos grants).
-- Ajustar: nome da BD, password, e o nome do user se não for portal_app.
-- =============================================================================

USE [master];
GO

IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = N'portal_app')
BEGIN
    CREATE LOGIN [portal_app] WITH PASSWORD = N'TROCAR_PASSWORD_FORTE', CHECK_POLICY = ON;
END
GO

-- >>> SUBSTITUIR pelo nome real da BD PHC do cliente <<<
USE [NOME_BD_PHC];
GO

IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
BEGIN
    CREATE USER [portal_app] FOR LOGIN [portal_app];
END
GO

PRINT N'OK: login/user portal_app (confirma password e nome da BD).';
GO
GO


/* ========== 02 / 000_verificar_campos_bi2_bo3.sql ========== */
-- =============================================================================
-- Verificar se os campos de utilizador existem nas tabelas correctas (BI2/BO3).
-- Esperado: COL_LENGTH NOT NULL para todos.
-- =============================================================================

SELECT
    N'BI2.u_qtdaut'   AS campo, COL_LENGTH(N'dbo.bi2', N'u_qtdaut')   AS bytes
UNION ALL SELECT N'BI2.u_qtdautur', COL_LENGTH(N'dbo.bi2', N'u_qtdautur')
UNION ALL SELECT N'BI2.u_qtdautdt', COL_LENGTH(N'dbo.bi2', N'u_qtdautdt')
UNION ALL SELECT N'BI2.u_qttorig',  COL_LENGTH(N'dbo.bi2', N'u_qttorig')
UNION ALL SELECT N'BI2.u_prcorig',  COL_LENGTH(N'dbo.bi2', N'u_prcorig')
UNION ALL SELECT N'BI2.u_prevId',   COL_LENGTH(N'dbo.bi2', N'u_prevId')
UNION ALL SELECT N'BI.u_cor',       COL_LENGTH(N'dbo.bi',  N'u_cor')
UNION ALL SELECT N'BO3.u_pickrdy',  COL_LENGTH(N'dbo.bo3', N'u_pickrdy')
UNION ALL SELECT N'BO3.u_pickrdr',  COL_LENGTH(N'dbo.bo3', N'u_pickrdr')
UNION ALL SELECT N'BO3.u_pickrdt',  COL_LENGTH(N'dbo.bo3', N'u_pickrdt')
UNION ALL SELECT N'BO3.u_pickstat', COL_LENGTH(N'dbo.bo3', N'u_pickstat')
UNION ALL SELECT N'BO3.u_pickcobs', COL_LENGTH(N'dbo.bo3', N'u_pickcobs')
UNION ALL SELECT N'BO3.u_urgente',  COL_LENGTH(N'dbo.bo3', N'u_urgente')
UNION ALL SELECT N'BO3.u_chkin',    COL_LENGTH(N'dbo.bo3', N'u_chkin')
UNION ALL SELECT N'BO3.u_chkinur',  COL_LENGTH(N'dbo.bo3', N'u_chkinur')
UNION ALL SELECT N'BO3.u_chkindt',  COL_LENGTH(N'dbo.bo3', N'u_chkindt')
UNION ALL SELECT N'BO3.u_modExp',   COL_LENGTH(N'dbo.bo3', N'u_modExp')
UNION ALL SELECT N'BO2.u_mEntrega', COL_LENGTH(N'dbo.bo2', N'u_mEntrega')
UNION ALL SELECT N'US.u_usaPort',   COL_LENGTH(N'dbo.us',  N'u_usaPort')
UNION ALL SELECT N'STOBS.u_dispPort', COL_LENGTH(N'dbo.stobs', N'u_dispPort')
UNION ALL SELECT N'STOBS.u_sfOrigem', COL_LENGTH(N'dbo.stobs', N'u_sfOrigem');
GO

-- Se algum bytes IS NULL → campo em falta ou na tabela errada (ex. criado em BI em vez de BI2).
GO


/* ========== 03 / 010_create_view_HCA_utilizadores.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 010_create_view_HCA_utilizadores.sql
-- Ambiente: UAT primeiro; repetir o mesmo script em Produção
-- =============================================================================
-- Objetivo:
--   Vista de leitura com dados mínimos de US para o portal.
--   Acesso: utilizadores activos com u_usaPort = 1.
-- =============================================================================

CREATE OR ALTER VIEW dbo.view_HCA_utilizadores
AS
SELECT
    us.usstamp AS userstamp,
    LTRIM(RTRIM(us.usercode)) AS login,
    LTRIM(RTRIM(us.username)) AS nome,
    LTRIM(RTRIM(us.iniciais)) AS usrinis,
    LTRIM(RTRIM(us.email)) AS email,
    us.u_portalph AS portal_hash
FROM dbo.us us WITH (NOLOCK)
WHERE ISNULL(us.inactivo, 0) = 0
  AND us.u_usaPort = 1;
GO
GO


/* ========== 04 / 012_create_view_HCA_encomendas_abertas.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 037_alter_view_HCA_encomendas_abertas_picking.sql
-- Ambiente: UAT / teste; Produção só no GO formal
-- Pré-requisitos: BO.u_pickrdy, BO.u_upickrdr, BO.u_upickrdt
-- =============================================================================

CREATE OR ALTER VIEW dbo.view_HCA_encomendas_abertas
AS
SELECT
    bo.bostamp,
    bo.obrano,
    bo.ndos,
    bo.nmdos,
    bo.dataobra,
    bo.ousrhora,
    bo.no AS cliente_no,
    bo.estab AS cliente_estab,
    LTRIM(RTRIM(bo.nome)) AS cliente_nome,

    COUNT(bi.bistamp) AS total_linhas,

    SUM(ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt)) AS quantidade_original_total,

    SUM(bi.qtt) AS quantidade_atual_total,

    SUM(bi.qtt2) AS quantidade_fornecida_total,

    SUM(ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) - bi.qtt2) AS quantidade_restante_total,

    SUM(bi.u_qtdaut) AS quantidade_autorizada_total,

    CAST(ISNULL(bo.u_pickrdy, 0) AS bit) AS pronta_picking,
    LTRIM(RTRIM(bo.u_upickrdr)) AS pronta_picking_por,
    CASE
        WHEN bo.u_upickrdt IS NULL OR YEAR(bo.u_upickrdt) < 1950 THEN CAST(NULL AS datetime)
        ELSE bo.u_upickrdt
    END AS pronta_picking_em

FROM dbo.bo bo WITH (NOLOCK)
INNER JOIN dbo.bi bi WITH (NOLOCK)
    ON bi.bostamp = bo.bostamp
WHERE bo.ndos = 1
  AND ISNULL(bo.fechada, 0) = 0
  AND (ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0
GROUP BY
    bo.bostamp,
    bo.obrano,
    bo.ndos,
    bo.nmdos,
    bo.dataobra,
    bo.ousrhora,
    bo.no,
    bo.estab,
    bo.nome,
    bo.u_pickrdy,
    bo.u_upickrdr,
    bo.u_upickrdt;
GO
GO


/* ========== 05 / 014_create_view_HCA_encomenda_linhas.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 014_create_view_HCA_encomenda_linhas.sql
-- Ambiente: UAT / teste primeiro; Produção só no fim da implementação (GO formal)
-- Pré-requisitos: campos BI u_qttorig, u_prcorig, u_qtdaut, u_qtdautur, u_qtdautdt
-- =============================================================================
-- Objetivo:
--   Uma linha por BI (detalhe da encomenda). Filtro API: WHERE bostamp = @boStamp.
--   Restante: ISNULL(NULLIF(BI.u_qttorig, 0), BI.qtt) - BI.qtt2
--   Stock disponível (RN-018): ST.stock
--   Representante / vendedor: fora de âmbito (sem filtro).
-- =============================================================================

CREATE OR ALTER VIEW dbo.view_HCA_encomenda_linhas
AS
SELECT
    bi.bostamp,
    bi.bistamp,
    bo.obrano,
    bo.ndos,
    bo.nmdos,
    bo.dataobra,
    bo.ousrhora,
    ISNULL(bo.fechada, 0) AS fecho,
    bo.no AS cliente_no,
    bo.estab AS cliente_estab,
    LTRIM(RTRIM(bo.nome)) AS cliente_nome,

    LTRIM(RTRIM(bi.ref)) AS ref,
    LTRIM(RTRIM(bi.design)) AS design,
    LTRIM(RTRIM(bi.cor)) AS cor,
    LTRIM(RTRIM(ISNULL(bi.unidade, ''))) AS unidade,

    bi.qtt AS quantidade_atual,
    bi.qtt2 AS quantidade_fornecida,
    bi.u_qttorig AS quantidade_original_campo,
    ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) AS quantidade_original_considerada,
    (ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) - bi.qtt2) AS quantidade_por_satisfazer,

    bi.edebito AS preco_unitario,
    bi.u_prcorig AS preco_original_campo,

    bi.u_qtdaut AS quantidade_autorizada,
    LTRIM(RTRIM(bi.u_qtdautur)) AS quantidade_autorizada_por,
    bi.u_qtdautdt AS quantidade_autorizada_em,

    ISNULL(st.stock, 0) AS stock_disponivel,

    LTRIM(RTRIM(bi.usrinis)) AS usrinis,
    bi.usrdata,
    bi.usrhora
FROM dbo.bi bi WITH (NOLOCK)
INNER JOIN dbo.bo bo WITH (NOLOCK)
    ON bo.bostamp = bi.bostamp
LEFT JOIN dbo.st st WITH (NOLOCK)
    ON LTRIM(RTRIM(st.ref)) = LTRIM(RTRIM(bi.ref))
WHERE bo.ndos = 1;
GO
GO


/* ========== 06 / 016_create_view_HCA_rastreio_artigos.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 016_create_view_HCA_rastreio_artigos.sql
-- Ambiente: UAT / teste primeiro; Produção só no fim da implementação (GO formal)
-- Pré-requisitos: campos BI u_qttorig, u_qtdaut*; vistas 012/014 validadas em UAT
-- =============================================================================
-- Objetivo:
--   Agregação da procura aberta por artigo (ref) + ST.stock (RN-018).
--   API: GET /artigos/procura-aberta
-- Filtros (iguais a encomendas abertas):
--   BO.ndos = 1, documento aberto, restante > 0
-- Nota: campo físico de fecho em UAT = BO.fechada (alias lógico: fecho)
-- =============================================================================

CREATE OR ALTER VIEW dbo.view_HCA_rastreio_artigos
AS
SELECT
    agg.ref,
    agg.design,
    agg.total_linhas,
    agg.total_encomendas,
    agg.quantidade_encomendada_total,
    agg.quantidade_fornecida_total,
    agg.quantidade_por_satisfazer_total,
    agg.quantidade_autorizada_total,
    ISNULL(st.stock, 0) AS stock_disponivel,
    CASE WHEN ISNULL(st.stock, 0) <= 0 THEN 1 ELSE 0 END AS em_rutura
FROM (
    SELECT
        LTRIM(RTRIM(bi.ref)) AS ref,
        MAX(LTRIM(RTRIM(bi.design))) AS design,
        COUNT(bi.bistamp) AS total_linhas,
        COUNT(DISTINCT bi.bostamp) AS total_encomendas,
        SUM(ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt)) AS quantidade_encomendada_total,
        SUM(bi.qtt2) AS quantidade_fornecida_total,
        SUM(ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) - bi.qtt2) AS quantidade_por_satisfazer_total,
        SUM(bi.u_qtdaut) AS quantidade_autorizada_total
    FROM dbo.bi bi WITH (NOLOCK)
    INNER JOIN dbo.bo bo WITH (NOLOCK)
        ON bo.bostamp = bi.bostamp
    WHERE bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0
      AND (ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0
    GROUP BY
        LTRIM(RTRIM(bi.ref))
) agg
LEFT JOIN dbo.st st WITH (NOLOCK)
    ON LTRIM(RTRIM(st.ref)) = agg.ref;
GO
GO


/* ========== 07 / 018_create_view_HCA_artigo_encomendas.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 018_create_view_HCA_artigo_encomendas.sql
-- Ambiente: UAT / teste primeiro; Produção só no fim da implementação (GO formal)
-- Pré-requisitos: campos BI u_qttorig, u_qtdaut*; vistas 012/014/016
-- =============================================================================
-- Objetivo:
--   Linhas / encomendas abertas por artigo (ref).
--   API: GET /artigos/{ref}/encomendas-abertas → WHERE ref = @ref
-- Filtros: ndos = 1, documento aberto, restante > 0
-- Nota: campo físico de fecho em UAT = BO.fechada
-- =============================================================================

CREATE OR ALTER VIEW dbo.view_HCA_artigo_encomendas
AS
SELECT
    bi.bistamp,
    bi.bostamp,
    LTRIM(RTRIM(bi.ref)) AS ref,
    LTRIM(RTRIM(bi.design)) AS design,

    bo.obrano,
    bo.ndos,
    bo.nmdos,
    bo.dataobra,
    bo.ousrhora,
    ISNULL(bo.fechada, 0) AS fecho,

    bo.no AS cliente_no,
    bo.estab AS cliente_estab,
    LTRIM(RTRIM(bo.nome)) AS cliente_nome,

    bi.qtt AS quantidade_atual,
    bi.qtt2 AS quantidade_fornecida,
    bi.u_qttorig AS quantidade_original_campo,
    ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) AS quantidade_pedida,
    (ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) - bi.qtt2) AS quantidade_por_satisfazer,

    bi.u_qtdaut AS quantidade_autorizada,
    LTRIM(RTRIM(bi.u_qtdautur)) AS quantidade_autorizada_por,
    bi.u_qtdautdt AS quantidade_autorizada_em,

    ISNULL(st.stock, 0) AS stock_disponivel
FROM dbo.bi bi WITH (NOLOCK)
INNER JOIN dbo.bo bo WITH (NOLOCK)
    ON bo.bostamp = bi.bostamp
LEFT JOIN dbo.st st WITH (NOLOCK)
    ON LTRIM(RTRIM(st.ref)) = LTRIM(RTRIM(bi.ref))
WHERE bo.ndos = 1
  AND ISNULL(bo.fechada, 0) = 0
  AND (ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;
GO
GO


/* ========== 08 / 020_create_sp_HCA_validar_login.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 020_create_sp_HCA_validar_login.sql
-- Ambiente: UAT / teste; Produção só no GO formal
-- =============================================================================
-- Exceção técnica (não é escrita de negócio):
--   Devolve dados mínimos de US activo com u_usaPort = 1.
--   Login do portal = US.usercode; email serve para ligar ao Identity.
-- =============================================================================

CREATE OR ALTER PROCEDURE dbo.sp_HCA_validar_login
    @login varchar(20)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @login IS NULL OR LTRIM(RTRIM(@login)) = ''
    BEGIN
        RAISERROR(N'Login (usercode) obrigatório.', 16, 1);
        RETURN;
    END;

    SELECT
        us.usstamp AS userstamp,
        LTRIM(RTRIM(us.usercode)) AS login,
        LTRIM(RTRIM(us.username)) AS nome,
        LTRIM(RTRIM(us.iniciais)) AS usrinis,
        LTRIM(RTRIM(us.email)) AS email,
        us.u_portalph AS portal_hash
    FROM dbo.us us WITH (NOLOCK)
    WHERE LOWER(LTRIM(RTRIM(us.usercode))) = LOWER(LTRIM(RTRIM(@login)))
      AND ISNULL(us.inactivo, 0) = 0
      AND us.u_usaPort = 1
      AND LTRIM(RTRIM(ISNULL(us.email, ''))) <> '';
END;
GO
GO


/* ========== 09 / 022_create_sp_HCA_atualizar_linha_qtt_preco.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 022_create_sp_HCA_atualizar_linha_qtt_preco.sql
-- Ambiente: UAT / teste; Produção só no GO formal
-- =============================================================================
-- RN-020 / RN-021:
--   - Se u_qttorig = 0 → gravar BI.qtt atual; atualizar qtt
--   - Se u_prcorig = 0 → gravar BI.edebito atual; atualizar edebito
--   - usr* em BI + BO; nunca ousr*
-- Totais linha (MVP UAT):
--   - Recalcula BI.ettdeb = qtt * edebito (campo confirmado Enciclopédia / u_bodebito)
--   - NÃO usa BI.etiliquido (inexistente nesta BD UAT)
--   - Cabeçalho BO: só usr* até discovery dos nomes de totais (ver 023a)
-- =============================================================================

CREATE OR ALTER PROCEDURE dbo.sp_HCA_atualizar_linha_qtt_preco
    @bistamp              varchar(25),
    @quantidade           numeric(16, 2) = NULL,  -- RN-020 (opcional)
    @preco                numeric(16, 2) = NULL,  -- RN-021 edebito (opcional)
    @usrinis              varchar(3),
    @qtt_anterior_esperado   numeric(16, 2) = NULL,  -- concorrência opcional
    @preco_anterior_esperado numeric(16, 2) = NULL   -- concorrência opcional
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bistamp IS NULL OR LTRIM(RTRIM(@bistamp)) = ''
    BEGIN
        RAISERROR(N'bistamp obrigatório.', 16, 1);
        RETURN;
    END;

    IF @quantidade IS NULL AND @preco IS NULL
    BEGIN
        RAISERROR(N'Indicar quantidade e/ou preço.', 16, 1);
        RETURN;
    END;

    IF @usrinis IS NULL OR LTRIM(RTRIM(@usrinis)) = ''
    BEGIN
        RAISERROR(N'usrinis obrigatório.', 16, 1);
        RETURN;
    END;

    DECLARE
        @bostamp varchar(25),
        @qtt_atual numeric(16, 2),
        @edebito_atual numeric(16, 2),
        @u_qttorig numeric(16, 2),
        @u_prcorig numeric(16, 2),
        @qtt_nova numeric(16, 2),
        @edebito_novo numeric(16, 2),
        @ettdeb_novo numeric(16, 2),
        @agora datetime = GETDATE(),
        @usrdata datetime,
        @usrhora varchar(8);

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);

    BEGIN TRAN;

    SELECT
        @bostamp = bi.bostamp,
        @qtt_atual = bi.qtt,
        @edebito_atual = bi.edebito,
        @u_qttorig = bi.u_qttorig,
        @u_prcorig = bi.u_prcorig
    FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        ON bo.bostamp = bi.bostamp
    WHERE bi.bistamp = @bistamp
      AND bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0;

    IF @bostamp IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Linha de encomenda não encontrada ou documento fechado/série inválida.', 16, 1);
        RETURN;
    END;

    IF @qtt_anterior_esperado IS NOT NULL AND @qtt_atual <> @qtt_anterior_esperado
    BEGIN
        ROLLBACK;
        RAISERROR(N'Conflito de concorrência na quantidade (valor anterior diferente).', 16, 1);
        RETURN;
    END;

    IF @preco_anterior_esperado IS NOT NULL AND @edebito_atual <> @preco_anterior_esperado
    BEGIN
        ROLLBACK;
        RAISERROR(N'Conflito de concorrência no preço (valor anterior diferente).', 16, 1);
        RETURN;
    END;

    SET @qtt_nova = ISNULL(@quantidade, @qtt_atual);
    SET @edebito_novo = ISNULL(@preco, @edebito_atual);

    -- RN-020: preservar original na 1.ª alteração
    IF @quantidade IS NOT NULL AND ISNULL(@u_qttorig, 0) = 0
        SET @u_qttorig = @qtt_atual;

    -- RN-021: preservar original na 1.ª alteração
    IF @preco IS NOT NULL AND ISNULL(@u_prcorig, 0) = 0
        SET @u_prcorig = @edebito_atual;

    -- Total linha (ilíquido): qtt * preço unitário
    SET @ettdeb_novo = ROUND(@qtt_nova * @edebito_novo, 2);

    UPDATE dbo.bi
    SET
        qtt = @qtt_nova,
        edebito = @edebito_novo,
        u_qttorig = @u_qttorig,
        u_prcorig = @u_prcorig,
        ettdeb = @ettdeb_novo,
        usrinis = LEFT(LTRIM(RTRIM(@usrinis)), 3),
        usrdata = @usrdata,
        usrhora = @usrhora
    WHERE bistamp = @bistamp;

    -- Cabeçalho: auditoria nativa (totais BO ficam para após discovery 023a)
    UPDATE dbo.bo
    SET
        usrinis = LEFT(LTRIM(RTRIM(@usrinis)), 3),
        usrdata = @usrdata,
        usrhora = @usrhora
    WHERE bostamp = @bostamp;

    COMMIT;

    SELECT
        bi.bistamp,
        bi.bostamp,
        bi.qtt AS quantidade_atual,
        bi.u_qttorig AS quantidade_original_campo,
        bi.edebito AS preco_unitario,
        bi.u_prcorig AS preco_original_campo,
        bi.ettdeb,
        bi.usrinis,
        bi.usrdata,
        bi.usrhora
    FROM dbo.bi bi WITH (NOLOCK)
    WHERE bi.bistamp = @bistamp;
END;
GO
GO


/* ========== 10 / 024_create_sp_HCA_atualizar_qtd_autorizada.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 024_create_sp_HCA_atualizar_qtd_autorizada.sql
-- Ambiente: UAT / teste; Produção só no GO formal
-- =============================================================================
-- Atualiza BI.u_qtdaut / u_qtdautur / u_qtdautdt
-- 1.ª alteração de u_qtdaut (u_qtdautur vazio):
--   1) u_qttorig = qtt actual
--   2) qtt = quantidade autorizada (+ ettdeb)
-- Alterações seguintes: só u_qtdaut*
-- Soma > ST.stock → erro, salvo @permitir_acima_stock = 1
-- =============================================================================

CREATE OR ALTER PROCEDURE dbo.sp_HCA_atualizar_qtd_autorizada
    @bistamp                   varchar(25),
    @quantidade_autorizada     numeric(16, 2),
    @usrlogin                  varchar(100),
    @valor_anterior_esperado   numeric(16, 2) = NULL,
    @permitir_acima_stock      bit = 0,
    @usrinis                   varchar(3) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bistamp IS NULL OR LTRIM(RTRIM(@bistamp)) = ''
    BEGIN
        RAISERROR(N'bistamp obrigatório.', 16, 1);
        RETURN;
    END;

    IF @quantidade_autorizada IS NULL OR @quantidade_autorizada < 0
    BEGIN
        RAISERROR(N'quantidade_autorizada inválida.', 16, 1);
        RETURN;
    END;

    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN
        RAISERROR(N'usrlogin obrigatório.', 16, 1);
        RETURN;
    END;

    DECLARE
        @ref varchar(18),
        @bostamp varchar(25),
        @u_qtdaut_atual numeric(16, 2),
        @u_qtdautur_atual varchar(100),
        @qtt_atual numeric(16, 2),
        @edebito_atual numeric(16, 2),
        @primeira_autorizacao bit,
        @stock numeric(16, 2),
        @soma_outras numeric(16, 2),
        @agora datetime = GETDATE(),
        @usrdata datetime,
        @usrhora varchar(8),
        @usrinis_n varchar(3);

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);

    BEGIN TRAN;

    SELECT
        @ref = LTRIM(RTRIM(bi.ref)),
        @bostamp = bi.bostamp,
        @u_qtdaut_atual = bi.u_qtdaut,
        @u_qtdautur_atual = bi.u_qtdautur,
        @qtt_atual = bi.qtt,
        @edebito_atual = bi.edebito
    FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    WHERE bi.bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT
      AND bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0;

    IF @ref IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Linha não encontrada ou documento fechado/série inválida.', 16, 1);
        RETURN;
    END;

    IF @valor_anterior_esperado IS NOT NULL AND @u_qtdaut_atual <> @valor_anterior_esperado
    BEGIN
        ROLLBACK;
        RAISERROR(N'Conflito de concorrência na quantidade autorizada.', 16, 1);
        RETURN;
    END;

    SET @primeira_autorizacao = CASE
        WHEN LTRIM(RTRIM(ISNULL(@u_qtdautur_atual, ''))) = '' THEN 1
        ELSE 0
    END;

    SELECT @stock = ISNULL(st.stock, 0)
    FROM dbo.st st WITH (UPDLOCK, ROWLOCK)
    WHERE LTRIM(RTRIM(st.ref)) COLLATE DATABASE_DEFAULT = @ref COLLATE DATABASE_DEFAULT;

    SET @stock = ISNULL(@stock, 0);

    SELECT @soma_outras = ISNULL(SUM(bi.u_qtdaut), 0)
    FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bo bo WITH (NOLOCK)
        ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    WHERE LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT = @ref COLLATE DATABASE_DEFAULT
      AND bi.bistamp COLLATE DATABASE_DEFAULT <> @bistamp COLLATE DATABASE_DEFAULT
      AND bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0
      AND (ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;

    IF ISNULL(@permitir_acima_stock, 0) = 0
       AND (@soma_outras + @quantidade_autorizada) > @stock
    BEGIN
        ROLLBACK;
        RAISERROR(N'Stock insuficiente: quantidades autorizadas excede o stock existente.', 16, 1);
        RETURN;
    END;

    IF @primeira_autorizacao = 1
    BEGIN
        -- 1) preservar qtt actual em u_qttorig e actualizar qtt
        UPDATE dbo.bi
        SET
            u_qttorig = @qtt_atual,
            qtt = @quantidade_autorizada,
            ettdeb = ROUND(@quantidade_autorizada * @edebito_atual, 2),
            usrinis = @usrinis_n,
            usrdata = @usrdata,
            usrhora = @usrhora
        WHERE bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

        UPDATE dbo.bo
        SET
            usrinis = @usrinis_n,
            usrdata = @usrdata,
            usrhora = @usrhora
        WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
    END;

    -- Sempre por último: u_qtdaut* (evita side-effects de triggers ao alterar qtt)
    UPDATE dbo.bi
    SET
        u_qtdaut = @quantidade_autorizada,
        u_qtdautur = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
        u_qtdautdt = @agora
    WHERE bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT
        bi.bistamp,
        bi.bostamp,
        LTRIM(RTRIM(bi.ref)) AS ref,
        bi.u_qtdaut AS quantidade_autorizada,
        LTRIM(RTRIM(bi.u_qtdautur)) AS quantidade_autorizada_por,
        bi.u_qtdautdt AS quantidade_autorizada_em,
        bi.qtt AS quantidade_atual,
        bi.u_qttorig AS quantidade_original_campo,
        ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) AS quantidade_original_considerada,
        bi.qtt2 AS quantidade_fornecida,
        @stock AS stock_disponivel,
        (@soma_outras + @quantidade_autorizada) AS soma_autorizada_artigo,
        @primeira_autorizacao AS primeira_autorizacao
    FROM dbo.bi bi WITH (NOLOCK)
    WHERE bi.bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;
END;
GO
GO


/* ========== 11 / 026_create_sp_HCA_alocacao_proporcional.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 035_alter_sp_HCA_alocacao_proporcional_disponivel_cor.sql
-- Ambiente: UAT / teste; Produção só no GO formal
-- =============================================================================
-- Se @disponivel NOT NULL → disponivel_usado = max(0, @disponivel) (valor operacional)
-- Se @disponivel IS NULL → disponivel_usado = ST.stock
-- Comparações texto: COLLATE DATABASE_DEFAULT
-- =============================================================================

CREATE OR ALTER PROCEDURE dbo.sp_HCA_alocacao_proporcional
    @ref          varchar(18),
    @usrlogin     varchar(100),
    @simular      bit = 0,
    @disponivel   numeric(16, 2) = NULL,
    @cor          varchar(50) = NULL,
    @filtrar_cor  bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @ref IS NULL OR LTRIM(RTRIM(@ref)) = ''
    BEGIN
        RAISERROR(N'ref obrigatória.', 16, 1);
        RETURN;
    END;

    IF @simular = 0 AND (@usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = '')
    BEGIN
        RAISERROR(N'usrlogin obrigatório para gravar.', 16, 1);
        RETURN;
    END;

    DECLARE
        @ref_n varchar(18) = LTRIM(RTRIM(@ref)),
        @cor_n varchar(50) = LTRIM(RTRIM(ISNULL(@cor, ''))),
        @stock numeric(16, 2),
        @disponivel_usado numeric(16, 2),
        @R numeric(16, 4),
        @sobra int,
        @agora datetime = GETDATE();

    IF OBJECT_ID('tempdb..#linhas') IS NOT NULL
        DROP TABLE #linhas;

    CREATE TABLE #linhas (
        bistamp varchar(25) COLLATE DATABASE_DEFAULT NOT NULL PRIMARY KEY,
        bostamp varchar(25) COLLATE DATABASE_DEFAULT NOT NULL,
        dataobra datetime NULL,
        obrano int NULL,
        restante numeric(16, 4) NOT NULL,
        bruto numeric(16, 8) NOT NULL DEFAULT 0,
        auth_floor int NOT NULL DEFAULT 0,
        frac numeric(16, 8) NOT NULL DEFAULT 0,
        auth_final int NOT NULL DEFAULT 0,
        rn int NULL
    );

    BEGIN TRAN;

    SELECT @stock = ISNULL(st.stock, 0)
    FROM dbo.st st WITH (UPDLOCK, ROWLOCK)
    WHERE LTRIM(RTRIM(st.ref)) COLLATE DATABASE_DEFAULT
        = @ref_n COLLATE DATABASE_DEFAULT;

    SET @stock = ISNULL(@stock, 0);

    -- Valor indicado pelo portal prevalece; ST.stock só quando @disponivel é NULL.
    IF @disponivel IS NULL
        SET @disponivel_usado = @stock;
    ELSE IF @disponivel < 0
        SET @disponivel_usado = 0;
    ELSE
        SET @disponivel_usado = @disponivel;

    INSERT INTO #linhas (bistamp, bostamp, dataobra, obrano, restante)
    SELECT
        bi.bistamp,
        bi.bostamp,
        bo.dataobra,
        bo.obrano,
        (ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) - bi.qtt2)
    FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    WHERE LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
          = @ref_n COLLATE DATABASE_DEFAULT
      AND bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0
      AND (ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0
      AND (
            @filtrar_cor = 0
         OR LTRIM(RTRIM(ISNULL(bi.cor, ''))) COLLATE DATABASE_DEFAULT
            = @cor_n COLLATE DATABASE_DEFAULT
          );

    SELECT @R = ISNULL(SUM(restante), 0) FROM #linhas;

    IF @R = 0 OR @disponivel_usado <= 0
    BEGIN
        UPDATE #linhas SET auth_final = 0, bruto = 0, auth_floor = 0, frac = 0;
    END
    ELSE
    BEGIN
        UPDATE #linhas
        SET
            bruto = CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R),
            auth_floor = FLOOR(CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R)),
            frac = (CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R))
                   - FLOOR(CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R));

        UPDATE #linhas SET auth_final = auth_floor;

        SELECT @sobra = CAST(FLOOR(@disponivel_usado) AS int) - ISNULL(SUM(auth_floor), 0)
        FROM #linhas;

        ;WITH ranked AS (
            SELECT
                bistamp,
                ROW_NUMBER() OVER (
                    ORDER BY frac DESC, dataobra ASC, obrano ASC, bistamp ASC
                ) AS rn
            FROM #linhas
        )
        UPDATE l
        SET
            l.rn = r.rn,
            l.auth_final = CASE
                WHEN r.rn <= @sobra THEN l.auth_floor + 1
                ELSE l.auth_floor
            END
        FROM #linhas l
        INNER JOIN ranked r ON r.bistamp = l.bistamp;

        UPDATE #linhas
        SET auth_final = CASE
            WHEN auth_final > FLOOR(restante) THEN FLOOR(restante)
            ELSE auth_final
        END;
    END;

    IF @simular = 0
    BEGIN
        -- 1.ª autorização (u_qtdautur vazio): u_qttorig = qtt; qtt = auth_final
        UPDATE bi
        SET
            u_qttorig = CASE
                WHEN LTRIM(RTRIM(ISNULL(bi.u_qtdautur, ''))) = '' THEN bi.qtt
                ELSE bi.u_qttorig
            END,
            qtt = CASE
                WHEN LTRIM(RTRIM(ISNULL(bi.u_qtdautur, ''))) = '' THEN l.auth_final
                ELSE bi.qtt
            END,
            ettdeb = CASE
                WHEN LTRIM(RTRIM(ISNULL(bi.u_qtdautur, ''))) = ''
                    THEN ROUND(l.auth_final * bi.edebito, 2)
                ELSE bi.ettdeb
            END,
            u_qtdaut = l.auth_final,
            u_qtdautur = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
            u_qtdautdt = @agora,
            usrinis = CASE
                WHEN LTRIM(RTRIM(ISNULL(bi.u_qtdautur, ''))) = ''
                    THEN LEFT(LTRIM(RTRIM(@usrlogin)), 3)
                ELSE bi.usrinis
            END,
            usrdata = CASE
                WHEN LTRIM(RTRIM(ISNULL(bi.u_qtdautur, ''))) = ''
                    THEN CAST(@agora AS date)
                ELSE bi.usrdata
            END,
            usrhora = CASE
                WHEN LTRIM(RTRIM(ISNULL(bi.u_qtdautur, ''))) = ''
                    THEN CONVERT(varchar(8), @agora, 108)
                ELSE bi.usrhora
            END
        FROM dbo.bi bi
        INNER JOIN #linhas l
            ON l.bistamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT;
    END;

    COMMIT;

    SELECT
        @ref_n AS ref,
        @stock AS stock_disponivel,
        @disponivel_usado AS disponivel_usado,
        @simular AS simular,
        ISNULL(SUM(auth_final), 0) AS soma_proposta
    FROM #linhas;

    SELECT
        l.bistamp,
        l.bostamp,
        l.obrano,
        l.dataobra,
        l.restante AS quantidade_por_satisfazer,
        l.bruto,
        l.auth_final AS quantidade_proposta
    FROM #linhas l
    ORDER BY l.dataobra ASC, l.obrano ASC, l.bistamp ASC;
END;
GO
GO


/* ========== 12 / 028_add_us_u_usaPort.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 028_add_us_u_usaPort.sql
-- Ambiente: UAT primeiro; Produção só no GO formal
-- =============================================================================
-- Preferível criar via Supervisor → Framework PHC (campos de utilizador) e
-- «Atualizar a Tabela». Este script é fallback SQL directo.
-- =============================================================================

IF COL_LENGTH('dbo.us', 'u_usaPort') IS NULL
BEGIN
    ALTER TABLE dbo.us ADD u_usaPort bit NOT NULL
        CONSTRAINT DF_us_u_usaPort DEFAULT (0);
END;
GO

-- Exemplo piloto UAT (ajustar email):
-- UPDATE dbo.us SET u_usaPort = 1
-- WHERE LOWER(LTRIM(RTRIM(email))) = LOWER(N'joao.lopes@hcaraujo.pt');
GO
GO


/* ========== 13 / 029_create_u_HcaLogi_identity_tables.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 029_create_u_HcaLogi_identity_tables.sql
-- Ambiente: UAT primeiro; Produção só no GO formal
-- =============================================================================
-- ASP.NET Core Identity — tabelas físicas com prefixo u_HcaLogi*
-- Equivalente à migration EF: InitialIdentityHcaLogi (8.0.22)
-- Pré-requisito opcional: 028 (US.u_usaPort)
-- Idempotente: não recria tabelas já existentes.
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;

-- Histórico EF (para a API não tentar recriar via Migrate)
IF OBJECT_ID(N'dbo.__EFMigrationsHistory', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.__EFMigrationsHistory
    (
        MigrationId    nvarchar(150) NOT NULL,
        ProductVersion nvarchar(32)  NOT NULL,
        CONSTRAINT PK___EFMigrationsHistory PRIMARY KEY (MigrationId)
    );
END;
GO

IF OBJECT_ID(N'dbo.u_HcaLogiRoles', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.u_HcaLogiRoles
    (
        Id               nvarchar(450)  NOT NULL,
        Name             nvarchar(256)  NULL,
        NormalizedName   nvarchar(256)  NULL,
        ConcurrencyStamp nvarchar(max)  NULL,
        CONSTRAINT PK_u_HcaLogiRoles PRIMARY KEY (Id)
    );
END;
GO

IF OBJECT_ID(N'dbo.u_HcaLogiUsers', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.u_HcaLogiUsers
    (
        Id                   nvarchar(450)     NOT NULL,
        UsStamp              nvarchar(25)      NULL,
        Usercode             nvarchar(20)      NULL,
        UserName             nvarchar(256)     NULL,
        NormalizedUserName   nvarchar(256)     NULL,
        Email                nvarchar(256)     NULL,
        NormalizedEmail      nvarchar(256)     NULL,
        EmailConfirmed       bit               NOT NULL,
        PasswordHash         nvarchar(max)     NULL,
        SecurityStamp        nvarchar(max)     NULL,
        ConcurrencyStamp     nvarchar(max)     NULL,
        PhoneNumber          nvarchar(max)     NULL,
        PhoneNumberConfirmed bit               NOT NULL,
        TwoFactorEnabled     bit               NOT NULL,
        LockoutEnd           datetimeoffset(7) NULL,
        LockoutEnabled       bit               NOT NULL,
        AccessFailedCount    int               NOT NULL,
        CONSTRAINT PK_u_HcaLogiUsers PRIMARY KEY (Id)
    );
END;
GO

IF OBJECT_ID(N'dbo.u_HcaLogiRoleClaims', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.u_HcaLogiRoleClaims
    (
        Id         int            NOT NULL IDENTITY(1, 1),
        RoleId     nvarchar(450)  NOT NULL,
        ClaimType  nvarchar(max)  NULL,
        ClaimValue nvarchar(max)  NULL,
        CONSTRAINT PK_u_HcaLogiRoleClaims PRIMARY KEY (Id),
        CONSTRAINT FK_u_HcaLogiRoleClaims_u_HcaLogiRoles_RoleId
            FOREIGN KEY (RoleId) REFERENCES dbo.u_HcaLogiRoles (Id) ON DELETE CASCADE
    );
END;
GO

IF OBJECT_ID(N'dbo.u_HcaLogiUserClaims', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.u_HcaLogiUserClaims
    (
        Id         int            NOT NULL IDENTITY(1, 1),
        UserId     nvarchar(450)  NOT NULL,
        ClaimType  nvarchar(max)  NULL,
        ClaimValue nvarchar(max)  NULL,
        CONSTRAINT PK_u_HcaLogiUserClaims PRIMARY KEY (Id),
        CONSTRAINT FK_u_HcaLogiUserClaims_u_HcaLogiUsers_UserId
            FOREIGN KEY (UserId) REFERENCES dbo.u_HcaLogiUsers (Id) ON DELETE CASCADE
    );
END;
GO

IF OBJECT_ID(N'dbo.u_HcaLogiUserLogins', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.u_HcaLogiUserLogins
    (
        LoginProvider       nvarchar(450) NOT NULL,
        ProviderKey         nvarchar(450) NOT NULL,
        ProviderDisplayName nvarchar(max) NULL,
        UserId              nvarchar(450) NOT NULL,
        CONSTRAINT PK_u_HcaLogiUserLogins PRIMARY KEY (LoginProvider, ProviderKey),
        CONSTRAINT FK_u_HcaLogiUserLogins_u_HcaLogiUsers_UserId
            FOREIGN KEY (UserId) REFERENCES dbo.u_HcaLogiUsers (Id) ON DELETE CASCADE
    );
END;
GO

IF OBJECT_ID(N'dbo.u_HcaLogiUserRoles', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.u_HcaLogiUserRoles
    (
        UserId nvarchar(450) NOT NULL,
        RoleId nvarchar(450) NOT NULL,
        CONSTRAINT PK_u_HcaLogiUserRoles PRIMARY KEY (UserId, RoleId),
        CONSTRAINT FK_u_HcaLogiUserRoles_u_HcaLogiRoles_RoleId
            FOREIGN KEY (RoleId) REFERENCES dbo.u_HcaLogiRoles (Id) ON DELETE CASCADE,
        CONSTRAINT FK_u_HcaLogiUserRoles_u_HcaLogiUsers_UserId
            FOREIGN KEY (UserId) REFERENCES dbo.u_HcaLogiUsers (Id) ON DELETE CASCADE
    );
END;
GO

IF OBJECT_ID(N'dbo.u_HcaLogiUserTokens', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.u_HcaLogiUserTokens
    (
        UserId        nvarchar(450) NOT NULL,
        LoginProvider nvarchar(450) NOT NULL,
        Name          nvarchar(450) NOT NULL,
        Value         nvarchar(max) NULL,
        CONSTRAINT PK_u_HcaLogiUserTokens PRIMARY KEY (UserId, LoginProvider, Name),
        CONSTRAINT FK_u_HcaLogiUserTokens_u_HcaLogiUsers_UserId
            FOREIGN KEY (UserId) REFERENCES dbo.u_HcaLogiUsers (Id) ON DELETE CASCADE
    );
END;
GO

-- Índices (criar só se em falta)
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_u_HcaLogiRoleClaims_RoleId' AND object_id = OBJECT_ID(N'dbo.u_HcaLogiRoleClaims'))
    CREATE INDEX IX_u_HcaLogiRoleClaims_RoleId ON dbo.u_HcaLogiRoleClaims (RoleId);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'RoleNameIndex' AND object_id = OBJECT_ID(N'dbo.u_HcaLogiRoles'))
    CREATE UNIQUE INDEX RoleNameIndex ON dbo.u_HcaLogiRoles (NormalizedName)
        WHERE [NormalizedName] IS NOT NULL;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_u_HcaLogiUserClaims_UserId' AND object_id = OBJECT_ID(N'dbo.u_HcaLogiUserClaims'))
    CREATE INDEX IX_u_HcaLogiUserClaims_UserId ON dbo.u_HcaLogiUserClaims (UserId);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_u_HcaLogiUserLogins_UserId' AND object_id = OBJECT_ID(N'dbo.u_HcaLogiUserLogins'))
    CREATE INDEX IX_u_HcaLogiUserLogins_UserId ON dbo.u_HcaLogiUserLogins (UserId);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_u_HcaLogiUserRoles_RoleId' AND object_id = OBJECT_ID(N'dbo.u_HcaLogiUserRoles'))
    CREATE INDEX IX_u_HcaLogiUserRoles_RoleId ON dbo.u_HcaLogiUserRoles (RoleId);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'EmailIndex' AND object_id = OBJECT_ID(N'dbo.u_HcaLogiUsers'))
    CREATE INDEX EmailIndex ON dbo.u_HcaLogiUsers (NormalizedEmail);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UserNameIndex' AND object_id = OBJECT_ID(N'dbo.u_HcaLogiUsers'))
    CREATE UNIQUE INDEX UserNameIndex ON dbo.u_HcaLogiUsers (NormalizedUserName)
        WHERE [NormalizedUserName] IS NOT NULL;
GO

IF NOT EXISTS (
    SELECT 1 FROM dbo.__EFMigrationsHistory
    WHERE MigrationId = N'20260811092935_InitialIdentityHcaLogi'
)
BEGIN
    INSERT INTO dbo.__EFMigrationsHistory (MigrationId, ProductVersion)
    VALUES (N'20260811092935_InitialIdentityHcaLogi', N'8.0.22');
END;
GO
GO


/* ========== 14 / 030_grant_portal_app.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 030_grant_portal_app.sql
-- Ambiente: UAT primeiro; Produção só no GO formal
-- =============================================================================
-- Pré-requisito: sql/000_criar_login_portal_app.sql (login/user portal_app).
-- No pack BI2/BO3 este script corre no FIM (depois de criar vistas/SPs).
-- =============================================================================

IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
BEGIN
    PRINT N'AVISO: user portal_app inexistente — saltar GRANTs. Correr 000_criar_login_portal_app.sql e reexecutar este script.';
END
ELSE
BEGIN
    IF OBJECT_ID(N'dbo.view_HCA_utilizadores', N'V') IS NOT NULL
        GRANT SELECT ON dbo.view_HCA_utilizadores TO [portal_app];
    IF OBJECT_ID(N'dbo.view_HCA_encomendas_abertas', N'V') IS NOT NULL
        GRANT SELECT ON dbo.view_HCA_encomendas_abertas TO [portal_app];
    IF OBJECT_ID(N'dbo.view_HCA_encomenda_linhas', N'V') IS NOT NULL
        GRANT SELECT ON dbo.view_HCA_encomenda_linhas TO [portal_app];
    IF OBJECT_ID(N'dbo.view_HCA_rastreio_artigos', N'V') IS NOT NULL
        GRANT SELECT ON dbo.view_HCA_rastreio_artigos TO [portal_app];
    IF OBJECT_ID(N'dbo.view_HCA_artigo_encomendas', N'V') IS NOT NULL
        GRANT SELECT ON dbo.view_HCA_artigo_encomendas TO [portal_app];
    IF OBJECT_ID(N'dbo.view_HCA_cortes_quantidade', N'V') IS NOT NULL
        GRANT SELECT ON dbo.view_HCA_cortes_quantidade TO [portal_app];

    IF OBJECT_ID(N'dbo.sp_HCA_validar_login', N'P') IS NOT NULL
        GRANT EXECUTE ON dbo.sp_HCA_validar_login TO [portal_app];
    IF OBJECT_ID(N'dbo.sp_HCA_atualizar_linha_qtt_preco', N'P') IS NOT NULL
        GRANT EXECUTE ON dbo.sp_HCA_atualizar_linha_qtt_preco TO [portal_app];
    IF OBJECT_ID(N'dbo.sp_HCA_atualizar_qtd_autorizada', N'P') IS NOT NULL
        GRANT EXECUTE ON dbo.sp_HCA_atualizar_qtd_autorizada TO [portal_app];
    IF OBJECT_ID(N'dbo.sp_HCA_alocacao_proporcional', N'P') IS NOT NULL
        GRANT EXECUTE ON dbo.sp_HCA_alocacao_proporcional TO [portal_app];
    IF OBJECT_ID(N'dbo.sp_HCA_marcar_pronta_picking', N'P') IS NOT NULL
        GRANT EXECUTE ON dbo.sp_HCA_marcar_pronta_picking TO [portal_app];
    IF OBJECT_ID(N'dbo.sp_HCA_listar_utilizadores_admin', N'P') IS NOT NULL
        GRANT EXECUTE ON dbo.sp_HCA_listar_utilizadores_admin TO [portal_app];
    IF OBJECT_ID(N'dbo.sp_HCA_actualizar_usa_port', N'P') IS NOT NULL
        GRANT EXECUTE ON dbo.sp_HCA_actualizar_usa_port TO [portal_app];

    IF OBJECT_ID(N'dbo.u_HcaLogiUsers', N'U') IS NOT NULL
    BEGIN
        GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.u_HcaLogiUsers TO [portal_app];
        GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.u_HcaLogiRoles TO [portal_app];
        GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.u_HcaLogiUserRoles TO [portal_app];
        GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.u_HcaLogiUserClaims TO [portal_app];
        GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.u_HcaLogiUserLogins TO [portal_app];
        GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.u_HcaLogiUserTokens TO [portal_app];
        GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.u_HcaLogiRoleClaims TO [portal_app];
    END

    PRINT N'OK: GRANTs portal_app (030).';
END
GO
GO


/* ========== 15 / 031_create_sp_HCA_listar_utilizadores_admin.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 031_create_sp_HCA_listar_utilizadores_admin.sql
-- =============================================================================
-- Lista utilizadores US activos (com email) para Administração do portal.
-- =============================================================================

CREATE OR ALTER PROCEDURE dbo.sp_HCA_listar_utilizadores_admin
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        us.usstamp AS userstamp,
        LTRIM(RTRIM(us.usercode)) AS login,
        LTRIM(RTRIM(us.username)) AS nome,
        LTRIM(RTRIM(us.iniciais)) AS usrinis,
        LTRIM(RTRIM(us.email)) AS email,
        CAST(ISNULL(us.u_usaPort, 0) AS bit) AS usa_port
    FROM dbo.us us WITH (NOLOCK)
    WHERE ISNULL(us.inactivo, 0) = 0
      AND LTRIM(RTRIM(ISNULL(us.email, ''))) <> ''
    ORDER BY LTRIM(RTRIM(us.usercode));
END;
GO
GO


/* ========== 16 / 032_create_sp_HCA_actualizar_usa_port.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 032_create_sp_HCA_actualizar_usa_port.sql
-- =============================================================================
-- Actualiza US.u_usaPort por email (utilizador activo).
-- =============================================================================

CREATE OR ALTER PROCEDURE dbo.sp_HCA_actualizar_usa_port
    @email varchar(100),
    @usaPort bit
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @email IS NULL OR LTRIM(RTRIM(@email)) = ''
    BEGIN
        RAISERROR(N'Email obrigatório.', 16, 1);
        RETURN;
    END;

    UPDATE dbo.us
    SET u_usaPort = @usaPort
    WHERE LOWER(LTRIM(RTRIM(email))) = LOWER(LTRIM(RTRIM(@email)))
      AND ISNULL(inactivo, 0) = 0;

    IF @@ROWCOUNT = 0
    BEGIN
        RAISERROR(N'Utilizador US activo com esse email não encontrado.', 16, 1);
        RETURN;
    END;

    SELECT
        us.usstamp AS userstamp,
        LTRIM(RTRIM(us.usercode)) AS login,
        LTRIM(RTRIM(us.username)) AS nome,
        LTRIM(RTRIM(us.iniciais)) AS usrinis,
        LTRIM(RTRIM(us.email)) AS email,
        CAST(ISNULL(us.u_usaPort, 0) AS bit) AS usa_port
    FROM dbo.us us WITH (NOLOCK)
    WHERE LOWER(LTRIM(RTRIM(us.email))) = LOWER(LTRIM(RTRIM(@email)));
END;
GO
GO


/* ========== 17 / 033_seed_role_Admin.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 033_seed_role_Admin.sql
-- Pré-requisitos: 029 (tabelas u_HcaLogi*), utilizador Identity do piloto `sa`
-- =============================================================================
-- Garante a role Identity `Admin` e atribui-a ao utilizador PHC usercode = sa
-- (conta em u_HcaLogiUsers com o mesmo email / Usercode), se existir.
-- Idempotente. Equivalente ao seed da API (PortalIdentitySeed).
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;

IF OBJECT_ID(N'dbo.u_HcaLogiRoles', N'U') IS NULL
   OR OBJECT_ID(N'dbo.u_HcaLogiUsers', N'U') IS NULL
   OR OBJECT_ID(N'dbo.u_HcaLogiUserRoles', N'U') IS NULL
BEGIN
    RAISERROR(N'Pré-requisito em falta: executar sql/029_create_u_HcaLogi_identity_tables.sql', 16, 1);
    RETURN;
END;

IF NOT EXISTS (
    SELECT 1
    FROM dbo.u_HcaLogiRoles
    WHERE NormalizedName = N'ADMIN'
)
BEGIN
    INSERT INTO dbo.u_HcaLogiRoles (Id, Name, NormalizedName, ConcurrencyStamp)
    VALUES (
        CONVERT(nvarchar(450), LOWER(CONVERT(nvarchar(36), NEWID()))),
        N'Admin',
        N'ADMIN',
        CONVERT(nvarchar(max), LOWER(CONVERT(nvarchar(36), NEWID())))
    );
END;

DECLARE @roleId nvarchar(450) =
(
    SELECT TOP (1) Id
    FROM dbo.u_HcaLogiRoles
    WHERE NormalizedName = N'ADMIN'
);

DECLARE @userId nvarchar(450) =
(
    SELECT TOP (1) u.Id
    FROM dbo.u_HcaLogiUsers u
    WHERE LTRIM(RTRIM(ISNULL(u.Usercode, N''))) = N'sa'
       OR EXISTS (
            SELECT 1
            FROM dbo.us us WITH (NOLOCK)
            WHERE ISNULL(us.inactivo, 0) = 0
              AND LTRIM(RTRIM(us.usercode)) = N'sa'
              AND LOWER(LTRIM(RTRIM(us.email))) = LOWER(LTRIM(RTRIM(u.Email)))
        )
    ORDER BY CASE WHEN LTRIM(RTRIM(ISNULL(u.Usercode, N''))) = N'sa' THEN 0 ELSE 1 END
);

IF @roleId IS NULL
BEGIN
    RAISERROR(N'Role Admin não encontrada após insert.', 16, 1);
    RETURN;
END;

IF @userId IS NULL
BEGIN
    PRINT N'AVISO: Identity do usercode sa ainda não existe — role Admin criada; atribuir depois (API seed ou reexecutar este script).';
    RETURN;
END;

IF NOT EXISTS (
    SELECT 1
    FROM dbo.u_HcaLogiUserRoles
    WHERE UserId = @userId
      AND RoleId = @roleId
)
BEGIN
    INSERT INTO dbo.u_HcaLogiUserRoles (UserId, RoleId)
    VALUES (@userId, @roleId);
    PRINT N'Role Admin atribuída ao Identity do usercode sa.';
END
ELSE
    PRINT N'Role Admin já estava atribuída ao Identity do usercode sa.';
GO
GO


/* ========== 18 / 034_alter_view_HCA_encomenda_linhas_unidade.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 034_alter_view_HCA_encomenda_linhas_unidade.sql
-- Object-aplica 014 com coluna unidade (BI.unidade) — executar em UAT/Prod
-- =============================================================================

CREATE OR ALTER VIEW dbo.view_HCA_encomenda_linhas
AS
SELECT
    bi.bostamp,
    bi.bistamp,
    bo.obrano,
    bo.ndos,
    bo.nmdos,
    bo.dataobra,
    bo.ousrhora,
    ISNULL(bo.fechada, 0) AS fecho,
    bo.no AS cliente_no,
    bo.estab AS cliente_estab,
    LTRIM(RTRIM(bo.nome)) AS cliente_nome,

    LTRIM(RTRIM(bi.ref)) AS ref,
    LTRIM(RTRIM(bi.design)) AS design,
    LTRIM(RTRIM(bi.cor)) AS cor,
    LTRIM(RTRIM(ISNULL(bi.unidade, ''))) AS unidade,

    bi.qtt AS quantidade_atual,
    bi.qtt2 AS quantidade_fornecida,
    bi.u_qttorig AS quantidade_original_campo,
    ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) AS quantidade_original_considerada,
    (ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) - bi.qtt2) AS quantidade_por_satisfazer,

    bi.edebito AS preco_unitario,
    bi.u_prcorig AS preco_original_campo,

    bi.u_qtdaut AS quantidade_autorizada,
    LTRIM(RTRIM(bi.u_qtdautur)) AS quantidade_autorizada_por,
    bi.u_qtdautdt AS quantidade_autorizada_em,

    ISNULL(st.stock, 0) AS stock_disponivel,

    LTRIM(RTRIM(bi.usrinis)) AS usrinis,
    bi.usrdata,
    bi.usrhora
FROM dbo.bi bi WITH (NOLOCK)
INNER JOIN dbo.bo bo WITH (NOLOCK)
    ON bo.bostamp = bi.bostamp
LEFT JOIN dbo.st st WITH (NOLOCK)
    ON LTRIM(RTRIM(st.ref)) = LTRIM(RTRIM(bi.ref))
WHERE bo.ndos = 1;
GO
GO


/* ========== 19 / 035_alter_sp_HCA_alocacao_proporcional_disponivel_cor.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 035_alter_sp_HCA_alocacao_proporcional_disponivel_cor.sql
-- Ambiente: UAT / teste; Produção só no GO formal
-- =============================================================================
-- Se @disponivel NOT NULL → disponivel_usado = max(0, @disponivel) (valor operacional)
-- Se @disponivel IS NULL → disponivel_usado = ST.stock
-- Comparações texto: COLLATE DATABASE_DEFAULT
-- =============================================================================

CREATE OR ALTER PROCEDURE dbo.sp_HCA_alocacao_proporcional
    @ref          varchar(18),
    @usrlogin     varchar(100),
    @simular      bit = 0,
    @disponivel   numeric(16, 2) = NULL,
    @cor          varchar(50) = NULL,
    @filtrar_cor  bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @ref IS NULL OR LTRIM(RTRIM(@ref)) = ''
    BEGIN
        RAISERROR(N'ref obrigatória.', 16, 1);
        RETURN;
    END;

    IF @simular = 0 AND (@usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = '')
    BEGIN
        RAISERROR(N'usrlogin obrigatório para gravar.', 16, 1);
        RETURN;
    END;

    DECLARE
        @ref_n varchar(18) = LTRIM(RTRIM(@ref)),
        @cor_n varchar(50) = LTRIM(RTRIM(ISNULL(@cor, ''))),
        @stock numeric(16, 2),
        @disponivel_usado numeric(16, 2),
        @R numeric(16, 4),
        @sobra int,
        @agora datetime = GETDATE();

    IF OBJECT_ID('tempdb..#linhas') IS NOT NULL
        DROP TABLE #linhas;

    CREATE TABLE #linhas (
        bistamp varchar(25) COLLATE DATABASE_DEFAULT NOT NULL PRIMARY KEY,
        bostamp varchar(25) COLLATE DATABASE_DEFAULT NOT NULL,
        dataobra datetime NULL,
        obrano int NULL,
        restante numeric(16, 4) NOT NULL,
        bruto numeric(16, 8) NOT NULL DEFAULT 0,
        auth_floor int NOT NULL DEFAULT 0,
        frac numeric(16, 8) NOT NULL DEFAULT 0,
        auth_final int NOT NULL DEFAULT 0,
        rn int NULL
    );

    BEGIN TRAN;

    SELECT @stock = ISNULL(st.stock, 0)
    FROM dbo.st st WITH (UPDLOCK, ROWLOCK)
    WHERE LTRIM(RTRIM(st.ref)) COLLATE DATABASE_DEFAULT
        = @ref_n COLLATE DATABASE_DEFAULT;

    SET @stock = ISNULL(@stock, 0);

    -- Valor indicado pelo portal prevalece; ST.stock só quando @disponivel é NULL.
    IF @disponivel IS NULL
        SET @disponivel_usado = @stock;
    ELSE IF @disponivel < 0
        SET @disponivel_usado = 0;
    ELSE
        SET @disponivel_usado = @disponivel;

    INSERT INTO #linhas (bistamp, bostamp, dataobra, obrano, restante)
    SELECT
        bi.bistamp,
        bi.bostamp,
        bo.dataobra,
        bo.obrano,
        (ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) - bi.qtt2)
    FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    WHERE LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
          = @ref_n COLLATE DATABASE_DEFAULT
      AND bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0
      AND (ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0
      AND (
            @filtrar_cor = 0
         OR LTRIM(RTRIM(ISNULL(bi.cor, ''))) COLLATE DATABASE_DEFAULT
            = @cor_n COLLATE DATABASE_DEFAULT
          );

    SELECT @R = ISNULL(SUM(restante), 0) FROM #linhas;

    IF @R = 0 OR @disponivel_usado <= 0
    BEGIN
        UPDATE #linhas SET auth_final = 0, bruto = 0, auth_floor = 0, frac = 0;
    END
    ELSE
    BEGIN
        UPDATE #linhas
        SET
            bruto = CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R),
            auth_floor = FLOOR(CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R)),
            frac = (CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R))
                   - FLOOR(CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R));

        UPDATE #linhas SET auth_final = auth_floor;

        SELECT @sobra = CAST(FLOOR(@disponivel_usado) AS int) - ISNULL(SUM(auth_floor), 0)
        FROM #linhas;

        ;WITH ranked AS (
            SELECT
                bistamp,
                ROW_NUMBER() OVER (
                    ORDER BY frac DESC, dataobra ASC, obrano ASC, bistamp ASC
                ) AS rn
            FROM #linhas
        )
        UPDATE l
        SET
            l.rn = r.rn,
            l.auth_final = CASE
                WHEN r.rn <= @sobra THEN l.auth_floor + 1
                ELSE l.auth_floor
            END
        FROM #linhas l
        INNER JOIN ranked r ON r.bistamp = l.bistamp;

        UPDATE #linhas
        SET auth_final = CASE
            WHEN auth_final > FLOOR(restante) THEN FLOOR(restante)
            ELSE auth_final
        END;
    END;

    IF @simular = 0
    BEGIN
        -- 1.ª autorização (u_qtdautur vazio): u_qttorig = qtt; qtt = auth_final
        -- Gravar qtt/orig primeiro; u_qtdaut* no fim (após qualquer trigger em qtt).
        UPDATE bi
        SET
            u_qttorig = CASE
                WHEN LTRIM(RTRIM(ISNULL(bi.u_qtdautur, ''))) = '' THEN bi.qtt
                ELSE bi.u_qttorig
            END,
            qtt = CASE
                WHEN LTRIM(RTRIM(ISNULL(bi.u_qtdautur, ''))) = '' THEN l.auth_final
                ELSE bi.qtt
            END,
            ettdeb = CASE
                WHEN LTRIM(RTRIM(ISNULL(bi.u_qtdautur, ''))) = ''
                    THEN ROUND(l.auth_final * bi.edebito, 2)
                ELSE bi.ettdeb
            END,
            usrinis = CASE
                WHEN LTRIM(RTRIM(ISNULL(bi.u_qtdautur, ''))) = ''
                    THEN LEFT(LTRIM(RTRIM(@usrlogin)), 3)
                ELSE bi.usrinis
            END,
            usrdata = CASE
                WHEN LTRIM(RTRIM(ISNULL(bi.u_qtdautur, ''))) = ''
                    THEN CAST(@agora AS date)
                ELSE bi.usrdata
            END,
            usrhora = CASE
                WHEN LTRIM(RTRIM(ISNULL(bi.u_qtdautur, ''))) = ''
                    THEN CONVERT(varchar(8), @agora, 108)
                ELSE bi.usrhora
            END
        FROM dbo.bi bi
        INNER JOIN #linhas l
            ON l.bistamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE LTRIM(RTRIM(ISNULL(bi.u_qtdautur, ''))) = '';

        UPDATE bi
        SET
            u_qtdaut = l.auth_final,
            u_qtdautur = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
            u_qtdautdt = @agora
        FROM dbo.bi bi
        INNER JOIN #linhas l
            ON l.bistamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT;
    END;

    COMMIT;

    SELECT
        @ref_n AS ref,
        @stock AS stock_disponivel,
        @disponivel_usado AS disponivel_usado,
        @simular AS simular,
        ISNULL(SUM(auth_final), 0) AS soma_proposta
    FROM #linhas;

    SELECT
        l.bistamp,
        l.bostamp,
        l.obrano,
        l.dataobra,
        l.restante AS quantidade_por_satisfazer,
        l.bruto,
        l.auth_final AS quantidade_proposta
    FROM #linhas l
    ORDER BY l.dataobra ASC, l.obrano ASC, l.bistamp ASC;
END;
GO
GO


/* ========== 20 / 036_alter_sp_HCA_atualizar_qtd_autorizada_permitir_stock.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 024_create_sp_HCA_atualizar_qtd_autorizada.sql
-- Ambiente: UAT / teste; Produção só no GO formal
-- =============================================================================
-- Atualiza BI.u_qtdaut / u_qtdautur / u_qtdautdt
-- 1.ª alteração de u_qtdaut (u_qtdautur vazio):
--   1) u_qttorig = qtt actual
--   2) qtt = quantidade autorizada (+ ettdeb)
-- Alterações seguintes: só u_qtdaut*
-- Soma > ST.stock → erro, salvo @permitir_acima_stock = 1
-- =============================================================================

CREATE OR ALTER PROCEDURE dbo.sp_HCA_atualizar_qtd_autorizada
    @bistamp                   varchar(25),
    @quantidade_autorizada     numeric(16, 2),
    @usrlogin                  varchar(100),
    @valor_anterior_esperado   numeric(16, 2) = NULL,
    @permitir_acima_stock      bit = 0,
    @usrinis                   varchar(3) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bistamp IS NULL OR LTRIM(RTRIM(@bistamp)) = ''
    BEGIN
        RAISERROR(N'bistamp obrigatório.', 16, 1);
        RETURN;
    END;

    IF @quantidade_autorizada IS NULL OR @quantidade_autorizada < 0
    BEGIN
        RAISERROR(N'quantidade_autorizada inválida.', 16, 1);
        RETURN;
    END;

    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN
        RAISERROR(N'usrlogin obrigatório.', 16, 1);
        RETURN;
    END;

    DECLARE
        @ref varchar(18),
        @bostamp varchar(25),
        @u_qtdaut_atual numeric(16, 2),
        @u_qtdautur_atual varchar(100),
        @qtt_atual numeric(16, 2),
        @edebito_atual numeric(16, 2),
        @primeira_autorizacao bit,
        @stock numeric(16, 2),
        @soma_outras numeric(16, 2),
        @agora datetime = GETDATE(),
        @usrdata datetime,
        @usrhora varchar(8),
        @usrinis_n varchar(3);

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);

    BEGIN TRAN;

    SELECT
        @ref = LTRIM(RTRIM(bi.ref)),
        @bostamp = bi.bostamp,
        @u_qtdaut_atual = bi.u_qtdaut,
        @u_qtdautur_atual = bi.u_qtdautur,
        @qtt_atual = bi.qtt,
        @edebito_atual = bi.edebito
    FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    WHERE bi.bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT
      AND bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0;

    IF @ref IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Linha não encontrada ou documento fechado/série inválida.', 16, 1);
        RETURN;
    END;

    IF @valor_anterior_esperado IS NOT NULL AND @u_qtdaut_atual <> @valor_anterior_esperado
    BEGIN
        ROLLBACK;
        RAISERROR(N'Conflito de concorrência na quantidade autorizada.', 16, 1);
        RETURN;
    END;

    SET @primeira_autorizacao = CASE
        WHEN LTRIM(RTRIM(ISNULL(@u_qtdautur_atual, ''))) = '' THEN 1
        ELSE 0
    END;

    SELECT @stock = ISNULL(st.stock, 0)
    FROM dbo.st st WITH (UPDLOCK, ROWLOCK)
    WHERE LTRIM(RTRIM(st.ref)) COLLATE DATABASE_DEFAULT = @ref COLLATE DATABASE_DEFAULT;

    SET @stock = ISNULL(@stock, 0);

    SELECT @soma_outras = ISNULL(SUM(bi.u_qtdaut), 0)
    FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bo bo WITH (NOLOCK)
        ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    WHERE LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT = @ref COLLATE DATABASE_DEFAULT
      AND bi.bistamp COLLATE DATABASE_DEFAULT <> @bistamp COLLATE DATABASE_DEFAULT
      AND bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0
      AND (ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;

    IF ISNULL(@permitir_acima_stock, 0) = 0
       AND (@soma_outras + @quantidade_autorizada) > @stock
    BEGIN
        ROLLBACK;
        RAISERROR(N'Stock insuficiente: quantidades autorizadas excede o stock existente.', 16, 1);
        RETURN;
    END;

    IF @primeira_autorizacao = 1
    BEGIN
        -- 1) preservar qtt actual em u_qttorig e actualizar qtt
        UPDATE dbo.bi
        SET
            u_qttorig = @qtt_atual,
            qtt = @quantidade_autorizada,
            ettdeb = ROUND(@quantidade_autorizada * @edebito_atual, 2),
            usrinis = @usrinis_n,
            usrdata = @usrdata,
            usrhora = @usrhora
        WHERE bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

        UPDATE dbo.bo
        SET
            usrinis = @usrinis_n,
            usrdata = @usrdata,
            usrhora = @usrhora
        WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
    END;

    -- Sempre por último: u_qtdaut* (evita side-effects de triggers ao alterar qtt)
    UPDATE dbo.bi
    SET
        u_qtdaut = @quantidade_autorizada,
        u_qtdautur = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
        u_qtdautdt = @agora
    WHERE bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT
        bi.bistamp,
        bi.bostamp,
        LTRIM(RTRIM(bi.ref)) AS ref,
        bi.u_qtdaut AS quantidade_autorizada,
        LTRIM(RTRIM(bi.u_qtdautur)) AS quantidade_autorizada_por,
        bi.u_qtdautdt AS quantidade_autorizada_em,
        bi.qtt AS quantidade_atual,
        bi.u_qttorig AS quantidade_original_campo,
        ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) AS quantidade_original_considerada,
        bi.qtt2 AS quantidade_fornecida,
        @stock AS stock_disponivel,
        (@soma_outras + @quantidade_autorizada) AS soma_autorizada_artigo,
        @primeira_autorizacao AS primeira_autorizacao
    FROM dbo.bi bi WITH (NOLOCK)
    WHERE bi.bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;
END;
GO
GO


/* ========== 21 / 037_alter_view_HCA_encomendas_abertas_picking.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 037_alter_view_HCA_encomendas_abertas_picking.sql
-- Ambiente: UAT / teste; Produção só no GO formal
-- Pré-requisitos: BO.u_pickrdy, BO.u_upickrdr, BO.u_upickrdt
-- =============================================================================

CREATE OR ALTER VIEW dbo.view_HCA_encomendas_abertas
AS
SELECT
    bo.bostamp,
    bo.obrano,
    bo.ndos,
    bo.nmdos,
    bo.dataobra,
    bo.ousrhora,
    bo.no AS cliente_no,
    bo.estab AS cliente_estab,
    LTRIM(RTRIM(bo.nome)) AS cliente_nome,

    COUNT(bi.bistamp) AS total_linhas,

    SUM(ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt)) AS quantidade_original_total,

    SUM(bi.qtt) AS quantidade_atual_total,

    SUM(bi.qtt2) AS quantidade_fornecida_total,

    SUM(ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) - bi.qtt2) AS quantidade_restante_total,

    SUM(bi.u_qtdaut) AS quantidade_autorizada_total,

    CAST(ISNULL(bo.u_pickrdy, 0) AS bit) AS pronta_picking,
    LTRIM(RTRIM(bo.u_upickrdr)) AS pronta_picking_por,
    CASE
        WHEN bo.u_upickrdt IS NULL OR YEAR(bo.u_upickrdt) < 1950 THEN CAST(NULL AS datetime)
        ELSE bo.u_upickrdt
    END AS pronta_picking_em

FROM dbo.bo bo WITH (NOLOCK)
INNER JOIN dbo.bi bi WITH (NOLOCK)
    ON bi.bostamp = bo.bostamp
WHERE bo.ndos = 1
  AND ISNULL(bo.fechada, 0) = 0
  AND (ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0
GROUP BY
    bo.bostamp,
    bo.obrano,
    bo.ndos,
    bo.nmdos,
    bo.dataobra,
    bo.ousrhora,
    bo.no,
    bo.estab,
    bo.nome,
    bo.u_pickrdy,
    bo.u_upickrdr,
    bo.u_upickrdt;
GO
GO


/* ========== 22 / 037b_add_bo_u_upickrdt_if_missing.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 037b_add_bo_u_upickrdt_if_missing.sql
-- Fallback se o Framework não tiver criado u_upickrdt (nomes físicos oficiais).
-- Preferir criar via Supervisor → Framework PHC + Atualizar a Tabela.
-- =============================================================================

IF COL_LENGTH('dbo.bo', 'u_upickrdt') IS NULL
BEGIN
    ALTER TABLE dbo.bo ADD u_upickrdt datetime NOT NULL
        CONSTRAINT DF_bo_u_upickrdt DEFAULT ('19000101');
END
GO
GO


/* ========== 23 / 038_create_sp_HCA_marcar_pronta_picking.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 038_create_sp_HCA_marcar_pronta_picking.sql
-- Ambiente: UAT / teste; Produção só no GO formal
-- =============================================================================
-- Marca / desmarca encomenda como pronta para picking (BO.u_pickrdy*).
-- Ao marcar: linhas abertas com u_qtdaut = 0 exigem @confirmar_linhas_zero = 1
-- e aplicam u_qttorig←qtt (se orig=0) e qtt←u_qtdaut.
-- Alter posterior: 040_alter_sp_HCA_marcar_pronta_picking_linhas_zero.sql
-- =============================================================================

CREATE OR ALTER PROCEDURE dbo.sp_HCA_marcar_pronta_picking
    @bostamp                varchar(25),
    @pronta                 bit,
    @usrlogin               varchar(100),
    @usrinis                varchar(3) = NULL,
    @confirmar_linhas_zero  bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN
        RAISERROR(N'bostamp obrigatório.', 16, 1);
        RETURN;
    END;

    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN
        RAISERROR(N'usrlogin obrigatório.', 16, 1);
        RETURN;
    END;

    DECLARE
        @agora datetime = GETDATE(),
        @usrdata datetime,
        @usrhora varchar(8),
        @usrinis_n varchar(3),
        @linhas_zero int = 0;

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = 1
          AND ISNULL(bo.fechada, 0) = 0
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'Encomenda não encontrada ou documento fechado/série inválida.', 16, 1);
        RETURN;
    END;

    IF ISNULL(@pronta, 0) = 1
    BEGIN
        SELECT @linhas_zero = COUNT(1)
        FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND ISNULL(bi.u_qtdaut, 0) = 0
          AND (ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;

        IF @linhas_zero > 0 AND ISNULL(@confirmar_linhas_zero, 0) = 0
        BEGIN
            ROLLBACK;
            RAISERROR(
                N'LINHAS_SEM_AUTORIZACAO: Existem linhas com quantidade autorizada a 0. Confirme para avançar.',
                16,
                1);
            RETURN;
        END;

        IF @linhas_zero > 0 AND ISNULL(@confirmar_linhas_zero, 0) = 1
        BEGIN
            UPDATE bi
            SET
                u_qttorig = CASE
                    WHEN ISNULL(bi.u_qttorig, 0) = 0 THEN bi.qtt
                    ELSE bi.u_qttorig
                END,
                qtt = bi.u_qtdaut,
                ettdeb = ROUND(bi.u_qtdaut * bi.edebito, 2),
                usrinis = @usrinis_n,
                usrdata = @usrdata,
                usrhora = @usrhora
            FROM dbo.bi bi
            WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
              AND ISNULL(bi.u_qtdaut, 0) = 0
              AND (ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;
        END;
    END;

    UPDATE dbo.bo
    SET
        u_pickrdy = ISNULL(@pronta, 0),
        u_upickrdr = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
        u_upickrdt = @agora,
        usrinis = @usrinis_n,
        usrdata = @usrdata,
        usrhora = @usrhora
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT
        bo.bostamp,
        CAST(ISNULL(bo.u_pickrdy, 0) AS bit) AS pronta_picking,
        LTRIM(RTRIM(bo.u_upickrdr)) AS pronta_picking_por,
        CASE
            WHEN YEAR(bo.u_upickrdt) < 1950 THEN CAST(NULL AS datetime)
            ELSE bo.u_upickrdt
        END AS pronta_picking_em
    FROM dbo.bo bo WITH (NOLOCK)
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO
GO


/* ========== 24 / 039_alter_views_excluir_pronta_picking.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 039_alter_views_excluir_pronta_picking.sql
-- Ambiente: UAT / teste; Produção só no GO formal
-- Exclui BO.u_pickrdy = 1 da procura aberta / rastreio / linhas de trabalho.
-- (A lista de picking lê view_HCA_encomendas_abertas com filtro pronta_picking = 1.)
-- =============================================================================

CREATE OR ALTER VIEW dbo.view_HCA_encomenda_linhas
AS
SELECT
    bi.bostamp,
    bi.bistamp,
    bo.obrano,
    bo.ndos,
    bo.nmdos,
    bo.dataobra,
    bo.ousrhora,
    ISNULL(bo.fechada, 0) AS fecho,
    CAST(ISNULL(bo.u_pickrdy, 0) AS bit) AS pronta_picking,
    bo.no AS cliente_no,
    bo.estab AS cliente_estab,
    LTRIM(RTRIM(bo.nome)) AS cliente_nome,

    LTRIM(RTRIM(bi.ref)) AS ref,
    LTRIM(RTRIM(bi.design)) AS design,
    LTRIM(RTRIM(bi.cor)) AS cor,
    LTRIM(RTRIM(ISNULL(bi.unidade, ''))) AS unidade,

    bi.qtt AS quantidade_atual,
    bi.qtt2 AS quantidade_fornecida,
    bi.u_qttorig AS quantidade_original_campo,
    ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) AS quantidade_original_considerada,
    (ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) - bi.qtt2) AS quantidade_por_satisfazer,

    bi.edebito AS preco_unitario,
    bi.u_prcorig AS preco_original_campo,

    bi.u_qtdaut AS quantidade_autorizada,
    LTRIM(RTRIM(bi.u_qtdautur)) AS quantidade_autorizada_por,
    bi.u_qtdautdt AS quantidade_autorizada_em,

    ISNULL(st.stock, 0) AS stock_disponivel,

    bi.usrinis,
    bi.usrdata,
    bi.usrhora
FROM dbo.bi bi WITH (NOLOCK)
INNER JOIN dbo.bo bo WITH (NOLOCK)
    ON bo.bostamp = bi.bostamp
LEFT JOIN dbo.st st WITH (NOLOCK)
    ON LTRIM(RTRIM(st.ref)) = LTRIM(RTRIM(bi.ref));
GO

CREATE OR ALTER VIEW dbo.view_HCA_rastreio_artigos
AS
SELECT
    agg.ref,
    agg.design,
    agg.total_linhas,
    agg.total_encomendas,
    agg.quantidade_encomendada_total,
    agg.quantidade_fornecida_total,
    agg.quantidade_por_satisfazer_total,
    agg.quantidade_autorizada_total,
    ISNULL(st.stock, 0) AS stock_disponivel,
    CASE WHEN ISNULL(st.stock, 0) <= 0 THEN 1 ELSE 0 END AS em_rutura
FROM (
    SELECT
        LTRIM(RTRIM(bi.ref)) AS ref,
        MAX(LTRIM(RTRIM(bi.design))) AS design,
        COUNT(bi.bistamp) AS total_linhas,
        COUNT(DISTINCT bi.bostamp) AS total_encomendas,
        SUM(ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt)) AS quantidade_encomendada_total,
        SUM(bi.qtt2) AS quantidade_fornecida_total,
        SUM(ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) - bi.qtt2) AS quantidade_por_satisfazer_total,
        SUM(bi.u_qtdaut) AS quantidade_autorizada_total
    FROM dbo.bi bi WITH (NOLOCK)
    INNER JOIN dbo.bo bo WITH (NOLOCK)
        ON bo.bostamp = bi.bostamp
    WHERE bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0
      AND ISNULL(bo.u_pickrdy, 0) = 0
      AND (ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0
    GROUP BY
        LTRIM(RTRIM(bi.ref))
) agg
LEFT JOIN dbo.st st WITH (NOLOCK)
    ON LTRIM(RTRIM(st.ref)) = agg.ref;
GO

CREATE OR ALTER VIEW dbo.view_HCA_artigo_encomendas
AS
SELECT
    bi.bistamp,
    bi.bostamp,
    LTRIM(RTRIM(bi.ref)) AS ref,
    LTRIM(RTRIM(bi.design)) AS design,

    bo.obrano,
    bo.ndos,
    bo.nmdos,
    bo.dataobra,
    bo.ousrhora,
    ISNULL(bo.fechada, 0) AS fecho,

    bo.no AS cliente_no,
    bo.estab AS cliente_estab,
    LTRIM(RTRIM(bo.nome)) AS cliente_nome,

    bi.qtt AS quantidade_atual,
    bi.qtt2 AS quantidade_fornecida,
    bi.u_qttorig AS quantidade_original_campo,
    ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) AS quantidade_pedida,
    (ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) - bi.qtt2) AS quantidade_por_satisfazer,

    bi.u_qtdaut AS quantidade_autorizada,
    LTRIM(RTRIM(bi.u_qtdautur)) AS quantidade_autorizada_por,
    bi.u_qtdautdt AS quantidade_autorizada_em,

    ISNULL(st.stock, 0) AS stock_disponivel
FROM dbo.bi bi WITH (NOLOCK)
INNER JOIN dbo.bo bo WITH (NOLOCK)
    ON bo.bostamp = bi.bostamp
LEFT JOIN dbo.st st WITH (NOLOCK)
    ON LTRIM(RTRIM(st.ref)) = LTRIM(RTRIM(bi.ref))
WHERE bo.ndos = 1
  AND ISNULL(bo.fechada, 0) = 0
  AND ISNULL(bo.u_pickrdy, 0) = 0
  AND (ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;
GO
GO


/* ========== 25 / 040_alter_sp_HCA_marcar_pronta_picking_linhas_zero.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 040_alter_sp_HCA_marcar_pronta_picking_linhas_zero.sql
-- Ambiente: UAT / teste; Produção só no GO formal
-- =============================================================================
-- Ao marcar pronta (@pronta = 1):
--   - Se existirem linhas abertas com u_qtdaut = 0 e @confirmar_linhas_zero = 0
--     → erro LINHAS_SEM_AUTORIZACAO (UI pede confirmação).
--   - Se confirmado: nas linhas com u_qtdaut = 0,
--       u_qttorig ← qtt (só se u_qttorig ainda = 0, RN-020),
--       qtt ← u_qtdaut, ettdeb recalculado.
-- Depois marca BO.u_pickrdy*.
-- =============================================================================

CREATE OR ALTER PROCEDURE dbo.sp_HCA_marcar_pronta_picking
    @bostamp                varchar(25),
    @pronta                 bit,
    @usrlogin               varchar(100),
    @usrinis                varchar(3) = NULL,
    @confirmar_linhas_zero  bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN
        RAISERROR(N'bostamp obrigatório.', 16, 1);
        RETURN;
    END;

    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN
        RAISERROR(N'usrlogin obrigatório.', 16, 1);
        RETURN;
    END;

    DECLARE
        @agora datetime = GETDATE(),
        @usrdata datetime,
        @usrhora varchar(8),
        @usrinis_n varchar(3),
        @linhas_zero int = 0;

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = 1
          AND ISNULL(bo.fechada, 0) = 0
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'Encomenda não encontrada ou documento fechado/série inválida.', 16, 1);
        RETURN;
    END;

    -- Só ao marcar como pronta: validar / aplicar linhas com autorizada = 0
    IF ISNULL(@pronta, 0) = 1
    BEGIN
        SELECT @linhas_zero = COUNT(1)
        FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND ISNULL(bi.u_qtdaut, 0) = 0
          AND (ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;

        IF @linhas_zero > 0 AND ISNULL(@confirmar_linhas_zero, 0) = 0
        BEGIN
            ROLLBACK;
            RAISERROR(
                N'LINHAS_SEM_AUTORIZACAO: Existem linhas com quantidade autorizada a 0. Confirme para avançar.',
                16,
                1);
            RETURN;
        END;

        IF @linhas_zero > 0 AND ISNULL(@confirmar_linhas_zero, 0) = 1
        BEGIN
            -- Mesma regra da 1.ª autorização: preservar qtt em u_qttorig (se ainda 0), depois qtt ← u_qtdaut
            UPDATE bi
            SET
                u_qttorig = CASE
                    WHEN ISNULL(bi.u_qttorig, 0) = 0 THEN bi.qtt
                    ELSE bi.u_qttorig
                END,
                qtt = bi.u_qtdaut,
                ettdeb = ROUND(bi.u_qtdaut * bi.edebito, 2),
                usrinis = @usrinis_n,
                usrdata = @usrdata,
                usrhora = @usrhora
            FROM dbo.bi bi
            WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
              AND ISNULL(bi.u_qtdaut, 0) = 0
              AND (ISNULL(NULLIF(bi.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;
        END;
    END;

    UPDATE dbo.bo
    SET
        u_pickrdy = ISNULL(@pronta, 0),
        u_upickrdr = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
        u_upickrdt = @agora,
        usrinis = @usrinis_n,
        usrdata = @usrdata,
        usrhora = @usrhora
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT
        bo.bostamp,
        CAST(ISNULL(bo.u_pickrdy, 0) AS bit) AS pronta_picking,
        LTRIM(RTRIM(bo.u_upickrdr)) AS pronta_picking_por,
        CASE
            WHEN YEAR(bo.u_upickrdt) < 1950 THEN CAST(NULL AS datetime)
            ELSE bo.u_upickrdt
        END AS pronta_picking_em
    FROM dbo.bo bo WITH (NOLOCK)
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO
GO


/* ========== 26 / 041_migrate_user_fields_bi2_bo3.sql ========== */
-- =============================================================================
-- Liliana & SerÃ³dio â€” Portal LogÃ­stico
-- Script: 041_migrate_user_fields_bi2_bo3.sql
-- Ambiente: UAT / teste; ProduÃ§Ã£o sÃ³ no GO formal
-- =============================================================================
-- Campos de utilizador passam das tabelas base para extensÃµes PHC:
--   BI.*  â†’ BI2.*   (u_qtdaut, u_qtdautur, u_qtdautdt, u_qttorig, u_prcorig)
--   BO.*  â†’ BO3.*   (u_pickrdy, u_pickrdr, u_pickrdt)  [antes u_upickrdr / u_upickrdt]
-- PrÃ©-requisito: campos criados no Framework em BI2 / BO3 + Atualizar a Tabela.
-- =============================================================================

/* ---------- Views ---------- */

CREATE OR ALTER VIEW dbo.view_HCA_encomendas_abertas
AS
SELECT
    bo.bostamp,
    bo.obrano,
    bo.ndos,
    bo.nmdos,
    bo.dataobra,
    bo.ousrhora,
    bo.no AS cliente_no,
    bo.estab AS cliente_estab,
    LTRIM(RTRIM(bo.nome)) AS cliente_nome,

    COUNT(bi.bistamp) AS total_linhas,
    SUM(ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt)) AS quantidade_original_total,
    SUM(bi.qtt) AS quantidade_atual_total,
    SUM(bi.qtt2) AS quantidade_fornecida_total,
    SUM(ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) AS quantidade_restante_total,
    SUM(ISNULL(bi2.u_qtdaut, 0)) AS quantidade_autorizada_total,

    CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
    LTRIM(RTRIM(ISNULL(bo3.u_pickrdr, ''))) AS pronta_picking_por,
    CASE
        WHEN bo3.u_pickrdt IS NULL OR YEAR(bo3.u_pickrdt) < 1950 THEN CAST(NULL AS datetime)
        ELSE bo3.u_pickrdt
    END AS pronta_picking_em,
    CAST(ISNULL(bo3.u_urgente, 0) AS bit) AS urgente
FROM dbo.bo bo WITH (NOLOCK)
INNER JOIN dbo.bi bi WITH (NOLOCK)
    ON bi.bostamp = bo.bostamp
LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
    ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
    ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
WHERE bo.ndos = 1
  AND ISNULL(bo.fechada, 0) = 0
  AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0
GROUP BY
    bo.bostamp,
    bo.obrano,
    bo.ndos,
    bo.nmdos,
    bo.dataobra,
    bo.ousrhora,
    bo.no,
    bo.estab,
    bo.nome,
    bo3.u_pickrdy,
    bo3.u_pickrdr,
    bo3.u_pickrdt,
    bo3.u_urgente;
GO

CREATE OR ALTER VIEW dbo.view_HCA_encomenda_linhas
AS
SELECT
    bi.bostamp,
    bi.bistamp,
    bo.obrano,
    bo.ndos,
    bo.nmdos,
    bo.dataobra,
    bo.ousrhora,
    ISNULL(bo.fechada, 0) AS fecho,
    CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
    CAST(ISNULL(bo3.u_urgente, 0) AS bit) AS urgente,
    bo.no AS cliente_no,
    bo.estab AS cliente_estab,
    LTRIM(RTRIM(bo.nome)) AS cliente_nome,

    LTRIM(RTRIM(bi.ref)) AS ref,
    LTRIM(RTRIM(bi.design)) AS design,
    -- Liliana: cor operacional em BI.u_cor (BI.cor nativo costuma vir vazio)
    LTRIM(RTRIM(COALESCE(
        NULLIF(LTRIM(RTRIM(ISNULL(bi.cor, ''))), ''),
        NULLIF(LTRIM(RTRIM(ISNULL(bi.u_cor, ''))), ''),
        ''
    ))) AS cor,
    LTRIM(RTRIM(ISNULL(bi.unidade, ''))) AS unidade,

    bi.qtt AS quantidade_atual,
    bi.qtt2 AS quantidade_fornecida,
    ISNULL(bi2.u_qttorig, 0) AS quantidade_original_campo,
    ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) AS quantidade_original_considerada,
    (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) AS quantidade_por_satisfazer,

    bi.edebito AS preco_unitario,
    ISNULL(bi2.u_prcorig, 0) AS preco_original_campo,

    ISNULL(bi2.u_qtdaut, 0) AS quantidade_autorizada,
    LTRIM(RTRIM(ISNULL(bi2.u_qtdautur, ''))) AS quantidade_autorizada_por,
    bi2.u_qtdautdt AS quantidade_autorizada_em,

    ISNULL(st.stock, 0) AS stock_disponivel,

    bi.usrinis,
    bi.usrdata,
    bi.usrhora
FROM dbo.bi bi WITH (NOLOCK)
INNER JOIN dbo.bo bo WITH (NOLOCK)
    ON bo.bostamp = bi.bostamp
LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
    ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
    ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
LEFT JOIN dbo.st st WITH (NOLOCK)
    ON LTRIM(RTRIM(st.ref)) = LTRIM(RTRIM(bi.ref));
GO

CREATE OR ALTER VIEW dbo.view_HCA_rastreio_artigos
AS
SELECT
    agg.ref,
    agg.design,
    agg.total_linhas,
    agg.total_encomendas,
    agg.quantidade_encomendada_total,
    agg.quantidade_fornecida_total,
    agg.quantidade_por_satisfazer_total,
    agg.quantidade_autorizada_total,
    ISNULL(st.stock, 0) AS stock_disponivel,
    CASE WHEN ISNULL(st.stock, 0) <= 0 THEN 1 ELSE 0 END AS em_rutura
FROM (
    SELECT
        LTRIM(RTRIM(bi.ref)) AS ref,
        MAX(LTRIM(RTRIM(bi.design))) AS design,
        COUNT(bi.bistamp) AS total_linhas,
        COUNT(DISTINCT bi.bostamp) AS total_encomendas,
        SUM(ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt)) AS quantidade_encomendada_total,
        SUM(bi.qtt2) AS quantidade_fornecida_total,
        SUM(ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) AS quantidade_por_satisfazer_total,
        SUM(ISNULL(bi2.u_qtdaut, 0)) AS quantidade_autorizada_total
    FROM dbo.bi bi WITH (NOLOCK)
    INNER JOIN dbo.bo bo WITH (NOLOCK)
        ON bo.bostamp = bi.bostamp
    LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
        ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0
      AND ISNULL(bo3.u_pickrdy, 0) = 0
      AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0
    GROUP BY
        LTRIM(RTRIM(bi.ref))
) agg
LEFT JOIN dbo.st st WITH (NOLOCK)
    ON LTRIM(RTRIM(st.ref)) = agg.ref;
GO

CREATE OR ALTER VIEW dbo.view_HCA_artigo_encomendas
AS
SELECT
    bi.bistamp,
    bi.bostamp,
    LTRIM(RTRIM(bi.ref)) AS ref,
    LTRIM(RTRIM(bi.design)) AS design,

    bo.obrano,
    bo.ndos,
    bo.nmdos,
    bo.dataobra,
    bo.ousrhora,
    ISNULL(bo.fechada, 0) AS fecho,

    bo.no AS cliente_no,
    bo.estab AS cliente_estab,
    LTRIM(RTRIM(bo.nome)) AS cliente_nome,

    bi.qtt AS quantidade_atual,
    bi.qtt2 AS quantidade_fornecida,
    ISNULL(bi2.u_qttorig, 0) AS quantidade_original_campo,
    ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) AS quantidade_pedida,
    (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) AS quantidade_por_satisfazer,

    ISNULL(bi2.u_qtdaut, 0) AS quantidade_autorizada,
    LTRIM(RTRIM(ISNULL(bi2.u_qtdautur, ''))) AS quantidade_autorizada_por,
    bi2.u_qtdautdt AS quantidade_autorizada_em,

    ISNULL(st.stock, 0) AS stock_disponivel
FROM dbo.bi bi WITH (NOLOCK)
INNER JOIN dbo.bo bo WITH (NOLOCK)
    ON bo.bostamp = bi.bostamp
LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
    ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
    ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
LEFT JOIN dbo.st st WITH (NOLOCK)
    ON LTRIM(RTRIM(st.ref)) = LTRIM(RTRIM(bi.ref))
WHERE bo.ndos = 1
  AND ISNULL(bo.fechada, 0) = 0
  AND ISNULL(bo3.u_pickrdy, 0) = 0
  AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;
GO

/* ---------- SP: quantidade autorizada ---------- */

CREATE OR ALTER PROCEDURE dbo.sp_HCA_atualizar_qtd_autorizada
    @bistamp                   varchar(25),
    @quantidade_autorizada     numeric(16, 2),
    @usrlogin                  varchar(100),
    @valor_anterior_esperado   numeric(16, 2) = NULL,
    @permitir_acima_stock      bit = 0,
    @usrinis                   varchar(3) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bistamp IS NULL OR LTRIM(RTRIM(@bistamp)) = ''
    BEGIN
        RAISERROR(N'bistamp obrigatÃ³rio.', 16, 1);
        RETURN;
    END;

    IF @quantidade_autorizada IS NULL OR @quantidade_autorizada < 0
    BEGIN
        RAISERROR(N'quantidade_autorizada invÃ¡lida.', 16, 1);
        RETURN;
    END;

    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN
        RAISERROR(N'usrlogin obrigatÃ³rio.', 16, 1);
        RETURN;
    END;

    DECLARE
        @ref varchar(18),
        @bostamp varchar(25),
        @u_qtdaut_atual numeric(16, 2),
        @u_qtdautur_atual varchar(100),
        @u_qttorig_atual numeric(16, 2),
        @qtt_atual numeric(16, 2),
        @edebito_atual numeric(16, 2),
        @primeira_autorizacao bit,
        @stock numeric(16, 2),
        @soma_outras numeric(16, 2),
        @agora datetime = GETDATE(),
        @usrdata datetime,
        @usrhora varchar(8),
        @usrinis_n varchar(3);

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);

    BEGIN TRAN;

    SELECT
        @ref = LTRIM(RTRIM(bi.ref)),
        @bostamp = bi.bostamp,
        @u_qtdaut_atual = ISNULL(bi2.u_qtdaut, 0),
        @u_qtdautur_atual = ISNULL(bi2.u_qtdautur, ''),
        @u_qttorig_atual = ISNULL(bi2.u_qttorig, 0),
        @qtt_atual = bi.qtt,
        @edebito_atual = bi.edebito
    FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    WHERE bi.bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT
      AND bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0;

    IF @ref IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Linha nÃ£o encontrada ou documento fechado/sÃ©rie invÃ¡lida.', 16, 1);
        RETURN;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bi2 WITH (UPDLOCK, ROWLOCK)
        WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT
    )
    BEGIN
        INSERT INTO dbo.bi2 (bi2stamp)
        VALUES (@bistamp);
    END;

    IF @valor_anterior_esperado IS NOT NULL AND @u_qtdaut_atual <> @valor_anterior_esperado
    BEGIN
        ROLLBACK;
        RAISERROR(N'Conflito de concorrÃªncia na quantidade autorizada.', 16, 1);
        RETURN;
    END;

    SET @primeira_autorizacao = CASE
        WHEN LTRIM(RTRIM(ISNULL(@u_qtdautur_atual, ''))) = '' THEN 1
        ELSE 0
    END;

    SELECT @stock = ISNULL(st.stock, 0)
    FROM dbo.st st WITH (UPDLOCK, ROWLOCK)
    WHERE LTRIM(RTRIM(st.ref)) COLLATE DATABASE_DEFAULT = @ref COLLATE DATABASE_DEFAULT;

    SET @stock = ISNULL(@stock, 0);

    SELECT @soma_outras = ISNULL(SUM(ISNULL(bi2.u_qtdaut, 0)), 0)
    FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bo bo WITH (NOLOCK)
        ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    WHERE LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT = @ref COLLATE DATABASE_DEFAULT
      AND bi.bistamp COLLATE DATABASE_DEFAULT <> @bistamp COLLATE DATABASE_DEFAULT
      AND bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0
      AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;

    -- Soma > ST.stock → erro, salvo @permitir_acima_stock = 1
    IF ISNULL(@permitir_acima_stock, 0) = 0
       AND (@soma_outras + @quantidade_autorizada) > @stock
    BEGIN
        ROLLBACK;
        RAISERROR(N'Stock insuficiente: quantidades autorizadas excede o stock existente.', 16, 1);
        RETURN;
    END;

    IF @primeira_autorizacao = 1
    BEGIN
        -- Original = quantidade inicial encomendada; grava uma vez e nunca sobrescreve.
        UPDATE dbo.bi2
        SET u_qttorig = CASE
            WHEN ISNULL(u_qttorig, 0) = 0 THEN @qtt_atual
            ELSE u_qttorig
        END
        WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

        UPDATE dbo.bi
        SET
            qtt = @quantidade_autorizada,
            ettdeb = ROUND(@quantidade_autorizada * @edebito_atual, 2),
            usrinis = @usrinis_n,
            usrdata = @usrdata,
            usrhora = @usrhora
        WHERE bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

        UPDATE dbo.bo
        SET
            usrinis = @usrinis_n,
            usrdata = @usrdata,
            usrhora = @usrhora
        WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
    END;

    UPDATE dbo.bi2
    SET
        u_qtdaut = @quantidade_autorizada,
        u_qtdautur = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
        u_qtdautdt = @agora
    WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT
        bi.bistamp,
        bi.bostamp,
        LTRIM(RTRIM(bi.ref)) AS ref,
        ISNULL(bi2.u_qtdaut, 0) AS quantidade_autorizada,
        LTRIM(RTRIM(ISNULL(bi2.u_qtdautur, ''))) AS quantidade_autorizada_por,
        bi2.u_qtdautdt AS quantidade_autorizada_em,
        bi.qtt AS quantidade_atual,
        ISNULL(bi2.u_qttorig, 0) AS quantidade_original_campo,
        ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) AS quantidade_original_considerada,
        bi.qtt2 AS quantidade_fornecida,
        @stock AS stock_disponivel,
        (@soma_outras + @quantidade_autorizada) AS soma_autorizada_artigo,
        @primeira_autorizacao AS primeira_autorizacao
    FROM dbo.bi bi WITH (NOLOCK)
    LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    WHERE bi.bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;
END;
GO

/* ---------- SP: linha qtt / preÃ§o ---------- */

CREATE OR ALTER PROCEDURE dbo.sp_HCA_atualizar_linha_qtt_preco
    @bistamp              varchar(25),
    @quantidade           numeric(16, 2) = NULL,
    @preco                numeric(16, 2) = NULL,
    @usrinis              varchar(3),
    @qtt_anterior_esperado   numeric(16, 2) = NULL,
    @preco_anterior_esperado numeric(16, 2) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bistamp IS NULL OR LTRIM(RTRIM(@bistamp)) = ''
    BEGIN
        RAISERROR(N'bistamp obrigatÃ³rio.', 16, 1);
        RETURN;
    END;

    IF @quantidade IS NULL AND @preco IS NULL
    BEGIN
        RAISERROR(N'Indicar quantidade e/ou preÃ§o.', 16, 1);
        RETURN;
    END;

    IF @usrinis IS NULL OR LTRIM(RTRIM(@usrinis)) = ''
    BEGIN
        RAISERROR(N'usrinis obrigatÃ³rio.', 16, 1);
        RETURN;
    END;

    DECLARE
        @bostamp varchar(25),
        @qtt_atual numeric(16, 2),
        @edebito_atual numeric(16, 2),
        @u_qttorig numeric(16, 2),
        @u_prcorig numeric(16, 2),
        @qtt_nova numeric(16, 2),
        @edebito_novo numeric(16, 2),
        @ettdeb_novo numeric(16, 2),
        @agora datetime = GETDATE(),
        @usrdata datetime,
        @usrhora varchar(8);

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);

    BEGIN TRAN;

    SELECT
        @bostamp = bi.bostamp,
        @qtt_atual = bi.qtt,
        @edebito_atual = bi.edebito,
        @u_qttorig = ISNULL(bi2.u_qttorig, 0),
        @u_prcorig = ISNULL(bi2.u_prcorig, 0)
    FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        ON bo.bostamp = bi.bostamp
    LEFT JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    WHERE bi.bistamp = @bistamp
      AND bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0;

    IF @bostamp IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Linha de encomenda nÃ£o encontrada ou documento fechado/sÃ©rie invÃ¡lida.', 16, 1);
        RETURN;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bi2 WITH (UPDLOCK, ROWLOCK)
        WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT
    )
        INSERT INTO dbo.bi2 (bi2stamp) VALUES (@bistamp);

    IF @qtt_anterior_esperado IS NOT NULL AND @qtt_atual <> @qtt_anterior_esperado
    BEGIN
        ROLLBACK;
        RAISERROR(N'Conflito de concorrÃªncia na quantidade (valor anterior diferente).', 16, 1);
        RETURN;
    END;

    IF @preco_anterior_esperado IS NOT NULL AND @edebito_atual <> @preco_anterior_esperado
    BEGIN
        ROLLBACK;
        RAISERROR(N'Conflito de concorrÃªncia no preÃ§o (valor anterior diferente).', 16, 1);
        RETURN;
    END;

    SET @qtt_nova = ISNULL(@quantidade, @qtt_atual);
    SET @edebito_novo = ISNULL(@preco, @edebito_atual);

    IF @quantidade IS NOT NULL AND ISNULL(@u_qttorig, 0) = 0
        SET @u_qttorig = @qtt_atual;

    IF @preco IS NOT NULL AND ISNULL(@u_prcorig, 0) = 0
        SET @u_prcorig = @edebito_atual;

    SET @ettdeb_novo = ROUND(@qtt_nova * @edebito_novo, 2);

    UPDATE dbo.bi
    SET
        qtt = @qtt_nova,
        edebito = @edebito_novo,
        ettdeb = @ettdeb_novo,
        usrinis = LEFT(LTRIM(RTRIM(@usrinis)), 3),
        usrdata = @usrdata,
        usrhora = @usrhora
    WHERE bistamp = @bistamp;

    UPDATE dbo.bi2
    SET
        u_qttorig = @u_qttorig,
        u_prcorig = @u_prcorig
    WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

    UPDATE dbo.bo
    SET
        usrinis = LEFT(LTRIM(RTRIM(@usrinis)), 3),
        usrdata = @usrdata,
        usrhora = @usrhora
    WHERE bostamp = @bostamp;

    COMMIT;

    SELECT
        bi.bistamp,
        bi.bostamp,
        bi.qtt AS quantidade_atual,
        ISNULL(bi2.u_qttorig, 0) AS quantidade_original_campo,
        bi.edebito AS preco_unitario,
        ISNULL(bi2.u_prcorig, 0) AS preco_original_campo,
        bi.ettdeb,
        bi.usrinis,
        bi.usrdata,
        bi.usrhora
    FROM dbo.bi bi WITH (NOLOCK)
    LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    WHERE bi.bistamp = @bistamp;
END;
GO

/* ---------- SP: alocaÃ§Ã£o proporcional ---------- */

CREATE OR ALTER PROCEDURE dbo.sp_HCA_alocacao_proporcional
    @ref          varchar(18),
    @usrlogin     varchar(100),
    @simular      bit = 0,
    @disponivel   numeric(16, 2) = NULL,
    @cor          varchar(50) = NULL,
    @filtrar_cor  bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @ref IS NULL OR LTRIM(RTRIM(@ref)) = ''
    BEGIN
        RAISERROR(N'ref obrigatÃ³ria.', 16, 1);
        RETURN;
    END;

    IF @simular = 0 AND (@usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = '')
    BEGIN
        RAISERROR(N'usrlogin obrigatÃ³rio para gravar.', 16, 1);
        RETURN;
    END;

    DECLARE
        @ref_n varchar(18) = LTRIM(RTRIM(@ref)),
        @cor_n varchar(50) = LTRIM(RTRIM(ISNULL(@cor, ''))),
        @stock numeric(16, 2),
        @disponivel_usado numeric(16, 2),
        @R numeric(16, 4),
        @sobra int,
        @agora datetime = GETDATE();

    IF OBJECT_ID('tempdb..#linhas') IS NOT NULL
        DROP TABLE #linhas;

    CREATE TABLE #linhas (
        bistamp varchar(25) COLLATE DATABASE_DEFAULT NOT NULL PRIMARY KEY,
        bostamp varchar(25) COLLATE DATABASE_DEFAULT NOT NULL,
        dataobra datetime NULL,
        obrano int NULL,
        restante numeric(16, 4) NOT NULL,
        bruto numeric(16, 8) NOT NULL DEFAULT 0,
        auth_floor int NOT NULL DEFAULT 0,
        frac numeric(16, 8) NOT NULL DEFAULT 0,
        auth_final int NOT NULL DEFAULT 0,
        rn int NULL,
        primeira bit NOT NULL DEFAULT 0
    );

    BEGIN TRAN;

    SELECT @stock = ISNULL(st.stock, 0)
    FROM dbo.st st WITH (UPDLOCK, ROWLOCK)
    WHERE LTRIM(RTRIM(st.ref)) COLLATE DATABASE_DEFAULT
        = @ref_n COLLATE DATABASE_DEFAULT;

    SET @stock = ISNULL(@stock, 0);

    IF @disponivel IS NULL
        SET @disponivel_usado = @stock;
    ELSE IF @disponivel < 0
        SET @disponivel_usado = 0;
    ELSE
        SET @disponivel_usado = @disponivel;

    INSERT INTO #linhas (bistamp, bostamp, dataobra, obrano, restante, primeira)
    SELECT
        bi.bistamp,
        bi.bostamp,
        bo.dataobra,
        bo.obrano,
        (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2),
        CASE WHEN LTRIM(RTRIM(ISNULL(bi2.u_qtdautur, ''))) = '' THEN 1 ELSE 0 END
    FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
        ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
          = @ref_n COLLATE DATABASE_DEFAULT
      AND bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0
      AND ISNULL(bo3.u_pickrdy, 0) = 0
      AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0
      AND (
            @filtrar_cor = 0
         OR LTRIM(RTRIM(COALESCE(
                NULLIF(LTRIM(RTRIM(ISNULL(bi.cor, ''))), ''),
                NULLIF(LTRIM(RTRIM(ISNULL(bi.u_cor, ''))), ''),
                ''
            ))) COLLATE DATABASE_DEFAULT
            = @cor_n COLLATE DATABASE_DEFAULT
          );

    SELECT @R = ISNULL(SUM(restante), 0) FROM #linhas;

    IF @R = 0 OR @disponivel_usado <= 0
    BEGIN
        UPDATE #linhas SET auth_final = 0, bruto = 0, auth_floor = 0, frac = 0;
    END
    ELSE
    BEGIN
        UPDATE #linhas
        SET
            bruto = CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R),
            auth_floor = FLOOR(CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R)),
            frac = (CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R))
                   - FLOOR(CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R));

        UPDATE #linhas SET auth_final = auth_floor;

        SELECT @sobra = CAST(FLOOR(@disponivel_usado) AS int) - ISNULL(SUM(auth_floor), 0)
        FROM #linhas;

        ;WITH ranked AS (
            SELECT
                bistamp,
                ROW_NUMBER() OVER (
                    ORDER BY frac DESC, dataobra ASC, obrano ASC, bistamp ASC
                ) AS rn
            FROM #linhas
        )
        UPDATE l
        SET
            l.rn = r.rn,
            l.auth_final = CASE
                WHEN r.rn <= @sobra THEN l.auth_floor + 1
                ELSE l.auth_floor
            END
        FROM #linhas l
        INNER JOIN ranked r ON r.bistamp = l.bistamp;

        UPDATE #linhas
        SET auth_final = CASE
            WHEN auth_final > FLOOR(restante) THEN FLOOR(restante)
            ELSE auth_final
        END;
    END;


    IF @simular = 0
    BEGIN
        INSERT INTO dbo.bi2 (bi2stamp)
        SELECT l.bistamp
        FROM #linhas l
        WHERE NOT EXISTS (
            SELECT 1 FROM dbo.bi2 bi2
            WHERE bi2.bi2stamp COLLATE DATABASE_DEFAULT = l.bistamp COLLATE DATABASE_DEFAULT
        );

        -- 1) preservar qtt em bi2.u_qttorig (antes de alterar qtt)
        UPDATE bi2
        SET u_qttorig = bi.qtt
        FROM dbo.bi2 bi2
        INNER JOIN #linhas l
            ON l.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
        INNER JOIN dbo.bi bi
            ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
        WHERE l.primeira = 1
          AND ISNULL(bi2.u_qttorig, 0) = 0;

        -- 2) qtt <- auth_final
        UPDATE bi
        SET
            qtt = l.auth_final,
            ettdeb = ROUND(l.auth_final * bi.edebito, 2),
            usrinis = LEFT(LTRIM(RTRIM(@usrlogin)), 3),
            usrdata = CAST(@agora AS date),
            usrhora = CONVERT(varchar(8), @agora, 108)
        FROM dbo.bi bi
        INNER JOIN #linhas l
            ON l.bistamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE l.primeira = 1;

        -- 3) u_qtdaut*
        UPDATE bi2
        SET
            u_qtdaut = l.auth_final,
            u_qtdautur = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
            u_qtdautdt = @agora
        FROM dbo.bi2 bi2
        INNER JOIN #linhas l
            ON l.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT;
    END;

    COMMIT;

    SELECT
        @ref_n AS ref,
        @stock AS stock_disponivel,
        @disponivel_usado AS disponivel_usado,
        @simular AS simular,
        ISNULL(SUM(auth_final), 0) AS soma_proposta
    FROM #linhas;

    SELECT
        l.bistamp,
        l.bostamp,
        l.obrano,
        l.dataobra,
        l.restante AS quantidade_por_satisfazer,
        l.bruto,
        l.auth_final AS quantidade_proposta
    FROM #linhas l
    ORDER BY l.dataobra ASC, l.obrano ASC, l.bistamp ASC;
END;
GO

/* ---------- SP: marcar pronta picking ---------- */

CREATE OR ALTER PROCEDURE dbo.sp_HCA_marcar_pronta_picking
    @bostamp                varchar(25),
    @pronta                 bit,
    @usrlogin               varchar(100),
    @usrinis                varchar(3) = NULL,
    @confirmar_linhas_zero  bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN
        RAISERROR(N'bostamp obrigatório.', 16, 1);
        RETURN;
    END;

    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN
        RAISERROR(N'usrlogin obrigatório.', 16, 1);
        RETURN;
    END;

    DECLARE
        @agora datetime = GETDATE(),
        @usrdata datetime,
        @usrhora varchar(8),
        @usrinis_n varchar(3),
        @linhas_zero int = 0;

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = 1
          AND ISNULL(bo.fechada, 0) = 0
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'Encomenda não encontrada ou documento fechado/série inválida.', 16, 1);
        RETURN;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
        WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
    )
        INSERT INTO dbo.bo3 (bo3stamp) VALUES (@bostamp);

    IF ISNULL(@pronta, 0) = 1
    BEGIN
        SELECT @linhas_zero = COUNT(1)
        FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
        LEFT JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND ISNULL(bi2.u_qtdaut, 0) = 0
          AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;

        IF @linhas_zero > 0 AND ISNULL(@confirmar_linhas_zero, 0) = 0
        BEGIN
            ROLLBACK;
            RAISERROR(
                N'LINHAS_SEM_AUTORIZACAO: Existem linhas com quantidade autorizada a 0. Confirme para avançar.',
                16,
                1);
            RETURN;
        END;

        IF @linhas_zero > 0 AND ISNULL(@confirmar_linhas_zero, 0) = 1
        BEGIN
            INSERT INTO dbo.bi2 (bi2stamp)
            SELECT bi.bistamp
            FROM dbo.bi bi
            WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
              AND NOT EXISTS (
                  SELECT 1 FROM dbo.bi2 bi2
                  WHERE bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
              );

            UPDATE bi2
            SET u_qttorig = CASE
                WHEN ISNULL(bi2.u_qttorig, 0) = 0 THEN bi.qtt
                ELSE bi2.u_qttorig
            END
            FROM dbo.bi2 bi2
            INNER JOIN dbo.bi bi
                ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
            WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
              AND ISNULL(bi2.u_qtdaut, 0) = 0
              AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;

            UPDATE bi
            SET
                qtt = ISNULL(bi2.u_qtdaut, 0),
                ettdeb = ROUND(ISNULL(bi2.u_qtdaut, 0) * bi.edebito, 2),
                usrinis = @usrinis_n,
                usrdata = @usrdata,
                usrhora = @usrhora
            FROM dbo.bi bi
            INNER JOIN dbo.bi2 bi2
                ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
            WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
              AND ISNULL(bi2.u_qtdaut, 0) = 0
              AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;
        END;
    END;
    ELSE
    BEGIN
        -- Cancelar picking: restaurar quantidades ao estado antes das autorizações.
        INSERT INTO dbo.bi2 (bi2stamp)
        SELECT bi.bistamp
        FROM dbo.bi bi
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND NOT EXISTS (
              SELECT 1 FROM dbo.bi2 bi2
              WHERE bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
          );

        UPDATE bi
        SET
            qtt = bi2.u_qttorig,
            ettdeb = ROUND(bi2.u_qttorig * bi.edebito, 2),
            usrinis = @usrinis_n,
            usrdata = @usrdata,
            usrhora = @usrhora
        FROM dbo.bi bi
        INNER JOIN dbo.bi2 bi2
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND ISNULL(bi2.u_qttorig, 0) > 0;

        UPDATE bi2
        SET
            u_qtdaut = 0,
            u_qtdautur = '',
            u_qtdautdt = CAST('19000101' AS datetime)
        FROM dbo.bi2 bi2
        INNER JOIN dbo.bi bi
            ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
    END;

    UPDATE dbo.bo3
    SET
        u_pickrdy = ISNULL(@pronta, 0),
        u_pickrdr = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
        u_pickrdt = @agora
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    UPDATE dbo.bo
    SET
        usrinis = @usrinis_n,
        usrdata = @usrdata,
        usrhora = @usrhora
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT
        bo.bostamp,
        CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
        LTRIM(RTRIM(ISNULL(bo3.u_pickrdr, ''))) AS pronta_picking_por,
        CASE
            WHEN bo3.u_pickrdt IS NULL OR YEAR(bo3.u_pickrdt) < 1950 THEN CAST(NULL AS datetime)
            ELSE bo3.u_pickrdt
        END AS pronta_picking_em
    FROM dbo.bo bo WITH (NOLOCK)
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
        ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO
GO


/* ========== 27 / 042_cor_efectiva_bi_u_cor.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 042_cor_efectiva_bi_u_cor.sql
-- Ambiente: UAT primeiro; Produção só no GO formal
-- =============================================================================
-- Nesta BD a cor das linhas está em BI.u_cor; BI.cor (nativo) vem vazio.
-- A vista e a SP passam a expor/filtrar a cor efectiva:
--   COALESCE(NULLIF(bi.cor,''), NULLIF(bi.u_cor,''), '')
-- =============================================================================

CREATE OR ALTER VIEW dbo.view_HCA_encomenda_linhas
AS
SELECT
    bi.bistamp,
    bi.bostamp,
    bo.obrano,
    bo.ndos,
    bo.nmdos,
    bo.dataobra,
    bo.ousrhora,
    ISNULL(bo.fechada, 0) AS fecho,
    CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
    bo.no AS cliente_no,
    bo.estab AS cliente_estab,
    LTRIM(RTRIM(bo.nome)) AS cliente_nome,

    LTRIM(RTRIM(bi.ref)) AS ref,
    LTRIM(RTRIM(bi.design)) AS design,
    LTRIM(RTRIM(COALESCE(
        NULLIF(LTRIM(RTRIM(ISNULL(bi.cor, ''))), ''),
        NULLIF(LTRIM(RTRIM(ISNULL(bi.u_cor, ''))), ''),
        ''
    ))) AS cor,
    LTRIM(RTRIM(ISNULL(bi.unidade, ''))) AS unidade,

    bi.qtt AS quantidade_atual,
    bi.qtt2 AS quantidade_fornecida,
    ISNULL(bi2.u_qttorig, 0) AS quantidade_original_campo,
    ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) AS quantidade_original_considerada,
    (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) AS quantidade_por_satisfazer,

    bi.edebito AS preco_unitario,
    ISNULL(bi2.u_prcorig, 0) AS preco_original_campo,

    ISNULL(bi2.u_qtdaut, 0) AS quantidade_autorizada,
    LTRIM(RTRIM(ISNULL(bi2.u_qtdautur, ''))) AS quantidade_autorizada_por,
    bi2.u_qtdautdt AS quantidade_autorizada_em,

    ISNULL(st.stock, 0) AS stock_disponivel,

    bi.usrinis,
    bi.usrdata,
    bi.usrhora
FROM dbo.bi bi WITH (NOLOCK)
INNER JOIN dbo.bo bo WITH (NOLOCK)
    ON bo.bostamp = bi.bostamp
LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
    ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
    ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
LEFT JOIN dbo.st st WITH (NOLOCK)
    ON LTRIM(RTRIM(st.ref)) = LTRIM(RTRIM(bi.ref));
GO
GO


/* ========== 28 / 043_create_view_HCA_cortes_quantidade.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 043_create_view_HCA_cortes_quantidade.sql
-- Ambiente: UAT primeiro; Produção só no GO formal
-- =============================================================================
-- Linhas em que, após pronta para picking OU documento fechado, a quantidade
-- original encomendada ficou acima da autorizada (corte = u_qttorig − u_qtdaut).
-- Cor efectiva: COALESCE(BI.cor, BI.u_cor) — ver 042.
-- =============================================================================

CREATE OR ALTER VIEW dbo.view_HCA_cortes_quantidade
AS
SELECT
    bi.bistamp,
    bi.bostamp,
    bo.obrano,
    bo.ndos,
    bo.dataobra,
    bo.ousrhora,
    ISNULL(bo.fechada, 0) AS fecho,
    CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
    bo.no AS cliente_no,
    bo.estab AS cliente_estab,
    LTRIM(RTRIM(bo.nome)) AS cliente_nome,

    LTRIM(RTRIM(bi.ref)) AS ref,
    LTRIM(RTRIM(bi.design)) AS design,
    LTRIM(RTRIM(COALESCE(
        NULLIF(LTRIM(RTRIM(ISNULL(bi.cor, ''))), ''),
        NULLIF(LTRIM(RTRIM(ISNULL(bi.u_cor, ''))), ''),
        ''
    ))) AS cor,
    LTRIM(RTRIM(ISNULL(bi.unidade, ''))) AS unidade,

    bi2.u_qttorig AS quantidade_original,
    bi2.u_qtdaut AS quantidade_autorizada,
    (bi2.u_qttorig - bi2.u_qtdaut) AS quantidade_nao_autorizada,
    bi.qtt2 AS quantidade_fornecida
FROM dbo.bi bi WITH (NOLOCK)
INNER JOIN dbo.bo bo WITH (NOLOCK)
    ON bo.bostamp = bi.bostamp
INNER JOIN dbo.bi2 bi2 WITH (NOLOCK)
    ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
    ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
WHERE bo.ndos = 1
  AND (
        ISNULL(bo3.u_pickrdy, 0) = 1
     OR ISNULL(bo.fechada, 0) = 1
      )
  AND bi2.u_qttorig > 0
  AND bi2.u_qtdaut >= 0
  AND bi2.u_qttorig > bi2.u_qtdaut;
GO
GO


/* ========== 29 / 044_add_bo3_u_urgente_views.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 044_add_bo3_u_urgente_views.sql
-- Ambiente: UAT primeiro; Produção só no GO formal
-- =============================================================================
-- Pré-requisito: BO3.u_urgente (Lógico) criado no Framework + Atualizar a Tabela.
-- =============================================================================

CREATE OR ALTER VIEW dbo.view_HCA_encomendas_abertas
AS
SELECT
    bo.bostamp,
    bo.obrano,
    bo.ndos,
    bo.nmdos,
    bo.dataobra,
    bo.ousrhora,
    bo.no AS cliente_no,
    bo.estab AS cliente_estab,
    LTRIM(RTRIM(bo.nome)) AS cliente_nome,

    COUNT(bi.bistamp) AS total_linhas,
    SUM(ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt)) AS quantidade_original_total,
    SUM(bi.qtt) AS quantidade_atual_total,
    SUM(bi.qtt2) AS quantidade_fornecida_total,
    SUM(ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) AS quantidade_restante_total,
    SUM(ISNULL(bi2.u_qtdaut, 0)) AS quantidade_autorizada_total,

    CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
    LTRIM(RTRIM(ISNULL(bo3.u_pickrdr, ''))) AS pronta_picking_por,
    CASE
        WHEN bo3.u_pickrdt IS NULL OR YEAR(bo3.u_pickrdt) < 1950 THEN CAST(NULL AS datetime)
        ELSE bo3.u_pickrdt
    END AS pronta_picking_em,
    CAST(ISNULL(bo3.u_urgente, 0) AS bit) AS urgente
FROM dbo.bo bo WITH (NOLOCK)
INNER JOIN dbo.bi bi WITH (NOLOCK)
    ON bi.bostamp = bo.bostamp
LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
    ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
    ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
WHERE bo.ndos = 1
  AND ISNULL(bo.fechada, 0) = 0
  AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0
GROUP BY
    bo.bostamp,
    bo.obrano,
    bo.ndos,
    bo.nmdos,
    bo.dataobra,
    bo.ousrhora,
    bo.no,
    bo.estab,
    bo.nome,
    bo3.u_pickrdy,
    bo3.u_pickrdr,
    bo3.u_pickrdt,
    bo3.u_urgente;
GO

CREATE OR ALTER VIEW dbo.view_HCA_encomenda_linhas
AS
SELECT
    bi.bistamp,
    bi.bostamp,
    bo.obrano,
    bo.ndos,
    bo.nmdos,
    bo.dataobra,
    bo.ousrhora,
    ISNULL(bo.fechada, 0) AS fecho,
    CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
    CAST(ISNULL(bo3.u_urgente, 0) AS bit) AS urgente,
    bo.no AS cliente_no,
    bo.estab AS cliente_estab,
    LTRIM(RTRIM(bo.nome)) AS cliente_nome,

    LTRIM(RTRIM(bi.ref)) AS ref,
    LTRIM(RTRIM(bi.design)) AS design,
    LTRIM(RTRIM(COALESCE(
        NULLIF(LTRIM(RTRIM(ISNULL(bi.cor, ''))), ''),
        NULLIF(LTRIM(RTRIM(ISNULL(bi.u_cor, ''))), ''),
        ''
    ))) AS cor,
    LTRIM(RTRIM(ISNULL(bi.unidade, ''))) AS unidade,

    bi.qtt AS quantidade_atual,
    bi.qtt2 AS quantidade_fornecida,
    ISNULL(bi2.u_qttorig, 0) AS quantidade_original_campo,
    ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) AS quantidade_original_considerada,
    (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) AS quantidade_por_satisfazer,

    bi.edebito AS preco_unitario,
    ISNULL(bi2.u_prcorig, 0) AS preco_original_campo,

    ISNULL(bi2.u_qtdaut, 0) AS quantidade_autorizada,
    LTRIM(RTRIM(ISNULL(bi2.u_qtdautur, ''))) AS quantidade_autorizada_por,
    bi2.u_qtdautdt AS quantidade_autorizada_em,

    ISNULL(st.stock, 0) AS stock_disponivel,

    bi.usrinis,
    bi.usrdata,
    bi.usrhora
FROM dbo.bi bi WITH (NOLOCK)
INNER JOIN dbo.bo bo WITH (NOLOCK)
    ON bo.bostamp = bi.bostamp
LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
    ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
    ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
LEFT JOIN dbo.st st WITH (NOLOCK)
    ON LTRIM(RTRIM(st.ref)) = LTRIM(RTRIM(bi.ref));
GO

CREATE OR ALTER VIEW dbo.view_HCA_cortes_quantidade
AS
SELECT
    bi.bistamp,
    bi.bostamp,
    bo.obrano,
    bo.ndos,
    bo.dataobra,
    bo.ousrhora,
    ISNULL(bo.fechada, 0) AS fecho,
    CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
    CAST(ISNULL(bo3.u_urgente, 0) AS bit) AS urgente,
    bo.no AS cliente_no,
    bo.estab AS cliente_estab,
    LTRIM(RTRIM(bo.nome)) AS cliente_nome,

    LTRIM(RTRIM(bi.ref)) AS ref,
    LTRIM(RTRIM(bi.design)) AS design,
    LTRIM(RTRIM(COALESCE(
        NULLIF(LTRIM(RTRIM(ISNULL(bi.cor, ''))), ''),
        NULLIF(LTRIM(RTRIM(ISNULL(bi.u_cor, ''))), ''),
        ''
    ))) AS cor,
    LTRIM(RTRIM(ISNULL(bi.unidade, ''))) AS unidade,

    bi2.u_qttorig AS quantidade_original,
    bi2.u_qtdaut AS quantidade_autorizada,
    (bi2.u_qttorig - bi2.u_qtdaut) AS quantidade_nao_autorizada,
    bi.qtt2 AS quantidade_fornecida
FROM dbo.bi bi WITH (NOLOCK)
INNER JOIN dbo.bo bo WITH (NOLOCK)
    ON bo.bostamp = bi.bostamp
INNER JOIN dbo.bi2 bi2 WITH (NOLOCK)
    ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
    ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
WHERE bo.ndos = 1
  AND (
        ISNULL(bo3.u_pickrdy, 0) = 1
     OR ISNULL(bo.fechada, 0) = 1
      )
  AND bi2.u_qttorig > 0
  AND bi2.u_qtdaut >= 0
  AND bi2.u_qttorig > bi2.u_qtdaut;
GO
GO


/* ========== 30 / 046_u_qttorig_original_inicial.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 046_u_qttorig_original_inicial.sql
-- Ambiente: UAT / teste; Produção só no GO formal
-- =============================================================================
-- 1) SP: na 1.ª autorização grava BI2.u_qttorig = qtt actual (só se ainda 0).
-- 2) Backfill: linhas abertas ainda sem autorização → u_qttorig = BI.qtt.
-- =============================================================================

/* ---------- Backfill seguro (só nunca autorizadas) ---------- */

UPDATE bi2
SET u_qttorig = bi.qtt
FROM dbo.bi2 bi2
INNER JOIN dbo.bi bi
    ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
INNER JOIN dbo.bo bo
    ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
WHERE bo.ndos = 1
  AND ISNULL(bo.fechada, 0) = 0
  AND ISNULL(bi2.u_qttorig, 0) = 0
  AND LTRIM(RTRIM(ISNULL(bi2.u_qtdautur, ''))) = '';
GO

/* ---------- SP quantidade autorizada (extracto alinhado a 041) ---------- */

CREATE OR ALTER PROCEDURE dbo.sp_HCA_atualizar_qtd_autorizada
    @bistamp                   varchar(25),
    @quantidade_autorizada     numeric(16, 2),
    @usrlogin                  varchar(100),
    @valor_anterior_esperado   numeric(16, 2) = NULL,
    @permitir_acima_stock      bit = 0,
    @usrinis                   varchar(3) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bistamp IS NULL OR LTRIM(RTRIM(@bistamp)) = ''
    BEGIN
        RAISERROR(N'bistamp obrigatório.', 16, 1);
        RETURN;
    END;

    IF @quantidade_autorizada IS NULL OR @quantidade_autorizada < 0
    BEGIN
        RAISERROR(N'quantidade_autorizada inválida.', 16, 1);
        RETURN;
    END;

    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN
        RAISERROR(N'usrlogin obrigatório.', 16, 1);
        RETURN;
    END;

    DECLARE
        @ref varchar(18),
        @bostamp varchar(25),
        @u_qtdaut_atual numeric(16, 2),
        @u_qtdautur_atual varchar(100),
        @u_qttorig_atual numeric(16, 2),
        @qtt_atual numeric(16, 2),
        @edebito_atual numeric(16, 2),
        @primeira_autorizacao bit,
        @stock numeric(16, 2),
        @soma_outras numeric(16, 2),
        @agora datetime = GETDATE(),
        @usrdata datetime,
        @usrhora varchar(8),
        @usrinis_n varchar(3);

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);

    BEGIN TRAN;

    SELECT
        @ref = LTRIM(RTRIM(bi.ref)),
        @bostamp = bi.bostamp,
        @u_qtdaut_atual = ISNULL(bi2.u_qtdaut, 0),
        @u_qtdautur_atual = ISNULL(bi2.u_qtdautur, ''),
        @u_qttorig_atual = ISNULL(bi2.u_qttorig, 0),
        @qtt_atual = bi.qtt,
        @edebito_atual = bi.edebito
    FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    WHERE bi.bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT
      AND bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0;

    IF @ref IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Linha não encontrada ou documento fechado/série inválida.', 16, 1);
        RETURN;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bi2 WITH (UPDLOCK, ROWLOCK)
        WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT
    )
    BEGIN
        INSERT INTO dbo.bi2 (bi2stamp)
        VALUES (@bistamp);
    END;

    IF @valor_anterior_esperado IS NOT NULL AND @u_qtdaut_atual <> @valor_anterior_esperado
    BEGIN
        ROLLBACK;
        RAISERROR(N'Conflito de concorrência na quantidade autorizada.', 16, 1);
        RETURN;
    END;

    SET @primeira_autorizacao = CASE
        WHEN LTRIM(RTRIM(ISNULL(@u_qtdautur_atual, ''))) = '' THEN 1
        ELSE 0
    END;

    SELECT @stock = ISNULL(st.stock, 0)
    FROM dbo.st st WITH (UPDLOCK, ROWLOCK)
    WHERE LTRIM(RTRIM(st.ref)) COLLATE DATABASE_DEFAULT = @ref COLLATE DATABASE_DEFAULT;

    SET @stock = ISNULL(@stock, 0);

    SELECT @soma_outras = ISNULL(SUM(ISNULL(bi2.u_qtdaut, 0)), 0)
    FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bo bo WITH (NOLOCK)
        ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    WHERE LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT = @ref COLLATE DATABASE_DEFAULT
      AND bi.bistamp COLLATE DATABASE_DEFAULT <> @bistamp COLLATE DATABASE_DEFAULT
      AND bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0
      AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;

    IF ISNULL(@permitir_acima_stock, 0) = 0
       AND (@soma_outras + @quantidade_autorizada) > @stock
    BEGIN
        ROLLBACK;
        RAISERROR(N'Stock insuficiente: quantidades autorizadas excede o stock existente.', 16, 1);
        RETURN;
    END;

    IF @primeira_autorizacao = 1
    BEGIN
        UPDATE dbo.bi2
        SET u_qttorig = CASE
            WHEN ISNULL(u_qttorig, 0) = 0 THEN @qtt_atual
            ELSE u_qttorig
        END
        WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

        UPDATE dbo.bi
        SET
            qtt = @quantidade_autorizada,
            ettdeb = ROUND(@quantidade_autorizada * @edebito_atual, 2),
            usrinis = @usrinis_n,
            usrdata = @usrdata,
            usrhora = @usrhora
        WHERE bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

        UPDATE dbo.bo
        SET
            usrinis = @usrinis_n,
            usrdata = @usrdata,
            usrhora = @usrhora
        WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
    END;

    UPDATE dbo.bi2
    SET
        u_qtdaut = @quantidade_autorizada,
        u_qtdautur = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
        u_qtdautdt = @agora
    WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT
        bi.bistamp,
        bi.bostamp,
        LTRIM(RTRIM(bi.ref)) AS ref,
        ISNULL(bi2.u_qtdaut, 0) AS quantidade_autorizada,
        LTRIM(RTRIM(ISNULL(bi2.u_qtdautur, ''))) AS quantidade_autorizada_por,
        bi2.u_qtdautdt AS quantidade_autorizada_em,
        bi.qtt AS quantidade_atual,
        ISNULL(bi2.u_qttorig, 0) AS quantidade_original_campo,
        ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) AS quantidade_original_considerada,
        bi.qtt2 AS quantidade_fornecida,
        @stock AS stock_disponivel,
        (@soma_outras + @quantidade_autorizada) AS soma_autorizada_artigo,
        @primeira_autorizacao AS primeira_autorizacao
    FROM dbo.bi bi WITH (NOLOCK)
    LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    WHERE bi.bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;
END;
GO
GO


/* ========== 31 / 047_alter_sp_HCA_marcar_pronta_picking_reverter_quantidades.sql ========== */
-- =============================================================================
-- Liliana & Serodio - Portal Logistico
-- Script: 047_alter_sp_HCA_marcar_pronta_picking_reverter_quantidades.sql
-- Ambiente: UAT / teste; Producao so no GO formal
-- =============================================================================
-- Ao cancelar picking (@pronta = 0):
--   BI.qtt <- BI2.u_qttorig (se > 0), ettdeb recalculado
--   BI2.u_qtdaut* limpos (autorizacao a 0 / utilizador vazio)
-- =============================================================================
CREATE OR ALTER PROCEDURE dbo.sp_HCA_marcar_pronta_picking
    @bostamp                varchar(25),
    @pronta                 bit,
    @usrlogin               varchar(100),
    @usrinis                varchar(3) = NULL,
    @confirmar_linhas_zero  bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN
        RAISERROR(N'bostamp obrigatório.', 16, 1);
        RETURN;
    END;

    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN
        RAISERROR(N'usrlogin obrigatório.', 16, 1);
        RETURN;
    END;

    DECLARE
        @agora datetime = GETDATE(),
        @usrdata datetime,
        @usrhora varchar(8),
        @usrinis_n varchar(3),
        @linhas_zero int = 0;

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = 1
          AND ISNULL(bo.fechada, 0) = 0
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'Encomenda não encontrada ou documento fechado/série inválida.', 16, 1);
        RETURN;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
        WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
    )
        INSERT INTO dbo.bo3 (bo3stamp) VALUES (@bostamp);

    IF ISNULL(@pronta, 0) = 1
    BEGIN
        SELECT @linhas_zero = COUNT(1)
        FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
        LEFT JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND ISNULL(bi2.u_qtdaut, 0) = 0
          AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;

        IF @linhas_zero > 0 AND ISNULL(@confirmar_linhas_zero, 0) = 0
        BEGIN
            ROLLBACK;
            RAISERROR(
                N'LINHAS_SEM_AUTORIZACAO: Existem linhas com quantidade autorizada a 0. Confirme para avançar.',
                16,
                1);
            RETURN;
        END;

        IF @linhas_zero > 0 AND ISNULL(@confirmar_linhas_zero, 0) = 1
        BEGIN
            INSERT INTO dbo.bi2 (bi2stamp)
            SELECT bi.bistamp
            FROM dbo.bi bi
            WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
              AND NOT EXISTS (
                  SELECT 1 FROM dbo.bi2 bi2
                  WHERE bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
              );

            UPDATE bi2
            SET u_qttorig = CASE
                WHEN ISNULL(bi2.u_qttorig, 0) = 0 THEN bi.qtt
                ELSE bi2.u_qttorig
            END
            FROM dbo.bi2 bi2
            INNER JOIN dbo.bi bi
                ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
            WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
              AND ISNULL(bi2.u_qtdaut, 0) = 0
              AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;

            UPDATE bi
            SET
                qtt = ISNULL(bi2.u_qtdaut, 0),
                ettdeb = ROUND(ISNULL(bi2.u_qtdaut, 0) * bi.edebito, 2),
                usrinis = @usrinis_n,
                usrdata = @usrdata,
                usrhora = @usrhora
            FROM dbo.bi bi
            INNER JOIN dbo.bi2 bi2
                ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
            WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
              AND ISNULL(bi2.u_qtdaut, 0) = 0
              AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;
        END;
    END;
    ELSE
    BEGIN
        -- Cancelar picking: restaurar quantidades ao estado antes das autorizações.
        INSERT INTO dbo.bi2 (bi2stamp)
        SELECT bi.bistamp
        FROM dbo.bi bi
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND NOT EXISTS (
              SELECT 1 FROM dbo.bi2 bi2
              WHERE bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
          );

        UPDATE bi
        SET
            qtt = bi2.u_qttorig,
            ettdeb = ROUND(bi2.u_qttorig * bi.edebito, 2),
            usrinis = @usrinis_n,
            usrdata = @usrdata,
            usrhora = @usrhora
        FROM dbo.bi bi
        INNER JOIN dbo.bi2 bi2
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND ISNULL(bi2.u_qttorig, 0) > 0;

        UPDATE bi2
        SET
            u_qtdaut = 0,
            u_qtdautur = '',
            u_qtdautdt = CAST('19000101' AS datetime)
        FROM dbo.bi2 bi2
        INNER JOIN dbo.bi bi
            ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
    END;

    UPDATE dbo.bo3
    SET
        u_pickrdy = ISNULL(@pronta, 0),
        u_pickrdr = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
        u_pickrdt = @agora
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    UPDATE dbo.bo
    SET
        usrinis = @usrinis_n,
        usrdata = @usrdata,
        usrhora = @usrhora
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT
        bo.bostamp,
        CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
        LTRIM(RTRIM(ISNULL(bo3.u_pickrdr, ''))) AS pronta_picking_por,
        CASE
            WHEN bo3.u_pickrdt IS NULL OR YEAR(bo3.u_pickrdt) < 1950 THEN CAST(NULL AS datetime)
            ELSE bo3.u_pickrdt
        END AS pronta_picking_em
    FROM dbo.bo bo WITH (NOLOCK)
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
        ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO
GO


/* ========== 32 / 048_create_sp_HCA_marcar_fecho_picking_dossier.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 048_create_sp_HCA_marcar_fecho_picking_dossier.sql
-- Ambiente: UAT / teste; Produção só no GO formal
-- =============================================================================
-- Fecha / reabre dossier de picking (ndos = @serie_picking): só actualiza BO.fechada.
-- =============================================================================

CREATE OR ALTER PROCEDURE dbo.sp_HCA_marcar_fecho_picking_dossier
    @bostamp         varchar(25),
    @fechada         bit,
    @serie_picking   int = 66,
    @usrlogin        varchar(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN
        RAISERROR(N'bostamp obrigatório.', 16, 1);
        RETURN;
    END;

    IF @serie_picking IS NULL OR @serie_picking <= 0
    BEGIN
        RAISERROR(N'serie_picking inválida.', 16, 1);
        RETURN;
    END;

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = @serie_picking
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'Dossier de picking não encontrado ou série inválida.', 16, 1);
        RETURN;
    END;

    UPDATE dbo.bo
    SET
        fechada = ISNULL(@fechada, 0),
        usrinis = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrlogin, ''), usrinis))), 3),
        usrdata = CAST(GETDATE() AS date),
        usrhora = CONVERT(varchar(8), GETDATE(), 108)
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
      AND ndos = @serie_picking;

    COMMIT;

    SELECT
        bo.bostamp,
        CAST(ISNULL(bo.fechada, 0) AS bit) AS fechada,
        bo.obrano,
        bo.ndos
    FROM dbo.bo bo WITH (NOLOCK)
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO
GO


/* ========== 33 / 049_alter_views_bo3_u_pickstat.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 049_alter_views_bo3_u_pickstat.sql
-- Ambiente: UAT / teste; Produção só no GO formal
-- Pré-requisito: BO3.u_pickstat (numérico) criado no Framework + Atualizar a Tabela.
-- =============================================================================
-- 0 = Em Aberto | 1 = Preparado | 2 = Em Curso | 3 = Concluído
-- Não altera filtros de ndos=66 / Expedição / Concluídas.
-- =============================================================================

CREATE OR ALTER VIEW dbo.view_HCA_encomendas_abertas
AS
SELECT
    bo.bostamp,
    bo.obrano,
    bo.ndos,
    bo.nmdos,
    bo.dataobra,
    bo.ousrhora,
    bo.no AS cliente_no,
    bo.estab AS cliente_estab,
    LTRIM(RTRIM(bo.nome)) AS cliente_nome,

    COUNT(bi.bistamp) AS total_linhas,
    SUM(ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt)) AS quantidade_original_total,
    SUM(bi.qtt) AS quantidade_atual_total,
    SUM(bi.qtt2) AS quantidade_fornecida_total,
    SUM(ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) AS quantidade_restante_total,
    SUM(ISNULL(bi2.u_qtdaut, 0)) AS quantidade_autorizada_total,

    CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
    LTRIM(RTRIM(ISNULL(bo3.u_pickrdr, ''))) AS pronta_picking_por,
    CASE
        WHEN bo3.u_pickrdt IS NULL OR YEAR(bo3.u_pickrdt) < 1950 THEN CAST(NULL AS datetime)
        ELSE bo3.u_pickrdt
    END AS pronta_picking_em,
    CAST(ISNULL(bo3.u_pickstat, 0) AS int) AS pick_status,
    CAST(ISNULL(bo3.u_urgente, 0) AS bit) AS urgente
FROM dbo.bo bo WITH (NOLOCK)
INNER JOIN dbo.bi bi WITH (NOLOCK)
    ON bi.bostamp = bo.bostamp
LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
    ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
    ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
WHERE bo.ndos = 1
  AND ISNULL(bo.fechada, 0) = 0
  AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0
GROUP BY
    bo.bostamp,
    bo.obrano,
    bo.ndos,
    bo.nmdos,
    bo.dataobra,
    bo.ousrhora,
    bo.no,
    bo.estab,
    bo.nome,
    bo3.u_pickrdy,
    bo3.u_pickrdr,
    bo3.u_pickrdt,
    bo3.u_pickstat,
    bo3.u_urgente;
GO

CREATE OR ALTER VIEW dbo.view_HCA_encomenda_linhas
AS
SELECT
    bi.bistamp,
    bi.bostamp,
    bo.obrano,
    bo.ndos,
    bo.nmdos,
    bo.dataobra,
    bo.ousrhora,
    ISNULL(bo.fechada, 0) AS fecho,
    CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
    CAST(ISNULL(bo3.u_pickstat, 0) AS int) AS pick_status,
    CAST(ISNULL(bo3.u_urgente, 0) AS bit) AS urgente,
    bo.no AS cliente_no,
    bo.estab AS cliente_estab,
    LTRIM(RTRIM(bo.nome)) AS cliente_nome,

    LTRIM(RTRIM(bi.ref)) AS ref,
    LTRIM(RTRIM(bi.design)) AS design,
    LTRIM(RTRIM(COALESCE(
        NULLIF(LTRIM(RTRIM(ISNULL(bi.cor, ''))), ''),
        NULLIF(LTRIM(RTRIM(ISNULL(bi.u_cor, ''))), ''),
        ''
    ))) AS cor,
    LTRIM(RTRIM(ISNULL(bi.unidade, ''))) AS unidade,

    bi.qtt AS quantidade_atual,
    bi.qtt2 AS quantidade_fornecida,
    ISNULL(bi2.u_qttorig, 0) AS quantidade_original_campo,
    ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) AS quantidade_original_considerada,
    (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) AS quantidade_por_satisfazer,

    bi.edebito AS preco_unitario,
    ISNULL(bi2.u_prcorig, 0) AS preco_original_campo,

    ISNULL(bi2.u_qtdaut, 0) AS quantidade_autorizada,
    LTRIM(RTRIM(ISNULL(bi2.u_qtdautur, ''))) AS quantidade_autorizada_por,
    bi2.u_qtdautdt AS quantidade_autorizada_em,

    ISNULL(st.stock, 0) AS stock_disponivel,

    bi.usrinis,
    bi.usrdata,
    bi.usrhora
FROM dbo.bi bi WITH (NOLOCK)
INNER JOIN dbo.bo bo WITH (NOLOCK)
    ON bo.bostamp = bi.bostamp
LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
    ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
    ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
LEFT JOIN dbo.st st WITH (NOLOCK)
    ON LTRIM(RTRIM(st.ref)) = LTRIM(RTRIM(bi.ref));
GO
GO


/* ========== 34 / 050_alter_sp_HCA_marcar_pronta_picking_u_pickstat.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 050_alter_sp_HCA_marcar_pronta_picking_u_pickstat.sql
-- Ambiente: UAT / teste; Produção só no GO formal
-- =============================================================================
-- Mantém u_pickrdy e passa a sincronizar u_pickstat:
--   @pronta = 1 → u_pickstat = 1 (Preparado)
--   @pronta = 0 → u_pickstat = 0 (Em Aberto) + reverte quantidades (como 047)
-- =============================================================================

CREATE OR ALTER PROCEDURE dbo.sp_HCA_marcar_pronta_picking
    @bostamp                varchar(25),
    @pronta                 bit,
    @usrlogin               varchar(100),
    @usrinis                varchar(3) = NULL,
    @confirmar_linhas_zero  bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN
        RAISERROR(N'bostamp obrigatório.', 16, 1);
        RETURN;
    END;

    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN
        RAISERROR(N'usrlogin obrigatório.', 16, 1);
        RETURN;
    END;

    DECLARE
        @agora datetime = GETDATE(),
        @usrdata datetime,
        @usrhora varchar(8),
        @usrinis_n varchar(3),
        @linhas_zero int = 0,
        @stat_atual int;

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = 1
          AND ISNULL(bo.fechada, 0) = 0
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'Encomenda não encontrada ou documento fechado/série inválida.', 16, 1);
        RETURN;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
        WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
    )
        INSERT INTO dbo.bo3 (bo3stamp) VALUES (@bostamp);

    SELECT @stat_atual = CAST(ISNULL(u_pickstat, 0) AS int)
    FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    IF ISNULL(@pronta, 0) = 1
    BEGIN
        IF @stat_atual NOT IN (0)
        BEGIN
            ROLLBACK;
            RAISERROR(N'Transição inválida: só é possível marcar para picking a partir de Em Aberto (u_pickstat=0).', 16, 1);
            RETURN;
        END;

        SELECT @linhas_zero = COUNT(1)
        FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
        LEFT JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND ISNULL(bi2.u_qtdaut, 0) = 0
          AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;

        IF @linhas_zero > 0 AND ISNULL(@confirmar_linhas_zero, 0) = 0
        BEGIN
            ROLLBACK;
            RAISERROR(
                N'LINHAS_SEM_AUTORIZACAO: Existem linhas com quantidade autorizada a 0. Confirme para avançar.',
                16,
                1);
            RETURN;
        END;

        IF @linhas_zero > 0 AND ISNULL(@confirmar_linhas_zero, 0) = 1
        BEGIN
            INSERT INTO dbo.bi2 (bi2stamp)
            SELECT bi.bistamp
            FROM dbo.bi bi
            WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
              AND NOT EXISTS (
                  SELECT 1 FROM dbo.bi2 bi2
                  WHERE bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
              );

            UPDATE bi2
            SET u_qttorig = CASE
                WHEN ISNULL(bi2.u_qttorig, 0) = 0 THEN bi.qtt
                ELSE bi2.u_qttorig
            END
            FROM dbo.bi2 bi2
            INNER JOIN dbo.bi bi
                ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
            WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
              AND ISNULL(bi2.u_qtdaut, 0) = 0
              AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;

            UPDATE bi
            SET
                qtt = ISNULL(bi2.u_qtdaut, 0),
                ettdeb = ROUND(ISNULL(bi2.u_qtdaut, 0) * bi.edebito, 2),
                usrinis = @usrinis_n,
                usrdata = @usrdata,
                usrhora = @usrhora
            FROM dbo.bi bi
            INNER JOIN dbo.bi2 bi2
                ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
            WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
              AND ISNULL(bi2.u_qtdaut, 0) = 0
              AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;
        END;
    END
    ELSE
    BEGIN
        IF @stat_atual NOT IN (1)
        BEGIN
            ROLLBACK;
            RAISERROR(N'Transição inválida: só é possível cancelar picking a partir de Preparado (u_pickstat=1).', 16, 1);
            RETURN;
        END;

        INSERT INTO dbo.bi2 (bi2stamp)
        SELECT bi.bistamp
        FROM dbo.bi bi
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND NOT EXISTS (
              SELECT 1 FROM dbo.bi2 bi2
              WHERE bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
          );

        UPDATE bi
        SET
            qtt = bi2.u_qttorig,
            ettdeb = ROUND(bi2.u_qttorig * bi.edebito, 2),
            usrinis = @usrinis_n,
            usrdata = @usrdata,
            usrhora = @usrhora
        FROM dbo.bi bi
        INNER JOIN dbo.bi2 bi2
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND ISNULL(bi2.u_qttorig, 0) > 0;

        UPDATE bi2
        SET
            u_qtdaut = 0,
            u_qtdautur = '',
            u_qtdautdt = CAST('19000101' AS datetime)
        FROM dbo.bi2 bi2
        INNER JOIN dbo.bi bi
            ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
    END;

    UPDATE dbo.bo3
    SET
        u_pickrdy = ISNULL(@pronta, 0),
        u_pickstat = CASE WHEN ISNULL(@pronta, 0) = 1 THEN 1 ELSE 0 END,
        u_pickrdr = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
        u_pickrdt = @agora
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    UPDATE dbo.bo
    SET
        usrinis = @usrinis_n,
        usrdata = @usrdata,
        usrhora = @usrhora
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT
        bo.bostamp,
        CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
        LTRIM(RTRIM(ISNULL(bo3.u_pickrdr, ''))) AS pronta_picking_por,
        CASE
            WHEN bo3.u_pickrdt IS NULL OR YEAR(bo3.u_pickrdt) < 1950 THEN CAST(NULL AS datetime)
            ELSE bo3.u_pickrdt
        END AS pronta_picking_em,
        CAST(ISNULL(bo3.u_pickstat, 0) AS int) AS pick_status
    FROM dbo.bo bo WITH (NOLOCK)
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
        ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO
GO


/* ========== 35 / 051_create_sp_HCA_picking_workflow.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 051_create_sp_HCA_picking_workflow.sql
-- Ambiente: UAT / teste; Produção só no GO formal
-- =============================================================================
-- Workflow picking (ndos=1):
--   start:           1 → 2
--   complete:        2 → 3
--   cancel:          1 → 0 (+ reverte qtt/autorizações; u_pickrdy=0)
--   back_to_ready:   2 → 1
--   reopen:          3 → 2
-- =============================================================================

CREATE OR ALTER PROCEDURE dbo.sp_HCA_picking_start
    @bostamp  varchar(25),
    @usrlogin varchar(100),
    @usrinis  varchar(3) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN RAISERROR(N'bostamp obrigatório.', 16, 1); RETURN; END;
    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN RAISERROR(N'usrlogin obrigatório.', 16, 1); RETURN; END;

    DECLARE @agora datetime = GETDATE(), @stat int, @usrinis_n varchar(3);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = 1 AND ISNULL(bo.fechada, 0) = 0)
    BEGIN ROLLBACK; RAISERROR(N'Encomenda não encontrada ou documento fechado/série inválida.', 16, 1); RETURN; END;

    IF NOT EXISTS (SELECT 1 FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
                   WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT)
        INSERT INTO dbo.bo3 (bo3stamp) VALUES (@bostamp);

    SELECT @stat = CAST(ISNULL(u_pickstat, 0) AS int)
    FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    IF @stat <> 1
    BEGIN ROLLBACK; RAISERROR(N'Transição inválida: Iniciar Picking só a partir de Preparado (u_pickstat=1).', 16, 1); RETURN; END;

    UPDATE dbo.bo3
    SET u_pickrdy = 1, u_pickstat = 2,
        u_pickrdr = LEFT(LTRIM(RTRIM(@usrlogin)), 100), u_pickrdt = @agora
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    UPDATE dbo.bo SET usrinis = @usrinis_n, usrdata = CAST(@agora AS date),
                      usrhora = CONVERT(varchar(8), @agora, 108)
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT bo.bostamp,
           CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
           CAST(ISNULL(bo3.u_pickstat, 0) AS int) AS pick_status,
           LTRIM(RTRIM(ISNULL(bo3.u_pickrdr, ''))) AS pronta_picking_por,
           CASE WHEN bo3.u_pickrdt IS NULL OR YEAR(bo3.u_pickrdt) < 1950 THEN CAST(NULL AS datetime) ELSE bo3.u_pickrdt END AS pronta_picking_em
    FROM dbo.bo bo WITH (NOLOCK)
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK) ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_picking_complete
    @bostamp  varchar(25),
    @usrlogin varchar(100),
    @usrinis  varchar(3) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN RAISERROR(N'bostamp obrigatório.', 16, 1); RETURN; END;
    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN RAISERROR(N'usrlogin obrigatório.', 16, 1); RETURN; END;

    DECLARE @agora datetime = GETDATE(), @stat int, @usrinis_n varchar(3);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = 1 AND ISNULL(bo.fechada, 0) = 0)
    BEGIN ROLLBACK; RAISERROR(N'Encomenda não encontrada ou documento fechado/série inválida.', 16, 1); RETURN; END;

    IF NOT EXISTS (SELECT 1 FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
                   WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT)
        INSERT INTO dbo.bo3 (bo3stamp) VALUES (@bostamp);

    SELECT @stat = CAST(ISNULL(u_pickstat, 0) AS int)
    FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    IF @stat <> 2
    BEGIN ROLLBACK; RAISERROR(N'Transição inválida: Concluir Picking só a partir de Em Curso (u_pickstat=2).', 16, 1); RETURN; END;

    UPDATE dbo.bo3
    SET u_pickrdy = 1, u_pickstat = 3,
        u_pickrdr = LEFT(LTRIM(RTRIM(@usrlogin)), 100), u_pickrdt = @agora
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    UPDATE dbo.bo SET usrinis = @usrinis_n, usrdata = CAST(@agora AS date),
                      usrhora = CONVERT(varchar(8), @agora, 108)
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT bo.bostamp,
           CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
           CAST(ISNULL(bo3.u_pickstat, 0) AS int) AS pick_status,
           LTRIM(RTRIM(ISNULL(bo3.u_pickrdr, ''))) AS pronta_picking_por,
           CASE WHEN bo3.u_pickrdt IS NULL OR YEAR(bo3.u_pickrdt) < 1950 THEN CAST(NULL AS datetime) ELSE bo3.u_pickrdt END AS pronta_picking_em
    FROM dbo.bo bo WITH (NOLOCK)
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK) ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_picking_cancel
    @bostamp  varchar(25),
    @usrlogin varchar(100),
    @usrinis  varchar(3) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN RAISERROR(N'bostamp obrigatório.', 16, 1); RETURN; END;
    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN RAISERROR(N'usrlogin obrigatório.', 16, 1); RETURN; END;

    DECLARE @agora datetime = GETDATE(), @stat int, @usrinis_n varchar(3),
            @usrdata datetime, @usrhora varchar(8);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);
    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = 1 AND ISNULL(bo.fechada, 0) = 0)
    BEGIN ROLLBACK; RAISERROR(N'Encomenda não encontrada ou documento fechado/série inválida.', 16, 1); RETURN; END;

    IF NOT EXISTS (SELECT 1 FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
                   WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT)
        INSERT INTO dbo.bo3 (bo3stamp) VALUES (@bostamp);

    SELECT @stat = CAST(ISNULL(u_pickstat, 0) AS int)
    FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    IF @stat <> 1
    BEGIN ROLLBACK; RAISERROR(N'Transição inválida: Cancelar Picking só a partir de Preparado (u_pickstat=1).', 16, 1); RETURN; END;

    -- Reverter quantidades (mesmo comportamento do cancel legado).
    INSERT INTO dbo.bi2 (bi2stamp)
    SELECT bi.bistamp FROM dbo.bi bi
    WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
      AND NOT EXISTS (SELECT 1 FROM dbo.bi2 bi2
                      WHERE bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT);

    UPDATE bi SET qtt = bi2.u_qttorig, ettdeb = ROUND(bi2.u_qttorig * bi.edebito, 2),
                  usrinis = @usrinis_n, usrdata = @usrdata, usrhora = @usrhora
    FROM dbo.bi bi
    INNER JOIN dbo.bi2 bi2 ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
      AND ISNULL(bi2.u_qttorig, 0) > 0;

    UPDATE bi2 SET u_qtdaut = 0, u_qtdautur = '', u_qtdautdt = CAST('19000101' AS datetime)
    FROM dbo.bi2 bi2
    INNER JOIN dbo.bi bi ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
    WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    UPDATE dbo.bo3
    SET u_pickrdy = 0, u_pickstat = 0,
        u_pickrdr = LEFT(LTRIM(RTRIM(@usrlogin)), 100), u_pickrdt = @agora
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    UPDATE dbo.bo SET usrinis = @usrinis_n, usrdata = @usrdata, usrhora = @usrhora
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT bo.bostamp,
           CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
           CAST(ISNULL(bo3.u_pickstat, 0) AS int) AS pick_status,
           LTRIM(RTRIM(ISNULL(bo3.u_pickrdr, ''))) AS pronta_picking_por,
           CASE WHEN bo3.u_pickrdt IS NULL OR YEAR(bo3.u_pickrdt) < 1950 THEN CAST(NULL AS datetime) ELSE bo3.u_pickrdt END AS pronta_picking_em
    FROM dbo.bo bo WITH (NOLOCK)
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK) ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_picking_back_to_ready
    @bostamp  varchar(25),
    @usrlogin varchar(100),
    @usrinis  varchar(3) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN RAISERROR(N'bostamp obrigatório.', 16, 1); RETURN; END;
    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN RAISERROR(N'usrlogin obrigatório.', 16, 1); RETURN; END;

    DECLARE @agora datetime = GETDATE(), @stat int, @usrinis_n varchar(3);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = 1 AND ISNULL(bo.fechada, 0) = 0)
    BEGIN ROLLBACK; RAISERROR(N'Encomenda não encontrada ou documento fechado/série inválida.', 16, 1); RETURN; END;

    IF NOT EXISTS (SELECT 1 FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
                   WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT)
        INSERT INTO dbo.bo3 (bo3stamp) VALUES (@bostamp);

    SELECT @stat = CAST(ISNULL(u_pickstat, 0) AS int)
    FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    IF @stat <> 2
    BEGIN ROLLBACK; RAISERROR(N'Transição inválida: Voltar a Preparado só a partir de Em Curso (u_pickstat=2).', 16, 1); RETURN; END;

    UPDATE dbo.bo3
    SET u_pickrdy = 1, u_pickstat = 1,
        u_pickrdr = LEFT(LTRIM(RTRIM(@usrlogin)), 100), u_pickrdt = @agora
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    UPDATE dbo.bo SET usrinis = @usrinis_n, usrdata = CAST(@agora AS date),
                      usrhora = CONVERT(varchar(8), @agora, 108)
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT bo.bostamp,
           CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
           CAST(ISNULL(bo3.u_pickstat, 0) AS int) AS pick_status,
           LTRIM(RTRIM(ISNULL(bo3.u_pickrdr, ''))) AS pronta_picking_por,
           CASE WHEN bo3.u_pickrdt IS NULL OR YEAR(bo3.u_pickrdt) < 1950 THEN CAST(NULL AS datetime) ELSE bo3.u_pickrdt END AS pronta_picking_em
    FROM dbo.bo bo WITH (NOLOCK)
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK) ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_picking_reopen
    @bostamp  varchar(25),
    @usrlogin varchar(100),
    @usrinis  varchar(3) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN RAISERROR(N'bostamp obrigatório.', 16, 1); RETURN; END;
    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN RAISERROR(N'usrlogin obrigatório.', 16, 1); RETURN; END;

    DECLARE @agora datetime = GETDATE(), @stat int, @usrinis_n varchar(3);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = 1 AND ISNULL(bo.fechada, 0) = 0)
    BEGIN ROLLBACK; RAISERROR(N'Encomenda não encontrada ou documento fechado/série inválida.', 16, 1); RETURN; END;

    IF NOT EXISTS (SELECT 1 FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
                   WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT)
        INSERT INTO dbo.bo3 (bo3stamp) VALUES (@bostamp);

    SELECT @stat = CAST(ISNULL(u_pickstat, 0) AS int)
    FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    IF @stat <> 3
    BEGIN ROLLBACK; RAISERROR(N'Transição inválida: Reabrir Picking só a partir de Concluído (u_pickstat=3).', 16, 1); RETURN; END;

    UPDATE dbo.bo3
    SET u_pickrdy = 1, u_pickstat = 2,
        u_pickrdr = LEFT(LTRIM(RTRIM(@usrlogin)), 100), u_pickrdt = @agora
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    UPDATE dbo.bo SET usrinis = @usrinis_n, usrdata = CAST(@agora AS date),
                      usrhora = CONVERT(varchar(8), @agora, 108)
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT bo.bostamp,
           CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
           CAST(ISNULL(bo3.u_pickstat, 0) AS int) AS pick_status,
           LTRIM(RTRIM(ISNULL(bo3.u_pickrdr, ''))) AS pronta_picking_por,
           CASE WHEN bo3.u_pickrdt IS NULL OR YEAR(bo3.u_pickrdt) < 1950 THEN CAST(NULL AS datetime) ELSE bo3.u_pickrdt END AS pronta_picking_em
    FROM dbo.bo bo WITH (NOLOCK)
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK) ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO
GO


/* ========== 36 / 052_grant_picking_workflow_sps.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 052_grant_picking_workflow_sps.sql
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
    PRINT N'AVISO: user portal_app inexistente — saltar GRANTs 052.';
ELSE
BEGIN
    IF OBJECT_ID(N'dbo.sp_HCA_picking_start', N'P') IS NOT NULL
        GRANT EXECUTE ON dbo.sp_HCA_picking_start TO [portal_app];
    IF OBJECT_ID(N'dbo.sp_HCA_picking_complete', N'P') IS NOT NULL
        GRANT EXECUTE ON dbo.sp_HCA_picking_complete TO [portal_app];
    IF OBJECT_ID(N'dbo.sp_HCA_picking_cancel', N'P') IS NOT NULL
        GRANT EXECUTE ON dbo.sp_HCA_picking_cancel TO [portal_app];
    IF OBJECT_ID(N'dbo.sp_HCA_picking_back_to_ready', N'P') IS NOT NULL
        GRANT EXECUTE ON dbo.sp_HCA_picking_back_to_ready TO [portal_app];
    IF OBJECT_ID(N'dbo.sp_HCA_picking_reopen', N'P') IS NOT NULL
        GRANT EXECUTE ON dbo.sp_HCA_picking_reopen TO [portal_app];
    PRINT N'OK: GRANTs picking workflow (052).';
END
GO
GO


/* ========== 37 / 053_backfill_bo3_u_pickstat_ready.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 053_backfill_bo3_u_pickstat_ready.sql
-- Ambiente: UAT / teste; Produção só no GO formal
-- =============================================================================
-- Encomendas já marcadas pronta (u_pickrdy=1) sem estado → Preparado (1).
-- Não altera ndos=66.
-- =============================================================================

UPDATE bo3
SET u_pickstat = 1
FROM dbo.bo3 bo3
INNER JOIN dbo.bo bo
    ON bo.bostamp COLLATE DATABASE_DEFAULT = bo3.bo3stamp COLLATE DATABASE_DEFAULT
WHERE bo.ndos = 1
  AND ISNULL(bo.fechada, 0) = 0
  AND CAST(ISNULL(bo3.u_pickrdy, 0) AS int) = 1
  AND CAST(ISNULL(bo3.u_pickstat, 0) AS int) = 0;
GO
GO


/* ========== 38 / 054_alter_view_HCA_cortes_quantidade_fechada_picking_concluido.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 054_alter_view_HCA_cortes_quantidade_fechada_picking_concluido.sql
-- Ambiente: UAT primeiro; Produção só no GO formal
-- =============================================================================
-- Quantidades não entregues: só encomendas (ndos=1) fechadas, com picking
-- concluído (BO3.u_pickstat = 3), em que u_qttorig > u_qtdaut.
-- =============================================================================

CREATE OR ALTER VIEW dbo.view_HCA_cortes_quantidade
AS
SELECT
    bi.bistamp,
    bi.bostamp,
    bo.obrano,
    bo.ndos,
    bo.dataobra,
    bo.ousrhora,
    ISNULL(bo.fechada, 0) AS fecho,
    CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
    CAST(ISNULL(bo3.u_urgente, 0) AS bit) AS urgente,
    CAST(ISNULL(bo3.u_pickstat, 0) AS int) AS pick_status,
    bo.no AS cliente_no,
    bo.estab AS cliente_estab,
    LTRIM(RTRIM(bo.nome)) AS cliente_nome,

    LTRIM(RTRIM(bi.ref)) AS ref,
    LTRIM(RTRIM(bi.design)) AS design,
    LTRIM(RTRIM(COALESCE(
        NULLIF(LTRIM(RTRIM(ISNULL(bi.cor, ''))), ''),
        NULLIF(LTRIM(RTRIM(ISNULL(bi.u_cor, ''))), ''),
        ''
    ))) AS cor,
    LTRIM(RTRIM(ISNULL(bi.unidade, ''))) AS unidade,

    bi2.u_qttorig AS quantidade_original,
    bi2.u_qtdaut AS quantidade_autorizada,
    (bi2.u_qttorig - bi2.u_qtdaut) AS quantidade_nao_autorizada,
    bi.qtt2 AS quantidade_fornecida
FROM dbo.bi bi WITH (NOLOCK)
INNER JOIN dbo.bo bo WITH (NOLOCK)
    ON bo.bostamp = bi.bostamp
INNER JOIN dbo.bi2 bi2 WITH (NOLOCK)
    ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
    ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
WHERE bo.ndos = 1
  AND ISNULL(bo.fechada, 0) = 1
  AND CAST(ISNULL(bo3.u_pickstat, 0) AS int) = 3
  AND bi2.u_qttorig > 0
  AND bi2.u_qtdaut >= 0
  AND bi2.u_qttorig > bi2.u_qtdaut;
GO
GO


/* ========== 39 / 055_alter_view_HCA_cortes_quantidade_so_fechadas.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 055_alter_view_HCA_cortes_quantidade_so_fechadas.sql
-- Ambiente: UAT primeiro; Produção só no GO formal
-- =============================================================================
-- Quantidades não entregues: só encomendas (ndos=1) fechadas em que
-- u_qttorig > u_qtdaut (pedido inicial não totalmente aprovado para picking).
-- Nota: em UAT o fecho operacional não deixa u_pickstat=3 nas encomendas;
-- o critério de «picking/processo concluído» é BO.fechada = 1.
-- =============================================================================

CREATE OR ALTER VIEW dbo.view_HCA_cortes_quantidade
AS
SELECT
    bi.bistamp,
    bi.bostamp,
    bo.obrano,
    bo.ndos,
    bo.dataobra,
    bo.ousrhora,
    ISNULL(bo.fechada, 0) AS fecho,
    CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
    CAST(ISNULL(bo3.u_urgente, 0) AS bit) AS urgente,
    CAST(ISNULL(bo3.u_pickstat, 0) AS int) AS pick_status,
    bo.no AS cliente_no,
    bo.estab AS cliente_estab,
    LTRIM(RTRIM(bo.nome)) AS cliente_nome,

    LTRIM(RTRIM(bi.ref)) AS ref,
    LTRIM(RTRIM(bi.design)) AS design,
    LTRIM(RTRIM(COALESCE(
        NULLIF(LTRIM(RTRIM(ISNULL(bi.cor, ''))), ''),
        NULLIF(LTRIM(RTRIM(ISNULL(bi.u_cor, ''))), ''),
        ''
    ))) AS cor,
    LTRIM(RTRIM(ISNULL(bi.unidade, ''))) AS unidade,

    bi2.u_qttorig AS quantidade_original,
    bi2.u_qtdaut AS quantidade_autorizada,
    (bi2.u_qttorig - bi2.u_qtdaut) AS quantidade_nao_autorizada,
    bi.qtt2 AS quantidade_fornecida
FROM dbo.bi bi WITH (NOLOCK)
INNER JOIN dbo.bo bo WITH (NOLOCK)
    ON bo.bostamp = bi.bostamp
INNER JOIN dbo.bi2 bi2 WITH (NOLOCK)
    ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
    ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
WHERE bo.ndos = 1
  AND ISNULL(bo.fechada, 0) = 1
  AND bi2.u_qttorig > 0
  AND bi2.u_qtdaut >= 0
  AND bi2.u_qttorig > bi2.u_qtdaut;
GO
GO


/* ========== 40 / 056_alter_sp_picking_cancel_motivo_u_pickcobs.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 056_alter_sp_picking_cancel_motivo_u_pickcobs.sql
-- Pré-requisito: BO3.u_pickcobs (Carácter / varchar(254)) no Framework + Atualizar a Tabela
-- =============================================================================
-- Grava motivo de cancelamento em BO3.u_pickcobs:
--   sp_HCA_picking_cancel          → @motivo obrigatório
--   sp_HCA_marcar_pronta_picking   → @motivo obrigatório quando @pronta=0;
--                                    limpa u_pickcobs quando @pronta=1
-- =============================================================================

CREATE OR ALTER PROCEDURE dbo.sp_HCA_picking_cancel
    @bostamp  varchar(25),
    @usrlogin varchar(100),
    @usrinis  varchar(3) = NULL,
    @motivo   varchar(254)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN RAISERROR(N'bostamp obrigatório.', 16, 1); RETURN; END;
    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN RAISERROR(N'usrlogin obrigatório.', 16, 1); RETURN; END;
    IF @motivo IS NULL OR LTRIM(RTRIM(@motivo)) = ''
    BEGIN RAISERROR(N'Motivo de cancelamento obrigatório.', 16, 1); RETURN; END;

    DECLARE @agora datetime = GETDATE(), @stat int, @usrinis_n varchar(3),
            @usrdata datetime, @usrhora varchar(8),
            @motivo_n varchar(254);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);
    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @motivo_n = LEFT(LTRIM(RTRIM(@motivo)), 254);

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = 1 AND ISNULL(bo.fechada, 0) = 0)
    BEGIN ROLLBACK; RAISERROR(N'Encomenda não encontrada ou documento fechado/série inválida.', 16, 1); RETURN; END;

    IF NOT EXISTS (SELECT 1 FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
                   WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT)
        INSERT INTO dbo.bo3 (bo3stamp) VALUES (@bostamp);

    SELECT @stat = CAST(ISNULL(u_pickstat, 0) AS int)
    FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    IF @stat <> 1
    BEGIN ROLLBACK; RAISERROR(N'Transição inválida: Cancelar Picking só a partir de Preparado (u_pickstat=1).', 16, 1); RETURN; END;

    INSERT INTO dbo.bi2 (bi2stamp)
    SELECT bi.bistamp FROM dbo.bi bi
    WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
      AND NOT EXISTS (SELECT 1 FROM dbo.bi2 bi2
                      WHERE bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT);

    UPDATE bi SET qtt = bi2.u_qttorig, ettdeb = ROUND(bi2.u_qttorig * bi.edebito, 2),
                  usrinis = @usrinis_n, usrdata = @usrdata, usrhora = @usrhora
    FROM dbo.bi bi
    INNER JOIN dbo.bi2 bi2 ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
      AND ISNULL(bi2.u_qttorig, 0) > 0;

    UPDATE bi2 SET u_qtdaut = 0, u_qtdautur = '', u_qtdautdt = CAST('19000101' AS datetime)
    FROM dbo.bi2 bi2
    INNER JOIN dbo.bi bi ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
    WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    UPDATE dbo.bo3
    SET u_pickrdy = 0, u_pickstat = 0,
        u_pickrdr = LEFT(LTRIM(RTRIM(@usrlogin)), 100), u_pickrdt = @agora,
        u_pickcobs = @motivo_n
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    UPDATE dbo.bo SET usrinis = @usrinis_n, usrdata = @usrdata, usrhora = @usrhora
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT bo.bostamp,
           CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
           CAST(ISNULL(bo3.u_pickstat, 0) AS int) AS pick_status,
           LTRIM(RTRIM(ISNULL(bo3.u_pickrdr, ''))) AS pronta_picking_por,
           CASE WHEN bo3.u_pickrdt IS NULL OR YEAR(bo3.u_pickrdt) < 1950 THEN CAST(NULL AS datetime) ELSE bo3.u_pickrdt END AS pronta_picking_em
    FROM dbo.bo bo WITH (NOLOCK)
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK) ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_marcar_pronta_picking
    @bostamp                varchar(25),
    @pronta                 bit,
    @usrlogin               varchar(100),
    @usrinis                varchar(3) = NULL,
    @confirmar_linhas_zero  bit = 0,
    @motivo                 varchar(254) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN
        RAISERROR(N'bostamp obrigatório.', 16, 1);
        RETURN;
    END;

    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN
        RAISERROR(N'usrlogin obrigatório.', 16, 1);
        RETURN;
    END;

    IF ISNULL(@pronta, 0) = 0 AND (@motivo IS NULL OR LTRIM(RTRIM(@motivo)) = '')
    BEGIN
        RAISERROR(N'Motivo de cancelamento obrigatório.', 16, 1);
        RETURN;
    END;

    DECLARE
        @agora datetime = GETDATE(),
        @usrdata datetime,
        @usrhora varchar(8),
        @usrinis_n varchar(3),
        @linhas_zero int = 0,
        @stat_atual int,
        @motivo_n varchar(254);

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);
    SET @motivo_n = LEFT(LTRIM(RTRIM(ISNULL(@motivo, ''))), 254);

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = 1
          AND ISNULL(bo.fechada, 0) = 0
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'Encomenda não encontrada ou documento fechado/série inválida.', 16, 1);
        RETURN;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
        WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
    )
        INSERT INTO dbo.bo3 (bo3stamp) VALUES (@bostamp);

    SELECT @stat_atual = CAST(ISNULL(u_pickstat, 0) AS int)
    FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    IF ISNULL(@pronta, 0) = 1
    BEGIN
        IF @stat_atual NOT IN (0)
        BEGIN
            ROLLBACK;
            RAISERROR(N'Transição inválida: só é possível marcar para picking a partir de Em Aberto (u_pickstat=0).', 16, 1);
            RETURN;
        END;

        SELECT @linhas_zero = COUNT(1)
        FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
        LEFT JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND ISNULL(bi2.u_qtdaut, 0) = 0
          AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;

        IF @linhas_zero > 0 AND ISNULL(@confirmar_linhas_zero, 0) = 0
        BEGIN
            ROLLBACK;
            RAISERROR(
                N'LINHAS_SEM_AUTORIZACAO: Existem linhas com quantidade autorizada a 0. Confirme para avançar.',
                16,
                1);
            RETURN;
        END;

        IF @linhas_zero > 0 AND ISNULL(@confirmar_linhas_zero, 0) = 1
        BEGIN
            INSERT INTO dbo.bi2 (bi2stamp)
            SELECT bi.bistamp
            FROM dbo.bi bi
            WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
              AND NOT EXISTS (
                  SELECT 1 FROM dbo.bi2 bi2
                  WHERE bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
              );

            UPDATE bi2
            SET
                u_qttorig = CASE WHEN ISNULL(bi2.u_qttorig, 0) = 0 THEN bi.qtt ELSE bi2.u_qttorig END,
                u_prcorig = CASE WHEN ISNULL(bi2.u_prcorig, 0) = 0 THEN bi.edebito ELSE bi2.u_prcorig END
            FROM dbo.bi2 bi2
            INNER JOIN dbo.bi bi
                ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
            WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
              AND ISNULL(bi2.u_qtdaut, 0) = 0
              AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;

            UPDATE bi
            SET
                qtt = ISNULL(bi2.u_qtdaut, 0),
                ettdeb = ROUND(ISNULL(bi2.u_qtdaut, 0) * bi.edebito, 2),
                usrinis = @usrinis_n,
                usrdata = @usrdata,
                usrhora = @usrhora
            FROM dbo.bi bi
            INNER JOIN dbo.bi2 bi2
                ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
            WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
              AND ISNULL(bi2.u_qtdaut, 0) = 0
              AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;
        END;
    END
    ELSE
    BEGIN
        IF @stat_atual NOT IN (1)
        BEGIN
            ROLLBACK;
            RAISERROR(N'Transição inválida: só é possível cancelar picking a partir de Preparado (u_pickstat=1).', 16, 1);
            RETURN;
        END;

        INSERT INTO dbo.bi2 (bi2stamp)
        SELECT bi.bistamp
        FROM dbo.bi bi
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND NOT EXISTS (
              SELECT 1 FROM dbo.bi2 bi2
              WHERE bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
          );

        UPDATE bi
        SET
            qtt = bi2.u_qttorig,
            ettdeb = ROUND(bi2.u_qttorig * bi.edebito, 2),
            usrinis = @usrinis_n,
            usrdata = @usrdata,
            usrhora = @usrhora
        FROM dbo.bi bi
        INNER JOIN dbo.bi2 bi2
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND ISNULL(bi2.u_qttorig, 0) > 0;

        UPDATE bi2
        SET
            u_qtdaut = 0,
            u_qtdautur = '',
            u_qtdautdt = CAST('19000101' AS datetime)
        FROM dbo.bi2 bi2
        INNER JOIN dbo.bi bi
            ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
    END;

    UPDATE dbo.bo3
    SET
        u_pickrdy = ISNULL(@pronta, 0),
        u_pickstat = CASE WHEN ISNULL(@pronta, 0) = 1 THEN 1 ELSE 0 END,
        u_pickrdr = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
        u_pickrdt = @agora,
        u_pickcobs = CASE WHEN ISNULL(@pronta, 0) = 1 THEN '' ELSE @motivo_n END
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    UPDATE dbo.bo
    SET
        usrinis = @usrinis_n,
        usrdata = @usrdata,
        usrhora = @usrhora
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT
        bo.bostamp,
        CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
        LTRIM(RTRIM(ISNULL(bo3.u_pickrdr, ''))) AS pronta_picking_por,
        CASE
            WHEN bo3.u_pickrdt IS NULL OR YEAR(bo3.u_pickrdt) < 1950 THEN CAST(NULL AS datetime)
            ELSE bo3.u_pickrdt
        END AS pronta_picking_em,
        CAST(ISNULL(bo3.u_pickstat, 0) AS int) AS pick_status
    FROM dbo.bo bo WITH (NOLOCK)
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
        ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO
GO


/* ========== 41 / 057_create_sp_HCA_marcar_urgente_encomenda.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 057_create_sp_HCA_marcar_urgente_encomenda.sql
-- Pré-requisito: BO3.u_urgente (Lógico) no Framework + Atualizar a Tabela
-- =============================================================================

CREATE OR ALTER PROCEDURE dbo.sp_HCA_marcar_urgente_encomenda
    @bostamp  varchar(25),
    @urgente  bit,
    @usrlogin varchar(100),
    @usrinis  varchar(3) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN RAISERROR(N'bostamp obrigatório.', 16, 1); RETURN; END;
    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN RAISERROR(N'usrlogin obrigatório.', 16, 1); RETURN; END;

    DECLARE @agora datetime = GETDATE(),
            @usrdata datetime,
            @usrhora varchar(8),
            @usrinis_n varchar(3);

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = 1
          AND ISNULL(bo.fechada, 0) = 0)
    BEGIN
        ROLLBACK;
        RAISERROR(N'Encomenda não encontrada ou documento fechado/série inválida.', 16, 1);
        RETURN;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
        WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
    )
        INSERT INTO dbo.bo3 (bo3stamp) VALUES (@bostamp);

    UPDATE dbo.bo3
    SET u_urgente = ISNULL(@urgente, 0)
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    UPDATE dbo.bo
    SET usrinis = @usrinis_n, usrdata = @usrdata, usrhora = @usrhora
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT
        bo.bostamp,
        CAST(ISNULL(bo3.u_urgente, 0) AS bit) AS urgente
    FROM dbo.bo bo WITH (NOLOCK)
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
        ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO
GO


/* ========== 42 / 058_create_sp_HCA_cancelar_encomenda.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 058_create_sp_HCA_cancelar_encomenda.sql
-- Pré-requisito: BO3.u_pickcobs (varchar 254) no Framework + Atualizar a Tabela
-- =============================================================================
-- Cancela / fecha encomenda (ndos=1) ainda não enviada a picking:
--   BO.fechada = 1
--   BO3.u_pickcobs = motivo (obrigatório)
-- =============================================================================

CREATE OR ALTER PROCEDURE dbo.sp_HCA_cancelar_encomenda
    @bostamp  varchar(25),
    @usrlogin varchar(100),
    @usrinis  varchar(3) = NULL,
    @motivo   varchar(254)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN RAISERROR(N'bostamp obrigatório.', 16, 1); RETURN; END;
    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN RAISERROR(N'usrlogin obrigatório.', 16, 1); RETURN; END;
    IF @motivo IS NULL OR LTRIM(RTRIM(@motivo)) = ''
    BEGIN RAISERROR(N'Motivo de cancelamento obrigatório.', 16, 1); RETURN; END;

    DECLARE @agora datetime = GETDATE(),
            @usrdata datetime,
            @usrhora varchar(8),
            @usrinis_n varchar(3),
            @motivo_n varchar(254),
            @pickrdy bit;

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);
    SET @motivo_n = LEFT(LTRIM(RTRIM(@motivo)), 254);

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = 1
          AND ISNULL(bo.fechada, 0) = 0)
    BEGIN
        ROLLBACK;
        RAISERROR(N'Encomenda não encontrada ou já fechada/série inválida.', 16, 1);
        RETURN;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
        WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
    )
        INSERT INTO dbo.bo3 (bo3stamp) VALUES (@bostamp);

    SELECT @pickrdy = CAST(ISNULL(u_pickrdy, 0) AS bit)
    FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    IF ISNULL(@pickrdy, 0) = 1
    BEGIN
        ROLLBACK;
        RAISERROR(N'Não é possível cancelar: a encomenda já está em picking. Cancele o picking primeiro.', 16, 1);
        RETURN;
    END;

    UPDATE dbo.bo3
    SET u_pickcobs = @motivo_n
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    UPDATE dbo.bo
    SET
        fechada = 1,
        usrinis = @usrinis_n,
        usrdata = @usrdata,
        usrhora = @usrhora
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
      AND ndos = 1;

    COMMIT;

    SELECT
        bo.bostamp,
        CAST(ISNULL(bo.fechada, 0) AS bit) AS fechada,
        bo.obrano,
        LTRIM(RTRIM(ISNULL(bo3.u_pickcobs, ''))) AS motivo
    FROM dbo.bo bo WITH (NOLOCK)
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
        ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO
GO


/* ========== 43 / 059_create_sp_HCA_marcar_checkin_dossier.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 059_create_sp_HCA_marcar_checkin_dossier.sql
-- Ambiente: UAT / teste; Produção só no GO formal
-- =============================================================================
-- Pré-requisito (Framework PHC → Atualizar a Tabela):
--   BO3.u_chkin   (Lógico / bit)     — Check-in realizado
--   BO3.u_chkinur (Carácter 100)     — Quem fez o Check-in
--   BO3.u_chkindt (Data / datetime)  — Quando
--
-- Marca Check-in em dossier ndos=@serie_picking (default 66):
--   @checkin = 1 → u_chkin=1, ur, dt  (só se ainda u_chkin=0)
--   @checkin = 0 → limpa check-in (desfazer)
-- Não altera u_pickstat nem BO.fechada.
-- =============================================================================

CREATE OR ALTER PROCEDURE dbo.sp_HCA_marcar_checkin_dossier
    @bostamp         varchar(25),
    @checkin         bit,
    @serie_picking   int = 66,
    @usrlogin        varchar(100),
    @usrinis         varchar(3) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN RAISERROR(N'bostamp obrigatório.', 16, 1); RETURN; END;
    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN RAISERROR(N'usrlogin obrigatório.', 16, 1); RETURN; END;
    IF @serie_picking IS NULL OR @serie_picking <= 0
    BEGIN RAISERROR(N'serie_picking inválida.', 16, 1); RETURN; END;

    DECLARE @agora datetime = GETDATE(),
            @usrdata datetime,
            @usrhora varchar(8),
            @usrinis_n varchar(3),
            @ja_checkin bit;

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = @serie_picking
          AND ISNULL(bo.fechada, 0) = 0)
    BEGIN
        ROLLBACK;
        RAISERROR(N'Dossier não encontrado, fechado ou fora da série configurada.', 16, 1);
        RETURN;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
        WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT)
        INSERT INTO dbo.bo3 (bo3stamp) VALUES (@bostamp);

    SELECT @ja_checkin = CAST(ISNULL(u_chkin, 0) AS bit)
    FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    IF ISNULL(@checkin, 0) = 1
    BEGIN
        IF ISNULL(@ja_checkin, 0) = 1
        BEGIN
            ROLLBACK;
            RAISERROR(N'Check-in já realizado neste dossier.', 16, 1);
            RETURN;
        END;

        UPDATE dbo.bo3
        SET u_chkin = 1,
            u_chkinur = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
            u_chkindt = @agora
        WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
    END
    ELSE
    BEGIN
        UPDATE dbo.bo3
        SET u_chkin = 0,
            u_chkinur = '',
            u_chkindt = CAST('19000101' AS datetime)
        WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
    END;

    UPDATE dbo.bo
    SET usrinis = @usrinis_n, usrdata = @usrdata, usrhora = @usrhora
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT
        bo.bostamp,
        CAST(ISNULL(bo3.u_chkin, 0) AS bit) AS check_in,
        LTRIM(RTRIM(ISNULL(bo3.u_chkinur, ''))) AS check_in_por,
        CASE
            WHEN bo3.u_chkindt IS NULL OR YEAR(bo3.u_chkindt) < 1950 THEN CAST(NULL AS datetime)
            ELSE bo3.u_chkindt
        END AS check_in_em,
        CAST(bo.obrano AS int) AS obrano,
        bo.ndos
    FROM dbo.bo bo WITH (NOLOCK)
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
        ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO
GO


/* ========== 44 / 059b_grant_sp_HCA_marcar_checkin_dossier.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 059b_grant_sp_HCA_marcar_checkin_dossier.sql
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
    PRINT N'AVISO: user portal_app inexistente — saltar GRANT 059b.';
ELSE IF OBJECT_ID(N'dbo.sp_HCA_marcar_checkin_dossier', N'P') IS NULL
    PRINT N'AVISO: sp_HCA_marcar_checkin_dossier inexistente — saltar GRANT 059b.';
ELSE
BEGIN
    GRANT EXECUTE ON dbo.sp_HCA_marcar_checkin_dossier TO [portal_app];
    PRINT N'OK: GRANT 059b.';
END
GO
GO


/* ========== 45 / 060_create_sp_HCA_reverter_checkin_dossier.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 060_create_sp_HCA_reverter_checkin_dossier.sql
-- Ambiente: UAT / teste; Produção só no GO formal
-- =============================================================================
-- Pré-requisito (Framework PHC → Atualizar a Tabela):
--   BO3.u_chkin   (Lógico / bit)
--   BO3.u_chkinur (Carácter 100)
--   BO3.u_chkindt (Data / datetime NOT NULL — limpeza = data base PHC 1900-01-01)
--
-- Reverte Check-in em dossier ndos=@serie_picking (default 66):
--   exige fechada=0 e u_chkin=1
--   limpa u_chkin / u_chkinur / u_chkindt
-- Não altera u_pickstat nem BO.fechada.
-- =============================================================================

CREATE OR ALTER PROCEDURE dbo.sp_HCA_reverter_checkin_dossier
    @bostamp         varchar(25),
    @serie_picking   int = 66,
    @usrlogin        varchar(100),
    @usrinis         varchar(3) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN RAISERROR(N'bostamp obrigatório.', 16, 1); RETURN; END;
    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN RAISERROR(N'usrlogin obrigatório.', 16, 1); RETURN; END;
    IF @serie_picking IS NULL OR @serie_picking <= 0
    BEGIN RAISERROR(N'serie_picking inválida.', 16, 1); RETURN; END;

    DECLARE @agora datetime = GETDATE(),
            @usrdata datetime,
            @usrhora varchar(8),
            @usrinis_n varchar(3),
            @ja_checkin bit;

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = @serie_picking
          AND ISNULL(bo.fechada, 0) = 0)
    BEGIN
        ROLLBACK;
        RAISERROR(N'Dossier não encontrado, fechado ou fora da série configurada.', 16, 1);
        RETURN;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
        WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT)
    BEGIN
        ROLLBACK;
        RAISERROR(N'Dossier sem Check-in activo.', 16, 1);
        RETURN;
    END;

    SELECT @ja_checkin = CAST(ISNULL(u_chkin, 0) AS bit)
    FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    IF ISNULL(@ja_checkin, 0) = 0
    BEGIN
        ROLLBACK;
        RAISERROR(N'Dossier sem Check-in activo.', 16, 1);
        RETURN;
    END;

    UPDATE dbo.bo3
    SET u_chkin = 0,
        u_chkinur = '',
        u_chkindt = CAST('19000101' AS datetime)
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    UPDATE dbo.bo
    SET usrinis = @usrinis_n, usrdata = @usrdata, usrhora = @usrhora
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT
        bo.bostamp,
        CAST(ISNULL(bo3.u_chkin, 0) AS bit) AS check_in,
        LTRIM(RTRIM(ISNULL(bo3.u_chkinur, ''))) AS check_in_por,
        CASE
            WHEN bo3.u_chkindt IS NULL OR YEAR(bo3.u_chkindt) < 1950 THEN CAST(NULL AS datetime)
            ELSE bo3.u_chkindt
        END AS check_in_em,
        CAST(bo.obrano AS int) AS obrano,
        bo.ndos
    FROM dbo.bo bo WITH (NOLOCK)
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
        ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO
GO


/* ========== 46 / 060b_grant_sp_HCA_reverter_checkin_dossier.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 060b_grant_sp_HCA_reverter_checkin_dossier.sql
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
    PRINT N'AVISO: user portal_app inexistente — saltar GRANT 060b.';
ELSE IF OBJECT_ID(N'dbo.sp_HCA_reverter_checkin_dossier', N'P') IS NULL
    PRINT N'AVISO: sp_HCA_reverter_checkin_dossier inexistente — saltar GRANT 060b.';
ELSE
BEGIN
    GRANT EXECUTE ON dbo.sp_HCA_reverter_checkin_dossier TO [portal_app];
    PRINT N'OK: GRANT 060b.';
END
GO
GO


/* ========== 47 / 061_alter_view_HCA_encomenda_linhas_disponivel_portal.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 061_alter_view_HCA_encomenda_linhas_disponivel_portal.sql
-- Ambiente: UAT primeiro; Produção só no GO formal
-- =============================================================================
-- Expõe STOBS.u_dispPort como disponivel_no_portal (linhas de encomenda).
-- Não filtra linhas: documentos existentes mantêm todas as referências.
-- Pré-requisito: STOBS.u_dispPort (bit NOT NULL DEFAULT 0); relação por ref.
-- Base: definição actual (049) + JOIN STOBS.
-- =============================================================================

CREATE OR ALTER VIEW dbo.view_HCA_encomenda_linhas
AS
SELECT
    bi.bistamp,
    bi.bostamp,
    bo.obrano,
    bo.ndos,
    bo.nmdos,
    bo.dataobra,
    bo.ousrhora,
    ISNULL(bo.fechada, 0) AS fecho,
    CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
    CAST(ISNULL(bo3.u_pickstat, 0) AS int) AS pick_status,
    CAST(ISNULL(bo3.u_urgente, 0) AS bit) AS urgente,
    bo.no AS cliente_no,
    bo.estab AS cliente_estab,
    LTRIM(RTRIM(bo.nome)) AS cliente_nome,

    LTRIM(RTRIM(bi.ref)) AS ref,
    LTRIM(RTRIM(bi.design)) AS design,
    LTRIM(RTRIM(COALESCE(
        NULLIF(LTRIM(RTRIM(ISNULL(bi.cor, ''))), ''),
        NULLIF(LTRIM(RTRIM(ISNULL(bi.u_cor, ''))), ''),
        ''
    ))) AS cor,
    LTRIM(RTRIM(ISNULL(bi.unidade, ''))) AS unidade,

    bi.qtt AS quantidade_atual,
    bi.qtt2 AS quantidade_fornecida,
    ISNULL(bi2.u_qttorig, 0) AS quantidade_original_campo,
    ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) AS quantidade_original_considerada,
    (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) AS quantidade_por_satisfazer,

    bi.edebito AS preco_unitario,
    ISNULL(bi2.u_prcorig, 0) AS preco_original_campo,

    ISNULL(bi2.u_qtdaut, 0) AS quantidade_autorizada,
    LTRIM(RTRIM(ISNULL(bi2.u_qtdautur, ''))) AS quantidade_autorizada_por,
    bi2.u_qtdautdt AS quantidade_autorizada_em,

    ISNULL(st.stock, 0) AS stock_disponivel,

    CAST(ISNULL(stobs.u_dispPort, 0) AS bit) AS disponivel_no_portal,

    bi.usrinis,
    bi.usrdata,
    bi.usrhora
FROM dbo.bi bi WITH (NOLOCK)
INNER JOIN dbo.bo bo WITH (NOLOCK)
    ON bo.bostamp = bi.bostamp
LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
    ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
    ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
LEFT JOIN dbo.st st WITH (NOLOCK)
    ON LTRIM(RTRIM(st.ref)) = LTRIM(RTRIM(bi.ref))
LEFT JOIN dbo.stobs stobs WITH (NOLOCK)
    ON LTRIM(RTRIM(stobs.ref)) = LTRIM(RTRIM(bi.ref));
GO
GO


/* ========== 48 / 062_create_u_HcaPrevEntrada_tables.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 062_create_u_HcaPrevEntrada_tables.sql
-- Ambiente: UAT primeiro; Produção só no GO formal
-- =============================================================================
-- Tabelas próprias do Portal (previsões de entrada). Prefixo u_Hca*.
-- Idempotente. Não altera STOBS.u_dispPort nem ST.stock.
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;

IF OBJECT_ID(N'dbo.u_HcaPrevEntrada', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.u_HcaPrevEntrada
    (
        Id          uniqueidentifier NOT NULL
            CONSTRAINT DF_u_HcaPrevEntrada_Id DEFAULT (NEWSEQUENTIALID()),
        DataInicio  date             NOT NULL,
        DataFim     date             NOT NULL,
        CriadoEm    datetime2(0)     NOT NULL
            CONSTRAINT DF_u_HcaPrevEntrada_CriadoEm DEFAULT (SYSUTCDATETIME()),
        CriadoPor   nvarchar(100)    NOT NULL
            CONSTRAINT DF_u_HcaPrevEntrada_CriadoPor DEFAULT (N''),
        AlteradoEm  datetime2(0)     NULL,
        AlteradoPor nvarchar(100)    NULL,
        CONSTRAINT PK_u_HcaPrevEntrada PRIMARY KEY (Id),
        CONSTRAINT UQ_u_HcaPrevEntrada_Periodo UNIQUE (DataInicio, DataFim),
        CONSTRAINT CK_u_HcaPrevEntrada_Datas CHECK (DataInicio <= DataFim)
    );
END;
GO

IF OBJECT_ID(N'dbo.u_HcaPrevEntradaLin', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.u_HcaPrevEntradaLin
    (
        Id                  uniqueidentifier NOT NULL
            CONSTRAINT DF_u_HcaPrevEntradaLin_Id DEFAULT (NEWSEQUENTIALID()),
        PrevisaoId          uniqueidentifier NOT NULL,
        Ref                 varchar(18)      NOT NULL,
        QuantidadePrevista  numeric(16, 2)   NOT NULL
            CONSTRAINT DF_u_HcaPrevEntradaLin_Qty DEFAULT (0),
        CONSTRAINT PK_u_HcaPrevEntradaLin PRIMARY KEY (Id),
        CONSTRAINT FK_u_HcaPrevEntradaLin_Cab
            FOREIGN KEY (PrevisaoId) REFERENCES dbo.u_HcaPrevEntrada (Id) ON DELETE CASCADE,
        CONSTRAINT UQ_u_HcaPrevEntradaLin_Ref UNIQUE (PrevisaoId, Ref),
        CONSTRAINT CK_u_HcaPrevEntradaLin_Qty CHECK (QuantidadePrevista >= 0)
    );
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_u_HcaPrevEntradaLin_PrevisaoId'
      AND object_id = OBJECT_ID(N'dbo.u_HcaPrevEntradaLin')
)
BEGIN
    CREATE INDEX IX_u_HcaPrevEntradaLin_PrevisaoId
        ON dbo.u_HcaPrevEntradaLin (PrevisaoId);
END;
GO
GO


/* ========== 49 / 063_create_sp_HCA_previsoes_entrada.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 063_create_sp_HCA_previsoes_entrada.sql
-- Ambiente: UAT primeiro; Produção só no GO formal
-- Pré-requisito: 062_create_u_HcaPrevEntrada_tables.sql
-- =============================================================================

SET NOCOUNT ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_listar
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        p.Id,
        p.DataInicio,
        p.DataFim,
        COUNT(l.Id) AS TotalLinhas,
        ISNULL(SUM(l.QuantidadePrevista), 0) AS QuantidadeTotal
    FROM dbo.u_HcaPrevEntrada p WITH (NOLOCK)
    LEFT JOIN dbo.u_HcaPrevEntradaLin l WITH (NOLOCK)
        ON l.PrevisaoId = p.Id
    GROUP BY p.Id, p.DataInicio, p.DataFim
    ORDER BY p.DataInicio DESC, p.DataFim DESC;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_obter
    @id uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        p.Id,
        p.DataInicio,
        p.DataFim
    FROM dbo.u_HcaPrevEntrada p WITH (NOLOCK)
    WHERE p.Id = @id;

    SELECT
        l.Id,
        l.PrevisaoId,
        LTRIM(RTRIM(l.Ref)) AS Ref,
        LTRIM(RTRIM(ISNULL(st.design, ''))) AS Design,
        l.QuantidadePrevista
    FROM dbo.u_HcaPrevEntradaLin l WITH (NOLOCK)
    LEFT JOIN dbo.st st WITH (NOLOCK)
        ON LTRIM(RTRIM(st.ref)) = LTRIM(RTRIM(l.Ref))
    WHERE l.PrevisaoId = @id
    ORDER BY LTRIM(RTRIM(l.Ref));
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_criar
    @dataInicio date,
    @dataFim    date,
    @usrlogin   nvarchar(100),
    @id         uniqueidentifier OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @dataInicio IS NULL OR @dataFim IS NULL
    BEGIN
        RAISERROR(N'Data início e data fim são obrigatórias.', 16, 1);
        RETURN;
    END;

    IF @dataInicio > @dataFim
    BEGIN
        RAISERROR(N'A data de início não pode ser posterior à data de fim.', 16, 1);
        RETURN;
    END;

    IF EXISTS (
        SELECT 1
        FROM dbo.u_HcaPrevEntrada WITH (UPDLOCK, HOLDLOCK)
        WHERE DataInicio = @dataInicio AND DataFim = @dataFim
    )
    BEGIN
        RAISERROR(N'Já existe uma previsão para este período (mesma data de início e fim).', 16, 1);
        RETURN;
    END;

    DECLARE @out TABLE (Id uniqueidentifier NOT NULL);

    INSERT INTO dbo.u_HcaPrevEntrada (DataInicio, DataFim, CriadoEm, CriadoPor)
    OUTPUT inserted.Id INTO @out
    VALUES (
        @dataInicio,
        @dataFim,
        SYSUTCDATETIME(),
        LEFT(LTRIM(RTRIM(ISNULL(@usrlogin, N''))), 100)
    );

    SELECT @id = Id FROM @out;

    SELECT @id AS Id, @dataInicio AS DataInicio, @dataFim AS DataFim;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_guardar
    @id       uniqueidentifier,
    @usrlogin nvarchar(100),
    @linhas   nvarchar(max) -- JSON: [{"ref":"…","quantidadePrevista":0}]
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF NOT EXISTS (SELECT 1 FROM dbo.u_HcaPrevEntrada WHERE Id = @id)
    BEGIN
        RAISERROR(N'Previsão não encontrada.', 16, 1);
        RETURN;
    END;

    BEGIN TRAN;

    DELETE FROM dbo.u_HcaPrevEntradaLin WHERE PrevisaoId = @id;

    IF @linhas IS NOT NULL AND LTRIM(RTRIM(@linhas)) <> N'' AND LTRIM(RTRIM(@linhas)) <> N'[]'
    BEGIN
        ;WITH src AS (
            SELECT
                LTRIM(RTRIM(j.ref)) AS Ref,
                CAST(j.quantidadePrevista AS numeric(16, 2)) AS QuantidadePrevista
            FROM OPENJSON(@linhas)
            WITH (
                ref nvarchar(40) '$.ref',
                quantidadePrevista float '$.quantidadePrevista'
            ) j
        )
        -- Id via DEFAULT (NEWSEQUENTIALID) — não usar NEWSEQUENTIALID() no SELECT
        INSERT INTO dbo.u_HcaPrevEntradaLin (PrevisaoId, Ref, QuantidadePrevista)
        SELECT
            @id,
            LEFT(s.Ref, 18),
            CASE WHEN s.QuantidadePrevista < 0 THEN 0 ELSE s.QuantidadePrevista END
        FROM src s
        WHERE s.Ref <> N''
          AND EXISTS (
              SELECT 1
              FROM dbo.stobs o WITH (NOLOCK)
              WHERE LTRIM(RTRIM(o.ref)) = s.Ref
                AND CAST(ISNULL(o.u_dispPort, 0) AS bit) = 1
          );
    END;

    UPDATE dbo.u_HcaPrevEntrada
    SET AlteradoEm = SYSUTCDATETIME(),
        AlteradoPor = LEFT(LTRIM(RTRIM(ISNULL(@usrlogin, N''))), 100)
    WHERE Id = @id;

    COMMIT TRAN;

    EXEC dbo.sp_HCA_prev_entrada_obter @id = @id;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_sugerir_artigos
    @q     nvarchar(100),
    @limit int = 20
AS
BEGIN
    SET NOCOUNT ON;

    IF @q IS NULL OR LTRIM(RTRIM(@q)) = N''
    BEGIN
        SELECT CAST(NULL AS varchar(18)) AS Ref, CAST(NULL AS varchar(60)) AS Design
        WHERE 1 = 0;
        RETURN;
    END;

    IF @limit IS NULL OR @limit < 1 SET @limit = 20;
    IF @limit > 50 SET @limit = 50;

    DECLARE @padrao nvarchar(110) = N'%' + REPLACE(REPLACE(REPLACE(LTRIM(RTRIM(@q)), N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]') + N'%';

    SELECT TOP (@limit)
        LTRIM(RTRIM(st.ref)) AS Ref,
        LTRIM(RTRIM(ISNULL(st.design, ''))) AS Design
    FROM dbo.st st WITH (NOLOCK)
    INNER JOIN dbo.stobs o WITH (NOLOCK)
        ON LTRIM(RTRIM(o.ref)) = LTRIM(RTRIM(st.ref))
    WHERE CAST(ISNULL(o.u_dispPort, 0) AS bit) = 1
      AND (
           LTRIM(RTRIM(st.ref)) LIKE @padrao
        OR LTRIM(RTRIM(ISNULL(st.design, ''))) LIKE @padrao
      )
    ORDER BY LTRIM(RTRIM(st.ref));
END;
GO
GO


/* ========== 50 / 063b_grant_sp_HCA_previsoes_entrada.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 063b_grant_sp_HCA_previsoes_entrada.sql
-- =============================================================================
-- Substituir [portal_app] se o login da app tiver outro nome.
-- Em UAT com sa, este script pode falhar se portal_app não existir — é opcional.
-- =============================================================================

IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
BEGIN
    GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.u_HcaPrevEntrada TO [portal_app];
    GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.u_HcaPrevEntradaLin TO [portal_app];
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_listar TO [portal_app];
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_obter TO [portal_app];
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_criar TO [portal_app];
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_guardar TO [portal_app];
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_sugerir_artigos TO [portal_app];
END;
GO
GO


/* ========== 51 / 064_alter_u_HcaPrevEntrada_ciclo.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 064_alter_u_HcaPrevEntrada_ciclo.sql
-- Ambiente: UAT primeiro; Produção só no GO formal
-- Pré-requisito: 062_create_u_HcaPrevEntrada_tables.sql
-- =============================================================================
-- PR1 — Infraestrutura do ciclo:
--   Fechada / FechadaEm / FechadaPor
--   Remove unique exacto (DataInicio, DataFim); overlap validado nas SPs
-- Não altera u_HcaPrevEntradaLin, BI2, ST.stock nem SPs de autorização.
--
-- Cutover: após este script, todas as previsões existentes ficam Fechada=0.
-- Se existirem várias, a criação de novas falha até restar no máximo uma aberta
-- (fechar as restantes manualmente em SQL com Fechada=1 — o fecho assistido é PR3).
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;

IF COL_LENGTH(N'dbo.u_HcaPrevEntrada', N'Fechada') IS NULL
BEGIN
    ALTER TABLE dbo.u_HcaPrevEntrada
        ADD Fechada bit NOT NULL
            CONSTRAINT DF_u_HcaPrevEntrada_Fechada DEFAULT (0);
END;
GO

IF COL_LENGTH(N'dbo.u_HcaPrevEntrada', N'FechadaEm') IS NULL
BEGIN
    ALTER TABLE dbo.u_HcaPrevEntrada
        ADD FechadaEm datetime2(0) NULL;
END;
GO

IF COL_LENGTH(N'dbo.u_HcaPrevEntrada', N'FechadaPor') IS NULL
BEGIN
    ALTER TABLE dbo.u_HcaPrevEntrada
        ADD FechadaPor nvarchar(100) NULL;
END;
GO

IF EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = N'UQ_u_HcaPrevEntrada_Periodo'
      AND object_id = OBJECT_ID(N'dbo.u_HcaPrevEntrada')
)
BEGIN
    ALTER TABLE dbo.u_HcaPrevEntrada
        DROP CONSTRAINT UQ_u_HcaPrevEntrada_Periodo;
END;
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = N'IX_u_HcaPrevEntrada_Periodo'
      AND object_id = OBJECT_ID(N'dbo.u_HcaPrevEntrada')
)
BEGIN
    CREATE INDEX IX_u_HcaPrevEntrada_Periodo
        ON dbo.u_HcaPrevEntrada (DataInicio, DataFim);
END;
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = N'IX_u_HcaPrevEntrada_Fechada'
      AND object_id = OBJECT_ID(N'dbo.u_HcaPrevEntrada')
)
BEGIN
    CREATE INDEX IX_u_HcaPrevEntrada_Fechada
        ON dbo.u_HcaPrevEntrada (Fechada)
        WHERE Fechada = 0;
END;
GO
GO


/* ========== 52 / 065_alter_sp_HCA_previsoes_entrada_ciclo.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 065_alter_sp_HCA_previsoes_entrada_ciclo.sql
-- Ambiente: UAT primeiro; Produção só no GO formal
-- Pré-requisito: 064_alter_u_HcaPrevEntrada_ciclo.sql
-- =============================================================================
-- PR1 — Estado Aberta/Fechada, anti-overlap inclusivo, no máximo 1 aberta.
-- Não implementa fecho/transferência, u_prevId nem tecto por previsão.
-- =============================================================================

SET NOCOUNT ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_listar
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        p.Id,
        p.DataInicio,
        p.DataFim,
        CAST(p.Fechada AS bit) AS Fechada,
        p.FechadaEm,
        LTRIM(RTRIM(ISNULL(p.FechadaPor, N''))) AS FechadaPor,
        COUNT(l.Id) AS TotalLinhas,
        ISNULL(SUM(l.QuantidadePrevista), 0) AS QuantidadeTotal
    FROM dbo.u_HcaPrevEntrada p WITH (NOLOCK)
    LEFT JOIN dbo.u_HcaPrevEntradaLin l WITH (NOLOCK)
        ON l.PrevisaoId = p.Id
    GROUP BY
        p.Id,
        p.DataInicio,
        p.DataFim,
        p.Fechada,
        p.FechadaEm,
        p.FechadaPor
    ORDER BY p.DataInicio DESC, p.DataFim DESC;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_obter
    @id uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        p.Id,
        p.DataInicio,
        p.DataFim,
        CAST(p.Fechada AS bit) AS Fechada,
        p.FechadaEm,
        LTRIM(RTRIM(ISNULL(p.FechadaPor, N''))) AS FechadaPor
    FROM dbo.u_HcaPrevEntrada p WITH (NOLOCK)
    WHERE p.Id = @id;

    SELECT
        l.Id,
        l.PrevisaoId,
        LTRIM(RTRIM(l.Ref)) AS Ref,
        LTRIM(RTRIM(ISNULL(st.design, ''))) AS Design,
        l.QuantidadePrevista
    FROM dbo.u_HcaPrevEntradaLin l WITH (NOLOCK)
    LEFT JOIN dbo.st st WITH (NOLOCK)
        ON LTRIM(RTRIM(st.ref)) = LTRIM(RTRIM(l.Ref))
    WHERE l.PrevisaoId = @id
    ORDER BY LTRIM(RTRIM(l.Ref));
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_criar
    @dataInicio date,
    @dataFim    date,
    @usrlogin   nvarchar(100),
    @id         uniqueidentifier OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @dataInicio IS NULL OR @dataFim IS NULL
    BEGIN
        RAISERROR(N'Data início e data fim são obrigatórias.', 16, 1);
        RETURN;
    END;

    IF @dataInicio > @dataFim
    BEGIN
        RAISERROR(N'A data de início não pode ser posterior à data de fim.', 16, 1);
        RETURN;
    END;

    BEGIN TRAN;

    IF EXISTS (
        SELECT 1
        FROM dbo.u_HcaPrevEntrada WITH (UPDLOCK, HOLDLOCK)
        WHERE Fechada = 0
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'Já existe uma previsão aberta. Feche-a antes de criar outra.', 16, 1);
        RETURN;
    END;

    IF EXISTS (
        SELECT 1
        FROM dbo.u_HcaPrevEntrada WITH (UPDLOCK, HOLDLOCK)
        WHERE DataInicio <= @dataFim
          AND DataFim >= @dataInicio
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'Já existe uma previsão com período sobreposto a estas datas.', 16, 1);
        RETURN;
    END;

    DECLARE @out TABLE (Id uniqueidentifier NOT NULL);

    INSERT INTO dbo.u_HcaPrevEntrada (
        DataInicio,
        DataFim,
        CriadoEm,
        CriadoPor,
        Fechada,
        FechadaEm,
        FechadaPor
    )
    OUTPUT inserted.Id INTO @out
    VALUES (
        @dataInicio,
        @dataFim,
        SYSUTCDATETIME(),
        LEFT(LTRIM(RTRIM(ISNULL(@usrlogin, N''))), 100),
        0,
        NULL,
        NULL
    );

    SELECT @id = Id FROM @out;

    COMMIT TRAN;

    SELECT
        @id AS Id,
        @dataInicio AS DataInicio,
        @dataFim AS DataFim,
        CAST(0 AS bit) AS Fechada,
        CAST(NULL AS datetime2(0)) AS FechadaEm,
        CAST(N'' AS nvarchar(100)) AS FechadaPor;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_guardar
    @id         uniqueidentifier,
    @usrlogin   nvarchar(100),
    @linhas     nvarchar(max), -- JSON: [{"ref":"…","quantidadePrevista":0}]
    @dataInicio date = NULL,
    @dataFim    date = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    DECLARE
        @fechada bit,
        @diAtual date,
        @dfAtual date;

    SELECT
        @fechada = Fechada,
        @diAtual = DataInicio,
        @dfAtual = DataFim
    FROM dbo.u_HcaPrevEntrada WITH (UPDLOCK, HOLDLOCK)
    WHERE Id = @id;

    IF @fechada IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Previsão não encontrada.', 16, 1);
        RETURN;
    END;

    IF @fechada = 1
    BEGIN
        ROLLBACK;
        RAISERROR(N'Previsão fechada: não pode ser alterada.', 16, 1);
        RETURN;
    END;

    IF @dataInicio IS NULL
        SET @dataInicio = @diAtual;
    IF @dataFim IS NULL
        SET @dataFim = @dfAtual;

    IF @dataInicio > @dataFim
    BEGIN
        ROLLBACK;
        RAISERROR(N'A data de início não pode ser posterior à data de fim.', 16, 1);
        RETURN;
    END;

    IF EXISTS (
        SELECT 1
        FROM dbo.u_HcaPrevEntrada WITH (UPDLOCK, HOLDLOCK)
        WHERE Id <> @id
          AND DataInicio <= @dataFim
          AND DataFim >= @dataInicio
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'Já existe uma previsão com período sobreposto a estas datas.', 16, 1);
        RETURN;
    END;

    UPDATE dbo.u_HcaPrevEntrada
    SET DataInicio = @dataInicio,
        DataFim = @dataFim,
        AlteradoEm = SYSUTCDATETIME(),
        AlteradoPor = LEFT(LTRIM(RTRIM(ISNULL(@usrlogin, N''))), 100)
    WHERE Id = @id;

    DELETE FROM dbo.u_HcaPrevEntradaLin WHERE PrevisaoId = @id;

    IF @linhas IS NOT NULL AND LTRIM(RTRIM(@linhas)) <> N'' AND LTRIM(RTRIM(@linhas)) <> N'[]'
    BEGIN
        ;WITH src AS (
            SELECT
                LTRIM(RTRIM(j.ref)) AS Ref,
                CAST(j.quantidadePrevista AS numeric(16, 2)) AS QuantidadePrevista
            FROM OPENJSON(@linhas)
            WITH (
                ref nvarchar(40) '$.ref',
                quantidadePrevista float '$.quantidadePrevista'
            ) j
        )
        INSERT INTO dbo.u_HcaPrevEntradaLin (PrevisaoId, Ref, QuantidadePrevista)
        SELECT
            @id,
            LEFT(s.Ref, 18),
            CASE WHEN s.QuantidadePrevista < 0 THEN 0 ELSE s.QuantidadePrevista END
        FROM src s
        WHERE s.Ref <> N''
          AND EXISTS (
              SELECT 1
              FROM dbo.stobs o WITH (NOLOCK)
              WHERE LTRIM(RTRIM(o.ref)) = s.Ref
                AND CAST(ISNULL(o.u_dispPort, 0) AS bit) = 1
          );
    END;

    COMMIT TRAN;

    EXEC dbo.sp_HCA_prev_entrada_obter @id = @id;
END;
GO
GO


/* ========== 53 / 065b_grant_sp_HCA_previsoes_entrada_ciclo.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 065b_grant_sp_HCA_previsoes_entrada_ciclo.sql
-- =============================================================================
-- Substituir [portal_app] se o login da app tiver outro nome.
-- Em UAT com sa, este script pode falhar se portal_app não existir — é opcional.
-- Pré-requisito: 064 + 065.
-- =============================================================================

IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
BEGIN
    GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.u_HcaPrevEntrada TO [portal_app];
    GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.u_HcaPrevEntradaLin TO [portal_app];
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_listar TO [portal_app];
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_obter TO [portal_app];
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_criar TO [portal_app];
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_guardar TO [portal_app];
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_sugerir_artigos TO [portal_app];
END;
GO
GO


/* ========== 54 / 068_alter_sp_HCA_atualizar_qtd_autorizada_prev.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 068_alter_sp_HCA_atualizar_qtd_autorizada_prev.sql
-- Ambiente: UAT primeiro; Produção só no GO formal
-- Pré-requisito: BI2.u_prevId varchar(50) NOT NULL DEFAULT '' ('' = sem associação; nunca NULL)
--                u_HcaPrevEntrada / Lin (062+064); SP base 046
-- Nota: script histórico mantido; deploy actual das SPs (NULL→'') = 073.
-- =============================================================================
-- PR2-A — Teto operacional = disponibilidade da previsão aberta.
--   Disponível(P,Ref) = Previsto − SUM(BI2.u_qtdaut WHERE u_prevId=P AND ref)
--   Alocado SEM filtro ndos (1→66→65 continua a consumir).
--   Sem fallback ST.stock. @permitir_acima_stock ignorado.
--   Índice de suporte (não UNIQUE).
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

/* ---------- Índice (várias linhas → mesma previsão; sem UNIQUE) ---------- */
-- bi2 no PHC costuma ter ANSI_NULLS OFF → índice filtrado (WHERE …) falha.
-- Usar índice normal (não filtrado).
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = N'IX_bi2_u_prevId'
      AND object_id = OBJECT_ID(N'dbo.bi2')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_bi2_u_prevId
        ON dbo.bi2 (u_prevId);
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_atualizar_qtd_autorizada
    @bistamp                   varchar(25),
    @quantidade_autorizada     numeric(16, 2),
    @usrlogin                  varchar(100),
    @valor_anterior_esperado   numeric(16, 2) = NULL,
    @permitir_acima_stock      bit = 0,  -- legado API; ignorado (sem bypass da previsão)
    @usrinis                   varchar(3) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bistamp IS NULL OR LTRIM(RTRIM(@bistamp)) = ''
    BEGIN
        RAISERROR(N'bistamp obrigatório.', 16, 1);
        RETURN;
    END;

    IF @quantidade_autorizada IS NULL OR @quantidade_autorizada < 0
    BEGIN
        RAISERROR(N'quantidade_autorizada inválida.', 16, 1);
        RETURN;
    END;

    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN
        RAISERROR(N'usrlogin obrigatório.', 16, 1);
        RETURN;
    END;

    -- Evitar warning de parâmetro não usado (compatibilidade de assinatura).
    SET @permitir_acima_stock = ISNULL(@permitir_acima_stock, 0);

    DECLARE
        @ref varchar(18),
        @bostamp varchar(25),
        @u_qtdaut_atual numeric(16, 2),
        @u_qtdautur_atual varchar(100),
        @qtt_atual numeric(16, 2),
        @edebito_atual numeric(16, 2),
        @primeira_autorizacao bit,
        @pickstat int,
        @prevIdAtual varchar(50),
        @prevIdGuid uniqueidentifier,
        @prevIdStr varchar(50),
        @fechada bit,
        @previsto numeric(16, 2),
        @alocado_outros numeric(16, 2),
        @disponivel numeric(16, 2),
        @tem_linha_prev bit,
        @agora datetime = GETDATE(),
        @usrdata datetime,
        @usrhora varchar(8),
        @usrinis_n varchar(3),
        @msg nvarchar(400);

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);

    BEGIN TRAN;

    SELECT
        @ref = LTRIM(RTRIM(bi.ref)),
        @bostamp = bi.bostamp,
        @u_qtdaut_atual = ISNULL(bi2.u_qtdaut, 0),
        @u_qtdautur_atual = ISNULL(bi2.u_qtdautur, ''),
        @qtt_atual = bi.qtt,
        @edebito_atual = bi.edebito,
        @prevIdAtual = LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))),
        @pickstat = CAST(ISNULL(bo3.u_pickstat, 0) AS int)
    FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bo3 bo3 WITH (UPDLOCK, ROWLOCK)
        ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE bi.bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT
      AND bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0;

    IF @ref IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Linha não encontrada ou documento fechado/série inválida.', 16, 1);
        RETURN;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bi2 WITH (UPDLOCK, ROWLOCK)
        WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT
    )
    BEGIN
        INSERT INTO dbo.bi2 (bi2stamp)
        VALUES (@bistamp);
        SET @prevIdAtual = '';
        SET @u_qtdaut_atual = 0;
        SET @u_qtdautur_atual = '';
    END;

    IF @valor_anterior_esperado IS NOT NULL AND @u_qtdaut_atual <> @valor_anterior_esperado
    BEGIN
        ROLLBACK;
        RAISERROR(N'Conflito de concorrência na quantidade autorizada.', 16, 1);
        RETURN;
    END;

    IF ISNULL(@pickstat, 0) >= 1
    BEGIN
        ROLLBACK;
        RAISERROR(N'Quantidade autorizada congelada (pronta para picking).', 16, 1);
        RETURN;
    END;

    SET @primeira_autorizacao = CASE
        WHEN LTRIM(RTRIM(ISNULL(@u_qtdautur_atual, ''))) = '' THEN 1
        ELSE 0
    END;

    /* ---------- Zero: libertar consumo; limpar u_prevId ---------- */
    IF @quantidade_autorizada = 0
    BEGIN
        IF @primeira_autorizacao = 1
        BEGIN
            UPDATE dbo.bi2
            SET u_qttorig = CASE
                WHEN ISNULL(u_qttorig, 0) = 0 THEN @qtt_atual
                ELSE u_qttorig
            END
            WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

            UPDATE dbo.bi
            SET
                qtt = 0,
                ettdeb = 0,
                usrinis = @usrinis_n,
                usrdata = @usrdata,
                usrhora = @usrhora
            WHERE bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

            UPDATE dbo.bo
            SET
                usrinis = @usrinis_n,
                usrdata = @usrdata,
                usrhora = @usrhora
            WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
        END;

        UPDATE dbo.bi2
        SET
            u_qtdaut = 0,
            u_qtdautur = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
            u_qtdautdt = @agora,
            u_prevId = NULL
        WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

        COMMIT;

        SELECT
            bi.bistamp,
            bi.bostamp,
            LTRIM(RTRIM(bi.ref)) AS ref,
            ISNULL(bi2.u_qtdaut, 0) AS quantidade_autorizada,
            LTRIM(RTRIM(ISNULL(bi2.u_qtdautur, ''))) AS quantidade_autorizada_por,
            bi2.u_qtdautdt AS quantidade_autorizada_em,
            bi.qtt AS quantidade_atual,
            ISNULL(bi2.u_qttorig, 0) AS quantidade_original_campo,
            ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) AS quantidade_original_considerada,
            bi.qtt2 AS quantidade_fornecida,
            CAST(0 AS numeric(16, 2)) AS stock_disponivel,
            CAST(0 AS numeric(16, 2)) AS soma_autorizada_artigo,
            @primeira_autorizacao AS primeira_autorizacao,
            CAST(NULL AS varchar(50)) AS u_prevId,
            CAST(0 AS numeric(16, 2)) AS previsto,
            CAST(0 AS numeric(16, 2)) AS alocado,
            CAST(0 AS numeric(16, 2)) AS disponivel_previsao
        FROM dbo.bi bi WITH (NOLOCK)
        LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE bi.bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

        RETURN;
    END;

    /* ---------- qty > 0: associar / manter previsão e validar capacidade ---------- */
    SET @prevIdGuid = NULL;
    SET @prevIdStr = NULL;
    SET @fechada = NULL;

    IF @prevIdAtual <> ''
    BEGIN
        SET @prevIdGuid = TRY_CONVERT(uniqueidentifier, @prevIdAtual);
        IF @prevIdGuid IS NULL
        BEGIN
            ROLLBACK;
            RAISERROR(N'A autorização está associada a uma previsão fechada.', 16, 1);
            RETURN;
        END;

        SELECT
            @fechada = CAST(ISNULL(p.Fechada, 0) AS bit),
            @prevIdStr = CONVERT(varchar(36), p.Id)
        FROM dbo.u_HcaPrevEntrada p WITH (UPDLOCK, ROWLOCK)
        WHERE p.Id = @prevIdGuid;

        IF @prevIdStr IS NULL
        BEGIN
            ROLLBACK;
            RAISERROR(N'A autorização está associada a uma previsão fechada.', 16, 1);
            RETURN;
        END;

        IF ISNULL(@fechada, 1) = 1
        BEGIN
            ROLLBACK;
            RAISERROR(N'A autorização está associada a uma previsão fechada.', 16, 1);
            RETURN;
        END;
    END
    ELSE
    BEGIN
        SELECT TOP (1)
            @prevIdGuid = p.Id,
            @prevIdStr = CONVERT(varchar(36), p.Id)
        FROM dbo.u_HcaPrevEntrada p WITH (UPDLOCK, ROWLOCK)
        WHERE ISNULL(p.Fechada, 0) = 0
        ORDER BY p.DataInicio ASC, p.DataFim ASC;

        IF @prevIdGuid IS NULL
        BEGIN
            ROLLBACK;
            RAISERROR(N'Não existe uma previsão de entrada aberta.', 16, 1);
            RETURN;
        END;
    END;

    SET @tem_linha_prev = 0;
    SET @previsto = NULL;

    SELECT
        @tem_linha_prev = 1,
        @previsto = ISNULL(l.QuantidadePrevista, 0)
    FROM dbo.u_HcaPrevEntradaLin l WITH (UPDLOCK, ROWLOCK)
    WHERE l.PrevisaoId = @prevIdGuid
      AND LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT = @ref COLLATE DATABASE_DEFAULT;

    IF ISNULL(@tem_linha_prev, 0) = 0
    BEGIN
        ROLLBACK;
        SET @msg = N'A referência ' + @ref + N' não tem quantidade prevista registada.';
        RAISERROR(@msg, 16, 1);
        RETURN;
    END;

    SET @previsto = ISNULL(@previsto, 0);

    -- Alocado noutras linhas do mesmo ciclo+ref (sem filtro ndos/fechada).
    SELECT @alocado_outros = ISNULL(SUM(ISNULL(bi2.u_qtdaut, 0)), 0)
    FROM dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bi bi WITH (UPDLOCK, ROWLOCK)
        ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
    WHERE LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))) COLLATE DATABASE_DEFAULT
          = @prevIdStr COLLATE DATABASE_DEFAULT
      AND LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT = @ref COLLATE DATABASE_DEFAULT
      AND bi.bistamp COLLATE DATABASE_DEFAULT <> @bistamp COLLATE DATABASE_DEFAULT;

    SET @alocado_outros = ISNULL(@alocado_outros, 0);
    SET @disponivel = @previsto - @alocado_outros;

    IF (@alocado_outros + @quantidade_autorizada) > @previsto
    BEGIN
        ROLLBACK;
        SET @msg = N'Quantidade prevista insuficiente. Disponível: '
            + CONVERT(nvarchar(40), CAST(@disponivel AS numeric(16, 2))) + N'.';
        RAISERROR(@msg, 16, 1);
        RETURN;
    END;

    IF @primeira_autorizacao = 1
    BEGIN
        UPDATE dbo.bi2
        SET u_qttorig = CASE
            WHEN ISNULL(u_qttorig, 0) = 0 THEN @qtt_atual
            ELSE u_qttorig
        END
        WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

        UPDATE dbo.bi
        SET
            qtt = @quantidade_autorizada,
            ettdeb = ROUND(@quantidade_autorizada * @edebito_atual, 2),
            usrinis = @usrinis_n,
            usrdata = @usrdata,
            usrhora = @usrhora
        WHERE bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

        UPDATE dbo.bo
        SET
            usrinis = @usrinis_n,
            usrdata = @usrdata,
            usrhora = @usrhora
        WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
    END;

    UPDATE dbo.bi2
    SET
        u_qtdaut = @quantidade_autorizada,
        u_qtdautur = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
        u_qtdautdt = @agora,
        u_prevId = @prevIdStr
    WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT
        bi.bistamp,
        bi.bostamp,
        LTRIM(RTRIM(bi.ref)) AS ref,
        ISNULL(bi2.u_qtdaut, 0) AS quantidade_autorizada,
        LTRIM(RTRIM(ISNULL(bi2.u_qtdautur, ''))) AS quantidade_autorizada_por,
        bi2.u_qtdautdt AS quantidade_autorizada_em,
        bi.qtt AS quantidade_atual,
        ISNULL(bi2.u_qttorig, 0) AS quantidade_original_campo,
        ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) AS quantidade_original_considerada,
        bi.qtt2 AS quantidade_fornecida,
        -- legado: coluna mantida; valor = disponível da previsão após esta linha
        (@previsto - (@alocado_outros + @quantidade_autorizada)) AS stock_disponivel,
        (@alocado_outros + @quantidade_autorizada) AS soma_autorizada_artigo,
        @primeira_autorizacao AS primeira_autorizacao,
        LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))) AS u_prevId,
        @previsto AS previsto,
        (@alocado_outros + @quantidade_autorizada) AS alocado,
        (@previsto - (@alocado_outros + @quantidade_autorizada)) AS disponivel_previsao
    FROM dbo.bi bi WITH (NOLOCK)
    LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    WHERE bi.bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;
END;
GO
GO


/* ========== 55 / 069_alter_sp_HCA_alocacao_proporcional_prev.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 069_alter_sp_HCA_alocacao_proporcional_prev.sql
-- Ambiente: UAT primeiro; Produção só no GO formal
-- Pré-requisito: 068 (teto previsão + IX_bi2_u_prevId); BI2.u_prevId varchar(50) NULL
-- =============================================================================
-- PR2-A — Alocação proporcional consome a previsão aberta.
--   Ignora @disponivel do cliente e ST.stock.
--   disponivel_usado = Previsto − Alocado(outras linhas fora do conjunto).
--   simular=0 grava u_qtdaut* + u_prevId; simular=1 não grava.
-- =============================================================================

SET NOCOUNT ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_alocacao_proporcional
    @ref          varchar(18),
    @usrlogin     varchar(100),
    @simular      bit = 0,
    @disponivel   numeric(16, 2) = NULL,  -- legado; ignorado (fonte = previsão)
    @cor          varchar(50) = NULL,
    @filtrar_cor  bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @ref IS NULL OR LTRIM(RTRIM(@ref)) = ''
    BEGIN
        RAISERROR(N'ref obrigatória.', 16, 1);
        RETURN;
    END;

    IF @simular = 0 AND (@usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = '')
    BEGIN
        RAISERROR(N'usrlogin obrigatório para gravar.', 16, 1);
        RETURN;
    END;

    -- Compatibilidade de assinatura: não usar @disponivel como teto.
    SET @disponivel = NULL;

    DECLARE
        @ref_n varchar(18) = LTRIM(RTRIM(@ref)),
        @cor_n varchar(50) = LTRIM(RTRIM(ISNULL(@cor, ''))),
        @prevIdGuid uniqueidentifier,
        @prevIdStr varchar(50),
        @previsto numeric(16, 2),
        @alocado_outros numeric(16, 2),
        @disponivel_usado numeric(16, 2),
        @tem_linha_prev bit,
        @R numeric(16, 4),
        @sobra int,
        @agora datetime = GETDATE(),
        @msg nvarchar(400);

    IF OBJECT_ID('tempdb..#linhas') IS NOT NULL
        DROP TABLE #linhas;

    CREATE TABLE #linhas (
        bistamp varchar(25) COLLATE DATABASE_DEFAULT NOT NULL PRIMARY KEY,
        bostamp varchar(25) COLLATE DATABASE_DEFAULT NOT NULL,
        dataobra datetime NULL,
        obrano int NULL,
        restante numeric(16, 4) NOT NULL,
        bruto numeric(16, 8) NOT NULL DEFAULT 0,
        auth_floor int NOT NULL DEFAULT 0,
        frac numeric(16, 8) NOT NULL DEFAULT 0,
        auth_final int NOT NULL DEFAULT 0,
        rn int NULL,
        primeira bit NOT NULL DEFAULT 0
    );

    BEGIN TRAN;

    SELECT TOP (1)
        @prevIdGuid = p.Id,
        @prevIdStr = CONVERT(varchar(36), p.Id)
    FROM dbo.u_HcaPrevEntrada p WITH (UPDLOCK, ROWLOCK)
    WHERE ISNULL(p.Fechada, 0) = 0
    ORDER BY p.DataInicio ASC, p.DataFim ASC;

    IF @prevIdGuid IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Não existe uma previsão de entrada aberta.', 16, 1);
        RETURN;
    END;

    SET @tem_linha_prev = 0;
    SET @previsto = NULL;

    SELECT
        @tem_linha_prev = 1,
        @previsto = ISNULL(l.QuantidadePrevista, 0)
    FROM dbo.u_HcaPrevEntradaLin l WITH (UPDLOCK, ROWLOCK)
    WHERE l.PrevisaoId = @prevIdGuid
      AND LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT = @ref_n COLLATE DATABASE_DEFAULT;

    IF ISNULL(@tem_linha_prev, 0) = 0
    BEGIN
        ROLLBACK;
        SET @msg = N'A referência ' + @ref_n + N' não tem quantidade prevista registada.';
        RAISERROR(@msg, 16, 1);
        RETURN;
    END;

    SET @previsto = ISNULL(@previsto, 0);

    INSERT INTO #linhas (bistamp, bostamp, dataobra, obrano, restante, primeira)
    SELECT
        bi.bistamp,
        bi.bostamp,
        bo.dataobra,
        bo.obrano,
        (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2),
        CASE WHEN LTRIM(RTRIM(ISNULL(bi2.u_qtdautur, ''))) = '' THEN 1 ELSE 0 END
    FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
        ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
          = @ref_n COLLATE DATABASE_DEFAULT
      AND bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0
      AND ISNULL(bo3.u_pickrdy, 0) = 0
      AND ISNULL(bo3.u_pickstat, 0) = 0
      AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0
      AND (
            @filtrar_cor = 0
         OR LTRIM(RTRIM(COALESCE(
                NULLIF(LTRIM(RTRIM(ISNULL(bi.cor, ''))), ''),
                NULLIF(LTRIM(RTRIM(ISNULL(bi.u_cor, ''))), ''),
                ''
            ))) COLLATE DATABASE_DEFAULT
            = @cor_n COLLATE DATABASE_DEFAULT
          );

    -- Anomalia: linha do conjunto com u_prevId de previsão fechada.
    IF EXISTS (
        SELECT 1
        FROM #linhas l
        INNER JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = l.bistamp COLLATE DATABASE_DEFAULT
        INNER JOIN dbo.u_HcaPrevEntrada p WITH (UPDLOCK, ROWLOCK)
            ON p.Id = TRY_CONVERT(uniqueidentifier, LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))))
        WHERE LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))) <> ''
          AND ISNULL(p.Fechada, 0) = 1
          AND ISNULL(bi2.u_qtdaut, 0) > 0
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'A autorização está associada a uma previsão fechada.', 16, 1);
        RETURN;
    END;

    -- Capacidade = Previsto − Alocado fora do conjunto a redistribuir (qualquer ndos).
    SELECT @alocado_outros = ISNULL(SUM(ISNULL(bi2.u_qtdaut, 0)), 0)
    FROM dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bi bi WITH (UPDLOCK, ROWLOCK)
        ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
    WHERE LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))) COLLATE DATABASE_DEFAULT
          = @prevIdStr COLLATE DATABASE_DEFAULT
      AND LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT = @ref_n COLLATE DATABASE_DEFAULT
      AND NOT EXISTS (
            SELECT 1 FROM #linhas l
            WHERE l.bistamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        );

    SET @alocado_outros = ISNULL(@alocado_outros, 0);
    SET @disponivel_usado = @previsto - @alocado_outros;
    IF @disponivel_usado < 0
        SET @disponivel_usado = 0;

    SELECT @R = ISNULL(SUM(restante), 0) FROM #linhas;

    IF @R = 0 OR @disponivel_usado <= 0
    BEGIN
        UPDATE #linhas SET auth_final = 0, bruto = 0, auth_floor = 0, frac = 0;
    END
    ELSE
    BEGIN
        UPDATE #linhas
        SET
            bruto = CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R),
            auth_floor = FLOOR(CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R)),
            frac = (CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R))
                   - FLOOR(CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R));

        UPDATE #linhas SET auth_final = auth_floor;

        SELECT @sobra = CAST(FLOOR(@disponivel_usado) AS int) - ISNULL(SUM(auth_floor), 0)
        FROM #linhas;

        ;WITH ranked AS (
            SELECT
                bistamp,
                ROW_NUMBER() OVER (
                    ORDER BY frac DESC, dataobra ASC, obrano ASC, bistamp ASC
                ) AS rn
            FROM #linhas
        )
        UPDATE l
        SET
            l.rn = r.rn,
            l.auth_final = CASE
                WHEN r.rn <= @sobra THEN l.auth_floor + 1
                ELSE l.auth_floor
            END
        FROM #linhas l
        INNER JOIN ranked r ON r.bistamp = l.bistamp;

        UPDATE #linhas
        SET auth_final = CASE
            WHEN auth_final > FLOOR(restante) THEN FLOOR(restante)
            ELSE auth_final
        END;
    END;

    IF @simular = 0
    BEGIN
        INSERT INTO dbo.bi2 (bi2stamp)
        SELECT l.bistamp
        FROM #linhas l
        WHERE NOT EXISTS (
            SELECT 1 FROM dbo.bi2 bi2
            WHERE bi2.bi2stamp COLLATE DATABASE_DEFAULT = l.bistamp COLLATE DATABASE_DEFAULT
        );

        UPDATE bi2
        SET u_qttorig = bi.qtt
        FROM dbo.bi2 bi2
        INNER JOIN #linhas l
            ON l.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
        INNER JOIN dbo.bi bi
            ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
        WHERE l.primeira = 1
          AND ISNULL(bi2.u_qttorig, 0) = 0;

        UPDATE bi
        SET
            qtt = l.auth_final,
            ettdeb = ROUND(l.auth_final * bi.edebito, 2),
            usrinis = LEFT(LTRIM(RTRIM(@usrlogin)), 3),
            usrdata = CAST(@agora AS date),
            usrhora = CONVERT(varchar(8), @agora, 108)
        FROM dbo.bi bi
        INNER JOIN #linhas l
            ON l.bistamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE l.primeira = 1;

        UPDATE bi2
        SET
            u_qtdaut = l.auth_final,
            u_qtdautur = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
            u_qtdautdt = @agora,
            u_prevId = CASE
                WHEN l.auth_final > 0 THEN @prevIdStr
                ELSE NULL
            END
        FROM dbo.bi2 bi2
        INNER JOIN #linhas l
            ON l.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT;
    END;

    COMMIT;

    SELECT
        @ref_n AS ref,
        CAST(0 AS numeric(16, 2)) AS stock_disponivel,
        @disponivel_usado AS disponivel_usado,
        @simular AS simular,
        ISNULL(SUM(auth_final), 0) AS soma_proposta,
        @previsto AS previsto,
        @alocado_outros AS alocado_outros,
        @prevIdStr AS u_prevId
    FROM #linhas;

    SELECT
        l.bistamp,
        l.bostamp,
        l.obrano,
        l.dataobra,
        l.restante AS quantidade_por_satisfazer,
        l.bruto,
        l.auth_final AS quantidade_proposta
    FROM #linhas l
    ORDER BY l.dataobra ASC, l.obrano ASC, l.bistamp ASC;
END;
GO
GO


/* ========== 56 / 070_alter_picking_clear_u_prevId.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 070_alter_picking_clear_u_prevId.sql
-- Ambiente: UAT primeiro; Produção só no GO formal
-- Pré-requisito: 056 (versão activa); BI2.u_prevId varchar(50) NULL
-- =============================================================================
-- PR2-A — Ao cancelar autorização no picking, limpar também u_prevId.
--   sp_HCA_picking_cancel
--   sp_HCA_marcar_pronta_picking (@pronta=0)
-- Não altera 1→66→65 (sem libertação nessas transições).
-- =============================================================================

SET NOCOUNT ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_picking_cancel
    @bostamp  varchar(25),
    @usrlogin varchar(100),
    @usrinis  varchar(3) = NULL,
    @motivo   varchar(254)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN RAISERROR(N'bostamp obrigatório.', 16, 1); RETURN; END;
    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN RAISERROR(N'usrlogin obrigatório.', 16, 1); RETURN; END;
    IF @motivo IS NULL OR LTRIM(RTRIM(@motivo)) = ''
    BEGIN RAISERROR(N'Motivo de cancelamento obrigatório.', 16, 1); RETURN; END;

    DECLARE @agora datetime = GETDATE(), @stat int, @usrinis_n varchar(3),
            @usrdata datetime, @usrhora varchar(8),
            @motivo_n varchar(254);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);
    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @motivo_n = LEFT(LTRIM(RTRIM(@motivo)), 254);

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = 1 AND ISNULL(bo.fechada, 0) = 0)
    BEGIN ROLLBACK; RAISERROR(N'Encomenda não encontrada ou documento fechado/série inválida.', 16, 1); RETURN; END;

    IF NOT EXISTS (SELECT 1 FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
                   WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT)
        INSERT INTO dbo.bo3 (bo3stamp) VALUES (@bostamp);

    SELECT @stat = CAST(ISNULL(u_pickstat, 0) AS int)
    FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    IF @stat <> 1
    BEGIN ROLLBACK; RAISERROR(N'Transição inválida: Cancelar Picking só a partir de Preparado (u_pickstat=1).', 16, 1); RETURN; END;

    INSERT INTO dbo.bi2 (bi2stamp)
    SELECT bi.bistamp FROM dbo.bi bi
    WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
      AND NOT EXISTS (SELECT 1 FROM dbo.bi2 bi2
                      WHERE bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT);

    UPDATE bi SET qtt = bi2.u_qttorig, ettdeb = ROUND(bi2.u_qttorig * bi.edebito, 2),
                  usrinis = @usrinis_n, usrdata = @usrdata, usrhora = @usrhora
    FROM dbo.bi bi
    INNER JOIN dbo.bi2 bi2 ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
      AND ISNULL(bi2.u_qttorig, 0) > 0;

    UPDATE bi2
    SET
        u_qtdaut = 0,
        u_qtdautur = '',
        u_qtdautdt = CAST('19000101' AS datetime),
        u_prevId = NULL
    FROM dbo.bi2 bi2
    INNER JOIN dbo.bi bi ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
    WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    UPDATE dbo.bo3
    SET u_pickrdy = 0, u_pickstat = 0,
        u_pickrdr = LEFT(LTRIM(RTRIM(@usrlogin)), 100), u_pickrdt = @agora,
        u_pickcobs = @motivo_n
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    UPDATE dbo.bo SET usrinis = @usrinis_n, usrdata = @usrdata, usrhora = @usrhora
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT bo.bostamp,
           CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
           CAST(ISNULL(bo3.u_pickstat, 0) AS int) AS pick_status,
           LTRIM(RTRIM(ISNULL(bo3.u_pickrdr, ''))) AS pronta_picking_por,
           CASE WHEN bo3.u_pickrdt IS NULL OR YEAR(bo3.u_pickrdt) < 1950 THEN CAST(NULL AS datetime) ELSE bo3.u_pickrdt END AS pronta_picking_em
    FROM dbo.bo bo WITH (NOLOCK)
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK) ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_marcar_pronta_picking
    @bostamp                varchar(25),
    @pronta                 bit,
    @usrlogin               varchar(100),
    @usrinis                varchar(3) = NULL,
    @confirmar_linhas_zero  bit = 0,
    @motivo                 varchar(254) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN
        RAISERROR(N'bostamp obrigatório.', 16, 1);
        RETURN;
    END;

    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN
        RAISERROR(N'usrlogin obrigatório.', 16, 1);
        RETURN;
    END;

    IF ISNULL(@pronta, 0) = 0 AND (@motivo IS NULL OR LTRIM(RTRIM(@motivo)) = '')
    BEGIN
        RAISERROR(N'Motivo de cancelamento obrigatório.', 16, 1);
        RETURN;
    END;

    DECLARE
        @agora datetime = GETDATE(),
        @usrdata datetime,
        @usrhora varchar(8),
        @usrinis_n varchar(3),
        @linhas_zero int = 0,
        @stat_atual int,
        @motivo_n varchar(254);

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);
    SET @motivo_n = LEFT(LTRIM(RTRIM(ISNULL(@motivo, ''))), 254);

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = 1
          AND ISNULL(bo.fechada, 0) = 0
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'Encomenda não encontrada ou documento fechado/série inválida.', 16, 1);
        RETURN;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
        WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
    )
        INSERT INTO dbo.bo3 (bo3stamp) VALUES (@bostamp);

    SELECT @stat_atual = CAST(ISNULL(u_pickstat, 0) AS int)
    FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    IF ISNULL(@pronta, 0) = 1
    BEGIN
        IF @stat_atual NOT IN (0)
        BEGIN
            ROLLBACK;
            RAISERROR(N'Transição inválida: só é possível marcar para picking a partir de Em Aberto (u_pickstat=0).', 16, 1);
            RETURN;
        END;

        SELECT @linhas_zero = COUNT(1)
        FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
        LEFT JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND ISNULL(bi2.u_qtdaut, 0) = 0
          AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;

        IF @linhas_zero > 0 AND ISNULL(@confirmar_linhas_zero, 0) = 0
        BEGIN
            ROLLBACK;
            RAISERROR(
                N'LINHAS_SEM_AUTORIZACAO: Existem linhas com quantidade autorizada a 0. Confirme para avançar.',
                16,
                1);
            RETURN;
        END;

        IF @linhas_zero > 0 AND ISNULL(@confirmar_linhas_zero, 0) = 1
        BEGIN
            INSERT INTO dbo.bi2 (bi2stamp)
            SELECT bi.bistamp
            FROM dbo.bi bi
            WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
              AND NOT EXISTS (
                  SELECT 1 FROM dbo.bi2 bi2
                  WHERE bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
              );

            UPDATE bi2
            SET
                u_qttorig = CASE WHEN ISNULL(bi2.u_qttorig, 0) = 0 THEN bi.qtt ELSE bi2.u_qttorig END,
                u_prcorig = CASE WHEN ISNULL(bi2.u_prcorig, 0) = 0 THEN bi.edebito ELSE bi2.u_prcorig END
            FROM dbo.bi2 bi2
            INNER JOIN dbo.bi bi
                ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
            WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
              AND ISNULL(bi2.u_qtdaut, 0) = 0
              AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;

            UPDATE bi
            SET
                qtt = ISNULL(bi2.u_qtdaut, 0),
                ettdeb = ROUND(ISNULL(bi2.u_qtdaut, 0) * bi.edebito, 2),
                usrinis = @usrinis_n,
                usrdata = @usrdata,
                usrhora = @usrhora
            FROM dbo.bi bi
            INNER JOIN dbo.bi2 bi2
                ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
            WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
              AND ISNULL(bi2.u_qtdaut, 0) = 0
              AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;
        END;
    END
    ELSE
    BEGIN
        IF @stat_atual NOT IN (1)
        BEGIN
            ROLLBACK;
            RAISERROR(N'Transição inválida: só é possível cancelar picking a partir de Preparado (u_pickstat=1).', 16, 1);
            RETURN;
        END;

        INSERT INTO dbo.bi2 (bi2stamp)
        SELECT bi.bistamp
        FROM dbo.bi bi
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND NOT EXISTS (
              SELECT 1 FROM dbo.bi2 bi2
              WHERE bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
          );

        UPDATE bi
        SET
            qtt = bi2.u_qttorig,
            ettdeb = ROUND(bi2.u_qttorig * bi.edebito, 2),
            usrinis = @usrinis_n,
            usrdata = @usrdata,
            usrhora = @usrhora
        FROM dbo.bi bi
        INNER JOIN dbo.bi2 bi2
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND ISNULL(bi2.u_qttorig, 0) > 0;

        UPDATE bi2
        SET
            u_qtdaut = 0,
            u_qtdautur = '',
            u_qtdautdt = CAST('19000101' AS datetime),
            u_prevId = NULL
        FROM dbo.bi2 bi2
        INNER JOIN dbo.bi bi
            ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
    END;

    UPDATE dbo.bo3
    SET
        u_pickrdy = ISNULL(@pronta, 0),
        u_pickstat = CASE WHEN ISNULL(@pronta, 0) = 1 THEN 1 ELSE 0 END,
        u_pickrdr = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
        u_pickrdt = @agora,
        u_pickcobs = CASE WHEN ISNULL(@pronta, 0) = 1 THEN '' ELSE @motivo_n END
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    UPDATE dbo.bo
    SET
        usrinis = @usrinis_n,
        usrdata = @usrdata,
        usrhora = @usrhora
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT
        bo.bostamp,
        CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
        LTRIM(RTRIM(ISNULL(bo3.u_pickrdr, ''))) AS pronta_picking_por,
        CASE
            WHEN bo3.u_pickrdt IS NULL OR YEAR(bo3.u_pickrdt) < 1950 THEN CAST(NULL AS datetime)
            ELSE bo3.u_pickrdt
        END AS pronta_picking_em,
        CAST(ISNULL(bo3.u_pickstat, 0) AS int) AS pick_status
    FROM dbo.bo bo WITH (NOLOCK)
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
        ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO
GO


/* ========== 57 / 073_fix_prev_entrada_empty_string.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 073_fix_prev_entrada_empty_string.sql
-- Ambiente: UAT primeiro; Produção só no GO formal
-- Pré-requisito: BI2.u_prevId varchar(50) NOT NULL DEFAULT '' (Framework / alter coluna)
--                068 índice IX_bi2_u_prevId; tabelas previsão 062+064
-- NÃO executar contra a BD a partir deste agente — deploy manual.
-- =============================================================================
-- PR2-A fix — u_prevId NEVER NULL: '' = sem associação.
--   Substitui clears/assigns NULL das SPs 068/069/070 por string vazia.
--   Lógica de negócio inalterada; só semântica NULL → ''.
--   Fontes: 068 (SP only), 069, 070 (ambas as SPs). Scripts históricos 068–070 mantidos.
-- =============================================================================

SET NOCOUNT ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_atualizar_qtd_autorizada
    @bistamp                   varchar(25),
    @quantidade_autorizada     numeric(16, 2),
    @usrlogin                  varchar(100),
    @valor_anterior_esperado   numeric(16, 2) = NULL,
    @permitir_acima_stock      bit = 0,  -- legado API; ignorado (sem bypass da previsão)
    @usrinis                   varchar(3) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bistamp IS NULL OR LTRIM(RTRIM(@bistamp)) = ''
    BEGIN
        RAISERROR(N'bistamp obrigatório.', 16, 1);
        RETURN;
    END;

    IF @quantidade_autorizada IS NULL OR @quantidade_autorizada < 0
    BEGIN
        RAISERROR(N'quantidade_autorizada inválida.', 16, 1);
        RETURN;
    END;

    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN
        RAISERROR(N'usrlogin obrigatório.', 16, 1);
        RETURN;
    END;

    -- Evitar warning de parâmetro não usado (compatibilidade de assinatura).
    SET @permitir_acima_stock = ISNULL(@permitir_acima_stock, 0);

    DECLARE
        @ref varchar(18),
        @bostamp varchar(25),
        @u_qtdaut_atual numeric(16, 2),
        @u_qtdautur_atual varchar(100),
        @qtt_atual numeric(16, 2),
        @edebito_atual numeric(16, 2),
        @primeira_autorizacao bit,
        @pickstat int,
        @prevIdAtual varchar(50),
        @prevIdGuid uniqueidentifier,
        @prevIdStr varchar(50),
        @fechada bit,
        @previsto numeric(16, 2),
        @alocado_outros numeric(16, 2),
        @disponivel numeric(16, 2),
        @tem_linha_prev bit,
        @agora datetime = GETDATE(),
        @usrdata datetime,
        @usrhora varchar(8),
        @usrinis_n varchar(3),
        @msg nvarchar(400);

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);

    BEGIN TRAN;

    SELECT
        @ref = LTRIM(RTRIM(bi.ref)),
        @bostamp = bi.bostamp,
        @u_qtdaut_atual = ISNULL(bi2.u_qtdaut, 0),
        @u_qtdautur_atual = ISNULL(bi2.u_qtdautur, ''),
        @qtt_atual = bi.qtt,
        @edebito_atual = bi.edebito,
        @prevIdAtual = LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))),
        @pickstat = CAST(ISNULL(bo3.u_pickstat, 0) AS int)
    FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bo3 bo3 WITH (UPDLOCK, ROWLOCK)
        ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE bi.bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT
      AND bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0;

    IF @ref IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Linha não encontrada ou documento fechado/série inválida.', 16, 1);
        RETURN;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bi2 WITH (UPDLOCK, ROWLOCK)
        WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT
    )
    BEGIN
        INSERT INTO dbo.bi2 (bi2stamp)
        VALUES (@bistamp);
        SET @prevIdAtual = '';
        SET @u_qtdaut_atual = 0;
        SET @u_qtdautur_atual = '';
    END;

    IF @valor_anterior_esperado IS NOT NULL AND @u_qtdaut_atual <> @valor_anterior_esperado
    BEGIN
        ROLLBACK;
        RAISERROR(N'Conflito de concorrência na quantidade autorizada.', 16, 1);
        RETURN;
    END;

    IF ISNULL(@pickstat, 0) >= 1
    BEGIN
        ROLLBACK;
        RAISERROR(N'Quantidade autorizada congelada (pronta para picking).', 16, 1);
        RETURN;
    END;

    SET @primeira_autorizacao = CASE
        WHEN LTRIM(RTRIM(ISNULL(@u_qtdautur_atual, ''))) = '' THEN 1
        ELSE 0
    END;

    /* ---------- Zero: libertar consumo; limpar u_prevId ---------- */
    IF @quantidade_autorizada = 0
    BEGIN
        IF @primeira_autorizacao = 1
        BEGIN
            UPDATE dbo.bi2
            SET u_qttorig = CASE
                WHEN ISNULL(u_qttorig, 0) = 0 THEN @qtt_atual
                ELSE u_qttorig
            END
            WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

            UPDATE dbo.bi
            SET
                qtt = 0,
                ettdeb = 0,
                usrinis = @usrinis_n,
                usrdata = @usrdata,
                usrhora = @usrhora
            WHERE bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

            UPDATE dbo.bo
            SET
                usrinis = @usrinis_n,
                usrdata = @usrdata,
                usrhora = @usrhora
            WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
        END;

        UPDATE dbo.bi2
        SET
            u_qtdaut = 0,
            u_qtdautur = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
            u_qtdautdt = @agora,
            u_prevId = ''
        WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

        COMMIT;

        SELECT
            bi.bistamp,
            bi.bostamp,
            LTRIM(RTRIM(bi.ref)) AS ref,
            ISNULL(bi2.u_qtdaut, 0) AS quantidade_autorizada,
            LTRIM(RTRIM(ISNULL(bi2.u_qtdautur, ''))) AS quantidade_autorizada_por,
            bi2.u_qtdautdt AS quantidade_autorizada_em,
            bi.qtt AS quantidade_atual,
            ISNULL(bi2.u_qttorig, 0) AS quantidade_original_campo,
            ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) AS quantidade_original_considerada,
            bi.qtt2 AS quantidade_fornecida,
            CAST(0 AS numeric(16, 2)) AS stock_disponivel,
            CAST(0 AS numeric(16, 2)) AS soma_autorizada_artigo,
            @primeira_autorizacao AS primeira_autorizacao,
            CAST('' AS varchar(50)) AS u_prevId,
            CAST(0 AS numeric(16, 2)) AS previsto,
            CAST(0 AS numeric(16, 2)) AS alocado,
            CAST(0 AS numeric(16, 2)) AS disponivel_previsao
        FROM dbo.bi bi WITH (NOLOCK)
        LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE bi.bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

        RETURN;
    END;

    /* ---------- qty > 0: associar / manter previsão e validar capacidade ---------- */
    SET @prevIdGuid = NULL;
    SET @prevIdStr = NULL;
    SET @fechada = NULL;

    IF @prevIdAtual <> ''
    BEGIN
        SET @prevIdGuid = TRY_CONVERT(uniqueidentifier, @prevIdAtual);
        IF @prevIdGuid IS NULL
        BEGIN
            ROLLBACK;
            RAISERROR(N'A autorização está associada a uma previsão fechada.', 16, 1);
            RETURN;
        END;

        SELECT
            @fechada = CAST(ISNULL(p.Fechada, 0) AS bit),
            @prevIdStr = CONVERT(varchar(36), p.Id)
        FROM dbo.u_HcaPrevEntrada p WITH (UPDLOCK, ROWLOCK)
        WHERE p.Id = @prevIdGuid;

        IF @prevIdStr IS NULL
        BEGIN
            ROLLBACK;
            RAISERROR(N'A autorização está associada a uma previsão fechada.', 16, 1);
            RETURN;
        END;

        IF ISNULL(@fechada, 1) = 1
        BEGIN
            ROLLBACK;
            RAISERROR(N'A autorização está associada a uma previsão fechada.', 16, 1);
            RETURN;
        END;
    END
    ELSE
    BEGIN
        SELECT TOP (1)
            @prevIdGuid = p.Id,
            @prevIdStr = CONVERT(varchar(36), p.Id)
        FROM dbo.u_HcaPrevEntrada p WITH (UPDLOCK, ROWLOCK)
        WHERE ISNULL(p.Fechada, 0) = 0
        ORDER BY p.DataInicio ASC, p.DataFim ASC;

        IF @prevIdGuid IS NULL
        BEGIN
            ROLLBACK;
            RAISERROR(N'Não existe uma previsão de entrada aberta.', 16, 1);
            RETURN;
        END;
    END;

    SET @tem_linha_prev = 0;
    SET @previsto = NULL;

    SELECT
        @tem_linha_prev = 1,
        @previsto = ISNULL(l.QuantidadePrevista, 0)
    FROM dbo.u_HcaPrevEntradaLin l WITH (UPDLOCK, ROWLOCK)
    WHERE l.PrevisaoId = @prevIdGuid
      AND LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT = @ref COLLATE DATABASE_DEFAULT;

    IF ISNULL(@tem_linha_prev, 0) = 0
    BEGIN
        ROLLBACK;
        SET @msg = N'A referência ' + @ref + N' não tem quantidade prevista registada.';
        RAISERROR(@msg, 16, 1);
        RETURN;
    END;

    SET @previsto = ISNULL(@previsto, 0);

    -- Alocado noutras linhas do mesmo ciclo+ref (sem filtro ndos/fechada).
    SELECT @alocado_outros = ISNULL(SUM(ISNULL(bi2.u_qtdaut, 0)), 0)
    FROM dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bi bi WITH (UPDLOCK, ROWLOCK)
        ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
    WHERE LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))) COLLATE DATABASE_DEFAULT
          = @prevIdStr COLLATE DATABASE_DEFAULT
      AND LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT = @ref COLLATE DATABASE_DEFAULT
      AND bi.bistamp COLLATE DATABASE_DEFAULT <> @bistamp COLLATE DATABASE_DEFAULT;

    SET @alocado_outros = ISNULL(@alocado_outros, 0);
    SET @disponivel = @previsto - @alocado_outros;

    IF (@alocado_outros + @quantidade_autorizada) > @previsto
    BEGIN
        ROLLBACK;
        SET @msg = N'Quantidade prevista insuficiente. Disponível: '
            + CONVERT(nvarchar(40), CAST(@disponivel AS numeric(16, 2))) + N'.';
        RAISERROR(@msg, 16, 1);
        RETURN;
    END;

    IF @primeira_autorizacao = 1
    BEGIN
        UPDATE dbo.bi2
        SET u_qttorig = CASE
            WHEN ISNULL(u_qttorig, 0) = 0 THEN @qtt_atual
            ELSE u_qttorig
        END
        WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

        UPDATE dbo.bi
        SET
            qtt = @quantidade_autorizada,
            ettdeb = ROUND(@quantidade_autorizada * @edebito_atual, 2),
            usrinis = @usrinis_n,
            usrdata = @usrdata,
            usrhora = @usrhora
        WHERE bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

        UPDATE dbo.bo
        SET
            usrinis = @usrinis_n,
            usrdata = @usrdata,
            usrhora = @usrhora
        WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
    END;

    UPDATE dbo.bi2
    SET
        u_qtdaut = @quantidade_autorizada,
        u_qtdautur = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
        u_qtdautdt = @agora,
        u_prevId = @prevIdStr
    WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT
        bi.bistamp,
        bi.bostamp,
        LTRIM(RTRIM(bi.ref)) AS ref,
        ISNULL(bi2.u_qtdaut, 0) AS quantidade_autorizada,
        LTRIM(RTRIM(ISNULL(bi2.u_qtdautur, ''))) AS quantidade_autorizada_por,
        bi2.u_qtdautdt AS quantidade_autorizada_em,
        bi.qtt AS quantidade_atual,
        ISNULL(bi2.u_qttorig, 0) AS quantidade_original_campo,
        ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) AS quantidade_original_considerada,
        bi.qtt2 AS quantidade_fornecida,
        -- legado: coluna mantida; valor = disponível da previsão após esta linha
        (@previsto - (@alocado_outros + @quantidade_autorizada)) AS stock_disponivel,
        (@alocado_outros + @quantidade_autorizada) AS soma_autorizada_artigo,
        @primeira_autorizacao AS primeira_autorizacao,
        LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))) AS u_prevId,
        @previsto AS previsto,
        (@alocado_outros + @quantidade_autorizada) AS alocado,
        (@previsto - (@alocado_outros + @quantidade_autorizada)) AS disponivel_previsao
    FROM dbo.bi bi WITH (NOLOCK)
    LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    WHERE bi.bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_alocacao_proporcional
    @ref          varchar(18),
    @usrlogin     varchar(100),
    @simular      bit = 0,
    @disponivel   numeric(16, 2) = NULL,  -- legado; ignorado (fonte = previsão)
    @cor          varchar(50) = NULL,
    @filtrar_cor  bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @ref IS NULL OR LTRIM(RTRIM(@ref)) = ''
    BEGIN
        RAISERROR(N'ref obrigatória.', 16, 1);
        RETURN;
    END;

    IF @simular = 0 AND (@usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = '')
    BEGIN
        RAISERROR(N'usrlogin obrigatório para gravar.', 16, 1);
        RETURN;
    END;

    -- Compatibilidade de assinatura: não usar @disponivel como teto.
    SET @disponivel = NULL;

    DECLARE
        @ref_n varchar(18) = LTRIM(RTRIM(@ref)),
        @cor_n varchar(50) = LTRIM(RTRIM(ISNULL(@cor, ''))),
        @prevIdGuid uniqueidentifier,
        @prevIdStr varchar(50),
        @previsto numeric(16, 2),
        @alocado_outros numeric(16, 2),
        @disponivel_usado numeric(16, 2),
        @tem_linha_prev bit,
        @R numeric(16, 4),
        @sobra int,
        @agora datetime = GETDATE(),
        @msg nvarchar(400);

    IF OBJECT_ID('tempdb..#linhas') IS NOT NULL
        DROP TABLE #linhas;

    CREATE TABLE #linhas (
        bistamp varchar(25) COLLATE DATABASE_DEFAULT NOT NULL PRIMARY KEY,
        bostamp varchar(25) COLLATE DATABASE_DEFAULT NOT NULL,
        dataobra datetime NULL,
        obrano int NULL,
        restante numeric(16, 4) NOT NULL,
        bruto numeric(16, 8) NOT NULL DEFAULT 0,
        auth_floor int NOT NULL DEFAULT 0,
        frac numeric(16, 8) NOT NULL DEFAULT 0,
        auth_final int NOT NULL DEFAULT 0,
        rn int NULL,
        primeira bit NOT NULL DEFAULT 0
    );

    BEGIN TRAN;

    SELECT TOP (1)
        @prevIdGuid = p.Id,
        @prevIdStr = CONVERT(varchar(36), p.Id)
    FROM dbo.u_HcaPrevEntrada p WITH (UPDLOCK, ROWLOCK)
    WHERE ISNULL(p.Fechada, 0) = 0
    ORDER BY p.DataInicio ASC, p.DataFim ASC;

    IF @prevIdGuid IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Não existe uma previsão de entrada aberta.', 16, 1);
        RETURN;
    END;

    SET @tem_linha_prev = 0;
    SET @previsto = NULL;

    SELECT
        @tem_linha_prev = 1,
        @previsto = ISNULL(l.QuantidadePrevista, 0)
    FROM dbo.u_HcaPrevEntradaLin l WITH (UPDLOCK, ROWLOCK)
    WHERE l.PrevisaoId = @prevIdGuid
      AND LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT = @ref_n COLLATE DATABASE_DEFAULT;

    IF ISNULL(@tem_linha_prev, 0) = 0
    BEGIN
        ROLLBACK;
        SET @msg = N'A referência ' + @ref_n + N' não tem quantidade prevista registada.';
        RAISERROR(@msg, 16, 1);
        RETURN;
    END;

    SET @previsto = ISNULL(@previsto, 0);

    INSERT INTO #linhas (bistamp, bostamp, dataobra, obrano, restante, primeira)
    SELECT
        bi.bistamp,
        bi.bostamp,
        bo.dataobra,
        bo.obrano,
        (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2),
        CASE WHEN LTRIM(RTRIM(ISNULL(bi2.u_qtdautur, ''))) = '' THEN 1 ELSE 0 END
    FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
        ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
          = @ref_n COLLATE DATABASE_DEFAULT
      AND bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0
      AND ISNULL(bo3.u_pickrdy, 0) = 0
      AND ISNULL(bo3.u_pickstat, 0) = 0
      AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0
      AND (
            @filtrar_cor = 0
         OR LTRIM(RTRIM(COALESCE(
                NULLIF(LTRIM(RTRIM(ISNULL(bi.cor, ''))), ''),
                NULLIF(LTRIM(RTRIM(ISNULL(bi.u_cor, ''))), ''),
                ''
            ))) COLLATE DATABASE_DEFAULT
            = @cor_n COLLATE DATABASE_DEFAULT
          );

    -- Anomalia: linha do conjunto com u_prevId de previsão fechada.
    IF EXISTS (
        SELECT 1
        FROM #linhas l
        INNER JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = l.bistamp COLLATE DATABASE_DEFAULT
        INNER JOIN dbo.u_HcaPrevEntrada p WITH (UPDLOCK, ROWLOCK)
            ON p.Id = TRY_CONVERT(uniqueidentifier, LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))))
        WHERE LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))) <> ''
          AND ISNULL(p.Fechada, 0) = 1
          AND ISNULL(bi2.u_qtdaut, 0) > 0
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'A autorização está associada a uma previsão fechada.', 16, 1);
        RETURN;
    END;

    -- Capacidade = Previsto − Alocado fora do conjunto a redistribuir (qualquer ndos).
    SELECT @alocado_outros = ISNULL(SUM(ISNULL(bi2.u_qtdaut, 0)), 0)
    FROM dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bi bi WITH (UPDLOCK, ROWLOCK)
        ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
    WHERE LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))) COLLATE DATABASE_DEFAULT
          = @prevIdStr COLLATE DATABASE_DEFAULT
      AND LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT = @ref_n COLLATE DATABASE_DEFAULT
      AND NOT EXISTS (
            SELECT 1 FROM #linhas l
            WHERE l.bistamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        );

    SET @alocado_outros = ISNULL(@alocado_outros, 0);
    SET @disponivel_usado = @previsto - @alocado_outros;
    IF @disponivel_usado < 0
        SET @disponivel_usado = 0;

    SELECT @R = ISNULL(SUM(restante), 0) FROM #linhas;

    IF @R = 0 OR @disponivel_usado <= 0
    BEGIN
        UPDATE #linhas SET auth_final = 0, bruto = 0, auth_floor = 0, frac = 0;
    END
    ELSE
    BEGIN
        UPDATE #linhas
        SET
            bruto = CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R),
            auth_floor = FLOOR(CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R)),
            frac = (CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R))
                   - FLOOR(CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R));

        UPDATE #linhas SET auth_final = auth_floor;

        SELECT @sobra = CAST(FLOOR(@disponivel_usado) AS int) - ISNULL(SUM(auth_floor), 0)
        FROM #linhas;

        ;WITH ranked AS (
            SELECT
                bistamp,
                ROW_NUMBER() OVER (
                    ORDER BY frac DESC, dataobra ASC, obrano ASC, bistamp ASC
                ) AS rn
            FROM #linhas
        )
        UPDATE l
        SET
            l.rn = r.rn,
            l.auth_final = CASE
                WHEN r.rn <= @sobra THEN l.auth_floor + 1
                ELSE l.auth_floor
            END
        FROM #linhas l
        INNER JOIN ranked r ON r.bistamp = l.bistamp;

        UPDATE #linhas
        SET auth_final = CASE
            WHEN auth_final > FLOOR(restante) THEN FLOOR(restante)
            ELSE auth_final
        END;
    END;

    IF @simular = 0
    BEGIN
        INSERT INTO dbo.bi2 (bi2stamp)
        SELECT l.bistamp
        FROM #linhas l
        WHERE NOT EXISTS (
            SELECT 1 FROM dbo.bi2 bi2
            WHERE bi2.bi2stamp COLLATE DATABASE_DEFAULT = l.bistamp COLLATE DATABASE_DEFAULT
        );

        UPDATE bi2
        SET u_qttorig = bi.qtt
        FROM dbo.bi2 bi2
        INNER JOIN #linhas l
            ON l.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
        INNER JOIN dbo.bi bi
            ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
        WHERE l.primeira = 1
          AND ISNULL(bi2.u_qttorig, 0) = 0;

        UPDATE bi
        SET
            qtt = l.auth_final,
            ettdeb = ROUND(l.auth_final * bi.edebito, 2),
            usrinis = LEFT(LTRIM(RTRIM(@usrlogin)), 3),
            usrdata = CAST(@agora AS date),
            usrhora = CONVERT(varchar(8), @agora, 108)
        FROM dbo.bi bi
        INNER JOIN #linhas l
            ON l.bistamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE l.primeira = 1;

        UPDATE bi2
        SET
            u_qtdaut = l.auth_final,
            u_qtdautur = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
            u_qtdautdt = @agora,
            u_prevId = CASE
                WHEN l.auth_final > 0 THEN @prevIdStr
                ELSE ''
            END
        FROM dbo.bi2 bi2
        INNER JOIN #linhas l
            ON l.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT;
    END;

    COMMIT;

    SELECT
        @ref_n AS ref,
        CAST(0 AS numeric(16, 2)) AS stock_disponivel,
        @disponivel_usado AS disponivel_usado,
        @simular AS simular,
        ISNULL(SUM(auth_final), 0) AS soma_proposta,
        @previsto AS previsto,
        @alocado_outros AS alocado_outros,
        @prevIdStr AS u_prevId
    FROM #linhas;

    SELECT
        l.bistamp,
        l.bostamp,
        l.obrano,
        l.dataobra,
        l.restante AS quantidade_por_satisfazer,
        l.bruto,
        l.auth_final AS quantidade_proposta
    FROM #linhas l
    ORDER BY l.dataobra ASC, l.obrano ASC, l.bistamp ASC;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_picking_cancel
    @bostamp  varchar(25),
    @usrlogin varchar(100),
    @usrinis  varchar(3) = NULL,
    @motivo   varchar(254)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN RAISERROR(N'bostamp obrigatório.', 16, 1); RETURN; END;
    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN RAISERROR(N'usrlogin obrigatório.', 16, 1); RETURN; END;
    IF @motivo IS NULL OR LTRIM(RTRIM(@motivo)) = ''
    BEGIN RAISERROR(N'Motivo de cancelamento obrigatório.', 16, 1); RETURN; END;

    DECLARE @agora datetime = GETDATE(), @stat int, @usrinis_n varchar(3),
            @usrdata datetime, @usrhora varchar(8),
            @motivo_n varchar(254);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);
    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @motivo_n = LEFT(LTRIM(RTRIM(@motivo)), 254);

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = 1 AND ISNULL(bo.fechada, 0) = 0)
    BEGIN ROLLBACK; RAISERROR(N'Encomenda não encontrada ou documento fechado/série inválida.', 16, 1); RETURN; END;

    IF NOT EXISTS (SELECT 1 FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
                   WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT)
        INSERT INTO dbo.bo3 (bo3stamp) VALUES (@bostamp);

    SELECT @stat = CAST(ISNULL(u_pickstat, 0) AS int)
    FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    IF @stat <> 1
    BEGIN ROLLBACK; RAISERROR(N'Transição inválida: Cancelar Picking só a partir de Preparado (u_pickstat=1).', 16, 1); RETURN; END;

    INSERT INTO dbo.bi2 (bi2stamp)
    SELECT bi.bistamp FROM dbo.bi bi
    WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
      AND NOT EXISTS (SELECT 1 FROM dbo.bi2 bi2
                      WHERE bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT);

    UPDATE bi SET qtt = bi2.u_qttorig, ettdeb = ROUND(bi2.u_qttorig * bi.edebito, 2),
                  usrinis = @usrinis_n, usrdata = @usrdata, usrhora = @usrhora
    FROM dbo.bi bi
    INNER JOIN dbo.bi2 bi2 ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
      AND ISNULL(bi2.u_qttorig, 0) > 0;

    UPDATE bi2
    SET
        u_qtdaut = 0,
        u_qtdautur = '',
        u_qtdautdt = CAST('19000101' AS datetime),
        u_prevId = ''
    FROM dbo.bi2 bi2
    INNER JOIN dbo.bi bi ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
    WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    UPDATE dbo.bo3
    SET u_pickrdy = 0, u_pickstat = 0,
        u_pickrdr = LEFT(LTRIM(RTRIM(@usrlogin)), 100), u_pickrdt = @agora,
        u_pickcobs = @motivo_n
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    UPDATE dbo.bo SET usrinis = @usrinis_n, usrdata = @usrdata, usrhora = @usrhora
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT bo.bostamp,
           CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
           CAST(ISNULL(bo3.u_pickstat, 0) AS int) AS pick_status,
           LTRIM(RTRIM(ISNULL(bo3.u_pickrdr, ''))) AS pronta_picking_por,
           CASE WHEN bo3.u_pickrdt IS NULL OR YEAR(bo3.u_pickrdt) < 1950 THEN CAST(NULL AS datetime) ELSE bo3.u_pickrdt END AS pronta_picking_em
    FROM dbo.bo bo WITH (NOLOCK)
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK) ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_marcar_pronta_picking
    @bostamp                varchar(25),
    @pronta                 bit,
    @usrlogin               varchar(100),
    @usrinis                varchar(3) = NULL,
    @confirmar_linhas_zero  bit = 0,
    @motivo                 varchar(254) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN
        RAISERROR(N'bostamp obrigatório.', 16, 1);
        RETURN;
    END;

    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN
        RAISERROR(N'usrlogin obrigatório.', 16, 1);
        RETURN;
    END;

    IF ISNULL(@pronta, 0) = 0 AND (@motivo IS NULL OR LTRIM(RTRIM(@motivo)) = '')
    BEGIN
        RAISERROR(N'Motivo de cancelamento obrigatório.', 16, 1);
        RETURN;
    END;

    DECLARE
        @agora datetime = GETDATE(),
        @usrdata datetime,
        @usrhora varchar(8),
        @usrinis_n varchar(3),
        @linhas_zero int = 0,
        @stat_atual int,
        @motivo_n varchar(254);

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);
    SET @motivo_n = LEFT(LTRIM(RTRIM(ISNULL(@motivo, ''))), 254);

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = 1
          AND ISNULL(bo.fechada, 0) = 0
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'Encomenda não encontrada ou documento fechado/série inválida.', 16, 1);
        RETURN;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
        WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
    )
        INSERT INTO dbo.bo3 (bo3stamp) VALUES (@bostamp);

    SELECT @stat_atual = CAST(ISNULL(u_pickstat, 0) AS int)
    FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    IF ISNULL(@pronta, 0) = 1
    BEGIN
        IF @stat_atual NOT IN (0)
        BEGIN
            ROLLBACK;
            RAISERROR(N'Transição inválida: só é possível marcar para picking a partir de Em Aberto (u_pickstat=0).', 16, 1);
            RETURN;
        END;

        SELECT @linhas_zero = COUNT(1)
        FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
        LEFT JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND ISNULL(bi2.u_qtdaut, 0) = 0
          AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;

        IF @linhas_zero > 0 AND ISNULL(@confirmar_linhas_zero, 0) = 0
        BEGIN
            ROLLBACK;
            RAISERROR(
                N'LINHAS_SEM_AUTORIZACAO: Existem linhas com quantidade autorizada a 0. Confirme para avançar.',
                16,
                1);
            RETURN;
        END;

        IF @linhas_zero > 0 AND ISNULL(@confirmar_linhas_zero, 0) = 1
        BEGIN
            INSERT INTO dbo.bi2 (bi2stamp)
            SELECT bi.bistamp
            FROM dbo.bi bi
            WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
              AND NOT EXISTS (
                  SELECT 1 FROM dbo.bi2 bi2
                  WHERE bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
              );

            UPDATE bi2
            SET
                u_qttorig = CASE WHEN ISNULL(bi2.u_qttorig, 0) = 0 THEN bi.qtt ELSE bi2.u_qttorig END,
                u_prcorig = CASE WHEN ISNULL(bi2.u_prcorig, 0) = 0 THEN bi.edebito ELSE bi2.u_prcorig END
            FROM dbo.bi2 bi2
            INNER JOIN dbo.bi bi
                ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
            WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
              AND ISNULL(bi2.u_qtdaut, 0) = 0
              AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;

            UPDATE bi
            SET
                qtt = ISNULL(bi2.u_qtdaut, 0),
                ettdeb = ROUND(ISNULL(bi2.u_qtdaut, 0) * bi.edebito, 2),
                usrinis = @usrinis_n,
                usrdata = @usrdata,
                usrhora = @usrhora
            FROM dbo.bi bi
            INNER JOIN dbo.bi2 bi2
                ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
            WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
              AND ISNULL(bi2.u_qtdaut, 0) = 0
              AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;
        END;
    END
    ELSE
    BEGIN
        IF @stat_atual NOT IN (1)
        BEGIN
            ROLLBACK;
            RAISERROR(N'Transição inválida: só é possível cancelar picking a partir de Preparado (u_pickstat=1).', 16, 1);
            RETURN;
        END;

        INSERT INTO dbo.bi2 (bi2stamp)
        SELECT bi.bistamp
        FROM dbo.bi bi
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND NOT EXISTS (
              SELECT 1 FROM dbo.bi2 bi2
              WHERE bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
          );

        UPDATE bi
        SET
            qtt = bi2.u_qttorig,
            ettdeb = ROUND(bi2.u_qttorig * bi.edebito, 2),
            usrinis = @usrinis_n,
            usrdata = @usrdata,
            usrhora = @usrhora
        FROM dbo.bi bi
        INNER JOIN dbo.bi2 bi2
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND ISNULL(bi2.u_qttorig, 0) > 0;

        UPDATE bi2
        SET
            u_qtdaut = 0,
            u_qtdautur = '',
            u_qtdautdt = CAST('19000101' AS datetime),
            u_prevId = ''
        FROM dbo.bi2 bi2
        INNER JOIN dbo.bi bi
            ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
    END;

    UPDATE dbo.bo3
    SET
        u_pickrdy = ISNULL(@pronta, 0),
        u_pickstat = CASE WHEN ISNULL(@pronta, 0) = 1 THEN 1 ELSE 0 END,
        u_pickrdr = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
        u_pickrdt = @agora,
        u_pickcobs = CASE WHEN ISNULL(@pronta, 0) = 1 THEN '' ELSE @motivo_n END
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    UPDATE dbo.bo
    SET
        usrinis = @usrinis_n,
        usrdata = @usrdata,
        usrhora = @usrhora
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT
        bo.bostamp,
        CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
        LTRIM(RTRIM(ISNULL(bo3.u_pickrdr, ''))) AS pronta_picking_por,
        CASE
            WHEN bo3.u_pickrdt IS NULL OR YEAR(bo3.u_pickrdt) < 1950 THEN CAST(NULL AS datetime)
            ELSE bo3.u_pickrdt
        END AS pronta_picking_em,
        CAST(ISNULL(bo3.u_pickstat, 0) AS int) AS pick_status
    FROM dbo.bo bo WITH (NOLOCK)
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
        ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO
GO


/* ========== 58 / 074_alter_sp_HCA_prev_entrada_obter_consumo.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 074_alter_sp_HCA_prev_entrada_obter_consumo.sql
-- Ambiente: UAT primeiro; Produção só no GO formal
-- Pré-requisito: 065 (sp_HCA_prev_entrada_obter); BI2.u_previd varchar(50) NOT NULL
-- =============================================================================
-- PR2-B1 — Visibilidade Previsto / Alocado / Disponível no detalhe Admin.
--   Só leitura. Não altera teto, BI2, Lin, autorização, picking, dados.
--   Alocado = SUM(u_qtdaut) WHERE u_previd = P AND bi.ref = Ref (sem filtro ndos).
-- =============================================================================

SET NOCOUNT ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_obter
    @id uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        p.Id,
        p.DataInicio,
        p.DataFim,
        CAST(p.Fechada AS bit) AS Fechada,
        p.FechadaEm,
        LTRIM(RTRIM(ISNULL(p.FechadaPor, N''))) AS FechadaPor
    FROM dbo.u_HcaPrevEntrada p WITH (NOLOCK)
    WHERE p.Id = @id;

    DECLARE @prevIdStr varchar(50) = CONVERT(varchar(50), @id);

    SELECT
        l.Id,
        l.PrevisaoId,
        LTRIM(RTRIM(l.Ref)) AS Ref,
        LTRIM(RTRIM(ISNULL(st.design, ''))) AS Design,
        l.QuantidadePrevista,
        ISNULL(a.QuantidadeAlocada, 0) AS QuantidadeAlocada,
        (l.QuantidadePrevista - ISNULL(a.QuantidadeAlocada, 0)) AS QuantidadeDisponivel
    FROM dbo.u_HcaPrevEntradaLin l WITH (NOLOCK)
    LEFT JOIN dbo.st st WITH (NOLOCK)
        ON LTRIM(RTRIM(st.ref)) COLLATE DATABASE_DEFAULT
         = LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT
    OUTER APPLY (
        SELECT SUM(ISNULL(bi2.u_qtdaut, 0)) AS QuantidadeAlocada
        FROM dbo.bi2 bi2 WITH (NOLOCK)
        INNER JOIN dbo.bi bi WITH (NOLOCK)
            ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
        WHERE LTRIM(RTRIM(ISNULL(bi2.u_previd, ''))) COLLATE DATABASE_DEFAULT
              = @prevIdStr COLLATE DATABASE_DEFAULT
          AND LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
              = LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT
    ) a
    WHERE l.PrevisaoId = @id
    ORDER BY LTRIM(RTRIM(l.Ref));
END;
GO
GO


/* ========== 59 / 075_alter_u_HcaPrevEntradaLin_cor.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 075_alter_u_HcaPrevEntradaLin_cor.sql
-- Ambiente: UAT primeiro; Produção só no GO formal
-- Pré-requisito: 062 (u_HcaPrevEntradaLin); limpeza fixtures PR2-A
-- =============================================================================
-- PR2-A2 — Previsão por Referência + Cor.
--   Cor varchar(100) NOT NULL DEFAULT '' (mesmo tipo/semântica de BI.u_cor).
--   Unicidade: (PrevisaoId, Ref, Cor). Remove UQ apenas (PrevisaoId, Ref).
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF COL_LENGTH(N'dbo.u_HcaPrevEntradaLin', N'Cor') IS NULL
BEGIN
    ALTER TABLE dbo.u_HcaPrevEntradaLin
        ADD Cor varchar(100) NOT NULL
            CONSTRAINT DF_u_HcaPrevEntradaLin_Cor DEFAULT ('');
END;
GO

IF EXISTS (
    SELECT 1
    FROM sys.key_constraints
    WHERE name = N'UQ_u_HcaPrevEntradaLin_Ref'
      AND parent_object_id = OBJECT_ID(N'dbo.u_HcaPrevEntradaLin')
)
BEGIN
    ALTER TABLE dbo.u_HcaPrevEntradaLin
        DROP CONSTRAINT UQ_u_HcaPrevEntradaLin_Ref;
END;
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.key_constraints
    WHERE name = N'UQ_u_HcaPrevEntradaLin_RefCor'
      AND parent_object_id = OBJECT_ID(N'dbo.u_HcaPrevEntradaLin')
)
BEGIN
    ALTER TABLE dbo.u_HcaPrevEntradaLin
        ADD CONSTRAINT UQ_u_HcaPrevEntradaLin_RefCor UNIQUE (PrevisaoId, Ref, Cor);
END;
GO
GO


/* ========== 60 / 076_alter_sps_prev_entrada_ref_cor.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 076_alter_sps_prev_entrada_ref_cor.sql
-- Ambiente: UAT primeiro; Produção só no GO formal
-- Pré-requisito: 075 (Cor + UQ Ref+Cor); 073 (u_prevId ''); 074 (obter consumo)
-- =============================================================================
-- PR2-A2 — Capacidade / autorizar / alocar / obter / guardar por Ref + Cor.
--   Alocado = SUM(BI2.u_qtdaut) WHERE u_previd=P AND BI.ref=Ref AND BI.u_cor=Cor
--   Relação: BI2.bi2stamp = BI.bistamp. Sem BI2.ref. Sem ST.stock. Sem filtro ndos
--   no consumo. Comparação de Cor exacta com BI.u_cor (NOT NULL, sem TRIM/UPPER).
-- =============================================================================

SET NOCOUNT ON;
GO

/* ---------- obter: devolve Cor + Alocado/Disponível por Ref+Cor ---------- */
CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_obter
    @id uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        p.Id,
        p.DataInicio,
        p.DataFim,
        CAST(p.Fechada AS bit) AS Fechada,
        p.FechadaEm,
        LTRIM(RTRIM(ISNULL(p.FechadaPor, N''))) AS FechadaPor
    FROM dbo.u_HcaPrevEntrada p WITH (NOLOCK)
    WHERE p.Id = @id;

    DECLARE @prevIdStr varchar(50) = CONVERT(varchar(50), @id);

    SELECT
        l.Id,
        l.PrevisaoId,
        LTRIM(RTRIM(l.Ref)) AS Ref,
        l.Cor AS Cor,
        LTRIM(RTRIM(ISNULL(st.design, ''))) AS Design,
        l.QuantidadePrevista,
        ISNULL(a.QuantidadeAlocada, 0) AS QuantidadeAlocada,
        (l.QuantidadePrevista - ISNULL(a.QuantidadeAlocada, 0)) AS QuantidadeDisponivel
    FROM dbo.u_HcaPrevEntradaLin l WITH (NOLOCK)
    LEFT JOIN dbo.st st WITH (NOLOCK)
        ON LTRIM(RTRIM(st.ref)) COLLATE DATABASE_DEFAULT
         = LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT
    OUTER APPLY (
        SELECT SUM(ISNULL(bi2.u_qtdaut, 0)) AS QuantidadeAlocada
        FROM dbo.bi2 bi2 WITH (NOLOCK)
        INNER JOIN dbo.bi bi WITH (NOLOCK)
            ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
        WHERE LTRIM(RTRIM(ISNULL(bi2.u_previd, ''))) COLLATE DATABASE_DEFAULT
              = @prevIdStr COLLATE DATABASE_DEFAULT
          AND LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
              = LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT
          AND bi.u_cor COLLATE DATABASE_DEFAULT = l.Cor COLLATE DATABASE_DEFAULT
    ) a
    WHERE l.PrevisaoId = @id
    ORDER BY LTRIM(RTRIM(l.Ref)), l.Cor;
END;
GO

/* ---------- guardar: JSON inclui cor; unicidade PrevisaoId+Ref+Cor ---------- */
CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_guardar
    @id         uniqueidentifier,
    @usrlogin   nvarchar(100),
    @linhas     nvarchar(max), -- JSON: [{"ref":"…","cor":"…","quantidadePrevista":0}]
    @dataInicio date = NULL,
    @dataFim    date = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    DECLARE
        @fechada bit,
        @diAtual date,
        @dfAtual date;

    SELECT
        @fechada = Fechada,
        @diAtual = DataInicio,
        @dfAtual = DataFim
    FROM dbo.u_HcaPrevEntrada WITH (UPDLOCK, HOLDLOCK)
    WHERE Id = @id;

    IF @fechada IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Previsão não encontrada.', 16, 1);
        RETURN;
    END;

    IF @fechada = 1
    BEGIN
        ROLLBACK;
        RAISERROR(N'Previsão fechada: não pode ser alterada.', 16, 1);
        RETURN;
    END;

    IF @dataInicio IS NULL
        SET @dataInicio = @diAtual;
    IF @dataFim IS NULL
        SET @dataFim = @dfAtual;

    IF @dataInicio > @dataFim
    BEGIN
        ROLLBACK;
        RAISERROR(N'A data de início não pode ser posterior à data de fim.', 16, 1);
        RETURN;
    END;

    IF EXISTS (
        SELECT 1
        FROM dbo.u_HcaPrevEntrada WITH (UPDLOCK, HOLDLOCK)
        WHERE Id <> @id
          AND DataInicio <= @dataFim
          AND DataFim >= @dataInicio
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'Já existe uma previsão com período sobreposto a estas datas.', 16, 1);
        RETURN;
    END;

    UPDATE dbo.u_HcaPrevEntrada
    SET DataInicio = @dataInicio,
        DataFim = @dataFim,
        AlteradoEm = SYSUTCDATETIME(),
        AlteradoPor = LEFT(LTRIM(RTRIM(ISNULL(@usrlogin, N''))), 100)
    WHERE Id = @id;

    DELETE FROM dbo.u_HcaPrevEntradaLin WHERE PrevisaoId = @id;

    IF @linhas IS NOT NULL AND LTRIM(RTRIM(@linhas)) <> N'' AND LTRIM(RTRIM(@linhas)) <> N'[]'
    BEGIN
        ;WITH src AS (
            SELECT
                LTRIM(RTRIM(j.ref)) AS Ref,
                /* Cor: sem TRIM — mesma semântica de BI.u_cor (NOT NULL). */
                ISNULL(j.cor, '') AS Cor,
                CAST(j.quantidadePrevista AS numeric(16, 2)) AS QuantidadePrevista
            FROM OPENJSON(@linhas)
            WITH (
                ref nvarchar(40) '$.ref',
                cor nvarchar(100) '$.cor',
                quantidadePrevista float '$.quantidadePrevista'
            ) j
        ),
        dedup AS (
            SELECT
                Ref,
                Cor,
                QuantidadePrevista,
                ROW_NUMBER() OVER (
                    PARTITION BY Ref, Cor
                    ORDER BY (SELECT NULL)
                ) AS rn
            FROM src
            WHERE Ref <> N''
        )
        INSERT INTO dbo.u_HcaPrevEntradaLin (PrevisaoId, Ref, Cor, QuantidadePrevista)
        SELECT
            @id,
            LEFT(d.Ref, 18),
            LEFT(d.Cor, 100),
            CASE WHEN d.QuantidadePrevista < 0 THEN 0 ELSE d.QuantidadePrevista END
        FROM dedup d
        WHERE d.rn = 1
          AND EXISTS (
              SELECT 1
              FROM dbo.stobs o WITH (NOLOCK)
              WHERE LTRIM(RTRIM(o.ref)) = d.Ref
                AND CAST(ISNULL(o.u_dispPort, 0) AS bit) = 1
          );
    END;

    COMMIT TRAN;

    EXEC dbo.sp_HCA_prev_entrada_obter @id = @id;
END;
GO

/* ---------- sugestões de cor a partir de BI.u_cor (sem catálogo novo) ---------- */
CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_sugerir_cores
    @ref   varchar(18),
    @q     nvarchar(100) = NULL,
    @limit int = 30
AS
BEGIN
    SET NOCOUNT ON;

    IF @ref IS NULL OR LTRIM(RTRIM(@ref)) = ''
    BEGIN
        SELECT CAST(NULL AS varchar(100)) AS Cor WHERE 1 = 0;
        RETURN;
    END;

    IF @limit IS NULL OR @limit < 1 SET @limit = 30;
    IF @limit > 100 SET @limit = 100;

    DECLARE
        @ref_n varchar(18) = LTRIM(RTRIM(@ref)),
        @padrao nvarchar(110) = NULL;

    IF @q IS NOT NULL AND LTRIM(RTRIM(@q)) <> N''
        SET @padrao = N'%' + REPLACE(REPLACE(REPLACE(LTRIM(RTRIM(@q)), N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]') + N'%';

    SELECT TOP (@limit)
        c.Cor
    FROM (
        SELECT DISTINCT bi.u_cor AS Cor
        FROM dbo.bi bi WITH (NOLOCK)
        INNER JOIN dbo.stobs o WITH (NOLOCK)
            ON LTRIM(RTRIM(o.ref)) COLLATE DATABASE_DEFAULT
             = LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
        WHERE LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT = @ref_n COLLATE DATABASE_DEFAULT
          AND CAST(ISNULL(o.u_dispPort, 0) AS bit) = 1
          AND (
                @padrao IS NULL
             OR bi.u_cor LIKE @padrao
          )
    ) c
    ORDER BY CASE WHEN c.Cor = '' THEN 0 ELSE 1 END, c.Cor;
END;
GO

/* ---------- autorizar por Ref + Cor ---------- */
CREATE OR ALTER PROCEDURE dbo.sp_HCA_atualizar_qtd_autorizada
    @bistamp                   varchar(25),
    @quantidade_autorizada     numeric(16, 2),
    @usrlogin                  varchar(100),
    @valor_anterior_esperado   numeric(16, 2) = NULL,
    @permitir_acima_stock      bit = 0,  -- legado API; ignorado (sem bypass da previsão)
    @usrinis                   varchar(3) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bistamp IS NULL OR LTRIM(RTRIM(@bistamp)) = ''
    BEGIN
        RAISERROR(N'bistamp obrigatório.', 16, 1);
        RETURN;
    END;

    IF @quantidade_autorizada IS NULL OR @quantidade_autorizada < 0
    BEGIN
        RAISERROR(N'quantidade_autorizada inválida.', 16, 1);
        RETURN;
    END;

    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN
        RAISERROR(N'usrlogin obrigatório.', 16, 1);
        RETURN;
    END;

    SET @permitir_acima_stock = ISNULL(@permitir_acima_stock, 0);

    DECLARE
        @ref varchar(18),
        @cor varchar(100),
        @bostamp varchar(25),
        @u_qtdaut_atual numeric(16, 2),
        @u_qtdautur_atual varchar(100),
        @qtt_atual numeric(16, 2),
        @edebito_atual numeric(16, 2),
        @primeira_autorizacao bit,
        @pickstat int,
        @prevIdAtual varchar(50),
        @prevIdGuid uniqueidentifier,
        @prevIdStr varchar(50),
        @fechada bit,
        @previsto numeric(16, 2),
        @alocado_outros numeric(16, 2),
        @disponivel numeric(16, 2),
        @tem_linha_prev bit,
        @agora datetime = GETDATE(),
        @usrdata datetime,
        @usrhora varchar(8),
        @usrinis_n varchar(3),
        @msg nvarchar(400);

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);

    BEGIN TRAN;

    SELECT
        @ref = LTRIM(RTRIM(bi.ref)),
        @cor = bi.u_cor, /* exacto; sem TRIM */
        @bostamp = bi.bostamp,
        @u_qtdaut_atual = ISNULL(bi2.u_qtdaut, 0),
        @u_qtdautur_atual = ISNULL(bi2.u_qtdautur, ''),
        @qtt_atual = bi.qtt,
        @edebito_atual = bi.edebito,
        @prevIdAtual = LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))),
        @pickstat = CAST(ISNULL(bo3.u_pickstat, 0) AS int)
    FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bo3 bo3 WITH (UPDLOCK, ROWLOCK)
        ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE bi.bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT
      AND bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0;

    IF @ref IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Linha não encontrada ou documento fechado/série inválida.', 16, 1);
        RETURN;
    END;

    SET @cor = ISNULL(@cor, '');

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bi2 WITH (UPDLOCK, ROWLOCK)
        WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT
    )
    BEGIN
        INSERT INTO dbo.bi2 (bi2stamp)
        VALUES (@bistamp);
        SET @prevIdAtual = '';
        SET @u_qtdaut_atual = 0;
        SET @u_qtdautur_atual = '';
    END;

    IF @valor_anterior_esperado IS NOT NULL AND @u_qtdaut_atual <> @valor_anterior_esperado
    BEGIN
        ROLLBACK;
        RAISERROR(N'Conflito de concorrência na quantidade autorizada.', 16, 1);
        RETURN;
    END;

    IF ISNULL(@pickstat, 0) >= 1
    BEGIN
        ROLLBACK;
        RAISERROR(N'Quantidade autorizada congelada (pronta para picking).', 16, 1);
        RETURN;
    END;

    SET @primeira_autorizacao = CASE
        WHEN LTRIM(RTRIM(ISNULL(@u_qtdautur_atual, ''))) = '' THEN 1
        ELSE 0
    END;

    /* ---------- Zero: libertar consumo; limpar u_prevId ---------- */
    IF @quantidade_autorizada = 0
    BEGIN
        IF @primeira_autorizacao = 1
        BEGIN
            UPDATE dbo.bi2
            SET u_qttorig = CASE
                WHEN ISNULL(u_qttorig, 0) = 0 THEN @qtt_atual
                ELSE u_qttorig
            END
            WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

            UPDATE dbo.bi
            SET
                qtt = 0,
                ettdeb = 0,
                usrinis = @usrinis_n,
                usrdata = @usrdata,
                usrhora = @usrhora
            WHERE bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

            UPDATE dbo.bo
            SET
                usrinis = @usrinis_n,
                usrdata = @usrdata,
                usrhora = @usrhora
            WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
        END;

        UPDATE dbo.bi2
        SET
            u_qtdaut = 0,
            u_qtdautur = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
            u_qtdautdt = @agora,
            u_prevId = ''
        WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

        COMMIT;

        SELECT
            bi.bistamp,
            bi.bostamp,
            LTRIM(RTRIM(bi.ref)) AS ref,
            bi.u_cor AS cor,
            ISNULL(bi2.u_qtdaut, 0) AS quantidade_autorizada,
            LTRIM(RTRIM(ISNULL(bi2.u_qtdautur, ''))) AS quantidade_autorizada_por,
            bi2.u_qtdautdt AS quantidade_autorizada_em,
            bi.qtt AS quantidade_atual,
            ISNULL(bi2.u_qttorig, 0) AS quantidade_original_campo,
            ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) AS quantidade_original_considerada,
            bi.qtt2 AS quantidade_fornecida,
            CAST(0 AS numeric(16, 2)) AS stock_disponivel,
            CAST(0 AS numeric(16, 2)) AS soma_autorizada_artigo,
            @primeira_autorizacao AS primeira_autorizacao,
            CAST('' AS varchar(50)) AS u_prevId,
            CAST(0 AS numeric(16, 2)) AS previsto,
            CAST(0 AS numeric(16, 2)) AS alocado,
            CAST(0 AS numeric(16, 2)) AS disponivel_previsao
        FROM dbo.bi bi WITH (NOLOCK)
        LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE bi.bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

        RETURN;
    END;

    /* ---------- qty > 0: associar / manter previsão e validar capacidade ---------- */
    SET @prevIdGuid = NULL;
    SET @prevIdStr = NULL;
    SET @fechada = NULL;

    IF @prevIdAtual <> ''
    BEGIN
        SET @prevIdGuid = TRY_CONVERT(uniqueidentifier, @prevIdAtual);
        IF @prevIdGuid IS NULL
        BEGIN
            ROLLBACK;
            RAISERROR(N'A autorização está associada a uma previsão fechada.', 16, 1);
            RETURN;
        END;

        SELECT
            @fechada = CAST(ISNULL(p.Fechada, 0) AS bit),
            @prevIdStr = CONVERT(varchar(36), p.Id)
        FROM dbo.u_HcaPrevEntrada p WITH (UPDLOCK, ROWLOCK)
        WHERE p.Id = @prevIdGuid;

        IF @prevIdStr IS NULL
        BEGIN
            ROLLBACK;
            RAISERROR(N'A autorização está associada a uma previsão fechada.', 16, 1);
            RETURN;
        END;

        IF ISNULL(@fechada, 1) = 1
        BEGIN
            ROLLBACK;
            RAISERROR(N'A autorização está associada a uma previsão fechada.', 16, 1);
            RETURN;
        END;
    END
    ELSE
    BEGIN
        SELECT TOP (1)
            @prevIdGuid = p.Id,
            @prevIdStr = CONVERT(varchar(36), p.Id)
        FROM dbo.u_HcaPrevEntrada p WITH (UPDLOCK, ROWLOCK)
        WHERE ISNULL(p.Fechada, 0) = 0
        ORDER BY p.DataInicio ASC, p.DataFim ASC;

        IF @prevIdGuid IS NULL
        BEGIN
            ROLLBACK;
            RAISERROR(N'Não existe uma previsão de entrada aberta.', 16, 1);
            RETURN;
        END;
    END;

    SET @tem_linha_prev = 0;
    SET @previsto = NULL;

    SELECT
        @tem_linha_prev = 1,
        @previsto = ISNULL(l.QuantidadePrevista, 0)
    FROM dbo.u_HcaPrevEntradaLin l WITH (UPDLOCK, ROWLOCK)
    WHERE l.PrevisaoId = @prevIdGuid
      AND LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT = @ref COLLATE DATABASE_DEFAULT
      AND l.Cor COLLATE DATABASE_DEFAULT = @cor COLLATE DATABASE_DEFAULT;

    IF ISNULL(@tem_linha_prev, 0) = 0
    BEGIN
        ROLLBACK;
        SET @msg = N'A referência ' + @ref + N' não tem quantidade prevista registada.';
        RAISERROR(@msg, 16, 1);
        RETURN;
    END;

    SET @previsto = ISNULL(@previsto, 0);

    -- Alocado noutras linhas do mesmo ciclo+ref+cor (sem filtro ndos/fechada).
    SELECT @alocado_outros = ISNULL(SUM(ISNULL(bi2.u_qtdaut, 0)), 0)
    FROM dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bi bi WITH (UPDLOCK, ROWLOCK)
        ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
    WHERE LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))) COLLATE DATABASE_DEFAULT
          = @prevIdStr COLLATE DATABASE_DEFAULT
      AND LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT = @ref COLLATE DATABASE_DEFAULT
      AND bi.u_cor COLLATE DATABASE_DEFAULT = @cor COLLATE DATABASE_DEFAULT
      AND bi.bistamp COLLATE DATABASE_DEFAULT <> @bistamp COLLATE DATABASE_DEFAULT;

    SET @alocado_outros = ISNULL(@alocado_outros, 0);
    SET @disponivel = @previsto - @alocado_outros;

    IF (@alocado_outros + @quantidade_autorizada) > @previsto
    BEGIN
        ROLLBACK;
        SET @msg = N'Quantidade prevista insuficiente. Disponível: '
            + CONVERT(nvarchar(40), CAST(@disponivel AS numeric(16, 2))) + N'.';
        RAISERROR(@msg, 16, 1);
        RETURN;
    END;

    IF @primeira_autorizacao = 1
    BEGIN
        UPDATE dbo.bi2
        SET u_qttorig = CASE
            WHEN ISNULL(u_qttorig, 0) = 0 THEN @qtt_atual
            ELSE u_qttorig
        END
        WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

        UPDATE dbo.bi
        SET
            qtt = @quantidade_autorizada,
            ettdeb = ROUND(@quantidade_autorizada * @edebito_atual, 2),
            usrinis = @usrinis_n,
            usrdata = @usrdata,
            usrhora = @usrhora
        WHERE bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

        UPDATE dbo.bo
        SET
            usrinis = @usrinis_n,
            usrdata = @usrdata,
            usrhora = @usrhora
        WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
    END;

    UPDATE dbo.bi2
    SET
        u_qtdaut = @quantidade_autorizada,
        u_qtdautur = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
        u_qtdautdt = @agora,
        u_prevId = @prevIdStr
    WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT
        bi.bistamp,
        bi.bostamp,
        LTRIM(RTRIM(bi.ref)) AS ref,
        bi.u_cor AS cor,
        ISNULL(bi2.u_qtdaut, 0) AS quantidade_autorizada,
        LTRIM(RTRIM(ISNULL(bi2.u_qtdautur, ''))) AS quantidade_autorizada_por,
        bi2.u_qtdautdt AS quantidade_autorizada_em,
        bi.qtt AS quantidade_atual,
        ISNULL(bi2.u_qttorig, 0) AS quantidade_original_campo,
        ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) AS quantidade_original_considerada,
        bi.qtt2 AS quantidade_fornecida,
        (@previsto - (@alocado_outros + @quantidade_autorizada)) AS stock_disponivel,
        (@alocado_outros + @quantidade_autorizada) AS soma_autorizada_artigo,
        @primeira_autorizacao AS primeira_autorizacao,
        LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))) AS u_prevId,
        @previsto AS previsto,
        (@alocado_outros + @quantidade_autorizada) AS alocado,
        (@previsto - (@alocado_outros + @quantidade_autorizada)) AS disponivel_previsao
    FROM dbo.bi bi WITH (NOLOCK)
    LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    WHERE bi.bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;
END;
GO

/* ---------- alocação proporcional por Ref + Cor ---------- */
CREATE OR ALTER PROCEDURE dbo.sp_HCA_alocacao_proporcional
    @ref          varchar(18),
    @usrlogin     varchar(100),
    @simular      bit = 0,
    @disponivel   numeric(16, 2) = NULL,  -- legado; ignorado (fonte = previsão)
    @cor          varchar(100) = NULL,
    @filtrar_cor  bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @ref IS NULL OR LTRIM(RTRIM(@ref)) = ''
    BEGIN
        RAISERROR(N'ref obrigatória.', 16, 1);
        RETURN;
    END;

    IF @simular = 0 AND (@usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = '')
    BEGIN
        RAISERROR(N'usrlogin obrigatório para gravar.', 16, 1);
        RETURN;
    END;

    SET @disponivel = NULL;

    DECLARE
        @ref_n varchar(18) = LTRIM(RTRIM(@ref)),
        /* Capacidade sempre por uma combinação Ref+Cor; não misturar cores. */
        @cor_cap varchar(100) = CASE
            WHEN ISNULL(@filtrar_cor, 0) = 1 THEN ISNULL(@cor, '')
            ELSE ''
        END,
        @prevIdGuid uniqueidentifier,
        @prevIdStr varchar(50),
        @previsto numeric(16, 2),
        @alocado_outros numeric(16, 2),
        @disponivel_usado numeric(16, 2),
        @tem_linha_prev bit,
        @R numeric(16, 4),
        @sobra int,
        @agora datetime = GETDATE(),
        @msg nvarchar(400);

    IF OBJECT_ID('tempdb..#linhas') IS NOT NULL
        DROP TABLE #linhas;

    CREATE TABLE #linhas (
        bistamp varchar(25) COLLATE DATABASE_DEFAULT NOT NULL PRIMARY KEY,
        bostamp varchar(25) COLLATE DATABASE_DEFAULT NOT NULL,
        dataobra datetime NULL,
        obrano int NULL,
        restante numeric(16, 4) NOT NULL,
        bruto numeric(16, 8) NOT NULL DEFAULT 0,
        auth_floor int NOT NULL DEFAULT 0,
        frac numeric(16, 8) NOT NULL DEFAULT 0,
        auth_final int NOT NULL DEFAULT 0,
        rn int NULL,
        primeira bit NOT NULL DEFAULT 0
    );

    BEGIN TRAN;

    SELECT TOP (1)
        @prevIdGuid = p.Id,
        @prevIdStr = CONVERT(varchar(36), p.Id)
    FROM dbo.u_HcaPrevEntrada p WITH (UPDLOCK, ROWLOCK)
    WHERE ISNULL(p.Fechada, 0) = 0
    ORDER BY p.DataInicio ASC, p.DataFim ASC;

    IF @prevIdGuid IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Não existe uma previsão de entrada aberta.', 16, 1);
        RETURN;
    END;

    SET @tem_linha_prev = 0;
    SET @previsto = NULL;

    SELECT
        @tem_linha_prev = 1,
        @previsto = ISNULL(l.QuantidadePrevista, 0)
    FROM dbo.u_HcaPrevEntradaLin l WITH (UPDLOCK, ROWLOCK)
    WHERE l.PrevisaoId = @prevIdGuid
      AND LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT = @ref_n COLLATE DATABASE_DEFAULT
      AND l.Cor COLLATE DATABASE_DEFAULT = @cor_cap COLLATE DATABASE_DEFAULT;

    IF ISNULL(@tem_linha_prev, 0) = 0
    BEGIN
        ROLLBACK;
        SET @msg = N'A referência ' + @ref_n + N' não tem quantidade prevista registada.';
        RAISERROR(@msg, 16, 1);
        RETURN;
    END;

    SET @previsto = ISNULL(@previsto, 0);

    INSERT INTO #linhas (bistamp, bostamp, dataobra, obrano, restante, primeira)
    SELECT
        bi.bistamp,
        bi.bostamp,
        bo.dataobra,
        bo.obrano,
        (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2),
        CASE WHEN LTRIM(RTRIM(ISNULL(bi2.u_qtdautur, ''))) = '' THEN 1 ELSE 0 END
    FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
        ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
          = @ref_n COLLATE DATABASE_DEFAULT
      AND bi.u_cor COLLATE DATABASE_DEFAULT = @cor_cap COLLATE DATABASE_DEFAULT
      AND bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0
      AND ISNULL(bo3.u_pickrdy, 0) = 0
      AND ISNULL(bo3.u_pickstat, 0) = 0
      AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;

    IF EXISTS (
        SELECT 1
        FROM #linhas l
        INNER JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = l.bistamp COLLATE DATABASE_DEFAULT
        INNER JOIN dbo.u_HcaPrevEntrada p WITH (UPDLOCK, ROWLOCK)
            ON p.Id = TRY_CONVERT(uniqueidentifier, LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))))
        WHERE LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))) <> ''
          AND ISNULL(p.Fechada, 0) = 1
          AND ISNULL(bi2.u_qtdaut, 0) > 0
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'A autorização está associada a uma previsão fechada.', 16, 1);
        RETURN;
    END;

    SELECT @alocado_outros = ISNULL(SUM(ISNULL(bi2.u_qtdaut, 0)), 0)
    FROM dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bi bi WITH (UPDLOCK, ROWLOCK)
        ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
    WHERE LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))) COLLATE DATABASE_DEFAULT
          = @prevIdStr COLLATE DATABASE_DEFAULT
      AND LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT = @ref_n COLLATE DATABASE_DEFAULT
      AND bi.u_cor COLLATE DATABASE_DEFAULT = @cor_cap COLLATE DATABASE_DEFAULT
      AND NOT EXISTS (
            SELECT 1 FROM #linhas l
            WHERE l.bistamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        );

    SET @alocado_outros = ISNULL(@alocado_outros, 0);
    SET @disponivel_usado = @previsto - @alocado_outros;
    IF @disponivel_usado < 0
        SET @disponivel_usado = 0;

    SELECT @R = ISNULL(SUM(restante), 0) FROM #linhas;

    IF @R = 0 OR @disponivel_usado <= 0
    BEGIN
        UPDATE #linhas SET auth_final = 0, bruto = 0, auth_floor = 0, frac = 0;
    END
    ELSE
    BEGIN
        UPDATE #linhas
        SET
            bruto = CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R),
            auth_floor = FLOOR(CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R)),
            frac = (CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R))
                   - FLOOR(CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R));

        UPDATE #linhas SET auth_final = auth_floor;

        SELECT @sobra = CAST(FLOOR(@disponivel_usado) AS int) - ISNULL(SUM(auth_floor), 0)
        FROM #linhas;

        ;WITH ranked AS (
            SELECT
                bistamp,
                ROW_NUMBER() OVER (
                    ORDER BY frac DESC, dataobra ASC, obrano ASC, bistamp ASC
                ) AS rn
            FROM #linhas
        )
        UPDATE l
        SET
            l.rn = r.rn,
            l.auth_final = CASE
                WHEN r.rn <= @sobra THEN l.auth_floor + 1
                ELSE l.auth_floor
            END
        FROM #linhas l
        INNER JOIN ranked r ON r.bistamp = l.bistamp;

        UPDATE #linhas
        SET auth_final = CASE
            WHEN auth_final > FLOOR(restante) THEN FLOOR(restante)
            ELSE auth_final
        END;
    END;

    IF @simular = 0
    BEGIN
        INSERT INTO dbo.bi2 (bi2stamp)
        SELECT l.bistamp
        FROM #linhas l
        WHERE NOT EXISTS (
            SELECT 1 FROM dbo.bi2 bi2
            WHERE bi2.bi2stamp COLLATE DATABASE_DEFAULT = l.bistamp COLLATE DATABASE_DEFAULT
        );

        UPDATE bi2
        SET u_qttorig = bi.qtt
        FROM dbo.bi2 bi2
        INNER JOIN #linhas l
            ON l.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
        INNER JOIN dbo.bi bi
            ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
        WHERE l.primeira = 1
          AND ISNULL(bi2.u_qttorig, 0) = 0;

        UPDATE bi
        SET
            qtt = l.auth_final,
            ettdeb = ROUND(l.auth_final * bi.edebito, 2),
            usrinis = LEFT(LTRIM(RTRIM(@usrlogin)), 3),
            usrdata = CAST(@agora AS date),
            usrhora = CONVERT(varchar(8), @agora, 108)
        FROM dbo.bi bi
        INNER JOIN #linhas l
            ON l.bistamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE l.primeira = 1;

        UPDATE bi2
        SET
            u_qtdaut = l.auth_final,
            u_qtdautur = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
            u_qtdautdt = @agora,
            u_prevId = CASE
                WHEN l.auth_final > 0 THEN @prevIdStr
                ELSE ''
            END
        FROM dbo.bi2 bi2
        INNER JOIN #linhas l
            ON l.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT;
    END;

    COMMIT;

    SELECT
        @ref_n AS ref,
        @cor_cap AS cor,
        CAST(0 AS numeric(16, 2)) AS stock_disponivel,
        @disponivel_usado AS disponivel_usado,
        @simular AS simular,
        ISNULL(SUM(auth_final), 0) AS soma_proposta,
        @previsto AS previsto,
        @alocado_outros AS alocado_outros,
        @prevIdStr AS u_prevId
    FROM #linhas;

    SELECT
        l.bistamp,
        l.bostamp,
        l.obrano,
        l.dataobra,
        l.restante AS quantidade_por_satisfazer,
        l.bruto,
        l.auth_final AS quantidade_proposta
    FROM #linhas l
    ORDER BY l.dataobra ASC, l.obrano ASC, l.bistamp ASC;
END;
GO
GO


/* ========== 61 / 076b_grant_sp_HCA_prev_entrada_ref_cor.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 076b_grant_sp_HCA_prev_entrada_ref_cor.sql
-- =============================================================================

SET NOCOUNT ON;

IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
BEGIN
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_obter TO [portal_app];
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_guardar TO [portal_app];
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_sugerir_cores TO [portal_app];
    GRANT EXECUTE ON dbo.sp_HCA_atualizar_qtd_autorizada TO [portal_app];
    GRANT EXECUTE ON dbo.sp_HCA_alocacao_proporcional TO [portal_app];
END;
GO
GO


/* ========== 62 / 079_alter_sp_HCA_prev_entrada_criar_seed_linhas.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 079_alter_sp_HCA_prev_entrada_criar_seed_linhas.sql
-- Ambiente: UAT primeiro; Produção só no GO formal
-- Pré-requisito: 075 (Cor); 076 (obter/guardar Ref+Cor)
-- =============================================================================
-- Ao criar previsão: pré-preenche linhas (Ref + Cor) a partir de encomendas
-- abertas no período (ndos=1, fechada=0, dataobra no intervalo),
-- apenas artigos com STOBS.u_dispPort=1 e restante > 0.
-- QuantidadePrevista = 0 (histórico). Em deploy actual: ver 106
-- (soma do restante das encomendas; operador só ajusta excepções).
-- Semântica de Cor = BI.u_cor (exacta, sem TRIM).
-- =============================================================================

SET NOCOUNT ON;
GO

/* Filtered index IX_u_HcaPrevEntrada_Fechada requires these ON at CREATE time. */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_criar
    @dataInicio date,
    @dataFim    date,
    @usrlogin   nvarchar(100),
    @id         uniqueidentifier OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @dataInicio IS NULL OR @dataFim IS NULL
    BEGIN
        RAISERROR(N'Data início e data fim são obrigatórias.', 16, 1);
        RETURN;
    END;

    IF @dataInicio > @dataFim
    BEGIN
        RAISERROR(N'A data de início não pode ser posterior à data de fim.', 16, 1);
        RETURN;
    END;

    BEGIN TRAN;

    IF EXISTS (
        SELECT 1
        FROM dbo.u_HcaPrevEntrada WITH (UPDLOCK, HOLDLOCK)
        WHERE Fechada = 0
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'Já existe uma previsão aberta. Feche-a antes de criar outra.', 16, 1);
        RETURN;
    END;

    IF EXISTS (
        SELECT 1
        FROM dbo.u_HcaPrevEntrada WITH (UPDLOCK, HOLDLOCK)
        WHERE DataInicio <= @dataFim
          AND DataFim >= @dataInicio
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'Já existe uma previsão com período sobreposto a estas datas.', 16, 1);
        RETURN;
    END;

    DECLARE @out TABLE (Id uniqueidentifier NOT NULL);

    INSERT INTO dbo.u_HcaPrevEntrada (
        DataInicio,
        DataFim,
        CriadoEm,
        CriadoPor,
        Fechada,
        FechadaEm,
        FechadaPor
    )
    OUTPUT inserted.Id INTO @out
    VALUES (
        @dataInicio,
        @dataFim,
        SYSUTCDATETIME(),
        LEFT(LTRIM(RTRIM(ISNULL(@usrlogin, N''))), 100),
        0,
        NULL,
        NULL
    );

    SELECT @id = Id FROM @out;

    /* Seed: Ref + Cor distintos das encomendas abertas no período. */
    INSERT INTO dbo.u_HcaPrevEntradaLin (PrevisaoId, Ref, Cor, QuantidadePrevista)
    SELECT DISTINCT
        @id,
        LEFT(LTRIM(RTRIM(bi.ref)), 18),
        bi.u_cor,
        CAST(0 AS numeric(16, 2))
    FROM dbo.bi bi WITH (NOLOCK)
    INNER JOIN dbo.bo bo WITH (NOLOCK)
        ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    INNER JOIN dbo.stobs o WITH (NOLOCK)
        ON LTRIM(RTRIM(o.ref)) COLLATE DATABASE_DEFAULT
         = LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
    WHERE bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0
      AND CAST(bo.dataobra AS date) >= @dataInicio
      AND CAST(bo.dataobra AS date) <= @dataFim
      AND CAST(ISNULL(o.u_dispPort, 0) AS bit) = 1
      AND LTRIM(RTRIM(ISNULL(bi.ref, ''))) <> ''
      AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;

    COMMIT TRAN;

    SELECT
        @id AS Id,
        @dataInicio AS DataInicio,
        @dataFim AS DataFim,
        CAST(0 AS bit) AS Fechada,
        CAST(NULL AS datetime2(0)) AS FechadaEm,
        CAST(N'' AS nvarchar(100)) AS FechadaPor;
END;
GO
GO


/* ========== 63 / 080_create_sp_HCA_prev_entrada_fechar.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 080_create_sp_HCA_prev_entrada_fechar.sql
-- Ambiente: UAT primeiro; Produção só no GO formal
-- Pré-requisito: 064 (Fechada); 076 (obter)
-- =============================================================================
-- Fecho simples da previsão aberta (sem transferência de u_prevId).
-- Autorizações já associadas mantêm u_prevId; novas autorizações passam
-- a exigir outra previsão aberta.
-- =============================================================================

SET NOCOUNT ON;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_fechar
    @id       uniqueidentifier,
    @usrlogin nvarchar(100)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    DECLARE @fechada bit;

    SELECT @fechada = Fechada
    FROM dbo.u_HcaPrevEntrada WITH (UPDLOCK, ROWLOCK)
    WHERE Id = @id;

    IF @fechada IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Previsão não encontrada.', 16, 1);
        RETURN;
    END;

    IF @fechada = 1
    BEGIN
        ROLLBACK;
        RAISERROR(N'A previsão já está fechada.', 16, 1);
        RETURN;
    END;

    UPDATE dbo.u_HcaPrevEntrada
    SET Fechada = 1,
        FechadaEm = SYSUTCDATETIME(),
        FechadaPor = LEFT(LTRIM(RTRIM(ISNULL(@usrlogin, N''))), 100),
        AlteradoEm = SYSUTCDATETIME(),
        AlteradoPor = LEFT(LTRIM(RTRIM(ISNULL(@usrlogin, N''))), 100)
    WHERE Id = @id;

    COMMIT TRAN;

    EXEC dbo.sp_HCA_prev_entrada_obter @id = @id;
END;
GO

IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_fechar TO [portal_app];
GO
GO


/* ========== 64 / 081_create_sp_HCA_prev_entrada_atualizar_linhas.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 081_create_sp_HCA_prev_entrada_atualizar_linhas.sql
-- Ambiente: UAT primeiro; Produção só no GO formal
-- Pré-requisito: 075 (Cor); 076 (obter); 079 (seed na criação)
-- =============================================================================
-- Actualiza previsão ABERTA: adiciona Ref+Cor novos das encomendas abertas
-- no período da previsão. Histórico: linhas existentes NÃO alteradas.
-- Deploy actual: ver 106 — novas linhas com soma restante; qty=0 actualizada;
-- qty > 0 intacta.
-- =============================================================================

SET NOCOUNT ON;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_atualizar_linhas
    @id       uniqueidentifier,
    @usrlogin nvarchar(100)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    DECLARE
        @fechada bit,
        @dataInicio date,
        @dataFim date,
        @adicionadas int = 0;

    SELECT
        @fechada = Fechada,
        @dataInicio = DataInicio,
        @dataFim = DataFim
    FROM dbo.u_HcaPrevEntrada WITH (UPDLOCK, ROWLOCK)
    WHERE Id = @id;

    IF @fechada IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Previsão não encontrada.', 16, 1);
        RETURN;
    END;

    IF @fechada = 1
    BEGIN
        ROLLBACK;
        RAISERROR(N'Previsão fechada: não pode ser actualizada.', 16, 1);
        RETURN;
    END;

    ;WITH candidatos AS (
        SELECT DISTINCT
            LEFT(LTRIM(RTRIM(bi.ref)), 18) AS Ref,
            ISNULL(bi.u_cor, '') AS Cor
        FROM dbo.bi bi WITH (NOLOCK)
        INNER JOIN dbo.bo bo WITH (NOLOCK)
            ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
        LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        INNER JOIN dbo.stobs o WITH (NOLOCK)
            ON LTRIM(RTRIM(o.ref)) COLLATE DATABASE_DEFAULT
             = LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
        WHERE bo.ndos = 1
          AND ISNULL(bo.fechada, 0) = 0
          AND CAST(bo.dataobra AS date) >= @dataInicio
          AND CAST(bo.dataobra AS date) <= @dataFim
          AND CAST(ISNULL(o.u_dispPort, 0) AS bit) = 1
          AND LTRIM(RTRIM(ISNULL(bi.ref, ''))) <> ''
          AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0
    )
    INSERT INTO dbo.u_HcaPrevEntradaLin (PrevisaoId, Ref, Cor, QuantidadePrevista)
    SELECT
        @id,
        c.Ref,
        c.Cor,
        CAST(0 AS numeric(16, 2))
    FROM candidatos c
    WHERE NOT EXISTS (
        SELECT 1
        FROM dbo.u_HcaPrevEntradaLin l WITH (UPDLOCK, HOLDLOCK)
        WHERE l.PrevisaoId = @id
          AND LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT
              = c.Ref COLLATE DATABASE_DEFAULT
          AND l.Cor COLLATE DATABASE_DEFAULT = c.Cor COLLATE DATABASE_DEFAULT
    );

    SET @adicionadas = @@ROWCOUNT;

    UPDATE dbo.u_HcaPrevEntrada
    SET AlteradoEm = SYSUTCDATETIME(),
        AlteradoPor = LEFT(LTRIM(RTRIM(ISNULL(@usrlogin, N''))), 100)
    WHERE Id = @id;

    COMMIT TRAN;

    /* 1º RS: número de linhas novas (para mensagem UI). */
    SELECT @adicionadas AS LinhasAdicionadas;

    EXEC dbo.sp_HCA_prev_entrada_obter @id = @id;
END;
GO

IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_atualizar_linhas TO [portal_app];
GO
GO


/* ========== 65 / 082_alter_sp_HCA_atualizar_qtd_autorizada_sem_teto_prev.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 082_alter_sp_HCA_atualizar_qtd_autorizada_sem_teto_prev.sql
-- Ambiente: UAT primeiro; Produção só no GO formal
-- Pré-requisito: 076 (Ref+Cor); 073 (u_prevId ''); previsão aberta
-- =============================================================================
-- PR3-C — Remover teto de previsão em sp_HCA_atualizar_qtd_autorizada.
--   Autorização pode exceder Previsto; Disponível = Previsto − Alocado pode ser < 0.
--   Mantém: previsão aberta, u_previd, Ref+Cor, limpeza u_previd='' se u_qtdaut=0,
--   bloqueio u_pickstat >= 1, auditoria. Sem MAX(0). Sem ST.stock.
--   Inclui também (inalterados face a 076) obter/guardar/cores/alocação proporcional.
-- =============================================================================

SET NOCOUNT ON;
GO

/* ---------- obter: devolve Cor + Alocado/Disponível por Ref+Cor ---------- */
CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_obter
    @id uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        p.Id,
        p.DataInicio,
        p.DataFim,
        CAST(p.Fechada AS bit) AS Fechada,
        p.FechadaEm,
        LTRIM(RTRIM(ISNULL(p.FechadaPor, N''))) AS FechadaPor
    FROM dbo.u_HcaPrevEntrada p WITH (NOLOCK)
    WHERE p.Id = @id;

    DECLARE @prevIdStr varchar(50) = CONVERT(varchar(50), @id);

    SELECT
        l.Id,
        l.PrevisaoId,
        LTRIM(RTRIM(l.Ref)) AS Ref,
        l.Cor AS Cor,
        LTRIM(RTRIM(ISNULL(st.design, ''))) AS Design,
        l.QuantidadePrevista,
        ISNULL(a.QuantidadeAlocada, 0) AS QuantidadeAlocada,
        (l.QuantidadePrevista - ISNULL(a.QuantidadeAlocada, 0)) AS QuantidadeDisponivel
    FROM dbo.u_HcaPrevEntradaLin l WITH (NOLOCK)
    LEFT JOIN dbo.st st WITH (NOLOCK)
        ON LTRIM(RTRIM(st.ref)) COLLATE DATABASE_DEFAULT
         = LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT
    OUTER APPLY (
        SELECT SUM(ISNULL(bi2.u_qtdaut, 0)) AS QuantidadeAlocada
        FROM dbo.bi2 bi2 WITH (NOLOCK)
        INNER JOIN dbo.bi bi WITH (NOLOCK)
            ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
        WHERE LTRIM(RTRIM(ISNULL(bi2.u_previd, ''))) COLLATE DATABASE_DEFAULT
              = @prevIdStr COLLATE DATABASE_DEFAULT
          AND LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
              = LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT
          AND bi.u_cor COLLATE DATABASE_DEFAULT = l.Cor COLLATE DATABASE_DEFAULT
    ) a
    WHERE l.PrevisaoId = @id
    ORDER BY LTRIM(RTRIM(l.Ref)), l.Cor;
END;
GO

/* ---------- guardar: JSON inclui cor; unicidade PrevisaoId+Ref+Cor ---------- */
CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_guardar
    @id         uniqueidentifier,
    @usrlogin   nvarchar(100),
    @linhas     nvarchar(max), -- JSON: [{"ref":"…","cor":"…","quantidadePrevista":0}]
    @dataInicio date = NULL,
    @dataFim    date = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    DECLARE
        @fechada bit,
        @diAtual date,
        @dfAtual date;

    SELECT
        @fechada = Fechada,
        @diAtual = DataInicio,
        @dfAtual = DataFim
    FROM dbo.u_HcaPrevEntrada WITH (UPDLOCK, HOLDLOCK)
    WHERE Id = @id;

    IF @fechada IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Previsão não encontrada.', 16, 1);
        RETURN;
    END;

    IF @fechada = 1
    BEGIN
        ROLLBACK;
        RAISERROR(N'Previsão fechada: não pode ser alterada.', 16, 1);
        RETURN;
    END;

    IF @dataInicio IS NULL
        SET @dataInicio = @diAtual;
    IF @dataFim IS NULL
        SET @dataFim = @dfAtual;

    IF @dataInicio > @dataFim
    BEGIN
        ROLLBACK;
        RAISERROR(N'A data de início não pode ser posterior à data de fim.', 16, 1);
        RETURN;
    END;

    IF EXISTS (
        SELECT 1
        FROM dbo.u_HcaPrevEntrada WITH (UPDLOCK, HOLDLOCK)
        WHERE Id <> @id
          AND DataInicio <= @dataFim
          AND DataFim >= @dataInicio
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'Já existe uma previsão com período sobreposto a estas datas.', 16, 1);
        RETURN;
    END;

    UPDATE dbo.u_HcaPrevEntrada
    SET DataInicio = @dataInicio,
        DataFim = @dataFim,
        AlteradoEm = SYSUTCDATETIME(),
        AlteradoPor = LEFT(LTRIM(RTRIM(ISNULL(@usrlogin, N''))), 100)
    WHERE Id = @id;

    DELETE FROM dbo.u_HcaPrevEntradaLin WHERE PrevisaoId = @id;

    IF @linhas IS NOT NULL AND LTRIM(RTRIM(@linhas)) <> N'' AND LTRIM(RTRIM(@linhas)) <> N'[]'
    BEGIN
        ;WITH src AS (
            SELECT
                LTRIM(RTRIM(j.ref)) AS Ref,
                /* Cor: sem TRIM — mesma semântica de BI.u_cor (NOT NULL). */
                ISNULL(j.cor, '') AS Cor,
                CAST(j.quantidadePrevista AS numeric(16, 2)) AS QuantidadePrevista
            FROM OPENJSON(@linhas)
            WITH (
                ref nvarchar(40) '$.ref',
                cor nvarchar(100) '$.cor',
                quantidadePrevista float '$.quantidadePrevista'
            ) j
        ),
        dedup AS (
            SELECT
                Ref,
                Cor,
                QuantidadePrevista,
                ROW_NUMBER() OVER (
                    PARTITION BY Ref, Cor
                    ORDER BY (SELECT NULL)
                ) AS rn
            FROM src
            WHERE Ref <> N''
        )
        INSERT INTO dbo.u_HcaPrevEntradaLin (PrevisaoId, Ref, Cor, QuantidadePrevista)
        SELECT
            @id,
            LEFT(d.Ref, 18),
            LEFT(d.Cor, 100),
            CASE WHEN d.QuantidadePrevista < 0 THEN 0 ELSE d.QuantidadePrevista END
        FROM dedup d
        WHERE d.rn = 1
          AND EXISTS (
              SELECT 1
              FROM dbo.stobs o WITH (NOLOCK)
              WHERE LTRIM(RTRIM(o.ref)) = d.Ref
                AND CAST(ISNULL(o.u_dispPort, 0) AS bit) = 1
          );
    END;

    COMMIT TRAN;

    EXEC dbo.sp_HCA_prev_entrada_obter @id = @id;
END;
GO

/* ---------- sugestões de cor a partir de BI.u_cor (sem catálogo novo) ---------- */
CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_sugerir_cores
    @ref   varchar(18),
    @q     nvarchar(100) = NULL,
    @limit int = 30
AS
BEGIN
    SET NOCOUNT ON;

    IF @ref IS NULL OR LTRIM(RTRIM(@ref)) = ''
    BEGIN
        SELECT CAST(NULL AS varchar(100)) AS Cor WHERE 1 = 0;
        RETURN;
    END;

    IF @limit IS NULL OR @limit < 1 SET @limit = 30;
    IF @limit > 100 SET @limit = 100;

    DECLARE
        @ref_n varchar(18) = LTRIM(RTRIM(@ref)),
        @padrao nvarchar(110) = NULL;

    IF @q IS NOT NULL AND LTRIM(RTRIM(@q)) <> N''
        SET @padrao = N'%' + REPLACE(REPLACE(REPLACE(LTRIM(RTRIM(@q)), N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]') + N'%';

    SELECT TOP (@limit)
        c.Cor
    FROM (
        SELECT DISTINCT bi.u_cor AS Cor
        FROM dbo.bi bi WITH (NOLOCK)
        INNER JOIN dbo.stobs o WITH (NOLOCK)
            ON LTRIM(RTRIM(o.ref)) COLLATE DATABASE_DEFAULT
             = LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
        WHERE LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT = @ref_n COLLATE DATABASE_DEFAULT
          AND CAST(ISNULL(o.u_dispPort, 0) AS bit) = 1
          AND (
                @padrao IS NULL
             OR bi.u_cor LIKE @padrao
          )
    ) c
    ORDER BY CASE WHEN c.Cor = '' THEN 0 ELSE 1 END, c.Cor;
END;
GO

/* ---------- autorizar por Ref + Cor ---------- */
CREATE OR ALTER PROCEDURE dbo.sp_HCA_atualizar_qtd_autorizada
    @bistamp                   varchar(25),
    @quantidade_autorizada     numeric(16, 2),
    @usrlogin                  varchar(100),
    @valor_anterior_esperado   numeric(16, 2) = NULL,
    @permitir_acima_stock      bit = 0,  -- legado API; ignorado (PR3-C: sem teto de previsão)
    @usrinis                   varchar(3) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bistamp IS NULL OR LTRIM(RTRIM(@bistamp)) = ''
    BEGIN
        RAISERROR(N'bistamp obrigatório.', 16, 1);
        RETURN;
    END;

    IF @quantidade_autorizada IS NULL OR @quantidade_autorizada < 0
    BEGIN
        RAISERROR(N'quantidade_autorizada inválida.', 16, 1);
        RETURN;
    END;

    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN
        RAISERROR(N'usrlogin obrigatório.', 16, 1);
        RETURN;
    END;

    SET @permitir_acima_stock = ISNULL(@permitir_acima_stock, 0);

    DECLARE
        @ref varchar(18),
        @cor varchar(100),
        @bostamp varchar(25),
        @u_qtdaut_atual numeric(16, 2),
        @u_qtdautur_atual varchar(100),
        @qtt_atual numeric(16, 2),
        @edebito_atual numeric(16, 2),
        @primeira_autorizacao bit,
        @pickstat int,
        @prevIdAtual varchar(50),
        @prevIdGuid uniqueidentifier,
        @prevIdStr varchar(50),
        @fechada bit,
        @previsto numeric(16, 2),
        @alocado_outros numeric(16, 2),
        @tem_linha_prev bit,
        @agora datetime = GETDATE(),
        @usrdata datetime,
        @usrhora varchar(8),
        @usrinis_n varchar(3),
        @msg nvarchar(400);

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);

    BEGIN TRAN;

    SELECT
        @ref = LTRIM(RTRIM(bi.ref)),
        @cor = bi.u_cor, /* exacto; sem TRIM */
        @bostamp = bi.bostamp,
        @u_qtdaut_atual = ISNULL(bi2.u_qtdaut, 0),
        @u_qtdautur_atual = ISNULL(bi2.u_qtdautur, ''),
        @qtt_atual = bi.qtt,
        @edebito_atual = bi.edebito,
        @prevIdAtual = LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))),
        @pickstat = CAST(ISNULL(bo3.u_pickstat, 0) AS int)
    FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bo3 bo3 WITH (UPDLOCK, ROWLOCK)
        ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE bi.bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT
      AND bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0;

    IF @ref IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Linha não encontrada ou documento fechado/série inválida.', 16, 1);
        RETURN;
    END;

    SET @cor = ISNULL(@cor, '');

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bi2 WITH (UPDLOCK, ROWLOCK)
        WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT
    )
    BEGIN
        INSERT INTO dbo.bi2 (bi2stamp)
        VALUES (@bistamp);
        SET @prevIdAtual = '';
        SET @u_qtdaut_atual = 0;
        SET @u_qtdautur_atual = '';
    END;

    IF @valor_anterior_esperado IS NOT NULL AND @u_qtdaut_atual <> @valor_anterior_esperado
    BEGIN
        ROLLBACK;
        RAISERROR(N'Conflito de concorrência na quantidade autorizada.', 16, 1);
        RETURN;
    END;

    IF ISNULL(@pickstat, 0) >= 1
    BEGIN
        ROLLBACK;
        RAISERROR(N'Quantidade autorizada congelada (pronta para picking).', 16, 1);
        RETURN;
    END;

    SET @primeira_autorizacao = CASE
        WHEN LTRIM(RTRIM(ISNULL(@u_qtdautur_atual, ''))) = '' THEN 1
        ELSE 0
    END;

    /* ---------- Zero: libertar consumo; limpar u_prevId ---------- */
    IF @quantidade_autorizada = 0
    BEGIN
        IF @primeira_autorizacao = 1
        BEGIN
            UPDATE dbo.bi2
            SET u_qttorig = CASE
                WHEN ISNULL(u_qttorig, 0) = 0 THEN @qtt_atual
                ELSE u_qttorig
            END
            WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

            UPDATE dbo.bi
            SET
                qtt = 0,
                ettdeb = 0,
                usrinis = @usrinis_n,
                usrdata = @usrdata,
                usrhora = @usrhora
            WHERE bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

            UPDATE dbo.bo
            SET
                usrinis = @usrinis_n,
                usrdata = @usrdata,
                usrhora = @usrhora
            WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
        END;

        UPDATE dbo.bi2
        SET
            u_qtdaut = 0,
            u_qtdautur = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
            u_qtdautdt = @agora,
            u_prevId = ''
        WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

        COMMIT;

        SELECT
            bi.bistamp,
            bi.bostamp,
            LTRIM(RTRIM(bi.ref)) AS ref,
            bi.u_cor AS cor,
            ISNULL(bi2.u_qtdaut, 0) AS quantidade_autorizada,
            LTRIM(RTRIM(ISNULL(bi2.u_qtdautur, ''))) AS quantidade_autorizada_por,
            bi2.u_qtdautdt AS quantidade_autorizada_em,
            bi.qtt AS quantidade_atual,
            ISNULL(bi2.u_qttorig, 0) AS quantidade_original_campo,
            ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) AS quantidade_original_considerada,
            bi.qtt2 AS quantidade_fornecida,
            CAST(0 AS numeric(16, 2)) AS stock_disponivel,
            CAST(0 AS numeric(16, 2)) AS soma_autorizada_artigo,
            @primeira_autorizacao AS primeira_autorizacao,
            CAST('' AS varchar(50)) AS u_prevId,
            CAST(0 AS numeric(16, 2)) AS previsto,
            CAST(0 AS numeric(16, 2)) AS alocado,
            CAST(0 AS numeric(16, 2)) AS disponivel_previsao
        FROM dbo.bi bi WITH (NOLOCK)
        LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE bi.bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

        RETURN;
    END;

    /* ---------- qty > 0: associar / manter previsão (PR3-C: sem teto de capacidade) ---------- */
    SET @prevIdGuid = NULL;
    SET @prevIdStr = NULL;
    SET @fechada = NULL;

    IF @prevIdAtual <> ''
    BEGIN
        SET @prevIdGuid = TRY_CONVERT(uniqueidentifier, @prevIdAtual);
        IF @prevIdGuid IS NULL
        BEGIN
            ROLLBACK;
            RAISERROR(N'A autorização está associada a uma previsão fechada.', 16, 1);
            RETURN;
        END;

        SELECT
            @fechada = CAST(ISNULL(p.Fechada, 0) AS bit),
            @prevIdStr = CONVERT(varchar(36), p.Id)
        FROM dbo.u_HcaPrevEntrada p WITH (UPDLOCK, ROWLOCK)
        WHERE p.Id = @prevIdGuid;

        IF @prevIdStr IS NULL
        BEGIN
            ROLLBACK;
            RAISERROR(N'A autorização está associada a uma previsão fechada.', 16, 1);
            RETURN;
        END;

        IF ISNULL(@fechada, 1) = 1
        BEGIN
            ROLLBACK;
            RAISERROR(N'A autorização está associada a uma previsão fechada.', 16, 1);
            RETURN;
        END;
    END
    ELSE
    BEGIN
        SELECT TOP (1)
            @prevIdGuid = p.Id,
            @prevIdStr = CONVERT(varchar(36), p.Id)
        FROM dbo.u_HcaPrevEntrada p WITH (UPDLOCK, ROWLOCK)
        WHERE ISNULL(p.Fechada, 0) = 0
        ORDER BY p.DataInicio ASC, p.DataFim ASC;

        IF @prevIdGuid IS NULL
        BEGIN
            ROLLBACK;
            RAISERROR(N'Não existe uma previsão de entrada aberta.', 16, 1);
            RETURN;
        END;
    END;

    SET @tem_linha_prev = 0;
    SET @previsto = NULL;

    SELECT
        @tem_linha_prev = 1,
        @previsto = ISNULL(l.QuantidadePrevista, 0)
    FROM dbo.u_HcaPrevEntradaLin l WITH (UPDLOCK, ROWLOCK)
    WHERE l.PrevisaoId = @prevIdGuid
      AND LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT = @ref COLLATE DATABASE_DEFAULT
      AND l.Cor COLLATE DATABASE_DEFAULT = @cor COLLATE DATABASE_DEFAULT;

    IF ISNULL(@tem_linha_prev, 0) = 0
    BEGIN
        ROLLBACK;
        SET @msg = N'A referência ' + @ref + N' não tem quantidade prevista registada.';
        RAISERROR(@msg, 16, 1);
        RETURN;
    END;

    SET @previsto = ISNULL(@previsto, 0);

    -- Alocado noutras linhas do mesmo ciclo+ref+cor (sem filtro ndos/fechada).
    SELECT @alocado_outros = ISNULL(SUM(ISNULL(bi2.u_qtdaut, 0)), 0)
    FROM dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bi bi WITH (UPDLOCK, ROWLOCK)
        ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
    WHERE LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))) COLLATE DATABASE_DEFAULT
          = @prevIdStr COLLATE DATABASE_DEFAULT
      AND LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT = @ref COLLATE DATABASE_DEFAULT
      AND bi.u_cor COLLATE DATABASE_DEFAULT = @cor COLLATE DATABASE_DEFAULT
      AND bi.bistamp COLLATE DATABASE_DEFAULT <> @bistamp COLLATE DATABASE_DEFAULT;

    SET @alocado_outros = ISNULL(@alocado_outros, 0);
    /* PR3-C: sem teto — (@alocado_outros + @quantidade_autorizada) pode exceder @previsto;
       stock_disponivel / disponivel_previsao no SELECT podem ser negativos. */

    IF @primeira_autorizacao = 1
    BEGIN
        UPDATE dbo.bi2
        SET u_qttorig = CASE
            WHEN ISNULL(u_qttorig, 0) = 0 THEN @qtt_atual
            ELSE u_qttorig
        END
        WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

        UPDATE dbo.bi
        SET
            qtt = @quantidade_autorizada,
            ettdeb = ROUND(@quantidade_autorizada * @edebito_atual, 2),
            usrinis = @usrinis_n,
            usrdata = @usrdata,
            usrhora = @usrhora
        WHERE bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

        UPDATE dbo.bo
        SET
            usrinis = @usrinis_n,
            usrdata = @usrdata,
            usrhora = @usrhora
        WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
    END;

    UPDATE dbo.bi2
    SET
        u_qtdaut = @quantidade_autorizada,
        u_qtdautur = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
        u_qtdautdt = @agora,
        u_prevId = @prevIdStr
    WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT
        bi.bistamp,
        bi.bostamp,
        LTRIM(RTRIM(bi.ref)) AS ref,
        bi.u_cor AS cor,
        ISNULL(bi2.u_qtdaut, 0) AS quantidade_autorizada,
        LTRIM(RTRIM(ISNULL(bi2.u_qtdautur, ''))) AS quantidade_autorizada_por,
        bi2.u_qtdautdt AS quantidade_autorizada_em,
        bi.qtt AS quantidade_atual,
        ISNULL(bi2.u_qttorig, 0) AS quantidade_original_campo,
        ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) AS quantidade_original_considerada,
        bi.qtt2 AS quantidade_fornecida,
        (@previsto - (@alocado_outros + @quantidade_autorizada)) AS stock_disponivel,
        (@alocado_outros + @quantidade_autorizada) AS soma_autorizada_artigo,
        @primeira_autorizacao AS primeira_autorizacao,
        LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))) AS u_prevId,
        @previsto AS previsto,
        (@alocado_outros + @quantidade_autorizada) AS alocado,
        (@previsto - (@alocado_outros + @quantidade_autorizada)) AS disponivel_previsao
    FROM dbo.bi bi WITH (NOLOCK)
    LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    WHERE bi.bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;
END;
GO

/* ---------- alocação proporcional por Ref + Cor ---------- */
CREATE OR ALTER PROCEDURE dbo.sp_HCA_alocacao_proporcional
    @ref          varchar(18),
    @usrlogin     varchar(100),
    @simular      bit = 0,
    @disponivel   numeric(16, 2) = NULL,  -- legado; ignorado (fonte = previsão)
    @cor          varchar(100) = NULL,
    @filtrar_cor  bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @ref IS NULL OR LTRIM(RTRIM(@ref)) = ''
    BEGIN
        RAISERROR(N'ref obrigatória.', 16, 1);
        RETURN;
    END;

    IF @simular = 0 AND (@usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = '')
    BEGIN
        RAISERROR(N'usrlogin obrigatório para gravar.', 16, 1);
        RETURN;
    END;

    SET @disponivel = NULL;

    DECLARE
        @ref_n varchar(18) = LTRIM(RTRIM(@ref)),
        /* Capacidade sempre por uma combinação Ref+Cor; não misturar cores. */
        @cor_cap varchar(100) = CASE
            WHEN ISNULL(@filtrar_cor, 0) = 1 THEN ISNULL(@cor, '')
            ELSE ''
        END,
        @prevIdGuid uniqueidentifier,
        @prevIdStr varchar(50),
        @previsto numeric(16, 2),
        @alocado_outros numeric(16, 2),
        @disponivel_usado numeric(16, 2),
        @tem_linha_prev bit,
        @R numeric(16, 4),
        @sobra int,
        @agora datetime = GETDATE(),
        @msg nvarchar(400);

    IF OBJECT_ID('tempdb..#linhas') IS NOT NULL
        DROP TABLE #linhas;

    CREATE TABLE #linhas (
        bistamp varchar(25) COLLATE DATABASE_DEFAULT NOT NULL PRIMARY KEY,
        bostamp varchar(25) COLLATE DATABASE_DEFAULT NOT NULL,
        dataobra datetime NULL,
        obrano int NULL,
        restante numeric(16, 4) NOT NULL,
        bruto numeric(16, 8) NOT NULL DEFAULT 0,
        auth_floor int NOT NULL DEFAULT 0,
        frac numeric(16, 8) NOT NULL DEFAULT 0,
        auth_final int NOT NULL DEFAULT 0,
        rn int NULL,
        primeira bit NOT NULL DEFAULT 0
    );

    BEGIN TRAN;

    SELECT TOP (1)
        @prevIdGuid = p.Id,
        @prevIdStr = CONVERT(varchar(36), p.Id)
    FROM dbo.u_HcaPrevEntrada p WITH (UPDLOCK, ROWLOCK)
    WHERE ISNULL(p.Fechada, 0) = 0
    ORDER BY p.DataInicio ASC, p.DataFim ASC;

    IF @prevIdGuid IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Não existe uma previsão de entrada aberta.', 16, 1);
        RETURN;
    END;

    SET @tem_linha_prev = 0;
    SET @previsto = NULL;

    SELECT
        @tem_linha_prev = 1,
        @previsto = ISNULL(l.QuantidadePrevista, 0)
    FROM dbo.u_HcaPrevEntradaLin l WITH (UPDLOCK, ROWLOCK)
    WHERE l.PrevisaoId = @prevIdGuid
      AND LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT = @ref_n COLLATE DATABASE_DEFAULT
      AND l.Cor COLLATE DATABASE_DEFAULT = @cor_cap COLLATE DATABASE_DEFAULT;

    IF ISNULL(@tem_linha_prev, 0) = 0
    BEGIN
        ROLLBACK;
        SET @msg = N'A referência ' + @ref_n + N' não tem quantidade prevista registada.';
        RAISERROR(@msg, 16, 1);
        RETURN;
    END;

    SET @previsto = ISNULL(@previsto, 0);

    INSERT INTO #linhas (bistamp, bostamp, dataobra, obrano, restante, primeira)
    SELECT
        bi.bistamp,
        bi.bostamp,
        bo.dataobra,
        bo.obrano,
        (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2),
        CASE WHEN LTRIM(RTRIM(ISNULL(bi2.u_qtdautur, ''))) = '' THEN 1 ELSE 0 END
    FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
        ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
          = @ref_n COLLATE DATABASE_DEFAULT
      AND bi.u_cor COLLATE DATABASE_DEFAULT = @cor_cap COLLATE DATABASE_DEFAULT
      AND bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0
      AND ISNULL(bo3.u_pickrdy, 0) = 0
      AND ISNULL(bo3.u_pickstat, 0) = 0
      AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;

    IF EXISTS (
        SELECT 1
        FROM #linhas l
        INNER JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = l.bistamp COLLATE DATABASE_DEFAULT
        INNER JOIN dbo.u_HcaPrevEntrada p WITH (UPDLOCK, ROWLOCK)
            ON p.Id = TRY_CONVERT(uniqueidentifier, LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))))
        WHERE LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))) <> ''
          AND ISNULL(p.Fechada, 0) = 1
          AND ISNULL(bi2.u_qtdaut, 0) > 0
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'A autorização está associada a uma previsão fechada.', 16, 1);
        RETURN;
    END;

    SELECT @alocado_outros = ISNULL(SUM(ISNULL(bi2.u_qtdaut, 0)), 0)
    FROM dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bi bi WITH (UPDLOCK, ROWLOCK)
        ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
    WHERE LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))) COLLATE DATABASE_DEFAULT
          = @prevIdStr COLLATE DATABASE_DEFAULT
      AND LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT = @ref_n COLLATE DATABASE_DEFAULT
      AND bi.u_cor COLLATE DATABASE_DEFAULT = @cor_cap COLLATE DATABASE_DEFAULT
      AND NOT EXISTS (
            SELECT 1 FROM #linhas l
            WHERE l.bistamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        );

    SET @alocado_outros = ISNULL(@alocado_outros, 0);
    SET @disponivel_usado = @previsto - @alocado_outros;
    IF @disponivel_usado < 0
        SET @disponivel_usado = 0;

    SELECT @R = ISNULL(SUM(restante), 0) FROM #linhas;

    IF @R = 0 OR @disponivel_usado <= 0
    BEGIN
        UPDATE #linhas SET auth_final = 0, bruto = 0, auth_floor = 0, frac = 0;
    END
    ELSE
    BEGIN
        UPDATE #linhas
        SET
            bruto = CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R),
            auth_floor = FLOOR(CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R)),
            frac = (CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R))
                   - FLOOR(CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R));

        UPDATE #linhas SET auth_final = auth_floor;

        SELECT @sobra = CAST(FLOOR(@disponivel_usado) AS int) - ISNULL(SUM(auth_floor), 0)
        FROM #linhas;

        ;WITH ranked AS (
            SELECT
                bistamp,
                ROW_NUMBER() OVER (
                    ORDER BY frac DESC, dataobra ASC, obrano ASC, bistamp ASC
                ) AS rn
            FROM #linhas
        )
        UPDATE l
        SET
            l.rn = r.rn,
            l.auth_final = CASE
                WHEN r.rn <= @sobra THEN l.auth_floor + 1
                ELSE l.auth_floor
            END
        FROM #linhas l
        INNER JOIN ranked r ON r.bistamp = l.bistamp;

        UPDATE #linhas
        SET auth_final = CASE
            WHEN auth_final > FLOOR(restante) THEN FLOOR(restante)
            ELSE auth_final
        END;
    END;

    IF @simular = 0
    BEGIN
        INSERT INTO dbo.bi2 (bi2stamp)
        SELECT l.bistamp
        FROM #linhas l
        WHERE NOT EXISTS (
            SELECT 1 FROM dbo.bi2 bi2
            WHERE bi2.bi2stamp COLLATE DATABASE_DEFAULT = l.bistamp COLLATE DATABASE_DEFAULT
        );

        UPDATE bi2
        SET u_qttorig = bi.qtt
        FROM dbo.bi2 bi2
        INNER JOIN #linhas l
            ON l.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
        INNER JOIN dbo.bi bi
            ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
        WHERE l.primeira = 1
          AND ISNULL(bi2.u_qttorig, 0) = 0;

        UPDATE bi
        SET
            qtt = l.auth_final,
            ettdeb = ROUND(l.auth_final * bi.edebito, 2),
            usrinis = LEFT(LTRIM(RTRIM(@usrlogin)), 3),
            usrdata = CAST(@agora AS date),
            usrhora = CONVERT(varchar(8), @agora, 108)
        FROM dbo.bi bi
        INNER JOIN #linhas l
            ON l.bistamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE l.primeira = 1;

        UPDATE bi2
        SET
            u_qtdaut = l.auth_final,
            u_qtdautur = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
            u_qtdautdt = @agora,
            u_prevId = CASE
                WHEN l.auth_final > 0 THEN @prevIdStr
                ELSE ''
            END
        FROM dbo.bi2 bi2
        INNER JOIN #linhas l
            ON l.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT;
    END;

    COMMIT;

    SELECT
        @ref_n AS ref,
        @cor_cap AS cor,
        CAST(0 AS numeric(16, 2)) AS stock_disponivel,
        @disponivel_usado AS disponivel_usado,
        @simular AS simular,
        ISNULL(SUM(auth_final), 0) AS soma_proposta,
        @previsto AS previsto,
        @alocado_outros AS alocado_outros,
        @prevIdStr AS u_prevId
    FROM #linhas;

    SELECT
        l.bistamp,
        l.bostamp,
        l.obrano,
        l.dataobra,
        l.restante AS quantidade_por_satisfazer,
        l.bruto,
        l.auth_final AS quantidade_proposta
    FROM #linhas l
    ORDER BY l.dataobra ASC, l.obrano ASC, l.bistamp ASC;
END;
GO
GO


/* ========== 66 / 083_create_sp_HCA_fechar_expedicao_dossier.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 083_create_sp_HCA_fechar_expedicao_dossier.sql
-- Ambiente: UAT / teste; Produção só no GO formal
-- =============================================================================
-- Fecho operacional de expedição (ndos=@serie_separacao, default 65):
--   BO.fechada = 1 e BI.fechada = 1 (todas as linhas do bostamp).
-- Não altera qtt/qtt2, não fatura, não cria documentos, não toca 66/1.
-- Exige documento aberto; se já fechado → erro (conflito).
-- NÃO altera sp_HCA_marcar_fecho_picking_dossier (048).
-- =============================================================================

CREATE OR ALTER PROCEDURE dbo.sp_HCA_fechar_expedicao_dossier
    @bostamp           varchar(25),
    @serie_separacao   int = 65,
    @usrlogin          varchar(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN
        RAISERROR(N'bostamp obrigatório.', 16, 1);
        RETURN;
    END;

    IF @serie_separacao IS NULL OR @serie_separacao <= 0
    BEGIN
        RAISERROR(N'serie_separacao inválida.', 16, 1);
        RETURN;
    END;

    DECLARE @agora datetime = GETDATE(),
            @usrdata date,
            @usrhora varchar(8),
            @usrinis_n varchar(3),
            @ja_fechada bit;

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrlogin, ''), 'PRT'))), 3);

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = @serie_separacao
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'Dossier de expedição não encontrado ou série inválida.', 16, 1);
        RETURN;
    END;

    SELECT @ja_fechada = CAST(ISNULL(bo.fechada, 0) AS bit)
    FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
      AND bo.ndos = @serie_separacao;

    IF ISNULL(@ja_fechada, 0) = 1
    BEGIN
        ROLLBACK;
        RAISERROR(N'Expedição já fechada.', 16, 1);
        RETURN;
    END;

    UPDATE dbo.bo
    SET
        fechada = 1,
        usrinis = @usrinis_n,
        usrdata = @usrdata,
        usrhora = @usrhora
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
      AND ndos = @serie_separacao
      AND ISNULL(fechada, 0) = 0;

    IF @@ROWCOUNT <> 1
    BEGIN
        ROLLBACK;
        RAISERROR(N'Expedição já fechada.', 16, 1);
        RETURN;
    END;

    UPDATE dbo.bi
    SET
        fechada = 1,
        usrinis = @usrinis_n,
        usrdata = @usrdata,
        usrhora = @usrhora
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT
        bo.bostamp,
        CAST(ISNULL(bo.fechada, 0) AS bit) AS fechada,
        bo.obrano,
        bo.ndos
    FROM dbo.bo bo WITH (NOLOCK)
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO
GO


/* ========== 67 / 083b_grant_sp_HCA_fecho_reabrir_expedicao.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 083b_grant_sp_HCA_fecho_reabrir_expedicao.sql
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
    PRINT N'AVISO: user portal_app inexistente — saltar GRANTs 083b.';
ELSE
BEGIN
    IF OBJECT_ID(N'dbo.sp_HCA_fechar_expedicao_dossier', N'P') IS NOT NULL
        GRANT EXECUTE ON dbo.sp_HCA_fechar_expedicao_dossier TO [portal_app];
    ELSE
        PRINT N'AVISO: sp_HCA_fechar_expedicao_dossier inexistente.';

    IF OBJECT_ID(N'dbo.sp_HCA_reabrir_expedicao_dossier', N'P') IS NOT NULL
        GRANT EXECUTE ON dbo.sp_HCA_reabrir_expedicao_dossier TO [portal_app];
    ELSE
        PRINT N'AVISO: sp_HCA_reabrir_expedicao_dossier inexistente.';

    PRINT N'OK: GRANTs 083b (quando objectos existem).';
END
GO
GO


/* ========== 68 / 084_create_sp_HCA_reabrir_expedicao_dossier.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 084_create_sp_HCA_reabrir_expedicao_dossier.sql
-- Ambiente: UAT / teste; Produção só no GO formal
-- =============================================================================
-- Reabertura operacional de expedição (ndos=@serie_separacao, default 65):
--   BO.fechada = 0 e BI.fechada = 0 (todas as linhas do bostamp).
-- Mantém BO e BI consistentes após fecho operacional (083).
-- Não altera qtt/qtt2, não fatura, não cria documentos.
-- Exige documento fechado; se já aberto → erro (conflito).
-- NÃO altera sp_HCA_marcar_fecho_picking_dossier (048).
-- =============================================================================

CREATE OR ALTER PROCEDURE dbo.sp_HCA_reabrir_expedicao_dossier
    @bostamp           varchar(25),
    @serie_separacao   int = 65,
    @usrlogin          varchar(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN
        RAISERROR(N'bostamp obrigatório.', 16, 1);
        RETURN;
    END;

    IF @serie_separacao IS NULL OR @serie_separacao <= 0
    BEGIN
        RAISERROR(N'serie_separacao inválida.', 16, 1);
        RETURN;
    END;

    DECLARE @agora datetime = GETDATE(),
            @usrdata date,
            @usrhora varchar(8),
            @usrinis_n varchar(3),
            @ja_fechada bit;

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrlogin, ''), 'PRT'))), 3);

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = @serie_separacao
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'Dossier de expedição não encontrado ou série inválida.', 16, 1);
        RETURN;
    END;

    SELECT @ja_fechada = CAST(ISNULL(bo.fechada, 0) AS bit)
    FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
      AND bo.ndos = @serie_separacao;

    IF ISNULL(@ja_fechada, 0) = 0
    BEGIN
        ROLLBACK;
        RAISERROR(N'Expedição já aberta.', 16, 1);
        RETURN;
    END;

    UPDATE dbo.bo
    SET
        fechada = 0,
        usrinis = @usrinis_n,
        usrdata = @usrdata,
        usrhora = @usrhora
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
      AND ndos = @serie_separacao
      AND ISNULL(fechada, 0) = 1;

    IF @@ROWCOUNT <> 1
    BEGIN
        ROLLBACK;
        RAISERROR(N'Expedição já aberta.', 16, 1);
        RETURN;
    END;

    UPDATE dbo.bi
    SET
        fechada = 0,
        usrinis = @usrinis_n,
        usrdata = @usrdata,
        usrhora = @usrhora
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT
        bo.bostamp,
        CAST(ISNULL(bo.fechada, 0) AS bit) AS fechada,
        bo.obrano,
        bo.ndos
    FROM dbo.bo bo WITH (NOLOCK)
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO
GO


/* ========== 69 / 085_alter_sp_HCA_prev_entrada_obter_perf.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 085_alter_sp_HCA_prev_entrada_obter_perf.sql
-- Ambiente: UAT / teste; Produção só no GO formal
-- Pré-requisito: 076 (obter Ref+Cor + consumo)
-- =============================================================================
-- Performance:
--   1) CTE/Alocado agregado uma vez (sem OUTER APPLY por linha)
--   2) Sem COLLATE em joins (colunas já SQL_Latin1_General_CP1_CI_AI)
--   3) #Alocado materializado — evita plano cacheado mau no JOIN bi/bi2
-- Semântica inalterada:
--   Alocado = SUM(BI2.u_qtdaut) WHERE u_previd=P AND BI.ref=Ref AND BI.u_cor=Cor
-- =============================================================================

SET NOCOUNT ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_obter
    @id uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        p.Id,
        p.DataInicio,
        p.DataFim,
        CAST(p.Fechada AS bit) AS Fechada,
        p.FechadaEm,
        LTRIM(RTRIM(ISNULL(p.FechadaPor, N''))) AS FechadaPor
    FROM dbo.u_HcaPrevEntrada p WITH (NOLOCK)
    WHERE p.Id = @id;

    DECLARE @prevIdStr varchar(50) = CONVERT(varchar(50), @id);

    -- Colunas com collation das tabelas PHC (tempdb pode ser CI_AS)
    CREATE TABLE #Alocado (
        Ref varchar(18) COLLATE SQL_Latin1_General_CP1_CI_AI NOT NULL,
        Cor varchar(50) COLLATE SQL_Latin1_General_CP1_CI_AI NOT NULL,
        QuantidadeAlocada decimal(18, 3) NOT NULL
    );

    INSERT INTO #Alocado (Ref, Cor, QuantidadeAlocada)
    SELECT
        LTRIM(RTRIM(bi.ref)),
        bi.u_cor,
        SUM(ISNULL(bi2.u_qtdaut, 0))
    FROM dbo.bi2 bi2 WITH (NOLOCK)
    INNER JOIN dbo.bi bi WITH (NOLOCK)
        ON bi.bistamp = bi2.bi2stamp
    WHERE bi2.u_previd = @prevIdStr
    GROUP BY
        LTRIM(RTRIM(bi.ref)),
        bi.u_cor;

    SELECT
        l.Id,
        l.PrevisaoId,
        LTRIM(RTRIM(l.Ref)) AS Ref,
        l.Cor AS Cor,
        LTRIM(RTRIM(ISNULL(st.design, ''))) AS Design,
        l.QuantidadePrevista,
        ISNULL(a.QuantidadeAlocada, 0) AS QuantidadeAlocada,
        (l.QuantidadePrevista - ISNULL(a.QuantidadeAlocada, 0)) AS QuantidadeDisponivel
    FROM dbo.u_HcaPrevEntradaLin l WITH (NOLOCK)
    LEFT JOIN dbo.st st WITH (NOLOCK)
        ON st.ref = l.Ref
    LEFT JOIN #Alocado a
        ON a.Ref = LTRIM(RTRIM(l.Ref))
       AND a.Cor = l.Cor
    WHERE l.PrevisaoId = @id
    ORDER BY LTRIM(RTRIM(l.Ref)), l.Cor;

    DROP TABLE #Alocado;
END;
GO
GO


/* ========== 70 / 086_alter_picking_cancel_block_when_qtt66.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 086_alter_picking_cancel_block_when_qtt66.sql
-- Ambiente: UAT / teste; Produção só no GO formal
-- =============================================================================
-- REGRA B: se EXISTS linha com SUM(66.BI.qtt) > 0 (obistamp = bistamp; ndos=66;
-- sem filtro fechada/u_chkin), impedir:
--   sp_HCA_picking_cancel
--   sp_HCA_marcar_pronta_picking (@pronta=0)
-- =============================================================================

CREATE OR ALTER PROCEDURE dbo.sp_HCA_picking_cancel
    @bostamp  varchar(25),
    @usrlogin varchar(100),
    @usrinis  varchar(3) = NULL,
    @motivo   varchar(254)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN RAISERROR(N'bostamp obrigatório.', 16, 1); RETURN; END;
    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN RAISERROR(N'usrlogin obrigatório.', 16, 1); RETURN; END;
    IF @motivo IS NULL OR LTRIM(RTRIM(@motivo)) = ''
    BEGIN RAISERROR(N'Motivo de cancelamento obrigatório.', 16, 1); RETURN; END;

    DECLARE @agora datetime = GETDATE(), @stat int, @usrinis_n varchar(3),
            @usrdata datetime, @usrhora varchar(8),
            @motivo_n varchar(254);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);
    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @motivo_n = LEFT(LTRIM(RTRIM(@motivo)), 254);

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = 1 AND ISNULL(bo.fechada, 0) = 0)
    BEGIN ROLLBACK; RAISERROR(N'Encomenda não encontrada ou documento fechado/série inválida.', 16, 1); RETURN; END;

    IF NOT EXISTS (SELECT 1 FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
                   WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT)
        INSERT INTO dbo.bo3 (bo3stamp) VALUES (@bostamp);

    SELECT @stat = CAST(ISNULL(u_pickstat, 0) AS int)
    FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    IF @stat <> 1
    BEGIN ROLLBACK; RAISERROR(N'Transição inválida: Cancelar Picking só a partir de Preparado (u_pickstat=1).', 16, 1); RETURN; END;

    -- REGRA B: quantidade já materializada em ndos=66.
    IF EXISTS (
        SELECT 1
        FROM dbo.bi bi1 WITH (UPDLOCK, ROWLOCK)
        WHERE bi1.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND ISNULL((
                SELECT SUM(ISNULL(bi66.qtt, 0))
                FROM dbo.bi bi66 WITH (NOLOCK)
                INNER JOIN dbo.bo bo66 WITH (NOLOCK)
                    ON bo66.bostamp COLLATE DATABASE_DEFAULT = bi66.bostamp COLLATE DATABASE_DEFAULT
                WHERE bo66.ndos = 66
                  AND bi66.obistamp COLLATE DATABASE_DEFAULT = bi1.bistamp COLLATE DATABASE_DEFAULT
            ), 0) > 0
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'Cancelar Picking bloqueado: já existe quantidade materializada em dossier de picking (ndos=66).', 16, 1);
        RETURN;
    END;

    INSERT INTO dbo.bi2 (bi2stamp)
    SELECT bi.bistamp FROM dbo.bi bi
    WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
      AND NOT EXISTS (SELECT 1 FROM dbo.bi2 bi2
                      WHERE bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT);

    UPDATE bi SET qtt = bi2.u_qttorig, ettdeb = ROUND(bi2.u_qttorig * bi.edebito, 2),
                  usrinis = @usrinis_n, usrdata = @usrdata, usrhora = @usrhora
    FROM dbo.bi bi
    INNER JOIN dbo.bi2 bi2 ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
      AND ISNULL(bi2.u_qttorig, 0) > 0;

    UPDATE bi2
    SET
        u_qtdaut = 0,
        u_qtdautur = '',
        u_qtdautdt = CAST('19000101' AS datetime),
        u_prevId = ''
    FROM dbo.bi2 bi2
    INNER JOIN dbo.bi bi ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
    WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    UPDATE dbo.bo3
    SET u_pickrdy = 0, u_pickstat = 0,
        u_pickrdr = LEFT(LTRIM(RTRIM(@usrlogin)), 100), u_pickrdt = @agora,
        u_pickcobs = @motivo_n
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    UPDATE dbo.bo SET usrinis = @usrinis_n, usrdata = @usrdata, usrhora = @usrhora
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT bo.bostamp,
           CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
           CAST(ISNULL(bo3.u_pickstat, 0) AS int) AS pick_status,
           LTRIM(RTRIM(ISNULL(bo3.u_pickrdr, ''))) AS pronta_picking_por,
           CASE WHEN bo3.u_pickrdt IS NULL OR YEAR(bo3.u_pickrdt) < 1950 THEN CAST(NULL AS datetime) ELSE bo3.u_pickrdt END AS pronta_picking_em
    FROM dbo.bo bo WITH (NOLOCK)
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK) ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_marcar_pronta_picking
    @bostamp                varchar(25),
    @pronta                 bit,
    @usrlogin               varchar(100),
    @usrinis                varchar(3) = NULL,
    @confirmar_linhas_zero  bit = 0,
    @motivo                 varchar(254) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN
        RAISERROR(N'bostamp obrigatório.', 16, 1);
        RETURN;
    END;

    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN
        RAISERROR(N'usrlogin obrigatório.', 16, 1);
        RETURN;
    END;

    IF ISNULL(@pronta, 0) = 0 AND (@motivo IS NULL OR LTRIM(RTRIM(@motivo)) = '')
    BEGIN
        RAISERROR(N'Motivo de cancelamento obrigatório.', 16, 1);
        RETURN;
    END;

    DECLARE
        @agora datetime = GETDATE(),
        @usrdata datetime,
        @usrhora varchar(8),
        @usrinis_n varchar(3),
        @linhas_zero int = 0,
        @stat_atual int,
        @motivo_n varchar(254);

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);
    SET @motivo_n = LEFT(LTRIM(RTRIM(ISNULL(@motivo, ''))), 254);

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = 1
          AND ISNULL(bo.fechada, 0) = 0
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'Encomenda não encontrada ou documento fechado/série inválida.', 16, 1);
        RETURN;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
        WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
    )
        INSERT INTO dbo.bo3 (bo3stamp) VALUES (@bostamp);

    SELECT @stat_atual = CAST(ISNULL(u_pickstat, 0) AS int)
    FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    IF ISNULL(@pronta, 0) = 1
    BEGIN
        IF @stat_atual NOT IN (0)
        BEGIN
            ROLLBACK;
            RAISERROR(N'Transição inválida: só é possível marcar para picking a partir de Em Aberto (u_pickstat=0).', 16, 1);
            RETURN;
        END;

        SELECT @linhas_zero = COUNT(1)
        FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
        LEFT JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND ISNULL(bi2.u_qtdaut, 0) = 0
          AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;

        IF @linhas_zero > 0 AND ISNULL(@confirmar_linhas_zero, 0) = 0
        BEGIN
            ROLLBACK;
            RAISERROR(
                N'LINHAS_SEM_AUTORIZACAO: Existem linhas com quantidade autorizada a 0. Confirme para avançar.',
                16,
                1);
            RETURN;
        END;

        IF @linhas_zero > 0 AND ISNULL(@confirmar_linhas_zero, 0) = 1
        BEGIN
            INSERT INTO dbo.bi2 (bi2stamp)
            SELECT bi.bistamp
            FROM dbo.bi bi
            WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
              AND NOT EXISTS (
                  SELECT 1 FROM dbo.bi2 bi2
                  WHERE bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
              );

            UPDATE bi2
            SET
                u_qttorig = CASE WHEN ISNULL(bi2.u_qttorig, 0) = 0 THEN bi.qtt ELSE bi2.u_qttorig END,
                u_prcorig = CASE WHEN ISNULL(bi2.u_prcorig, 0) = 0 THEN bi.edebito ELSE bi2.u_prcorig END
            FROM dbo.bi2 bi2
            INNER JOIN dbo.bi bi
                ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
            WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
              AND ISNULL(bi2.u_qtdaut, 0) = 0
              AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;

            UPDATE bi
            SET
                qtt = ISNULL(bi2.u_qtdaut, 0),
                ettdeb = ROUND(ISNULL(bi2.u_qtdaut, 0) * bi.edebito, 2),
                usrinis = @usrinis_n,
                usrdata = @usrdata,
                usrhora = @usrhora
            FROM dbo.bi bi
            INNER JOIN dbo.bi2 bi2
                ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
            WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
              AND ISNULL(bi2.u_qtdaut, 0) = 0
              AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;
        END;
    END
    ELSE
    BEGIN
        IF @stat_atual NOT IN (1)
        BEGIN
            ROLLBACK;
            RAISERROR(N'Transição inválida: só é possível cancelar picking a partir de Preparado (u_pickstat=1).', 16, 1);
            RETURN;
        END;

        -- REGRA B: quantidade já materializada em ndos=66.
        IF EXISTS (
            SELECT 1
            FROM dbo.bi bi1 WITH (UPDLOCK, ROWLOCK)
            WHERE bi1.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
              AND ISNULL((
                    SELECT SUM(ISNULL(bi66.qtt, 0))
                    FROM dbo.bi bi66 WITH (NOLOCK)
                    INNER JOIN dbo.bo bo66 WITH (NOLOCK)
                        ON bo66.bostamp COLLATE DATABASE_DEFAULT = bi66.bostamp COLLATE DATABASE_DEFAULT
                    WHERE bo66.ndos = 66
                      AND bi66.obistamp COLLATE DATABASE_DEFAULT = bi1.bistamp COLLATE DATABASE_DEFAULT
                ), 0) > 0
        )
        BEGIN
            ROLLBACK;
            RAISERROR(N'Cancelar Picking bloqueado: já existe quantidade materializada em dossier de picking (ndos=66).', 16, 1);
            RETURN;
        END;

        INSERT INTO dbo.bi2 (bi2stamp)
        SELECT bi.bistamp
        FROM dbo.bi bi
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND NOT EXISTS (
              SELECT 1 FROM dbo.bi2 bi2
              WHERE bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
          );

        UPDATE bi
        SET
            qtt = bi2.u_qttorig,
            ettdeb = ROUND(bi2.u_qttorig * bi.edebito, 2),
            usrinis = @usrinis_n,
            usrdata = @usrdata,
            usrhora = @usrhora
        FROM dbo.bi bi
        INNER JOIN dbo.bi2 bi2
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND ISNULL(bi2.u_qttorig, 0) > 0;

        UPDATE bi2
        SET
            u_qtdaut = 0,
            u_qtdautur = '',
            u_qtdautdt = CAST('19000101' AS datetime),
            u_prevId = ''
        FROM dbo.bi2 bi2
        INNER JOIN dbo.bi bi
            ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
    END;

    UPDATE dbo.bo3
    SET
        u_pickrdy = ISNULL(@pronta, 0),
        u_pickstat = CASE WHEN ISNULL(@pronta, 0) = 1 THEN 1 ELSE 0 END,
        u_pickrdr = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
        u_pickrdt = @agora,
        u_pickcobs = CASE WHEN ISNULL(@pronta, 0) = 1 THEN '' ELSE @motivo_n END
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    UPDATE dbo.bo
    SET
        usrinis = @usrinis_n,
        usrdata = @usrdata,
        usrhora = @usrhora
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT
        bo.bostamp,
        CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
        LTRIM(RTRIM(ISNULL(bo3.u_pickrdr, ''))) AS pronta_picking_por,
        CASE
            WHEN bo3.u_pickrdt IS NULL OR YEAR(bo3.u_pickrdt) < 1950 THEN CAST(NULL AS datetime)
            ELSE bo3.u_pickrdt
        END AS pronta_picking_em,
        CAST(ISNULL(bo3.u_pickstat, 0) AS int) AS pick_status
    FROM dbo.bo bo WITH (NOLOCK)
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
        ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO
GO


/* ========== 71 / 087_alter_view_HCA_encomendas_abertas_ousrdata.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 087_alter_view_HCA_encomendas_abertas_ousrdata.sql
-- Ambiente: UAT / teste; Produção só no GO formal
-- Pré-requisitos: view_HCA_encomendas_abertas (049+), coluna nativa BO.ousrdata
-- =============================================================================
-- Expõe BO.ousrdata (data de criação/entrada) para a futura regra «Fora de prazo».
-- Não altera filtros, agregados nem restantes colunas. Idempotente (CREATE OR ALTER).
-- =============================================================================

CREATE OR ALTER VIEW dbo.view_HCA_encomendas_abertas
AS
SELECT
    bo.bostamp,
    bo.obrano,
    bo.ndos,
    bo.nmdos,
    bo.dataobra,
    bo.ousrdata,
    bo.ousrhora,
    bo.no AS cliente_no,
    bo.estab AS cliente_estab,
    LTRIM(RTRIM(bo.nome)) AS cliente_nome,

    COUNT(bi.bistamp) AS total_linhas,
    SUM(ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt)) AS quantidade_original_total,
    SUM(bi.qtt) AS quantidade_atual_total,
    SUM(bi.qtt2) AS quantidade_fornecida_total,
    SUM(ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) AS quantidade_restante_total,
    SUM(ISNULL(bi2.u_qtdaut, 0)) AS quantidade_autorizada_total,

    CAST(ISNULL(bo3.u_pickrdy, 0) AS bit) AS pronta_picking,
    LTRIM(RTRIM(ISNULL(bo3.u_pickrdr, ''))) AS pronta_picking_por,
    CASE
        WHEN bo3.u_pickrdt IS NULL OR YEAR(bo3.u_pickrdt) < 1950 THEN CAST(NULL AS datetime)
        ELSE bo3.u_pickrdt
    END AS pronta_picking_em,
    CAST(ISNULL(bo3.u_pickstat, 0) AS int) AS pick_status,
    CAST(ISNULL(bo3.u_urgente, 0) AS bit) AS urgente
FROM dbo.bo bo WITH (NOLOCK)
INNER JOIN dbo.bi bi WITH (NOLOCK)
    ON bi.bostamp = bo.bostamp
LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
    ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
    ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
WHERE bo.ndos = 1
  AND ISNULL(bo.fechada, 0) = 0
  AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0
GROUP BY
    bo.bostamp,
    bo.obrano,
    bo.ndos,
    bo.nmdos,
    bo.dataobra,
    bo.ousrdata,
    bo.ousrhora,
    bo.no,
    bo.estab,
    bo.nome,
    bo3.u_pickrdy,
    bo3.u_pickrdr,
    bo3.u_pickrdt,
    bo3.u_pickstat,
    bo3.u_urgente;
GO
GO


/* ========== 72 / 091_create_sp_HCA_criar_pedido_mobile.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Mobile
-- Script: 091_create_sp_HCA_criar_pedido_mobile.sql
-- Ambiente: UAT / teste; Produção só no GO formal
-- =============================================================================
-- Cria Pedido Mobile autónomo (ndos=67): BO + BO2 + BO3 + BI + BI2.
-- NÃO usa SP_u_Kapps_Dossiers. NÃO cria documento de destino.
--
-- Stamps (decisão de projecto a validar em UAT — NÃO é formato nativo PHC):
--   LEFT(CONVERT(varchar(36), NEWID()), 23)  →  char(25) com padding
--
-- Preços: calculados no servidor a partir de CL.preco → ST.epvN (nunca do browser).
-- Escudos: factor fixo 200.482 (validado vs dossier ref UAT: 13.50 * 200.482 = 2706.507).
-- IVA: dbo.regiva WHERE descricao='PT' AND tabiva=ST.tabiva (ref: tabiva=1 → 6%).
-- ivaincl=1 como no dossier de referência Desktop; totais de cabeçalho em líquido.
--
-- Idempotência: @IdempotencyKey → tabela u_HcaPedidoMobileIdem.
-- Numeração: applock + MAX(obrano)+1 com UPDLOCK/HOLDLOCK por (ndos, boano).
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

/* ---- TVP linhas ---- */
IF TYPE_ID(N'dbo.HCA_PedidoMobileLinhaType') IS NULL
BEGIN
    CREATE TYPE dbo.HCA_PedidoMobileLinhaType AS TABLE
    (
        linha_ord int            NOT NULL,
        ref       varchar(18)    NOT NULL,
        qtt       numeric(16, 4) NOT NULL,
        PRIMARY KEY (linha_ord)
    );
END
GO

/* ---- Idempotência ---- */
IF OBJECT_ID(N'dbo.u_HcaPedidoMobileIdem', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.u_HcaPedidoMobileIdem
    (
        IdempotencyKey varchar(64)  NOT NULL,
        bostamp        char(25)     NOT NULL,
        obrano         numeric(10, 0) NOT NULL,
        boano          numeric(4, 0)  NOT NULL,
        no             numeric(10, 0) NOT NULL,
        estab          numeric(3, 0)  NOT NULL,
        CreatedAt      datetime2(0) NOT NULL
            CONSTRAINT DF_u_HcaPedidoMobileIdem_CreatedAt DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT PK_u_HcaPedidoMobileIdem PRIMARY KEY (IdempotencyKey)
    );
END
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_criar_pedido_mobile
    @no               numeric(10, 0),
    @estab            numeric(3, 0) = 0,
    @Linhas           dbo.HCA_PedidoMobileLinhaType READONLY,
    @IdempotencyKey   varchar(64),
    @usrinis          varchar(3) = N'MOB',
    @armazem          numeric(5, 0) = 1,
    @dataobra         date = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE
        @ndos           numeric(3, 0) = 67,
        @nmdos          varchar(24),
        @EuroEscudo     numeric(18, 6) = 200.482, -- PTE↔EUR fixo; validado vs ref UAT
        @agora          datetime = GETDATE(),
        @usrdata        datetime,
        @usrhora        varchar(8),
        @usr            varchar(3),
        @boano          numeric(4, 0),
        @obrano         numeric(10, 0),
        @bostamp        char(25),
        @lockRes        int,
        @cl_nome        varchar(55),
        @cl_morada      varchar(55),
        @cl_local       varchar(43),
        @cl_codpost     varchar(45),
        @cl_ncont       varchar(20),
        @cl_zona        varchar(20),
        @cl_vendedor    numeric(4, 0),
        @cl_moeda       varchar(11),
        @cl_preco       numeric(5, 0),
        @cl_inactivo    bit,
        @etotaldeb      numeric(19, 6) = 0,
        @totaldeb       numeric(18, 5) = 0,
        @linhaCount     int,
        @stampAttempts  int;

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usr = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, N''), N'MOB'))), 3);
    SET @boano = YEAR(ISNULL(@dataobra, @usrdata));
    SET @dataobra = ISNULL(@dataobra, CAST(@usrdata AS date));

    IF @IdempotencyKey IS NULL OR LTRIM(RTRIM(@IdempotencyKey)) = N''
    BEGIN
        RAISERROR(N'IdempotencyKey obrigatória.', 16, 1);
        RETURN;
    END;

    SET @IdempotencyKey = LEFT(LTRIM(RTRIM(@IdempotencyKey)), 64);

    IF @no IS NULL OR @no <= 0
    BEGIN
        RAISERROR(N'Cliente (no) inválido.', 16, 1);
        RETURN;
    END;

    IF @estab IS NULL OR @estab < 0
    BEGIN
        RAISERROR(N'estab inválido.', 16, 1);
        RETURN;
    END;

    IF @armazem IS NULL OR @armazem <= 0
    BEGIN
        RAISERROR(N'armazem inválido.', 16, 1);
        RETURN;
    END;

    SELECT @linhaCount = COUNT(*) FROM @Linhas;
    IF @linhaCount IS NULL OR @linhaCount < 1
    BEGIN
        RAISERROR(N'É obrigatória pelo menos uma linha.', 16, 1);
        RETURN;
    END;

    IF EXISTS (SELECT 1 FROM @Linhas WHERE qtt IS NULL OR qtt <= 0)
    BEGIN
        RAISERROR(N'Quantidades devem ser > 0.', 16, 1);
        RETURN;
    END;

    IF EXISTS (
        SELECT 1 FROM @Linhas
        WHERE ref IS NULL OR LTRIM(RTRIM(ref)) = N''
    )
    BEGIN
        RAISERROR(N'Referência de artigo obrigatória em todas as linhas.', 16, 1);
        RETURN;
    END;

    IF EXISTS (
        SELECT linha_ord FROM @Linhas GROUP BY linha_ord HAVING COUNT(*) > 1
    )
    BEGIN
        RAISERROR(N'linha_ord duplicada no pedido.', 16, 1);
        RETURN;
    END;

    SELECT
        @nmdos = RTRIM(ts.nmdos)
    FROM dbo.ts ts WITH (NOLOCK)
    WHERE ts.ndos = @ndos;

    IF @nmdos IS NULL OR @nmdos = N''
    BEGIN
        RAISERROR(N'Tipo de dossier ndos=67 (Pedido Mobile) não encontrado em TS.', 16, 1);
        RETURN;
    END;

    /* ---- cliente ---- */
    SELECT
        @cl_nome     = LEFT(RTRIM(cl.nome), 55),
        @cl_morada   = LEFT(RTRIM(cl.morada), 55),
        @cl_local    = LEFT(RTRIM(cl.[local]), 43),
        @cl_codpost  = LEFT(RTRIM(cl.codpost), 45),
        @cl_ncont    = LEFT(RTRIM(cl.ncont), 20),
        @cl_zona     = LEFT(RTRIM(cl.zona), 20),
        @cl_vendedor = CAST(ISNULL(cl.vendedor, 0) AS numeric(4, 0)),
        @cl_moeda    = LEFT(NULLIF(RTRIM(cl.moeda), N''), 11),
        @cl_preco    = cl.preco,
        @cl_inactivo = CAST(ISNULL(cl.inactivo, 0) AS bit)
    FROM dbo.cl cl WITH (NOLOCK)
    WHERE cl.no = @no
      AND cl.estab = @estab;

    IF @cl_nome IS NULL
    BEGIN
        RAISERROR(N'Cliente inexistente.', 16, 1);
        RETURN;
    END;

    IF ISNULL(@cl_inactivo, 0) = 1
    BEGIN
        RAISERROR(N'Cliente inactivo.', 16, 1);
        RETURN;
    END;

    IF @cl_moeda IS NULL OR @cl_moeda = N''
        SET @cl_moeda = N'EURO';

    IF @cl_preco IS NULL OR @cl_preco < 1 OR @cl_preco > 5
    BEGIN
        RAISERROR(N'CL.preco inválido (esperado 1..5).', 16, 1);
        RETURN;
    END;

    /* ---- artigos / preços / IVA (staging) ---- */
    IF OBJECT_ID(N'tempdb..#lin') IS NOT NULL
        DROP TABLE #lin;

    CREATE TABLE #lin
    (
        linha_ord int            NOT NULL PRIMARY KEY,
        ref       varchar(18)    NOT NULL,
        design    varchar(60)    NOT NULL,
        qtt       numeric(16, 4) NOT NULL,
        unidade   varchar(4)     NOT NULL,
        tabiva    numeric(1, 0)  NOT NULL,
        iva       numeric(5, 2)  NOT NULL,
        edebito   numeric(19, 6) NOT NULL,
        debito    numeric(18, 5) NOT NULL,
        ettdeb    numeric(19, 6) NOT NULL,
        ttdeb     numeric(18, 5) NOT NULL,
        ettdeb_liq numeric(19, 6) NOT NULL,
        bistamp   char(25)       NULL
    );

    INSERT INTO #lin (linha_ord, ref, design, qtt, unidade, tabiva, iva, edebito, debito, ettdeb, ttdeb, ettdeb_liq)
    SELECT
        l.linha_ord,
        LEFT(RTRIM(st.ref), 18),
        LEFT(RTRIM(st.design), 60),
        l.qtt,
        LEFT(NULLIF(RTRIM(st.unidade), N''), 4),
        ISNULL(st.tabiva, 0),
        ISNULL(ri.taxa, 0),
        CAST(ROUND(
            CASE @cl_preco
                WHEN 1 THEN st.epv1
                WHEN 2 THEN st.epv2
                WHEN 3 THEN st.epv3
                WHEN 4 THEN st.epv4
                WHEN 5 THEN st.epv5
                ELSE st.epv1
            END
        , 6) AS numeric(19, 6)),
        CAST(0 AS numeric(18, 5)),
        CAST(0 AS numeric(19, 6)),
        CAST(0 AS numeric(18, 5)),
        CAST(0 AS numeric(19, 6))
    FROM @Linhas l
    INNER JOIN dbo.st st WITH (NOLOCK)
        ON RTRIM(st.ref) = RTRIM(l.ref)
    LEFT JOIN dbo.regiva ri WITH (NOLOCK)
        ON ri.tabiva = st.tabiva
       AND RTRIM(ri.descricao) = N'PT';

    IF (SELECT COUNT(*) FROM #lin) <> @linhaCount
    BEGIN
        RAISERROR(N'Uma ou mais referências não existem em ST.', 16, 1);
        RETURN;
    END;

    IF EXISTS (
        SELECT 1
        FROM @Linhas l
        INNER JOIN dbo.st st WITH (NOLOCK) ON RTRIM(st.ref) = RTRIM(l.ref)
        WHERE ISNULL(st.inactivo, 0) = 1
    )
    BEGIN
        RAISERROR(N'Um ou mais artigos estão inactivos.', 16, 1);
        RETURN;
    END;

    IF EXISTS (SELECT 1 FROM #lin WHERE unidade IS NULL OR unidade = N'')
    BEGIN
        UPDATE #lin SET unidade = N'UN' WHERE unidade IS NULL OR unidade = N'';
    END;

    IF EXISTS (SELECT 1 FROM #lin WHERE edebito IS NULL OR edebito < 0)
    BEGIN
        RAISERROR(N'Preço inválido para um ou mais artigos.', 16, 1);
        RETURN;
    END;

    -- Valores linha (espelho do dossier ref: ivaincl=1)
    UPDATE #lin
    SET
        debito = CAST(ROUND(edebito * @EuroEscudo, 5) AS numeric(18, 5)),
        ettdeb = CAST(ROUND(qtt * edebito, 6) AS numeric(19, 6)),
        ttdeb  = CAST(ROUND(qtt * ROUND(edebito * @EuroEscudo, 5), 0) AS numeric(18, 5)),
        ettdeb_liq = CAST(
            ROUND(
                CASE
                    WHEN iva IS NULL OR iva = 0 THEN ROUND(qtt * edebito, 6)
                    ELSE ROUND(qtt * edebito, 6) / (1.0 + (iva / 100.0))
                END
            , 2) AS numeric(19, 6)
        );

    SELECT
        @etotaldeb = CAST(SUM(ettdeb_liq) AS numeric(19, 6))
    FROM #lin;

    SET @totaldeb = CAST(ROUND(@etotaldeb * @EuroEscudo, 5) AS numeric(18, 5));

    BEGIN TRAN;

    BEGIN TRY
        /* Idempotência: se já existe, devolver o documento anterior */
        SELECT
            @bostamp = idem.bostamp,
            @obrano  = idem.obrano,
            @boano   = idem.boano
        FROM dbo.u_HcaPedidoMobileIdem idem WITH (UPDLOCK, HOLDLOCK)
        WHERE idem.IdempotencyKey = @IdempotencyKey;

        IF @bostamp IS NOT NULL
        BEGIN
            COMMIT;
            SELECT
                CAST(1 AS bit) AS alreadyExists,
                RTRIM(@bostamp) AS bostamp,
                @obrano AS obrano,
                @boano AS boano,
                @ndos AS ndos,
                @nmdos AS nmdos,
                @etotaldeb AS etotaldeb,
                @totaldeb AS totaldeb,
                @linhaCount AS linhas;
            RETURN;
        END;

        /* Numeração concorrente segura */
        EXEC @lockRes = sys.sp_getapplock
            @Resource = N'HCA_pedido_mobile_obrano_67',
            @LockMode = N'Exclusive',
            @LockOwner = N'Transaction',
            @LockTimeout = 15000;

        IF @lockRes < 0
        BEGIN
            RAISERROR(N'Não foi possível obter lock de numeração (obrano).', 16, 1);
        END;

        SELECT @obrano = ISNULL(MAX(bo.obrano), 0) + 1
        FROM dbo.bo bo WITH (UPDLOCK, HOLDLOCK)
        WHERE bo.ndos = @ndos
          AND bo.boano = @boano;

        /* Stamps únicos */
        SET @stampAttempts = 0;
        SET @bostamp = NULL;
        WHILE @bostamp IS NULL AND @stampAttempts < 20
        BEGIN
            SET @stampAttempts += 1;
            SET @bostamp = CONVERT(char(25), LEFT(CONVERT(varchar(36), NEWID()), 23));
            IF EXISTS (SELECT 1 FROM dbo.bo WHERE bostamp = @bostamp)
                SET @bostamp = NULL;
        END;

        IF @bostamp IS NULL
        BEGIN
            RAISERROR(N'Falha a gerar bostamp único.', 16, 1);
        END;

        DECLARE @ord int, @cand char(25), @ok bit;
        DECLARE c_lin CURSOR LOCAL FAST_FORWARD FOR
            SELECT linha_ord FROM #lin ORDER BY linha_ord;
        OPEN c_lin;
        FETCH NEXT FROM c_lin INTO @ord;
        WHILE @@FETCH_STATUS = 0
        BEGIN
            SET @ok = 0;
            SET @stampAttempts = 0;
            WHILE @ok = 0 AND @stampAttempts < 30
            BEGIN
                SET @stampAttempts += 1;
                SET @cand = CONVERT(char(25), LEFT(CONVERT(varchar(36), NEWID()), 23));
                IF NOT EXISTS (SELECT 1 FROM dbo.bi WHERE bistamp = @cand)
                   AND NOT EXISTS (SELECT 1 FROM #lin WHERE bistamp = @cand)
                BEGIN
                    UPDATE #lin SET bistamp = @cand WHERE linha_ord = @ord;
                    SET @ok = 1;
                END
            END
            IF @ok = 0
            BEGIN
                CLOSE c_lin; DEALLOCATE c_lin;
                RAISERROR(N'Falha a gerar bistamp único para a linha %d.', 16, 1, @ord);
            END
            FETCH NEXT FROM c_lin INTO @ord;
        END
        CLOSE c_lin;
        DEALLOCATE c_lin;

        /* BO */
        INSERT INTO dbo.bo
        (
            bostamp, nmdos, obrano, dataobra, no, boano, fechada, ndos,
            moeda, estab, memissao, nome, morada, [local], codpost, ncont,
            zona, vendedor, origem,
            etotaldeb, totaldeb, etotal, total,
            ousrinis, ousrdata, ousrhora, usrinis, usrdata, usrhora
        )
        VALUES
        (
            @bostamp, @nmdos, @obrano, @dataobra, @no, @boano, 0, @ndos,
            @cl_moeda, @estab, @cl_moeda, @cl_nome, @cl_morada, @cl_local, @cl_codpost, @cl_ncont,
            @cl_zona, @cl_vendedor, N'BO',
            @etotaldeb, @totaldeb, @etotaldeb, @totaldeb,
            @usr, @usrdata, @usrhora, @usr, @usrdata, @usrhora
        );

        /* BO2 / BO3 */
        INSERT INTO dbo.bo2 (bo2stamp)
        VALUES (@bostamp);

        INSERT INTO dbo.bo3 (bo3stamp)
        VALUES (@bostamp);

        /* BI + BI2 */
        INSERT INTO dbo.bi
        (
            bistamp, bostamp, ndos, obrano, no, estab,
            ref, design, qtt, qtt2, unidade, armazem,
            edebito, debito, ettdeb, ttdeb,
            iva, tabiva, ivaincl, stipo, lordem, fechada, rdata,
            obistamp, oobistamp,
            ousrinis, ousrdata, ousrhora, usrinis, usrdata, usrhora
        )
        SELECT
            l.bistamp, @bostamp, @ndos, @obrano, @no, @estab,
            l.ref, l.design, l.qtt, 0, l.unidade, @armazem,
            l.edebito, l.debito, l.ettdeb, l.ttdeb,
            l.iva, l.tabiva, 1, 4, (l.linha_ord * 10000), 0, @dataobra,
            N'', N'',
            @usr, @usrdata, @usrhora, @usr, @usrdata, @usrhora
        FROM #lin l
        ORDER BY l.linha_ord;

        INSERT INTO dbo.bi2 (bi2stamp)
        SELECT l.bistamp
        FROM #lin l;

        INSERT INTO dbo.u_HcaPedidoMobileIdem
        (
            IdempotencyKey, bostamp, obrano, boano, no, estab
        )
        VALUES
        (
            @IdempotencyKey, @bostamp, @obrano, @boano, @no, @estab
        );

        COMMIT;

        SELECT
            CAST(0 AS bit) AS alreadyExists,
            RTRIM(@bostamp) AS bostamp,
            @obrano AS obrano,
            @boano AS boano,
            @ndos AS ndos,
            @nmdos AS nmdos,
            @etotaldeb AS etotaldeb,
            @totaldeb AS totaldeb,
            @linhaCount AS linhas;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK;
        THROW;
    END CATCH
END
GO

/* Nota de contrato API (ainda NÃO implementado no .NET):
   - POST body: { no, estab, idempotencyKey, linhas:[{linhaOrd,ref,qtt}], usrinis? }
   - Header sugerido: Idempotency-Key (eco em @IdempotencyKey)
   - Resposta: { alreadyExists, bostamp, obrano, boano, ndos, nmdos, etotaldeb, totaldeb, linhas? }
   - Preços NUNCA aceites do browser; recalculados na SP.
*/
GO


/* ========== 73 / 091c_grant_sp_HCA_criar_pedido_mobile.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Mobile
-- Script: 091c_grant_sp_HCA_criar_pedido_mobile.sql
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
    PRINT N'AVISO: user portal_app inexistente — saltar GRANTs 091c.';
ELSE
BEGIN
    IF TYPE_ID(N'dbo.HCA_PedidoMobileLinhaType') IS NOT NULL
        GRANT EXECUTE ON TYPE::dbo.HCA_PedidoMobileLinhaType TO [portal_app];

    IF OBJECT_ID(N'dbo.sp_HCA_criar_pedido_mobile', N'P') IS NOT NULL
        GRANT EXECUTE ON dbo.sp_HCA_criar_pedido_mobile TO [portal_app];
    ELSE
        PRINT N'AVISO: sp_HCA_criar_pedido_mobile inexistente.';

    -- INSERT nas tabelas PHC exige permissões de tabela (já tipicamente via role);
    -- a SP corre como caller — confirmar em UAT se portal_app tem INSERT em bo/bi/bo2/bo3/bi2
    -- ou usar EXECUTE AS OWNER (não activado neste script).

    PRINT N'OK: GRANTs 091c (quando objectos existem).';
END
GO
GO


/* ========== 74 / 092_create_u_HcaClienteAuth.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Mobile
-- Script: 092_create_u_HcaClienteAuth.sql
-- Ambiente: UAT primeiro; Produção só com autorização explícita
-- =============================================================================
-- Credenciais de clientes do Portal Mobile (hash ASP.NET Identity).
-- NÃO usa CL2.u_passp. Chave lógica = (ClNo, ClEstab) = CL.no + CL.estab.
-- Idempotente.
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF OBJECT_ID(N'dbo.u_HcaClienteAuth', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.u_HcaClienteAuth
    (
        ClNo                 numeric(10, 0)  NOT NULL,
        ClEstab              numeric(3, 0)   NOT NULL,
        PasswordHash         nvarchar(max)   NULL,
        FailedPhoneAttempts  int             NOT NULL
            CONSTRAINT DF_u_HcaClienteAuth_FailedPhone DEFAULT (0),
        PhoneLockoutEnd      datetime2(0)    NULL,
        FailedLoginAttempts  int             NOT NULL
            CONSTRAINT DF_u_HcaClienteAuth_FailedLogin DEFAULT (0),
        LoginLockoutEnd      datetime2(0)    NULL,
        PasswordSetAt        datetime2(0)    NULL,
        UpdatedAt            datetime2(0)    NOT NULL
            CONSTRAINT DF_u_HcaClienteAuth_UpdatedAt DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT PK_u_HcaClienteAuth PRIMARY KEY (ClNo, ClEstab)
    );
END
GO

PRINT N'OK: u_HcaClienteAuth pronta.';
GO
GO


/* ========== 75 / 092b_grant_u_HcaClienteAuth.sql ========== */
-- =============================================================================
-- Script: 092b_grant_u_HcaClienteAuth.sql
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
    PRINT N'AVISO: user portal_app inexistente — saltar GRANTs 092b.';
ELSE IF OBJECT_ID(N'dbo.u_HcaClienteAuth', N'U') IS NOT NULL
BEGIN
    GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.u_HcaClienteAuth TO [portal_app];
    PRINT N'OK: GRANT u_HcaClienteAuth → portal_app.';
END
ELSE
    PRINT N'AVISO: u_HcaClienteAuth inexistente.';
GO
GO


/* ========== 76 / 093_alter_sp_HCA_criar_pedido_mobile_cor.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Mobile
-- Script: 093_alter_sp_HCA_criar_pedido_mobile_cor.sql
-- Ambiente: UAT; Produção só com autorização explícita
-- =============================================================================
-- Acrescenta cor (→ BI.u_cor) ao TVP e à SP sp_HCA_criar_pedido_mobile.
-- Recria TYPE (exige DROP da SP primeiro).
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF OBJECT_ID(N'dbo.sp_HCA_criar_pedido_mobile', N'P') IS NOT NULL
    DROP PROCEDURE dbo.sp_HCA_criar_pedido_mobile;
GO

IF TYPE_ID(N'dbo.HCA_PedidoMobileLinhaType') IS NOT NULL
    DROP TYPE dbo.HCA_PedidoMobileLinhaType;
GO

CREATE TYPE dbo.HCA_PedidoMobileLinhaType AS TABLE
(
    linha_ord int            NOT NULL,
    ref       varchar(18)    NOT NULL,
    qtt       numeric(16, 4) NOT NULL,
    cor       varchar(100)   NOT NULL DEFAULT (N''),
    PRIMARY KEY (linha_ord)
);
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_criar_pedido_mobile
    @no               numeric(10, 0),
    @estab            numeric(3, 0) = 0,
    @Linhas           dbo.HCA_PedidoMobileLinhaType READONLY,
    @IdempotencyKey   varchar(64),
    @usrinis          varchar(3) = N'MOB',
    @armazem          numeric(5, 0) = 1,
    @dataobra         date = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE
        @ndos           numeric(3, 0) = 67,
        @nmdos          varchar(24),
        @EuroEscudo     numeric(18, 6) = 200.482,
        @agora          datetime = GETDATE(),
        @usrdata        datetime,
        @usrhora        varchar(8),
        @usr            varchar(3),
        @boano          numeric(4, 0),
        @obrano         numeric(10, 0),
        @bostamp        char(25),
        @lockRes        int,
        @cl_nome        varchar(55),
        @cl_morada      varchar(55),
        @cl_local       varchar(43),
        @cl_codpost     varchar(45),
        @cl_ncont       varchar(20),
        @cl_zona        varchar(20),
        @cl_vendedor    numeric(4, 0),
        @cl_moeda       varchar(11),
        @cl_preco       numeric(5, 0),
        @cl_inactivo    bit,
        @etotaldeb      numeric(19, 6) = 0,
        @totaldeb       numeric(18, 5) = 0,
        @linhaCount     int,
        @stampAttempts  int;

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usr = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, N''), N'MOB'))), 3);
    SET @boano = YEAR(ISNULL(@dataobra, @usrdata));
    SET @dataobra = ISNULL(@dataobra, CAST(@usrdata AS date));

    IF @IdempotencyKey IS NULL OR LTRIM(RTRIM(@IdempotencyKey)) = N''
    BEGIN
        RAISERROR(N'IdempotencyKey obrigatória.', 16, 1);
        RETURN;
    END;

    SET @IdempotencyKey = LEFT(LTRIM(RTRIM(@IdempotencyKey)), 64);

    IF @no IS NULL OR @no <= 0
    BEGIN
        RAISERROR(N'Cliente (no) inválido.', 16, 1);
        RETURN;
    END;

    IF @estab IS NULL OR @estab < 0
    BEGIN
        RAISERROR(N'estab inválido.', 16, 1);
        RETURN;
    END;

    IF @armazem IS NULL OR @armazem <= 0
    BEGIN
        RAISERROR(N'armazem inválido.', 16, 1);
        RETURN;
    END;

    SELECT @linhaCount = COUNT(*) FROM @Linhas;
    IF @linhaCount IS NULL OR @linhaCount < 1
    BEGIN
        RAISERROR(N'É obrigatória pelo menos uma linha.', 16, 1);
        RETURN;
    END;

    IF EXISTS (SELECT 1 FROM @Linhas WHERE qtt IS NULL OR qtt <= 0)
    BEGIN
        RAISERROR(N'Quantidades devem ser > 0.', 16, 1);
        RETURN;
    END;

    IF EXISTS (
        SELECT 1 FROM @Linhas
        WHERE ref IS NULL OR LTRIM(RTRIM(ref)) = N''
    )
    BEGIN
        RAISERROR(N'Referência de artigo obrigatória em todas as linhas.', 16, 1);
        RETURN;
    END;

    IF EXISTS (
        SELECT linha_ord FROM @Linhas GROUP BY linha_ord HAVING COUNT(*) > 1
    )
    BEGIN
        RAISERROR(N'linha_ord duplicada no pedido.', 16, 1);
        RETURN;
    END;

    SELECT @nmdos = RTRIM(ts.nmdos)
    FROM dbo.ts ts WITH (NOLOCK)
    WHERE ts.ndos = @ndos;

    IF @nmdos IS NULL OR @nmdos = N''
    BEGIN
        RAISERROR(N'Tipo de dossier ndos=67 (Pedido Mobile) não encontrado em TS.', 16, 1);
        RETURN;
    END;

    SELECT
        @cl_nome     = LEFT(RTRIM(cl.nome), 55),
        @cl_morada   = LEFT(RTRIM(cl.morada), 55),
        @cl_local    = LEFT(RTRIM(cl.[local]), 43),
        @cl_codpost  = LEFT(RTRIM(cl.codpost), 45),
        @cl_ncont    = LEFT(RTRIM(cl.ncont), 20),
        @cl_zona     = LEFT(RTRIM(cl.zona), 20),
        @cl_vendedor = CAST(ISNULL(cl.vendedor, 0) AS numeric(4, 0)),
        @cl_moeda    = LEFT(NULLIF(RTRIM(cl.moeda), N''), 11),
        @cl_preco    = cl.preco,
        @cl_inactivo = CAST(ISNULL(cl.inactivo, 0) AS bit)
    FROM dbo.cl cl WITH (NOLOCK)
    WHERE cl.no = @no
      AND cl.estab = @estab;

    IF @cl_nome IS NULL
    BEGIN
        RAISERROR(N'Cliente inexistente.', 16, 1);
        RETURN;
    END;

    IF ISNULL(@cl_inactivo, 0) = 1
    BEGIN
        RAISERROR(N'Cliente inactivo.', 16, 1);
        RETURN;
    END;

    IF @cl_moeda IS NULL OR @cl_moeda = N''
        SET @cl_moeda = N'EURO';

    IF @cl_preco IS NULL OR @cl_preco < 1 OR @cl_preco > 5
    BEGIN
        RAISERROR(N'CL.preco inválido (esperado 1..5).', 16, 1);
        RETURN;
    END;

    IF OBJECT_ID(N'tempdb..#lin') IS NOT NULL
        DROP TABLE #lin;

    CREATE TABLE #lin
    (
        linha_ord int            NOT NULL PRIMARY KEY,
        ref       varchar(18)    NOT NULL,
        design    varchar(60)    NOT NULL,
        qtt       numeric(16, 4) NOT NULL,
        cor       varchar(100)   NOT NULL,
        unidade   varchar(4)     NOT NULL,
        tabiva    numeric(1, 0)  NOT NULL,
        iva       numeric(5, 2)  NOT NULL,
        edebito   numeric(19, 6) NOT NULL,
        debito    numeric(18, 5) NOT NULL,
        ettdeb    numeric(19, 6) NOT NULL,
        ttdeb     numeric(18, 5) NOT NULL,
        ettdeb_liq numeric(19, 6) NOT NULL,
        bistamp   char(25)       NULL
    );

    INSERT INTO #lin (linha_ord, ref, design, qtt, cor, unidade, tabiva, iva, edebito, debito, ettdeb, ttdeb, ettdeb_liq)
    SELECT
        l.linha_ord,
        LEFT(RTRIM(st.ref), 18),
        LEFT(RTRIM(st.design), 60),
        l.qtt,
        LEFT(LTRIM(RTRIM(ISNULL(l.cor, N''))), 100),
        LEFT(NULLIF(RTRIM(st.unidade), N''), 4),
        ISNULL(st.tabiva, 0),
        ISNULL(ri.taxa, 0),
        CAST(ROUND(
            CASE @cl_preco
                WHEN 1 THEN st.epv1
                WHEN 2 THEN st.epv2
                WHEN 3 THEN st.epv3
                WHEN 4 THEN st.epv4
                WHEN 5 THEN st.epv5
                ELSE st.epv1
            END
        , 6) AS numeric(19, 6)),
        CAST(0 AS numeric(18, 5)),
        CAST(0 AS numeric(19, 6)),
        CAST(0 AS numeric(18, 5)),
        CAST(0 AS numeric(19, 6))
    FROM @Linhas l
    INNER JOIN dbo.st st WITH (NOLOCK)
        ON RTRIM(st.ref) = RTRIM(l.ref)
    LEFT JOIN dbo.regiva ri WITH (NOLOCK)
        ON ri.tabiva = st.tabiva
       AND RTRIM(ri.descricao) = N'PT';

    IF (SELECT COUNT(*) FROM #lin) <> @linhaCount
    BEGIN
        RAISERROR(N'Uma ou mais referências não existem em ST.', 16, 1);
        RETURN;
    END;

    IF EXISTS (
        SELECT 1
        FROM @Linhas l
        INNER JOIN dbo.st st WITH (NOLOCK) ON RTRIM(st.ref) = RTRIM(l.ref)
        WHERE ISNULL(st.inactivo, 0) = 1
    )
    BEGIN
        RAISERROR(N'Um ou mais artigos estão inactivos.', 16, 1);
        RETURN;
    END;

    IF EXISTS (SELECT 1 FROM #lin WHERE unidade IS NULL OR unidade = N'')
        UPDATE #lin SET unidade = N'UN' WHERE unidade IS NULL OR unidade = N'';

    IF EXISTS (SELECT 1 FROM #lin WHERE edebito IS NULL OR edebito < 0)
    BEGIN
        RAISERROR(N'Preço inválido para um ou mais artigos.', 16, 1);
        RETURN;
    END;

    UPDATE #lin
    SET
        debito = CAST(ROUND(edebito * @EuroEscudo, 5) AS numeric(18, 5)),
        ettdeb = CAST(ROUND(qtt * edebito, 6) AS numeric(19, 6)),
        ttdeb  = CAST(ROUND(qtt * ROUND(edebito * @EuroEscudo, 5), 0) AS numeric(18, 5)),
        ettdeb_liq = CAST(
            ROUND(
                CASE
                    WHEN iva IS NULL OR iva = 0 THEN ROUND(qtt * edebito, 6)
                    ELSE ROUND(qtt * edebito, 6) / (1.0 + (iva / 100.0))
                END
            , 2) AS numeric(19, 6)
        );

    SELECT
        @etotaldeb = CAST(SUM(ettdeb_liq) AS numeric(19, 6))
    FROM #lin;

    SET @etotaldeb = ISNULL(@etotaldeb, 0);
    SET @totaldeb = CAST(ROUND(@etotaldeb * @EuroEscudo, 5) AS numeric(18, 5));

    BEGIN TRY
        BEGIN TRAN;

        SELECT
            @bostamp = bostamp,
            @obrano  = obrano,
            @boano   = boano
        FROM dbo.u_HcaPedidoMobileIdem WITH (UPDLOCK, HOLDLOCK)
        WHERE IdempotencyKey = @IdempotencyKey;

        IF @bostamp IS NOT NULL
        BEGIN
            COMMIT;
            SELECT
                CAST(1 AS bit) AS alreadyExists,
                RTRIM(@bostamp) AS bostamp,
                @obrano AS obrano,
                @boano AS boano,
                @ndos AS ndos,
                @nmdos AS nmdos,
                @etotaldeb AS etotaldeb,
                @totaldeb AS totaldeb,
                @linhaCount AS linhas;
            RETURN;
        END;

        EXEC @lockRes = sp_getapplock
            @Resource = N'HCA_PedidoMobile_obrano',
            @LockMode = N'Exclusive',
            @LockOwner = N'Transaction',
            @LockTimeout = 15000;

        IF @lockRes < 0
        BEGIN
            RAISERROR(N'Não foi possível obter lock de numeração.', 16, 1);
        END;

        SELECT @obrano = ISNULL(MAX(bo.obrano), 0) + 1
        FROM dbo.bo bo WITH (UPDLOCK, HOLDLOCK)
        WHERE bo.ndos = @ndos
          AND bo.boano = @boano;

        SET @stampAttempts = 0;
        WHILE @stampAttempts < 20
        BEGIN
            SET @bostamp = LEFT(CONVERT(varchar(36), NEWID()), 23);
            IF NOT EXISTS (SELECT 1 FROM dbo.bo WITH (NOLOCK) WHERE bostamp = @bostamp)
                BREAK;
            SET @stampAttempts += 1;
            SET @bostamp = NULL;
        END

        IF @bostamp IS NULL
        BEGIN
            RAISERROR(N'Falha a gerar bostamp único.', 16, 1);
        END;

        DECLARE @ord int, @cand char(25), @ok bit;
        DECLARE c_lin CURSOR LOCAL FAST_FORWARD FOR
            SELECT linha_ord FROM #lin ORDER BY linha_ord;
        OPEN c_lin;
        FETCH NEXT FROM c_lin INTO @ord;
        WHILE @@FETCH_STATUS = 0
        BEGIN
            SET @ok = 0;
            SET @stampAttempts = 0;
            WHILE @stampAttempts < 20 AND @ok = 0
            BEGIN
                SET @cand = LEFT(CONVERT(varchar(36), NEWID()), 23);
                SET @stampAttempts += 1;
                IF NOT EXISTS (SELECT 1 FROM dbo.bi WITH (NOLOCK) WHERE bistamp = @cand)
                   AND NOT EXISTS (SELECT 1 FROM #lin WHERE bistamp = @cand)
                BEGIN
                    UPDATE #lin SET bistamp = @cand WHERE linha_ord = @ord;
                    SET @ok = 1;
                END
            END
            IF @ok = 0
            BEGIN
                CLOSE c_lin; DEALLOCATE c_lin;
                RAISERROR(N'Falha a gerar bistamp único para a linha %d.', 16, 1, @ord);
            END
            FETCH NEXT FROM c_lin INTO @ord;
        END
        CLOSE c_lin;
        DEALLOCATE c_lin;

        INSERT INTO dbo.bo
        (
            bostamp, nmdos, obrano, dataobra, no, boano, fechada, ndos,
            moeda, estab, memissao, nome, morada, [local], codpost, ncont,
            zona, vendedor, origem,
            etotaldeb, totaldeb, etotal, total,
            ousrinis, ousrdata, ousrhora, usrinis, usrdata, usrhora
        )
        VALUES
        (
            @bostamp, @nmdos, @obrano, @dataobra, @no, @boano, 0, @ndos,
            @cl_moeda, @estab, @cl_moeda, @cl_nome, @cl_morada, @cl_local, @cl_codpost, @cl_ncont,
            @cl_zona, @cl_vendedor, N'BO',
            @etotaldeb, @totaldeb, @etotaldeb, @totaldeb,
            @usr, @usrdata, @usrhora, @usr, @usrdata, @usrhora
        );

        INSERT INTO dbo.bo2 (bo2stamp) VALUES (@bostamp);
        INSERT INTO dbo.bo3 (bo3stamp) VALUES (@bostamp);

        INSERT INTO dbo.bi
        (
            bistamp, bostamp, ndos, obrano, no, estab,
            ref, design, qtt, qtt2, unidade, armazem,
            edebito, debito, ettdeb, ttdeb,
            iva, tabiva, ivaincl, stipo, lordem, fechada, rdata,
            obistamp, oobistamp,
            u_cor,
            ousrinis, ousrdata, ousrhora, usrinis, usrdata, usrhora
        )
        SELECT
            l.bistamp, @bostamp, @ndos, @obrano, @no, @estab,
            l.ref, l.design, l.qtt, 0, l.unidade, @armazem,
            l.edebito, l.debito, l.ettdeb, l.ttdeb,
            l.iva, l.tabiva, 1, 4, (l.linha_ord * 10000), 0, @dataobra,
            N'', N'',
            l.cor,
            @usr, @usrdata, @usrhora, @usr, @usrdata, @usrhora
        FROM #lin l
        ORDER BY l.linha_ord;

        INSERT INTO dbo.bi2 (bi2stamp)
        SELECT l.bistamp FROM #lin l;

        INSERT INTO dbo.u_HcaPedidoMobileIdem
        (
            IdempotencyKey, bostamp, obrano, boano, no, estab
        )
        VALUES
        (
            @IdempotencyKey, @bostamp, @obrano, @boano, @no, @estab
        );

        COMMIT;

        SELECT
            CAST(0 AS bit) AS alreadyExists,
            RTRIM(@bostamp) AS bostamp,
            @obrano AS obrano,
            @boano AS boano,
            @ndos AS ndos,
            @nmdos AS nmdos,
            @etotaldeb AS etotaldeb,
            @totaldeb AS totaldeb,
            @linhaCount AS linhas;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK;
        THROW;
    END CATCH
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
    PRINT N'AVISO: portal_app inexistente — saltar GRANTs 093.';
ELSE
BEGIN
    GRANT EXECUTE ON TYPE::dbo.HCA_PedidoMobileLinhaType TO [portal_app];
    GRANT EXECUTE ON dbo.sp_HCA_criar_pedido_mobile TO [portal_app];
END
GO

PRINT N'OK: SP mobile com suporte a cor (BI.u_cor).';
GO
GO


/* ========== 77 / 094_create_u_HcaPedidoMobileCancel.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Mobile
-- Script: 094_create_u_HcaPedidoMobileCancel.sql
-- Cancelamento de pedidos mobile sem DELETE em BO/BI.
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF OBJECT_ID(N'dbo.u_HcaPedidoMobileCancel', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.u_HcaPedidoMobileCancel
    (
        bostamp     char(25)       NOT NULL,
        ClNo        numeric(10, 0) NOT NULL,
        ClEstab     numeric(3, 0)  NOT NULL,
        CancelledAt datetime2(0)   NOT NULL
            CONSTRAINT DF_u_HcaPedidoMobileCancel_At DEFAULT (SYSUTCDATETIME()),
        Motivo      nvarchar(200)  NULL,
        CONSTRAINT PK_u_HcaPedidoMobileCancel PRIMARY KEY (bostamp)
    );

    CREATE INDEX IX_u_HcaPedidoMobileCancel_Cl
        ON dbo.u_HcaPedidoMobileCancel (ClNo, ClEstab, CancelledAt DESC);
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
    PRINT N'AVISO: user portal_app inexistente — saltar GRANT 094.';
ELSE IF OBJECT_ID(N'dbo.u_HcaPedidoMobileCancel', N'U') IS NOT NULL
BEGIN
    GRANT SELECT, INSERT ON dbo.u_HcaPedidoMobileCancel TO [portal_app];
    PRINT N'OK: GRANT u_HcaPedidoMobileCancel → portal_app.';
END
GO
GO


/* ========== 78 / 095_create_sp_HCA_cancelar_pedido_mobile.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Mobile
-- Script: 095_create_sp_HCA_cancelar_pedido_mobile.sql
-- Pré-requisito: 094_create_u_HcaPedidoMobileCancel.sql
-- =============================================================================
-- Cancela pedido mobile (ndos configurável, tipicamente 67):
--   1) INSERT u_HcaPedidoMobileCancel (histórico portal)
--   2) BO.fechada = 1  (+ BI.fechada = 1 nas linhas)
-- Não apaga BO/BI. Idempotente se já cancelado/fechado → erro controlado.
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_cancelar_pedido_mobile
    @bostamp  varchar(25),
    @no       numeric(10, 0),
    @estab    numeric(3, 0),
    @ndos     numeric(5, 0) = 67,
    @motivo   nvarchar(200) = N'Cancelado pelo cliente no Portal Mobile',
    @usrinis  varchar(3) = N'MOB'
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN RAISERROR(N'bostamp obrigatório.', 16, 1); RETURN; END;

    DECLARE @bs varchar(25) = LTRIM(RTRIM(@bostamp));
    DECLARE @agora datetime = GETDATE();
    DECLARE @usrdata datetime = CAST(@agora AS date);
    DECLARE @usrhora varchar(8) = CONVERT(varchar(8), @agora, 108);
    DECLARE @usr varchar(3) = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), N'MOB'))), 3);
    DECLARE @mot nvarchar(200) = LEFT(LTRIM(RTRIM(ISNULL(@motivo, N''))), 200);
    IF @mot = N'' SET @mot = N'Cancelado pelo cliente no Portal Mobile';

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE RTRIM(bo.bostamp) = @bs
          AND bo.ndos = @ndos
          AND bo.no = @no
          AND bo.estab = @estab
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'Pedido mobile não encontrado.', 16, 1);
        RETURN;
    END;

    IF EXISTS (
        SELECT 1 FROM dbo.u_HcaPedidoMobileCancel WITH (UPDLOCK, ROWLOCK)
        WHERE RTRIM(bostamp) = @bs
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'Pedido já cancelado.', 16, 1);
        RETURN;
    END;

    IF EXISTS (
        SELECT 1 FROM dbo.bo WITH (UPDLOCK, ROWLOCK)
        WHERE RTRIM(bostamp) = @bs
          AND ISNULL(fechada, 0) = 1
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'Pedido já fechado no PHC.', 16, 1);
        RETURN;
    END;

    INSERT INTO dbo.u_HcaPedidoMobileCancel (bostamp, ClNo, ClEstab, Motivo)
    VALUES (@bs, @no, @estab, @mot);

    UPDATE dbo.bo
    SET
        fechada = 1,
        usrinis = @usr,
        usrdata = @usrdata,
        usrhora = @usrhora
    WHERE RTRIM(bostamp) = @bs
      AND ndos = @ndos
      AND no = @no
      AND estab = @estab
      AND ISNULL(fechada, 0) = 0;

    UPDATE dbo.bi
    SET
        fechada = 1,
        usrinis = @usr,
        usrdata = @usrdata,
        usrhora = @usrhora
    WHERE RTRIM(bostamp) = @bs
      AND ISNULL(fechada, 0) = 0;

    COMMIT;

    SELECT
        RTRIM(bo.bostamp) AS bostamp,
        CAST(ISNULL(bo.fechada, 0) AS bit) AS fechada,
        bo.obrano,
        @mot AS motivo
    FROM dbo.bo bo WITH (NOLOCK)
    WHERE RTRIM(bo.bostamp) = @bs;
END;
GO

IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
    PRINT N'AVISO: user portal_app inexistente — saltar GRANT 095.';
ELSE
BEGIN
    GRANT EXECUTE ON dbo.sp_HCA_cancelar_pedido_mobile TO [portal_app];
    PRINT N'OK: GRANT sp_HCA_cancelar_pedido_mobile → portal_app.';
END
GO
GO


/* ========== 79 / 096_create_u_HcaPmPedido.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Mobile Fase 1
-- Script: 096_create_u_HcaPmPedido.sql
-- Pedido interno (antes da integração PHC ndos=67).
-- Idempotente: IF OBJECT_ID IS NULL. Não DROP. Não migra BO existentes.
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF OBJECT_ID(N'dbo.u_HcaPmPedido', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.u_HcaPmPedido
    (
        PedidoId                 bigint         NOT NULL IDENTITY(1, 1),
        NumeroInterno            varchar(24)    NULL,
        ClNo                     numeric(10, 0) NOT NULL,
        ClEstab                  numeric(3, 0)  NOT NULL,
        EstadoInterno            varchar(32)    NOT NULL
            CONSTRAINT DF_u_HcaPmPedido_Estado DEFAULT (N'recebido'),
        DataSubmissao            datetime2(0)   NOT NULL
            CONSTRAINT DF_u_HcaPmPedido_Sub DEFAULT (SYSUTCDATETIME()),
        DataAlteracao            datetime2(0)   NOT NULL
            CONSTRAINT DF_u_HcaPmPedido_Alt DEFAULT (SYSUTCDATETIME()),
        Etotaldeb                numeric(19, 6) NOT NULL,
        SubmissaoIdempotencyKey  varchar(64)    NOT NULL,
        SubmissaoPayloadHash     char(64)       NOT NULL,
        CriadoPor                varchar(16)    NOT NULL
            CONSTRAINT DF_u_HcaPmPedido_Usr DEFAULT (N'MOB'),
        Bostamp                  varchar(25)    NULL,
        Obrano                   numeric(10, 0) NULL,
        Boano                    numeric(4, 0)  NULL,
        Ndos                     numeric(5, 0)  NULL,
        CONSTRAINT PK_u_HcaPmPedido PRIMARY KEY (PedidoId),
        CONSTRAINT UQ_u_HcaPmPedido_NumeroInterno UNIQUE (NumeroInterno),
        CONSTRAINT UQ_u_HcaPmPedido_IdemKey UNIQUE (SubmissaoIdempotencyKey)
    );

    CREATE INDEX IX_u_HcaPmPedido_Cl_Data
        ON dbo.u_HcaPmPedido (ClNo, ClEstab, DataSubmissao DESC);
END
GO
GO


/* ========== 80 / 096b_create_u_HcaPmPedidoLin.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Mobile Fase 1
-- Script: 096b_create_u_HcaPmPedidoLin.sql
-- Pré-requisito: 096_create_u_HcaPmPedido.sql
-- FK sem ON DELETE CASCADE (integridade operacional).
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF OBJECT_ID(N'dbo.u_HcaPmPedidoLin', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.u_HcaPmPedidoLin
    (
        LinhaId        bigint         NOT NULL IDENTITY(1, 1),
        PedidoId       bigint         NOT NULL,
        LinhaOrd       int            NOT NULL,
        Ref            varchar(18)    NOT NULL,
        Design         varchar(60)    NOT NULL,
        Cor            varchar(100)   NOT NULL
            CONSTRAINT DF_u_HcaPmPedidoLin_Cor DEFAULT (N''),
        Qtt            numeric(16, 4) NOT NULL,
        PrecoUnitario  numeric(19, 6) NOT NULL,
        TotalLinha     numeric(19, 6) NOT NULL,
        CONSTRAINT PK_u_HcaPmPedidoLin PRIMARY KEY (LinhaId),
        CONSTRAINT FK_u_HcaPmPedidoLin_Cab
            FOREIGN KEY (PedidoId) REFERENCES dbo.u_HcaPmPedido (PedidoId),
        CONSTRAINT UQ_u_HcaPmPedidoLin_Ord UNIQUE (PedidoId, LinhaOrd),
        CONSTRAINT CK_u_HcaPmPedidoLin_Ord CHECK (LinhaOrd > 0),
        CONSTRAINT CK_u_HcaPmPedidoLin_Qtt CHECK (Qtt > 0)
    );

    CREATE INDEX IX_u_HcaPmPedidoLin_Pedido
        ON dbo.u_HcaPmPedidoLin (PedidoId, LinhaOrd);
END
GO
GO


/* ========== 81 / 096c_grant_u_HcaPmPedido.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Mobile Fase 1
-- Script: 096c_grant_u_HcaPmPedido.sql
-- Pré-requisito: 096 + 096b
-- =============================================================================

SET NOCOUNT ON;
GO

IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
    PRINT N'AVISO: user portal_app inexistente — saltar GRANTs 096c.';
ELSE
BEGIN
    IF OBJECT_ID(N'dbo.u_HcaPmPedido', N'U') IS NOT NULL
        GRANT SELECT, INSERT, UPDATE ON dbo.u_HcaPmPedido TO [portal_app];

    IF OBJECT_ID(N'dbo.u_HcaPmPedidoLin', N'U') IS NOT NULL
        GRANT SELECT, INSERT ON dbo.u_HcaPmPedidoLin TO [portal_app];

    PRINT N'OK: GRANTs 096c u_HcaPmPedido / Lin → portal_app (quando objectos existem).';
END
GO
GO


/* ========== 82 / 097_grant_kapps_portal_app.sql ========== */
/*
  Grants Kapps para o login SQL portal_app.
  Necessário para GET /api/v1/painel/tv-kapps-resumo (Centro de Operações / Vista TV).

  Sintomas sem este grant:
  - Banner "Ocorreu um erro. Tente novamente." no Centro
  - HTTP 500 em /api/v1/painel/tv-kapps-resumo
  - SQL: SELECT permission denied on u_Kapps_DossierLin / u_Kapps_Terminals

  Executar como sysadmin / db_owner na BD PHC (ex. LillianaSerodioPhc).
*/
SET NOCOUNT ON;
SET XACT_ABORT ON;

IF DATABASE_PRINCIPAL_ID(N'portal_app') IS NULL
BEGIN
    RAISERROR(N'Utilizador de BD [portal_app] em falta. Crie o user mapeado ao login antes dos GRANTs.', 16, 1);
    RETURN;
END;

IF OBJECT_ID(N'dbo.u_Kapps_DossierLin', N'U') IS NULL
BEGIN
    RAISERROR(N'Objecto dbo.u_Kapps_DossierLin em falta.', 16, 1);
    RETURN;
END;

IF OBJECT_ID(N'dbo.u_Kapps_Terminals', N'U') IS NULL
BEGIN
    RAISERROR(N'Objecto dbo.u_Kapps_Terminals em falta.', 16, 1);
    RETURN;
END;

GRANT SELECT ON dbo.u_Kapps_DossierLin TO [portal_app];
GRANT SELECT ON dbo.u_Kapps_Terminals TO [portal_app];

-- Objectpcionais usados noutros fluxos Kapps (idempotente se já existirem)
IF OBJECT_ID(N'dbo.v_Kapps_Picking_Lines', N'V') IS NOT NULL
    GRANT SELECT ON dbo.v_Kapps_Picking_Lines TO [portal_app];
IF OBJECT_ID(N'dbo.v_Kapps_Picking_Documents', N'V') IS NOT NULL
    GRANT SELECT ON dbo.v_Kapps_Picking_Documents TO [portal_app];

PRINT N'OK: GRANTs Kapps aplicados a [portal_app].';

SELECT
    HAS_PERMS_BY_NAME(N'dbo.u_Kapps_DossierLin', N'OBJECT', N'SELECT') AS sel_dossierlin,
    HAS_PERMS_BY_NAME(N'dbo.u_Kapps_Terminals', N'OBJECT', N'SELECT') AS sel_terminals;
GO


/* ========== 83 / 098_alter_u_HcaPmPedido_decisao_staff.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Pedidos Mobile staff (aprovação / rejeição)
-- Script: 098_alter_u_HcaPmPedido_decisao_staff.sql
-- Pré-requisito: 096_create_u_HcaPmPedido.sql
-- Idempotente. Não DROP. Não executar automaticamente pelo deploy — aplicar em UAT/SSMS.
--
-- Finalidade:
--   - MotivoRejeicao / DecididoPor / DataDecisao para rejeição e auditoria de decisão
--   - Índice de suporte à lista staff de pendentes
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF OBJECT_ID(N'dbo.u_HcaPmPedido', N'U') IS NULL
BEGIN
    RAISERROR(N'u_HcaPmPedido em falta — aplicar 096 primeiro.', 16, 1);
    RETURN;
END
GO

IF COL_LENGTH(N'dbo.u_HcaPmPedido', N'MotivoRejeicao') IS NULL
BEGIN
    ALTER TABLE dbo.u_HcaPmPedido
        ADD MotivoRejeicao nvarchar(500) NULL;
END
GO

IF COL_LENGTH(N'dbo.u_HcaPmPedido', N'DecididoPor') IS NULL
BEGIN
    ALTER TABLE dbo.u_HcaPmPedido
        ADD DecididoPor varchar(16) NULL;
END
GO

IF COL_LENGTH(N'dbo.u_HcaPmPedido', N'DataDecisao') IS NULL
BEGIN
    ALTER TABLE dbo.u_HcaPmPedido
        ADD DataDecisao datetime2(0) NULL;
END
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_u_HcaPmPedido_Estado_Data'
      AND object_id = OBJECT_ID(N'dbo.u_HcaPmPedido')
)
BEGIN
    CREATE INDEX IX_u_HcaPmPedido_Estado_Data
        ON dbo.u_HcaPmPedido (EstadoInterno, DataSubmissao DESC)
        INCLUDE (NumeroInterno, ClNo, ClEstab, Bostamp, Etotaldeb);
END
GO

PRINT N'OK: 098 — colunas de decisão staff em u_HcaPmPedido.';
GO
GO


/* ========== 84 / 099_alter_u_HcaPmPedidoLin_preco_submissao.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Pedidos Mobile staff: preço submetido vs operador
-- Script: 099_alter_u_HcaPmPedidoLin_preco_submissao.sql
-- Pré-requisito: 096b_create_u_HcaPmPedidoLin.sql
-- NÃO executar automaticamente pelo deploy — aplicar em UAT/SSMS.
--
-- Semântica:
--   PrecoSubmissao = preço calculado no servidor na submissão (imutável)
--   PrecoUnitario  = preço de trabalho do operador staff (editável se pendente)
--   TotalLinha     = Qtt * PrecoUnitario
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF OBJECT_ID(N'dbo.u_HcaPmPedidoLin', N'U') IS NULL
BEGIN
    RAISERROR(N'u_HcaPmPedidoLin em falta — aplicar 096b primeiro.', 16, 1);
    RETURN;
END
GO

IF COL_LENGTH(N'dbo.u_HcaPmPedidoLin', N'PrecoSubmissao') IS NULL
BEGIN
    ALTER TABLE dbo.u_HcaPmPedidoLin
        ADD PrecoSubmissao numeric(19, 6) NULL;
END
GO

UPDATE dbo.u_HcaPmPedidoLin
SET PrecoSubmissao = PrecoUnitario
WHERE PrecoSubmissao IS NULL;
GO

IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
   AND OBJECT_ID(N'dbo.u_HcaPmPedidoLin', N'U') IS NOT NULL
BEGIN
    GRANT SELECT, INSERT, UPDATE ON dbo.u_HcaPmPedidoLin TO [portal_app];
END
GO

PRINT N'OK: 099 — PrecoSubmissao em u_HcaPmPedidoLin (+ GRANT UPDATE portal_app).';
GO
GO


/* ========== 85 / 100_alter_sp_HCA_criar_pedido_mobile_edebito_opcional.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Mobile
-- Script: 100_alter_sp_HCA_criar_pedido_mobile_edebito_opcional.sql
-- Ambiente: UAT; Produção só com autorização explícita
-- Pré-requisito: 093 (cor) aplicado
-- NÃO executar automaticamente pelo deploy — aplicar em UAT/SSMS.
-- =============================================================================
-- Acrescenta edebito opcional ao TVP HCA_PedidoMobileLinhaType:
--   NULL     → preço legado via CL.preco / ST.epvN (comportamento 093)
--   NOT NULL → preço do operador staff (persistido em u_HcaPmPedidoLin.PrecoUnitario)
-- Recria TYPE (exige DROP da SP primeiro). Consumidores .NET devem enviar a coluna
-- edebito (DBNull no legado; valor no fluxo staff).
-- Idempotência: se a chave já existir, não recria BO nem altera BI.edebito.
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF OBJECT_ID(N'dbo.sp_HCA_criar_pedido_mobile', N'P') IS NOT NULL
    DROP PROCEDURE dbo.sp_HCA_criar_pedido_mobile;
GO

IF TYPE_ID(N'dbo.HCA_PedidoMobileLinhaType') IS NOT NULL
    DROP TYPE dbo.HCA_PedidoMobileLinhaType;
GO

CREATE TYPE dbo.HCA_PedidoMobileLinhaType AS TABLE
(
    linha_ord int            NOT NULL,
    ref       varchar(18)    NOT NULL,
    qtt       numeric(16, 4) NOT NULL,
    cor       varchar(100)   NOT NULL DEFAULT (N''),
    edebito   numeric(19, 6) NULL,
    PRIMARY KEY (linha_ord)
);
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_criar_pedido_mobile
    @no               numeric(10, 0),
    @estab            numeric(3, 0) = 0,
    @Linhas           dbo.HCA_PedidoMobileLinhaType READONLY,
    @IdempotencyKey   varchar(64),
    @usrinis          varchar(3) = N'MOB',
    @armazem          numeric(5, 0) = 1,
    @dataobra         date = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE
        @ndos           numeric(3, 0) = 67,
        @nmdos          varchar(24),
        @EuroEscudo     numeric(18, 6) = 200.482,
        @agora          datetime = GETDATE(),
        @usrdata        datetime,
        @usrhora        varchar(8),
        @usr            varchar(3),
        @boano          numeric(4, 0),
        @obrano         numeric(10, 0),
        @bostamp        char(25),
        @lockRes        int,
        @cl_nome        varchar(55),
        @cl_morada      varchar(55),
        @cl_local       varchar(43),
        @cl_codpost     varchar(45),
        @cl_ncont       varchar(20),
        @cl_zona        varchar(20),
        @cl_vendedor    numeric(4, 0),
        @cl_moeda       varchar(11),
        @cl_preco       numeric(5, 0),
        @cl_inactivo    bit,
        @etotaldeb      numeric(19, 6) = 0,
        @totaldeb       numeric(18, 5) = 0,
        @linhaCount     int,
        @stampAttempts  int;

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usr = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, N''), N'MOB'))), 3);
    SET @boano = YEAR(ISNULL(@dataobra, @usrdata));
    SET @dataobra = ISNULL(@dataobra, CAST(@usrdata AS date));

    IF @IdempotencyKey IS NULL OR LTRIM(RTRIM(@IdempotencyKey)) = N''
    BEGIN
        RAISERROR(N'IdempotencyKey obrigatória.', 16, 1);
        RETURN;
    END;

    SET @IdempotencyKey = LEFT(LTRIM(RTRIM(@IdempotencyKey)), 64);

    IF @no IS NULL OR @no <= 0
    BEGIN
        RAISERROR(N'Cliente (no) inválido.', 16, 1);
        RETURN;
    END;

    IF @estab IS NULL OR @estab < 0
    BEGIN
        RAISERROR(N'estab inválido.', 16, 1);
        RETURN;
    END;

    IF @armazem IS NULL OR @armazem <= 0
    BEGIN
        RAISERROR(N'armazem inválido.', 16, 1);
        RETURN;
    END;

    SELECT @linhaCount = COUNT(*) FROM @Linhas;
    IF @linhaCount IS NULL OR @linhaCount < 1
    BEGIN
        RAISERROR(N'É obrigatória pelo menos uma linha.', 16, 1);
        RETURN;
    END;

    IF EXISTS (SELECT 1 FROM @Linhas WHERE qtt IS NULL OR qtt <= 0)
    BEGIN
        RAISERROR(N'Quantidades devem ser > 0.', 16, 1);
        RETURN;
    END;

    IF EXISTS (
        SELECT 1 FROM @Linhas
        WHERE ref IS NULL OR LTRIM(RTRIM(ref)) = N''
    )
    BEGIN
        RAISERROR(N'Referência de artigo obrigatória em todas as linhas.', 16, 1);
        RETURN;
    END;

    IF EXISTS (
        SELECT linha_ord FROM @Linhas GROUP BY linha_ord HAVING COUNT(*) > 1
    )
    BEGIN
        RAISERROR(N'linha_ord duplicada no pedido.', 16, 1);
        RETURN;
    END;

    IF EXISTS (SELECT 1 FROM @Linhas WHERE edebito IS NOT NULL AND edebito < 0)
    BEGIN
        RAISERROR(N'Preço unitário (edebito) inválido — não pode ser negativo.', 16, 1);
        RETURN;
    END;

    SELECT @nmdos = RTRIM(ts.nmdos)
    FROM dbo.ts ts WITH (NOLOCK)
    WHERE ts.ndos = @ndos;

    IF @nmdos IS NULL OR @nmdos = N''
    BEGIN
        RAISERROR(N'Tipo de dossier ndos=67 (Pedido Mobile) não encontrado em TS.', 16, 1);
        RETURN;
    END;

    SELECT
        @cl_nome     = LEFT(RTRIM(cl.nome), 55),
        @cl_morada   = LEFT(RTRIM(cl.morada), 55),
        @cl_local    = LEFT(RTRIM(cl.[local]), 43),
        @cl_codpost  = LEFT(RTRIM(cl.codpost), 45),
        @cl_ncont    = LEFT(RTRIM(cl.ncont), 20),
        @cl_zona     = LEFT(RTRIM(cl.zona), 20),
        @cl_vendedor = CAST(ISNULL(cl.vendedor, 0) AS numeric(4, 0)),
        @cl_moeda    = LEFT(NULLIF(RTRIM(cl.moeda), N''), 11),
        @cl_preco    = cl.preco,
        @cl_inactivo = CAST(ISNULL(cl.inactivo, 0) AS bit)
    FROM dbo.cl cl WITH (NOLOCK)
    WHERE cl.no = @no
      AND cl.estab = @estab;

    IF @cl_nome IS NULL
    BEGIN
        RAISERROR(N'Cliente inexistente.', 16, 1);
        RETURN;
    END;

    IF ISNULL(@cl_inactivo, 0) = 1
    BEGIN
        RAISERROR(N'Cliente inactivo.', 16, 1);
        RETURN;
    END;

    IF @cl_moeda IS NULL OR @cl_moeda = N''
        SET @cl_moeda = N'EURO';

    IF @cl_preco IS NULL OR @cl_preco < 1 OR @cl_preco > 5
    BEGIN
        RAISERROR(N'CL.preco inválido (esperado 1..5).', 16, 1);
        RETURN;
    END;

    IF OBJECT_ID(N'tempdb..#lin') IS NOT NULL
        DROP TABLE #lin;

    CREATE TABLE #lin
    (
        linha_ord int            NOT NULL PRIMARY KEY,
        ref       varchar(18)    NOT NULL,
        design    varchar(60)    NOT NULL,
        qtt       numeric(16, 4) NOT NULL,
        cor       varchar(100)   NOT NULL,
        unidade   varchar(4)     NOT NULL,
        tabiva    numeric(1, 0)  NOT NULL,
        iva       numeric(5, 2)  NOT NULL,
        edebito   numeric(19, 6) NOT NULL,
        debito    numeric(18, 5) NOT NULL,
        ettdeb    numeric(19, 6) NOT NULL,
        ttdeb     numeric(18, 5) NOT NULL,
        ettdeb_liq numeric(19, 6) NOT NULL,
        bistamp   char(25)       NULL
    );

    INSERT INTO #lin (linha_ord, ref, design, qtt, cor, unidade, tabiva, iva, edebito, debito, ettdeb, ttdeb, ettdeb_liq)
    SELECT
        l.linha_ord,
        LEFT(RTRIM(st.ref), 18),
        LEFT(RTRIM(st.design), 60),
        l.qtt,
        LEFT(LTRIM(RTRIM(ISNULL(l.cor, N''))), 100),
        LEFT(NULLIF(RTRIM(st.unidade), N''), 4),
        ISNULL(st.tabiva, 0),
        ISNULL(ri.taxa, 0),
        CAST(ROUND(
            CASE
                WHEN l.edebito IS NOT NULL THEN l.edebito
                ELSE
                    CASE @cl_preco
                        WHEN 1 THEN st.epv1
                        WHEN 2 THEN st.epv2
                        WHEN 3 THEN st.epv3
                        WHEN 4 THEN st.epv4
                        WHEN 5 THEN st.epv5
                        ELSE st.epv1
                    END
            END
        , 6) AS numeric(19, 6)),
        CAST(0 AS numeric(18, 5)),
        CAST(0 AS numeric(19, 6)),
        CAST(0 AS numeric(18, 5)),
        CAST(0 AS numeric(19, 6))
    FROM @Linhas l
    INNER JOIN dbo.st st WITH (NOLOCK)
        ON RTRIM(st.ref) = RTRIM(l.ref)
    LEFT JOIN dbo.regiva ri WITH (NOLOCK)
        ON ri.tabiva = st.tabiva
       AND RTRIM(ri.descricao) = N'PT';

    IF (SELECT COUNT(*) FROM #lin) <> @linhaCount
    BEGIN
        RAISERROR(N'Uma ou mais referências não existem em ST.', 16, 1);
        RETURN;
    END;

    IF EXISTS (
        SELECT 1
        FROM @Linhas l
        INNER JOIN dbo.st st WITH (NOLOCK) ON RTRIM(st.ref) = RTRIM(l.ref)
        WHERE ISNULL(st.inactivo, 0) = 1
    )
    BEGIN
        RAISERROR(N'Um ou mais artigos estão inactivos.', 16, 1);
        RETURN;
    END;

    IF EXISTS (SELECT 1 FROM #lin WHERE unidade IS NULL OR unidade = N'')
        UPDATE #lin SET unidade = N'UN' WHERE unidade IS NULL OR unidade = N'';

    IF EXISTS (SELECT 1 FROM #lin WHERE edebito IS NULL OR edebito < 0)
    BEGIN
        RAISERROR(N'Preço inválido para um ou mais artigos.', 16, 1);
        RETURN;
    END;

    UPDATE #lin
    SET
        debito = CAST(ROUND(edebito * @EuroEscudo, 5) AS numeric(18, 5)),
        ettdeb = CAST(ROUND(qtt * edebito, 6) AS numeric(19, 6)),
        ttdeb  = CAST(ROUND(qtt * ROUND(edebito * @EuroEscudo, 5), 0) AS numeric(18, 5)),
        ettdeb_liq = CAST(
            ROUND(
                CASE
                    WHEN iva IS NULL OR iva = 0 THEN ROUND(qtt * edebito, 6)
                    ELSE ROUND(qtt * edebito, 6) / (1.0 + (iva / 100.0))
                END
            , 2) AS numeric(19, 6)
        );

    SELECT
        @etotaldeb = CAST(SUM(ettdeb_liq) AS numeric(19, 6))
    FROM #lin;

    SET @etotaldeb = ISNULL(@etotaldeb, 0);
    SET @totaldeb = CAST(ROUND(@etotaldeb * @EuroEscudo, 5) AS numeric(18, 5));

    BEGIN TRY
        BEGIN TRAN;

        SELECT
            @bostamp = bostamp,
            @obrano  = obrano,
            @boano   = boano
        FROM dbo.u_HcaPedidoMobileIdem WITH (UPDLOCK, HOLDLOCK)
        WHERE IdempotencyKey = @IdempotencyKey;

        IF @bostamp IS NOT NULL
        BEGIN
            COMMIT;
            SELECT
                CAST(1 AS bit) AS alreadyExists,
                RTRIM(@bostamp) AS bostamp,
                @obrano AS obrano,
                @boano AS boano,
                @ndos AS ndos,
                @nmdos AS nmdos,
                @etotaldeb AS etotaldeb,
                @totaldeb AS totaldeb,
                @linhaCount AS linhas;
            RETURN;
        END;

        EXEC @lockRes = sp_getapplock
            @Resource = N'HCA_PedidoMobile_obrano',
            @LockMode = N'Exclusive',
            @LockOwner = N'Transaction',
            @LockTimeout = 15000;

        IF @lockRes < 0
        BEGIN
            RAISERROR(N'Não foi possível obter lock de numeração.', 16, 1);
        END;

        SELECT @obrano = ISNULL(MAX(bo.obrano), 0) + 1
        FROM dbo.bo bo WITH (UPDLOCK, HOLDLOCK)
        WHERE bo.ndos = @ndos
          AND bo.boano = @boano;

        SET @stampAttempts = 0;
        WHILE @stampAttempts < 20
        BEGIN
            SET @bostamp = LEFT(CONVERT(varchar(36), NEWID()), 23);
            IF NOT EXISTS (SELECT 1 FROM dbo.bo WITH (NOLOCK) WHERE bostamp = @bostamp)
                BREAK;
            SET @stampAttempts += 1;
            SET @bostamp = NULL;
        END

        IF @bostamp IS NULL
        BEGIN
            RAISERROR(N'Falha a gerar bostamp único.', 16, 1);
        END;

        DECLARE @ord int, @cand char(25), @ok bit;
        DECLARE c_lin CURSOR LOCAL FAST_FORWARD FOR
            SELECT linha_ord FROM #lin ORDER BY linha_ord;
        OPEN c_lin;
        FETCH NEXT FROM c_lin INTO @ord;
        WHILE @@FETCH_STATUS = 0
        BEGIN
            SET @ok = 0;
            SET @stampAttempts = 0;
            WHILE @stampAttempts < 20 AND @ok = 0
            BEGIN
                SET @cand = LEFT(CONVERT(varchar(36), NEWID()), 23);
                SET @stampAttempts += 1;
                IF NOT EXISTS (SELECT 1 FROM dbo.bi WITH (NOLOCK) WHERE bistamp = @cand)
                   AND NOT EXISTS (SELECT 1 FROM #lin WHERE bistamp = @cand)
                BEGIN
                    UPDATE #lin SET bistamp = @cand WHERE linha_ord = @ord;
                    SET @ok = 1;
                END
            END
            IF @ok = 0
            BEGIN
                CLOSE c_lin; DEALLOCATE c_lin;
                RAISERROR(N'Falha a gerar bistamp único para a linha %d.', 16, 1, @ord);
            END
            FETCH NEXT FROM c_lin INTO @ord;
        END
        CLOSE c_lin;
        DEALLOCATE c_lin;

        INSERT INTO dbo.bo
        (
            bostamp, nmdos, obrano, dataobra, no, boano, fechada, ndos,
            moeda, estab, memissao, nome, morada, [local], codpost, ncont,
            zona, vendedor, origem,
            etotaldeb, totaldeb, etotal, total,
            ousrinis, ousrdata, ousrhora, usrinis, usrdata, usrhora
        )
        VALUES
        (
            @bostamp, @nmdos, @obrano, @dataobra, @no, @boano, 0, @ndos,
            @cl_moeda, @estab, @cl_moeda, @cl_nome, @cl_morada, @cl_local, @cl_codpost, @cl_ncont,
            @cl_zona, @cl_vendedor, N'BO',
            @etotaldeb, @totaldeb, @etotaldeb, @totaldeb,
            @usr, @usrdata, @usrhora, @usr, @usrdata, @usrhora
        );

        INSERT INTO dbo.bo2 (bo2stamp) VALUES (@bostamp);
        INSERT INTO dbo.bo3 (bo3stamp) VALUES (@bostamp);

        INSERT INTO dbo.bi
        (
            bistamp, bostamp, ndos, obrano, no, estab,
            ref, design, qtt, qtt2, unidade, armazem,
            edebito, debito, ettdeb, ttdeb,
            iva, tabiva, ivaincl, stipo, lordem, fechada, rdata,
            obistamp, oobistamp,
            u_cor,
            ousrinis, ousrdata, ousrhora, usrinis, usrdata, usrhora
        )
        SELECT
            l.bistamp, @bostamp, @ndos, @obrano, @no, @estab,
            l.ref, l.design, l.qtt, 0, l.unidade, @armazem,
            l.edebito, l.debito, l.ettdeb, l.ttdeb,
            l.iva, l.tabiva, 1, 4, (l.linha_ord * 10000), 0, @dataobra,
            N'', N'',
            l.cor,
            @usr, @usrdata, @usrhora, @usr, @usrdata, @usrhora
        FROM #lin l
        ORDER BY l.linha_ord;

        INSERT INTO dbo.bi2 (bi2stamp)
        SELECT l.bistamp FROM #lin l;

        INSERT INTO dbo.u_HcaPedidoMobileIdem
        (
            IdempotencyKey, bostamp, obrano, boano, no, estab
        )
        VALUES
        (
            @IdempotencyKey, @bostamp, @obrano, @boano, @no, @estab
        );

        COMMIT;

        SELECT
            CAST(0 AS bit) AS alreadyExists,
            RTRIM(@bostamp) AS bostamp,
            @obrano AS obrano,
            @boano AS boano,
            @ndos AS ndos,
            @nmdos AS nmdos,
            @etotaldeb AS etotaldeb,
            @totaldeb AS totaldeb,
            @linhaCount AS linhas;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK;
        THROW;
    END CATCH
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
    PRINT N'AVISO: portal_app inexistente — saltar GRANTs 093.';
ELSE
BEGIN
    GRANT EXECUTE ON TYPE::dbo.HCA_PedidoMobileLinhaType TO [portal_app];
    GRANT EXECUTE ON dbo.sp_HCA_criar_pedido_mobile TO [portal_app];
END
GO

PRINT N'OK: SP mobile com edebito opcional (NULL=ST.epv; NOT NULL=operador → BI.edebito).';
GO
GO


/* ========== 86 / 101_doc_estado_em_aprovacao_pedidos_mobile.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Pedidos Mobile staff: estado intermédio em_aprovacao
-- Script: 101_doc_estado_em_aprovacao_pedidos_mobile.sql
-- NÃO altera schema. Documentação + verificação de leitura para UAT.
-- NÃO executar como pré-requisito de deploy — o código usa varchar(32) existente
-- (096_create_u_HcaPmPedido.EstadoInterno). Sem CHECK constraint a alterar.
--
-- Semântica:
--   recebido / em_analise → editável (preços) e rejeitável
--   em_aprovacao         → claim atómico antes de sp_HCA_criar_pedido_mobile;
--                          não rejeitável; preços bloqueados; aprovação idempotente
--   integrado            → dossier PHC ligado (Bostamp)
--   rejeitado            → terminal; sem dossier
-- =============================================================================

SET NOCOUNT ON;
GO

IF OBJECT_ID(N'dbo.u_HcaPmPedido', N'U') IS NULL
BEGIN
    RAISERROR(N'u_HcaPmPedido em falta — aplicar 096 primeiro.', 16, 1);
    RETURN;
END
GO

-- Verificação: coluna suporta o novo valor (comprimento).
IF COL_LENGTH(N'dbo.u_HcaPmPedido', N'EstadoInterno') IS NULL
BEGIN
    RAISERROR(N'Coluna EstadoInterno em falta.', 16, 1);
    RETURN;
END
GO

PRINT N'OK: 101 — documentação. Estado em_aprovacao é valor de aplicação (sem ALTER).';
PRINT N'Valores: recebido | em_analise | em_aprovacao | integrado | rejeitado | cancelado';
GO
GO


/* ========== 87 / 102_diagnose_pedidos_mobile_uat_readonly.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Diagnóstico READ-ONLY Pedidos Mobile (UAT)
-- Script: 102_diagnose_pedidos_mobile_uat_readonly.sql
--
-- READ-ONLY permitido: SELECT; metadados (sys.*, OBJECT_ID, COL_LENGTH, TYPE_ID);
-- DECLARE/SET de variáveis; PRINT; SET NOCOUNT ON.
-- PROIBIDO: INSERT/UPDATE/DELETE/MERGE; CREATE/ALTER/DROP/TRUNCATE;
-- EXEC/EXECUTE/sp_executesql; SQL dinâmico; alteração de permissões/config.
--
-- ---------------------------------------------------------------------------
-- CONTRATO DE COMPILAÇÃO vs. AUSÊNCIA DE OBJECTOS (sem SQL dinâmico)
-- ---------------------------------------------------------------------------
-- Em SQL Server, IF OBJECT_ID(...) / IF COL_LENGTH(...) NÃO impedem a validação
-- em tempo de compilação de nomes de colunas referenciados em SELECT estáticos
-- no mesmo batch. Uma coluna inexistente pode falhar a compilação mesmo dentro
-- de um ramo IF que em runtime seria falso.
--
-- Este script NÃO usa SQL dinâmico. Por isso:
--   1) Secção A usa só metadados (compatível com esquemas incompletos).
--   2) Colunas opcionais 098/099 (MotivoRejeicao, DecididoPor, DataDecisao,
--      PrecoSubmissao) NUNCA aparecem em SELECT executável — só em A via COL_LENGTH.
--   3) Secções B–F pressupõem o baseline aplicado:
--        091  → u_HcaPedidoMobileIdem (IdempotencyKey varchar(64), bostamp char(25),
--               obrano, boano, no, estab, CreatedAt) + SP/TVP
--        096  → u_HcaPmPedido (PedidoId, NumeroInterno, ClNo, ClEstab, EstadoInterno,
--               DataSubmissao, DataAlteracao, Etotaldeb, Bostamp varchar(25),
--               Obrano, Boano, Ndos, …)
--        096b → u_HcaPmPedidoLin (PedidoId, LinhaOrd, Ref, Qtt, PrecoUnitario, TotalLinha, …)
--        PHC  → dbo.bo / dbo.bi com colunas usadas pela SP 091/100
--               (bostamp, obrano, boano, ndos, no, estab, etotaldeb, dataobra, nmdos,
--                ref, qtt, edebito, ettdeb, iva, tabiva, ivaincl, lordem, bistamp)
--   4) Se o baseline divergir, o batch afetado pode falhar na compilação/execução;
--      A identifica a divergência; esses diagnósticos B–F não são portáveis sem
--      alinhar o esquema ou reescrever com dinâmico (proibido aqui).
--
-- Prefixo staff: 'HCA-PM-APROV-' (13 chars) → sufixo na posição 14.
-- Conclusões: só o que a consulta prova; ndos=67 ≠ inventário “só mobile”.
--
-- Parâmetros manuais de Bostamp: variáveis de ENTRADA varchar(100) para preservar
-- o valor digitado antes da validação; só após validação se copia para varchar(25).
-- Se o cliente colar o parâmetro diretamente numa variável varchar(25), o motor
-- pode truncar antes deste script ver o original — use as variáveis *_Input.
-- =============================================================================

SET NOCOUNT ON;
GO

/*==============================================================================
  A) ESQUEMA E PERMISSÕES (INDICATIVAS)
==============================================================================*/
PRINT N'=== A0. Contrato (ler antes de interpretar B–F) ===';
PRINT N'IF/COL_LENGTH não protegem compilação de colunas estáticas ausentes.';
PRINT N'Sem SQL dinâmico: B–F exigem baseline 091/096/096b + bo/bi da SP.';
PRINT N'098/099: só metadados A2b; nunca SELECT executável neste script.';
PRINT N'Bostamp manual: editar *_Input (varchar(100)), não a variável de pesquisa 25.';

PRINT N'=== A1. Existência de objectos ===';
SELECT v.objeto,
       CASE WHEN v.existe = 1 THEN N'SIM' ELSE N'NÃO' END AS existe
FROM (
    SELECT N'dbo.u_HcaPmPedido' AS objeto,
           CASE WHEN OBJECT_ID(N'dbo.u_HcaPmPedido', N'U') IS NOT NULL THEN 1 ELSE 0 END AS existe
    UNION ALL SELECT N'dbo.u_HcaPmPedidoLin',
           CASE WHEN OBJECT_ID(N'dbo.u_HcaPmPedidoLin', N'U') IS NOT NULL THEN 1 ELSE 0 END
    UNION ALL SELECT N'dbo.u_HcaPedidoMobileIdem',
           CASE WHEN OBJECT_ID(N'dbo.u_HcaPedidoMobileIdem', N'U') IS NOT NULL THEN 1 ELSE 0 END
    UNION ALL SELECT N'dbo.HCA_PedidoMobileLinhaType (TVP)',
           CASE WHEN TYPE_ID(N'dbo.HCA_PedidoMobileLinhaType') IS NOT NULL THEN 1 ELSE 0 END
    UNION ALL SELECT N'dbo.sp_HCA_criar_pedido_mobile',
           CASE WHEN OBJECT_ID(N'dbo.sp_HCA_criar_pedido_mobile', N'P') IS NOT NULL THEN 1 ELSE 0 END
    UNION ALL SELECT N'dbo.bo',
           CASE WHEN OBJECT_ID(N'dbo.bo', N'U') IS NOT NULL THEN 1 ELSE 0 END
    UNION ALL SELECT N'dbo.bi',
           CASE WHEN OBJECT_ID(N'dbo.bi', N'U') IS NOT NULL THEN 1 ELSE 0 END
) v;

PRINT N'=== A2. Colunas u_HcaPmPedido ===';
IF OBJECT_ID(N'dbo.u_HcaPmPedido', N'U') IS NOT NULL
    SELECT c.column_id, c.name AS coluna, ty.name AS tipo,
           c.max_length, c.precision, c.scale, c.is_nullable
    FROM sys.columns c
    JOIN sys.types ty ON c.user_type_id = ty.user_type_id
    WHERE c.object_id = OBJECT_ID(N'dbo.u_HcaPmPedido')
    ORDER BY c.column_id;
ELSE
    PRINT N'u_HcaPmPedido inexistente — batches B/C/E que o referenciam podem falhar.';

PRINT N'=== A2b. COL_LENGTH (NULL = em falta; 098/099 só aqui) ===';
SELECT
    COL_LENGTH(N'dbo.u_HcaPmPedido', N'PedidoId') AS PedidoId,
    COL_LENGTH(N'dbo.u_HcaPmPedido', N'NumeroInterno') AS NumeroInterno,
    COL_LENGTH(N'dbo.u_HcaPmPedido', N'EstadoInterno') AS EstadoInterno,
    COL_LENGTH(N'dbo.u_HcaPmPedido', N'Bostamp') AS Bostamp,
    COL_LENGTH(N'dbo.u_HcaPmPedido', N'Obrano') AS Obrano,
    COL_LENGTH(N'dbo.u_HcaPmPedido', N'Boano') AS Boano,
    COL_LENGTH(N'dbo.u_HcaPmPedido', N'Ndos') AS Ndos,
    COL_LENGTH(N'dbo.u_HcaPmPedido', N'Etotaldeb') AS Etotaldeb,
    COL_LENGTH(N'dbo.u_HcaPmPedido', N'DataSubmissao') AS DataSubmissao,
    COL_LENGTH(N'dbo.u_HcaPmPedido', N'DataAlteracao') AS DataAlteracao,
    COL_LENGTH(N'dbo.u_HcaPmPedido', N'ClNo') AS ClNo,
    COL_LENGTH(N'dbo.u_HcaPmPedido', N'ClEstab') AS ClEstab,
    COL_LENGTH(N'dbo.u_HcaPmPedido', N'MotivoRejeicao') AS MotivoRejeicao_req098,
    COL_LENGTH(N'dbo.u_HcaPmPedido', N'DecididoPor') AS DecididoPor_req098,
    COL_LENGTH(N'dbo.u_HcaPmPedido', N'DataDecisao') AS DataDecisao_req098,
    COL_LENGTH(N'dbo.u_HcaPmPedidoLin', N'LinhaOrd') AS Lin_LinhaOrd,
    COL_LENGTH(N'dbo.u_HcaPmPedidoLin', N'Ref') AS Lin_Ref,
    COL_LENGTH(N'dbo.u_HcaPmPedidoLin', N'Qtt') AS Lin_Qtt,
    COL_LENGTH(N'dbo.u_HcaPmPedidoLin', N'PrecoUnitario') AS PrecoUnitario,
    COL_LENGTH(N'dbo.u_HcaPmPedidoLin', N'TotalLinha') AS TotalLinha,
    COL_LENGTH(N'dbo.u_HcaPmPedidoLin', N'PrecoSubmissao') AS PrecoSubmissao_req099,
    COL_LENGTH(N'dbo.u_HcaPedidoMobileIdem', N'IdempotencyKey') AS Idem_Key,
    COL_LENGTH(N'dbo.u_HcaPedidoMobileIdem', N'bostamp') AS Idem_bostamp,
    COL_LENGTH(N'dbo.u_HcaPedidoMobileIdem', N'obrano') AS Idem_obrano,
    COL_LENGTH(N'dbo.u_HcaPedidoMobileIdem', N'boano') AS Idem_boano,
    COL_LENGTH(N'dbo.u_HcaPedidoMobileIdem', N'no') AS Idem_no,
    COL_LENGTH(N'dbo.u_HcaPedidoMobileIdem', N'estab') AS Idem_estab,
    COL_LENGTH(N'dbo.u_HcaPedidoMobileIdem', N'CreatedAt') AS Idem_CreatedAt,
    COL_LENGTH(N'dbo.bo', N'bostamp') AS bo_bostamp,
    COL_LENGTH(N'dbo.bo', N'obrano') AS bo_obrano,
    COL_LENGTH(N'dbo.bo', N'boano') AS bo_boano,
    COL_LENGTH(N'dbo.bo', N'ndos') AS bo_ndos,
    COL_LENGTH(N'dbo.bo', N'etotaldeb') AS bo_etotaldeb,
    COL_LENGTH(N'dbo.bo', N'dataobra') AS bo_dataobra,
    COL_LENGTH(N'dbo.bo', N'nmdos') AS bo_nmdos,
    COL_LENGTH(N'dbo.bo', N'no') AS bo_no,
    COL_LENGTH(N'dbo.bo', N'estab') AS bo_estab,
    COL_LENGTH(N'dbo.bi', N'bostamp') AS bi_bostamp,
    COL_LENGTH(N'dbo.bi', N'bistamp') AS bi_bistamp,
    COL_LENGTH(N'dbo.bi', N'ref') AS bi_ref,
    COL_LENGTH(N'dbo.bi', N'qtt') AS bi_qtt,
    COL_LENGTH(N'dbo.bi', N'edebito') AS bi_edebito,
    COL_LENGTH(N'dbo.bi', N'ettdeb') AS bi_ettdeb,
    COL_LENGTH(N'dbo.bi', N'iva') AS bi_iva,
    COL_LENGTH(N'dbo.bi', N'tabiva') AS bi_tabiva,
    COL_LENGTH(N'dbo.bi', N'ivaincl') AS bi_ivaincl,
    COL_LENGTH(N'dbo.bi', N'lordem') AS bi_lordem;

PRINT N'=== A3. Colunas u_HcaPmPedidoLin ===';
IF OBJECT_ID(N'dbo.u_HcaPmPedidoLin', N'U') IS NOT NULL
    SELECT c.column_id, c.name AS coluna, ty.name AS tipo,
           c.max_length, c.precision, c.scale, c.is_nullable
    FROM sys.columns c
    JOIN sys.types ty ON c.user_type_id = ty.user_type_id
    WHERE c.object_id = OBJECT_ID(N'dbo.u_HcaPmPedidoLin')
    ORDER BY c.column_id;
ELSE
    PRINT N'u_HcaPmPedidoLin inexistente.';

PRINT N'=== A4. u_HcaPedidoMobileIdem + tipo IdempotencyKey (091: varchar(64)) ===';
IF OBJECT_ID(N'dbo.u_HcaPedidoMobileIdem', N'U') IS NULL
    PRINT N'u_HcaPedidoMobileIdem inexistente.';
ELSE
BEGIN
    SELECT c.column_id, c.name AS coluna, ty.name AS tipo,
           c.max_length, c.precision, c.scale, c.is_nullable
    FROM sys.columns c
    JOIN sys.types ty ON c.user_type_id = ty.user_type_id
    WHERE c.object_id = OBJECT_ID(N'dbo.u_HcaPedidoMobileIdem')
    ORDER BY c.column_id;

    SELECT
        c.name AS coluna,
        ty.name AS tipo,
        c.max_length,
        CASE
            WHEN ty.name = N'varchar' AND c.max_length = 64 THEN N'OK_VARCHAR_64'
            ELSE N'DIVERGENCIA_TIPO_OU_COMPRIMENTO'
        END AS check_vs_091,
        CASE
            WHEN ty.name = N'varchar' AND c.max_length = 64
                THEN N'C3: DATALENGTH/LEN aplicável a trailing spaces em varchar (bytes=chars em code page single-byte para ASCII)'
            WHEN ty.name = N'nvarchar'
                THEN N'C3 saltado: DATALENGTH em nvarchar é em bytes (≠ LEN); validação deste script não se aplica'
            ELSE N'C3 saltado: tipo/comprimento ≠ varchar(64) confirmado em 091'
        END AS nota_c3
    FROM sys.columns c
    JOIN sys.types ty ON c.user_type_id = ty.user_type_id
    WHERE c.object_id = OBJECT_ID(N'dbo.u_HcaPedidoMobileIdem')
      AND c.name = N'IdempotencyKey';
END

PRINT N'=== A5. TVP HCA_PedidoMobileLinhaType ===';
IF TYPE_ID(N'dbo.HCA_PedidoMobileLinhaType') IS NOT NULL
    SELECT c.column_id, c.name AS coluna, ty.name AS tipo,
           c.max_length, c.precision, c.scale, c.is_nullable
    FROM sys.table_types tt
    JOIN sys.columns c ON c.object_id = tt.type_table_object_id
    JOIN sys.types ty ON c.user_type_id = ty.user_type_id
    WHERE tt.schema_id = SCHEMA_ID(N'dbo')
      AND tt.name = N'HCA_PedidoMobileLinhaType'
    ORDER BY c.column_id;
ELSE
    PRINT N'TVP inexistente.';

PRINT N'=== A6. Índices/PK u_HcaPedidoMobileIdem ===';
IF OBJECT_ID(N'dbo.u_HcaPedidoMobileIdem', N'U') IS NOT NULL
    SELECT i.name AS indice, i.is_primary_key, i.is_unique, i.type_desc,
           c.name AS coluna, ic.key_ordinal
    FROM sys.indexes i
    JOIN sys.index_columns ic
      ON ic.object_id = i.object_id AND ic.index_id = i.index_id
    JOIN sys.columns c
      ON c.object_id = ic.object_id AND c.column_id = ic.column_id
    WHERE i.object_id = OBJECT_ID(N'dbo.u_HcaPedidoMobileIdem')
    ORDER BY i.index_id, ic.key_ordinal;
ELSE
    PRINT N'Tabela idem inexistente.';

PRINT N'=== A6b. Índices em bo.bostamp (evidência; não assume unicidade) ===';
IF OBJECT_ID(N'dbo.bo', N'U') IS NOT NULL
   AND COL_LENGTH(N'dbo.bo', N'bostamp') IS NOT NULL
    SELECT i.name AS indice, i.is_primary_key, i.is_unique, i.type_desc,
           c.name AS coluna, ic.key_ordinal
    FROM sys.indexes i
    JOIN sys.index_columns ic
      ON ic.object_id = i.object_id AND ic.index_id = i.index_id
    JOIN sys.columns c
      ON c.object_id = ic.object_id AND c.column_id = ic.column_id
    WHERE i.object_id = OBJECT_ID(N'dbo.bo')
      AND c.name = N'bostamp'
    ORDER BY i.index_id, ic.key_ordinal;
ELSE
    PRINT N'bo.bostamp indisponível para listar índices.';

PRINT N'=== A7. Parâmetros sp_HCA_criar_pedido_mobile (metadados; SP NÃO executada) ===';
IF OBJECT_ID(N'dbo.sp_HCA_criar_pedido_mobile', N'P') IS NOT NULL
    SELECT p.parameter_id, p.name, ty.name AS tipo,
           p.max_length, p.precision, p.scale
    FROM sys.parameters p
    JOIN sys.types ty ON p.user_type_id = ty.user_type_id
    WHERE p.object_id = OBJECT_ID(N'dbo.sp_HCA_criar_pedido_mobile')
    ORDER BY p.parameter_id;
ELSE
    PRINT N'SP inexistente.';

PRINT N'=== A8. Grants EXPLÍCITOS portal_app (INDICATIVO — NÃO prova permissões efetivas) ===';
PRINT N'Roles/ownership chaining/impersonation/DENY/runtime não são avaliados.';
IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
BEGIN
    SELECT dp.name AS grantee, o.type_desc,
           OBJECT_SCHEMA_NAME(o.object_id) + N'.' + o.name AS objeto,
           perm.permission_name, perm.state_desc
    FROM sys.database_permissions perm
    JOIN sys.database_principals dp ON perm.grantee_principal_id = dp.principal_id
    JOIN sys.objects o ON perm.major_id = o.object_id AND perm.class = 1
    WHERE dp.name = N'portal_app'
      AND o.name IN (
          N'u_HcaPmPedido', N'u_HcaPmPedidoLin',
          N'u_HcaPedidoMobileIdem', N'sp_HCA_criar_pedido_mobile')
    ORDER BY o.name, perm.permission_name;

    SELECT dp.name AS grantee,
           SCHEMA_NAME(tt.schema_id) + N'.' + tt.name AS tipo_tvp,
           perm.permission_name, perm.state_desc
    FROM sys.database_permissions perm
    JOIN sys.database_principals dp ON perm.grantee_principal_id = dp.principal_id
    JOIN sys.types tt ON perm.major_id = tt.user_type_id AND perm.class = 6
    WHERE dp.name = N'portal_app'
      AND tt.name = N'HCA_PedidoMobileLinhaType';

    PRINT N'=== A8b. Membership de roles (contexto; não prova effective permissions) ===';
    SELECT r.name AS role_name, m.name AS member_name
    FROM sys.database_role_members drm
    JOIN sys.database_principals r ON drm.role_principal_id = r.principal_id
    JOIN sys.database_principals m ON drm.member_principal_id = m.principal_id
    WHERE m.name = N'portal_app';
END
ELSE
    PRINT N'Principal portal_app inexistente.';
GO

/*==============================================================================
  B) PEDIDOS INTERNOS — baseline 096 (sem colunas 098 em SELECT)
  Se u_HcaPmPedido ou colunas baseline faltarem: este batch pode falhar.
==============================================================================*/
PRINT N'=== B1. Contagem por EstadoInterno ===';
IF OBJECT_ID(N'dbo.u_HcaPmPedido', N'U') IS NULL
    PRINT N'u_HcaPmPedido inexistente — saltar B (runtime). Se o batch falhou antes, ver A.';
ELSE
BEGIN
    SELECT EstadoInterno, COUNT(*) AS qtd
    FROM dbo.u_HcaPmPedido WITH (READCOMMITTED)
    WHERE NumeroInterno IS NOT NULL
    GROUP BY EstadoInterno
    ORDER BY EstadoInterno;

    PRINT N'=== B2. Amostra recente (TOP 50; não inventário) ===';
    SELECT TOP (50)
        PedidoId, NumeroInterno, EstadoInterno, ClNo, ClEstab,
        NULLIF(LTRIM(RTRIM(Bostamp)), N'') AS Bostamp,
        Obrano, Boano, Ndos, Etotaldeb,
        DataSubmissao, DataAlteracao
    FROM dbo.u_HcaPmPedido WITH (READCOMMITTED)
    WHERE NumeroInterno IS NOT NULL
    ORDER BY DataAlteracao DESC;

    /* 098: MotivoRejeicao/DecididoPor/DataDecisao — NÃO referenciados (compilação). */

    PRINT N'=== B3. em_aprovacao sem Bostamp (diagnóstico; sem UPDATE) ===';
    SELECT PedidoId, NumeroInterno, EstadoInterno,
           NULLIF(LTRIM(RTRIM(Bostamp)), N'') AS Bostamp, DataAlteracao
    FROM dbo.u_HcaPmPedido WITH (READCOMMITTED)
    WHERE NumeroInterno IS NOT NULL
      AND EstadoInterno = N'em_aprovacao'
      AND NULLIF(LTRIM(RTRIM(Bostamp)), N'') IS NULL
    ORDER BY DataAlteracao DESC;

    PRINT N'=== B4. em_aprovacao COM Bostamp (possível inconsistência de estado) ===';
    SELECT PedidoId, NumeroInterno, EstadoInterno,
           NULLIF(LTRIM(RTRIM(Bostamp)), N'') AS Bostamp,
           Obrano, Boano, Ndos, DataAlteracao
    FROM dbo.u_HcaPmPedido WITH (READCOMMITTED)
    WHERE NumeroInterno IS NOT NULL
      AND EstadoInterno = N'em_aprovacao'
      AND NULLIF(LTRIM(RTRIM(Bostamp)), N'') IS NOT NULL;

    PRINT N'=== B5. integrado sem Bostamp ou Ndos IS NULL ou Ndos<>67 ===';
    SELECT PedidoId, NumeroInterno, EstadoInterno,
           NULLIF(LTRIM(RTRIM(Bostamp)), N'') AS Bostamp,
           Obrano, Boano, Ndos
    FROM dbo.u_HcaPmPedido WITH (READCOMMITTED)
    WHERE NumeroInterno IS NOT NULL
      AND EstadoInterno = N'integrado'
      AND (
            NULLIF(LTRIM(RTRIM(Bostamp)), N'') IS NULL
         OR Ndos IS NULL
         OR Ndos <> 67
      );

    PRINT N'=== B6. rejeitado com Bostamp (só observação) ===';
    SELECT PedidoId, NumeroInterno, EstadoInterno,
           NULLIF(LTRIM(RTRIM(Bostamp)), N'') AS Bostamp
    FROM dbo.u_HcaPmPedido WITH (READCOMMITTED)
    WHERE NumeroInterno IS NOT NULL
      AND EstadoInterno = N'rejeitado'
      AND NULLIF(LTRIM(RTRIM(Bostamp)), N'') IS NOT NULL;
END
GO

/*==============================================================================
  C) IDEMPOTÊNCIA / ASSOCIAÇÃO / DOSSIER — EDITAR PARÂMETROS
==============================================================================*/
DECLARE @PedidoId bigint = 4;                    -- <<< EDITAR
DECLARE @BostampManualInput varchar(100) = NULL; -- <<< EDITAR opcional (entrada; até 100)
DECLARE @BostampManual varchar(25) = NULL;       -- pesquisa; só preenchida após validação

DECLARE @PrefixoAprovacao varchar(13) = 'HCA-PM-APROV-';
DECLARE @PrefixoLen int = 13;
DECLARE @IdemKey varchar(64) = NULL;
DECLARE @BostampResolvido varchar(25) = NULL;
DECLARE @BostampOrigem varchar(40) = N'NAO_RESOLVIDO';
DECLARE @IdemKeyTipoOk bit = 0;
DECLARE @ManualOk bit = 0;
DECLARE @CntFonte int = 0;
DECLARE @CntBo int = 0;
DECLARE @CntPedido int = 0;

IF @PedidoId IS NOT NULL
    SET @IdemKey = @PrefixoAprovacao + CONVERT(varchar(20), @PedidoId);

IF OBJECT_ID(N'dbo.u_HcaPedidoMobileIdem', N'U') IS NOT NULL
   AND EXISTS (
        SELECT 1
        FROM sys.columns c
        JOIN sys.types ty ON c.user_type_id = ty.user_type_id
        WHERE c.object_id = OBJECT_ID(N'dbo.u_HcaPedidoMobileIdem')
          AND c.name = N'IdempotencyKey'
          AND ty.name = N'varchar'
          AND c.max_length = 64
   )
    SET @IdemKeyTipoOk = 1;

PRINT N'=== C0. Parâmetros ===';
SELECT @PedidoId AS PedidoId,
       @IdemKey AS IdemKey,
       @PrefixoAprovacao AS Prefixo,
       @PrefixoLen AS PrefixoLen,
       14 AS SufixoPosicao_1based,
       @BostampManualInput AS BostampManualInput,
       CASE WHEN @BostampManualInput IS NULL THEN NULL ELSE LEN(@BostampManualInput) END AS BostampManualInput_LEN,
       CASE WHEN @BostampManualInput IS NULL THEN NULL ELSE DATALENGTH(@BostampManualInput) END AS BostampManualInput_DATALENGTH,
       @IdemKeyTipoOk AS IdempotencyKey_varchar64_ok;

IF OBJECT_ID(N'dbo.u_HcaPedidoMobileIdem', N'U') IS NOT NULL AND @IdemKeyTipoOk = 0
    PRINT N'AVISO: IdempotencyKey ≠ varchar(64) — C3/C3b saltados (ver A4).';

PRINT N'=== C1. Registo idem pela chave esperada ===';
IF @IdemKey IS NULL
    PRINT N'Saltar C1 — defina @PedidoId.';
ELSE IF OBJECT_ID(N'dbo.u_HcaPedidoMobileIdem', N'U') IS NULL
    PRINT N'u_HcaPedidoMobileIdem inexistente.';
ELSE
BEGIN
    SELECT @CntFonte = COUNT(*)
    FROM dbo.u_HcaPedidoMobileIdem WITH (READCOMMITTED)
    WHERE IdempotencyKey = @IdemKey;

    SELECT @CntFonte AS qtd_linhas_idem_para_chave,
           CASE WHEN @CntFonte > 1 THEN N'AMBIGUO_PK_PARTIDA_OU_DADOS' ELSE N'OK_OU_ZERO' END AS nota_contagem;

    SELECT IdempotencyKey,
           NULLIF(LTRIM(RTRIM(bostamp)), N'') AS bostamp,
           obrano, boano, no AS cl_no, estab AS cl_estab, CreatedAt
    FROM dbo.u_HcaPedidoMobileIdem WITH (READCOMMITTED)
    WHERE IdempotencyKey = @IdemKey;
END

PRINT N'=== C2. Associação pedido / idem / bo (sem JOIN que multiplique linhas) ===';
PRINT N'SEM_REGISTO_IDEM ≠ prova de ausência de dossier PHC.';
PRINT N'OK_ASSOCIACAO exige: 1 pedido, 1 idem, 1 bo via pedido, 1 bo via idem,';
PRINT N'1 pedido com esse Bostamp, e Bostamp/Obrano/Boano/Ndos preenchidos e coerentes.';
PRINT N'Com qtd>1, campos agregados ficam NULL — MAX() não prova coerência.';
PRINT N'DIVERGENCIA_* = ambos preenchidos e diferentes; INCOMPLETO_*_CAMPO_AUSENTE = um lado vazio;';
PRINT N'INCOMPLETO_*_AMBOS_AUSENTES = ambos vazios na comparação.';
PRINT N'Bostamp: NULLIF(LTRIM(RTRIM(...)), N'''') nas três origens (NULL/vazio/só espaços = ausência).';
PRINT N'Nota: u_HcaPedidoMobileIdem não tem Ndos — Ndos do lado idem só via bo.';

IF @PedidoId IS NULL
    PRINT N'Saltar C2 — defina @PedidoId.';
ELSE IF OBJECT_ID(N'dbo.u_HcaPmPedido', N'U') IS NULL
    OR OBJECT_ID(N'dbo.u_HcaPedidoMobileIdem', N'U') IS NULL
    OR OBJECT_ID(N'dbo.bo', N'U') IS NULL
    PRINT N'AVISO C2: objecto baseline em falta — saltar (runtime).';
ELSE
BEGIN
    SELECT @CntPedido = COUNT(*)
    FROM dbo.u_HcaPmPedido WITH (READCOMMITTED)
    WHERE PedidoId = @PedidoId;

    IF @CntPedido = 0
        PRINT N'C2: PedidoId sem registo em u_HcaPmPedido.';
    ELSE IF @CntPedido > 1
        PRINT N'AVISO C2: múltiplos registos para PedidoId — associação ambígua; sem OK_ASSOCIACAO.';
    ELSE
    BEGIN
        ;WITH p AS (
            SELECT
                PedidoId,
                NumeroInterno,
                EstadoInterno,
                NULLIF(LTRIM(RTRIM(Bostamp)), N'') AS Pedido_Bostamp,
                Obrano AS Pedido_Obrano,
                Boano AS Pedido_Boano,
                Ndos AS Pedido_Ndos
            FROM dbo.u_HcaPmPedido WITH (READCOMMITTED)
            WHERE PedidoId = @PedidoId
        ),
        idem_agg AS (
            SELECT
                COUNT(*) AS qtd_idem,
                CASE WHEN COUNT(*) = 1 THEN MAX(IdempotencyKey) END AS IdempotencyKey,
                CASE WHEN COUNT(*) = 1 THEN MAX(NULLIF(LTRIM(RTRIM(bostamp)), N'')) END AS Idem_bostamp,
                CASE WHEN COUNT(*) = 1 THEN MAX(obrano) END AS Idem_obrano,
                CASE WHEN COUNT(*) = 1 THEN MAX(boano) END AS Idem_boano
            FROM dbo.u_HcaPedidoMobileIdem WITH (READCOMMITTED)
            WHERE IdempotencyKey = @IdemKey
        ),
        bo_p_agg AS (
            SELECT
                COUNT(*) AS qtd_bo_pedido,
                CASE WHEN COUNT(*) = 1 THEN MAX(NULLIF(LTRIM(RTRIM(b.bostamp)), N'')) END AS Bo_via_pedido_bostamp,
                CASE WHEN COUNT(*) = 1 THEN MAX(b.obrano) END AS Bo_via_pedido_obrano,
                CASE WHEN COUNT(*) = 1 THEN MAX(b.boano) END AS Bo_via_pedido_boano,
                CASE WHEN COUNT(*) = 1 THEN MAX(b.ndos) END AS Bo_via_pedido_ndos
            FROM dbo.bo b WITH (READCOMMITTED)
            INNER JOIN p
                ON p.Pedido_Bostamp IS NOT NULL
               AND NULLIF(LTRIM(RTRIM(b.bostamp)), N'') = p.Pedido_Bostamp
        ),
        bo_i_agg AS (
            SELECT
                COUNT(*) AS qtd_bo_idem,
                CASE WHEN COUNT(*) = 1 THEN MAX(NULLIF(LTRIM(RTRIM(b.bostamp)), N'')) END AS Bo_via_idem_bostamp,
                CASE WHEN COUNT(*) = 1 THEN MAX(b.obrano) END AS Bo_via_idem_obrano,
                CASE WHEN COUNT(*) = 1 THEN MAX(b.boano) END AS Bo_via_idem_boano,
                CASE WHEN COUNT(*) = 1 THEN MAX(b.ndos) END AS Bo_via_idem_ndos
            FROM dbo.bo b WITH (READCOMMITTED)
            INNER JOIN idem_agg i
                ON i.qtd_idem = 1
               AND i.Idem_bostamp IS NOT NULL
               AND NULLIF(LTRIM(RTRIM(b.bostamp)), N'') = i.Idem_bostamp
        ),
        ped_mesmo_bs AS (
            SELECT COUNT(*) AS qtd_pedidos_mesmo_bostamp
            FROM dbo.u_HcaPmPedido px WITH (READCOMMITTED)
            INNER JOIN p
                ON p.Pedido_Bostamp IS NOT NULL
               AND NULLIF(LTRIM(RTRIM(px.Bostamp)), N'') = p.Pedido_Bostamp
        )
        SELECT
            p.PedidoId,
            p.NumeroInterno,
            p.EstadoInterno,
            p.Pedido_Bostamp,
            p.Pedido_Obrano,
            p.Pedido_Boano,
            p.Pedido_Ndos,
            @IdemKey AS IdemKey_esperada,
            CASE WHEN i.qtd_idem = 0 THEN 0 ELSE 1 END AS tem_registo_idem,
            i.qtd_idem,
            i.Idem_bostamp,
            i.Idem_obrano,
            i.Idem_boano,
            bi.qtd_bo_idem,
            bi.Bo_via_idem_bostamp,
            bi.Bo_via_idem_obrano,
            bi.Bo_via_idem_boano,
            bi.Bo_via_idem_ndos,
            bp.qtd_bo_pedido,
            bp.Bo_via_pedido_bostamp,
            bp.Bo_via_pedido_obrano,
            bp.Bo_via_pedido_boano,
            bp.Bo_via_pedido_ndos,
            pm.qtd_pedidos_mesmo_bostamp,
            CASE
                /* ---- 1) Ambiguidade prevalece ---- */
                WHEN i.qtd_idem > 1
                    THEN N'AMBIGUO_MULTIPLAS_LINHAS_IDEM'
                WHEN bp.qtd_bo_pedido > 1
                    THEN N'AMBIGUO_MULTIPLOS_BO_MESMO_PEDIDO_BOSTAMP'
                WHEN bi.qtd_bo_idem > 1
                    THEN N'AMBIGUO_MULTIPLOS_BO_MESMO_IDEM_BOSTAMP'
                WHEN pm.qtd_pedidos_mesmo_bostamp > 1
                    THEN N'AMBIGUO_MULTIPLOS_PEDIDOS_MESMO_BOSTAMP'

                /* ---- 2) Pedido vs Idem (só com qtd_idem = 1) ---- */
                WHEN i.qtd_idem = 1
                 AND p.Pedido_Bostamp IS NOT NULL AND i.Idem_bostamp IS NOT NULL
                 AND p.Pedido_Bostamp <> i.Idem_bostamp
                    THEN N'DIVERGENCIA_BOSTAMP_PEDIDO_VS_IDEM'
                WHEN i.qtd_idem = 1
                 AND (
                        (p.Pedido_Bostamp IS NOT NULL AND i.Idem_bostamp IS NULL)
                     OR (p.Pedido_Bostamp IS NULL AND i.Idem_bostamp IS NOT NULL)
                 )
                    THEN N'INCOMPLETO_BOSTAMP_PEDIDO_VS_IDEM_CAMPO_AUSENTE'
                WHEN i.qtd_idem = 1
                 AND p.Pedido_Bostamp IS NULL AND i.Idem_bostamp IS NULL
                    THEN N'INCOMPLETO_BOSTAMP_PEDIDO_VS_IDEM_AMBOS_AUSENTES'

                WHEN i.qtd_idem = 1
                 AND p.Pedido_Obrano IS NOT NULL AND i.Idem_obrano IS NOT NULL
                 AND p.Pedido_Obrano <> i.Idem_obrano
                    THEN N'DIVERGENCIA_OBRANO_PEDIDO_VS_IDEM'
                WHEN i.qtd_idem = 1
                 AND (
                        (p.Pedido_Obrano IS NOT NULL AND i.Idem_obrano IS NULL)
                     OR (p.Pedido_Obrano IS NULL AND i.Idem_obrano IS NOT NULL)
                 )
                    THEN N'INCOMPLETO_OBRANO_PEDIDO_VS_IDEM_CAMPO_AUSENTE'
                WHEN i.qtd_idem = 1
                 AND p.Pedido_Obrano IS NULL AND i.Idem_obrano IS NULL
                    THEN N'INCOMPLETO_OBRANO_PEDIDO_VS_IDEM_AMBOS_AUSENTES'

                WHEN i.qtd_idem = 1
                 AND p.Pedido_Boano IS NOT NULL AND i.Idem_boano IS NOT NULL
                 AND p.Pedido_Boano <> i.Idem_boano
                    THEN N'DIVERGENCIA_BOANO_PEDIDO_VS_IDEM'
                WHEN i.qtd_idem = 1
                 AND (
                        (p.Pedido_Boano IS NOT NULL AND i.Idem_boano IS NULL)
                     OR (p.Pedido_Boano IS NULL AND i.Idem_boano IS NOT NULL)
                 )
                    THEN N'INCOMPLETO_BOANO_PEDIDO_VS_IDEM_CAMPO_AUSENTE'
                WHEN i.qtd_idem = 1
                 AND p.Pedido_Boano IS NULL AND i.Idem_boano IS NULL
                    THEN N'INCOMPLETO_BOANO_PEDIDO_VS_IDEM_AMBOS_AUSENTES'

                /* ---- 3) Pedido vs Bo (só com qtd_bo_pedido = 1) ---- */
                WHEN bp.qtd_bo_pedido = 1
                 AND p.Pedido_Obrano IS NOT NULL AND bp.Bo_via_pedido_obrano IS NOT NULL
                 AND p.Pedido_Obrano <> bp.Bo_via_pedido_obrano
                    THEN N'DIVERGENCIA_OBRANO_PEDIDO_VS_BO'
                WHEN bp.qtd_bo_pedido = 1
                 AND (
                        (p.Pedido_Obrano IS NOT NULL AND bp.Bo_via_pedido_obrano IS NULL)
                     OR (p.Pedido_Obrano IS NULL AND bp.Bo_via_pedido_obrano IS NOT NULL)
                 )
                    THEN N'INCOMPLETO_OBRANO_PEDIDO_VS_BO_CAMPO_AUSENTE'
                WHEN bp.qtd_bo_pedido = 1
                 AND p.Pedido_Obrano IS NULL AND bp.Bo_via_pedido_obrano IS NULL
                    THEN N'INCOMPLETO_OBRANO_PEDIDO_VS_BO_AMBOS_AUSENTES'

                WHEN bp.qtd_bo_pedido = 1
                 AND p.Pedido_Boano IS NOT NULL AND bp.Bo_via_pedido_boano IS NOT NULL
                 AND p.Pedido_Boano <> bp.Bo_via_pedido_boano
                    THEN N'DIVERGENCIA_BOANO_PEDIDO_VS_BO'
                WHEN bp.qtd_bo_pedido = 1
                 AND (
                        (p.Pedido_Boano IS NOT NULL AND bp.Bo_via_pedido_boano IS NULL)
                     OR (p.Pedido_Boano IS NULL AND bp.Bo_via_pedido_boano IS NOT NULL)
                 )
                    THEN N'INCOMPLETO_BOANO_PEDIDO_VS_BO_CAMPO_AUSENTE'
                WHEN bp.qtd_bo_pedido = 1
                 AND p.Pedido_Boano IS NULL AND bp.Bo_via_pedido_boano IS NULL
                    THEN N'INCOMPLETO_BOANO_PEDIDO_VS_BO_AMBOS_AUSENTES'

                WHEN bp.qtd_bo_pedido = 1
                 AND p.Pedido_Ndos IS NOT NULL AND bp.Bo_via_pedido_ndos IS NOT NULL
                 AND p.Pedido_Ndos <> bp.Bo_via_pedido_ndos
                    THEN N'DIVERGENCIA_NDOS_PEDIDO_VS_BO'
                WHEN bp.qtd_bo_pedido = 1
                 AND (
                        (p.Pedido_Ndos IS NOT NULL AND bp.Bo_via_pedido_ndos IS NULL)
                     OR (p.Pedido_Ndos IS NULL AND bp.Bo_via_pedido_ndos IS NOT NULL)
                 )
                    THEN N'INCOMPLETO_NDOS_PEDIDO_VS_BO_CAMPO_AUSENTE'
                WHEN bp.qtd_bo_pedido = 1
                 AND p.Pedido_Ndos IS NULL AND bp.Bo_via_pedido_ndos IS NULL
                    THEN N'INCOMPLETO_NDOS_PEDIDO_VS_BO_AMBOS_AUSENTES'

                WHEN bp.qtd_bo_pedido = 1
                 AND bp.Bo_via_pedido_ndos IS NOT NULL
                 AND bp.Bo_via_pedido_ndos <> 67
                    THEN N'DIVERGENCIA_NDOS_BO_VIA_PEDIDO_NAO_67'
                WHEN p.Pedido_Ndos IS NOT NULL
                 AND p.Pedido_Ndos <> 67
                    THEN N'DIVERGENCIA_NDOS_PEDIDO_NAO_67'

                /* ---- 4) Idem vs Bo (só com qtd_idem = 1 e qtd_bo_idem = 1) ---- */
                WHEN i.qtd_idem = 1 AND bi.qtd_bo_idem = 1
                 AND i.Idem_obrano IS NOT NULL AND bi.Bo_via_idem_obrano IS NOT NULL
                 AND i.Idem_obrano <> bi.Bo_via_idem_obrano
                    THEN N'DIVERGENCIA_OBRANO_IDEM_VS_BO'
                WHEN i.qtd_idem = 1 AND bi.qtd_bo_idem = 1
                 AND (
                        (i.Idem_obrano IS NOT NULL AND bi.Bo_via_idem_obrano IS NULL)
                     OR (i.Idem_obrano IS NULL AND bi.Bo_via_idem_obrano IS NOT NULL)
                 )
                    THEN N'INCOMPLETO_OBRANO_IDEM_VS_BO_CAMPO_AUSENTE'
                WHEN i.qtd_idem = 1 AND bi.qtd_bo_idem = 1
                 AND i.Idem_obrano IS NULL AND bi.Bo_via_idem_obrano IS NULL
                    THEN N'INCOMPLETO_OBRANO_IDEM_VS_BO_AMBOS_AUSENTES'

                WHEN i.qtd_idem = 1 AND bi.qtd_bo_idem = 1
                 AND i.Idem_boano IS NOT NULL AND bi.Bo_via_idem_boano IS NOT NULL
                 AND i.Idem_boano <> bi.Bo_via_idem_boano
                    THEN N'DIVERGENCIA_BOANO_IDEM_VS_BO'
                WHEN i.qtd_idem = 1 AND bi.qtd_bo_idem = 1
                 AND (
                        (i.Idem_boano IS NOT NULL AND bi.Bo_via_idem_boano IS NULL)
                     OR (i.Idem_boano IS NULL AND bi.Bo_via_idem_boano IS NOT NULL)
                 )
                    THEN N'INCOMPLETO_BOANO_IDEM_VS_BO_CAMPO_AUSENTE'
                WHEN i.qtd_idem = 1 AND bi.qtd_bo_idem = 1
                 AND i.Idem_boano IS NULL AND bi.Bo_via_idem_boano IS NULL
                    THEN N'INCOMPLETO_BOANO_IDEM_VS_BO_AMBOS_AUSENTES'

                WHEN bi.qtd_bo_idem = 1
                 AND bi.Bo_via_idem_ndos IS NOT NULL
                 AND bi.Bo_via_idem_ndos <> 67
                    THEN N'DIVERGENCIA_NDOS_BO_VIA_IDEM_NAO_67'
                WHEN bi.qtd_bo_idem = 1
                 AND bi.Bo_via_idem_ndos IS NULL
                    THEN N'INCOMPLETO_NDOS_BO_VIA_IDEM_CAMPO_AUSENTE'
                    /* Sem Ndos na tabela idem — só se avalia Ndos do bo via idem. */

                /* ---- 5) Bo via pedido vs Bo via idem (ambos únicos) ---- */
                WHEN bp.qtd_bo_pedido = 1 AND bi.qtd_bo_idem = 1
                 AND bp.Bo_via_pedido_bostamp IS NOT NULL AND bi.Bo_via_idem_bostamp IS NOT NULL
                 AND bp.Bo_via_pedido_bostamp <> bi.Bo_via_idem_bostamp
                    THEN N'DIVERGENCIA_BOSTAMP_BO_VIA_PEDIDO_VS_BO_VIA_IDEM'
                WHEN bp.qtd_bo_pedido = 1 AND bi.qtd_bo_idem = 1
                 AND (
                        (bp.Bo_via_pedido_bostamp IS NOT NULL AND bi.Bo_via_idem_bostamp IS NULL)
                     OR (bp.Bo_via_pedido_bostamp IS NULL AND bi.Bo_via_idem_bostamp IS NOT NULL)
                 )
                    THEN N'INCOMPLETO_BOSTAMP_BO_VIA_PEDIDO_VS_BO_VIA_IDEM_CAMPO_AUSENTE'
                WHEN bp.qtd_bo_pedido = 1 AND bi.qtd_bo_idem = 1
                 AND bp.Bo_via_pedido_bostamp IS NULL AND bi.Bo_via_idem_bostamp IS NULL
                    THEN N'INCOMPLETO_BOSTAMP_BO_VIA_PEDIDO_VS_BO_VIA_IDEM_AMBOS_AUSENTES'

                WHEN bp.qtd_bo_pedido = 1 AND bi.qtd_bo_idem = 1
                 AND bp.Bo_via_pedido_obrano IS NOT NULL AND bi.Bo_via_idem_obrano IS NOT NULL
                 AND bp.Bo_via_pedido_obrano <> bi.Bo_via_idem_obrano
                    THEN N'DIVERGENCIA_OBRANO_BO_VIA_PEDIDO_VS_BO_VIA_IDEM'
                WHEN bp.qtd_bo_pedido = 1 AND bi.qtd_bo_idem = 1
                 AND (
                        (bp.Bo_via_pedido_obrano IS NOT NULL AND bi.Bo_via_idem_obrano IS NULL)
                     OR (bp.Bo_via_pedido_obrano IS NULL AND bi.Bo_via_idem_obrano IS NOT NULL)
                 )
                    THEN N'INCOMPLETO_OBRANO_BO_VIA_PEDIDO_VS_BO_VIA_IDEM_CAMPO_AUSENTE'
                WHEN bp.qtd_bo_pedido = 1 AND bi.qtd_bo_idem = 1
                 AND bp.Bo_via_pedido_obrano IS NULL AND bi.Bo_via_idem_obrano IS NULL
                    THEN N'INCOMPLETO_OBRANO_BO_VIA_PEDIDO_VS_BO_VIA_IDEM_AMBOS_AUSENTES'

                WHEN bp.qtd_bo_pedido = 1 AND bi.qtd_bo_idem = 1
                 AND bp.Bo_via_pedido_boano IS NOT NULL AND bi.Bo_via_idem_boano IS NOT NULL
                 AND bp.Bo_via_pedido_boano <> bi.Bo_via_idem_boano
                    THEN N'DIVERGENCIA_BOANO_BO_VIA_PEDIDO_VS_BO_VIA_IDEM'
                WHEN bp.qtd_bo_pedido = 1 AND bi.qtd_bo_idem = 1
                 AND (
                        (bp.Bo_via_pedido_boano IS NOT NULL AND bi.Bo_via_idem_boano IS NULL)
                     OR (bp.Bo_via_pedido_boano IS NULL AND bi.Bo_via_idem_boano IS NOT NULL)
                 )
                    THEN N'INCOMPLETO_BOANO_BO_VIA_PEDIDO_VS_BO_VIA_IDEM_CAMPO_AUSENTE'
                WHEN bp.qtd_bo_pedido = 1 AND bi.qtd_bo_idem = 1
                 AND bp.Bo_via_pedido_boano IS NULL AND bi.Bo_via_idem_boano IS NULL
                    THEN N'INCOMPLETO_BOANO_BO_VIA_PEDIDO_VS_BO_VIA_IDEM_AMBOS_AUSENTES'

                WHEN bp.qtd_bo_pedido = 1 AND bi.qtd_bo_idem = 1
                 AND bp.Bo_via_pedido_ndos IS NOT NULL AND bi.Bo_via_idem_ndos IS NOT NULL
                 AND bp.Bo_via_pedido_ndos <> bi.Bo_via_idem_ndos
                    THEN N'DIVERGENCIA_NDOS_BO_VIA_PEDIDO_VS_BO_VIA_IDEM'
                WHEN bp.qtd_bo_pedido = 1 AND bi.qtd_bo_idem = 1
                 AND (
                        (bp.Bo_via_pedido_ndos IS NOT NULL AND bi.Bo_via_idem_ndos IS NULL)
                     OR (bp.Bo_via_pedido_ndos IS NULL AND bi.Bo_via_idem_ndos IS NOT NULL)
                 )
                    THEN N'INCOMPLETO_NDOS_BO_VIA_PEDIDO_VS_BO_VIA_IDEM_CAMPO_AUSENTE'
                WHEN bp.qtd_bo_pedido = 1 AND bi.qtd_bo_idem = 1
                 AND bp.Bo_via_pedido_ndos IS NULL AND bi.Bo_via_idem_ndos IS NULL
                    THEN N'INCOMPLETO_NDOS_BO_VIA_PEDIDO_VS_BO_VIA_IDEM_AMBOS_AUSENTES'

                /* ---- 6) Ausência de idem / claim / bo ---- */
                WHEN p.Pedido_Bostamp IS NULL
                 AND p.EstadoInterno = N'em_aprovacao'
                    THEN N'CLAIM_SEM_BOSTAMP_NO_PEDIDO'

                WHEN i.qtd_idem = 0 AND p.Pedido_Bostamp IS NULL
                    THEN N'SEM_REGISTO_IDEM'

                WHEN i.qtd_idem = 0
                 AND p.Pedido_Bostamp IS NOT NULL
                 AND bp.qtd_bo_pedido = 0
                    THEN N'SEM_REGISTO_IDEM_E_BO_NAO_ENCONTRADO_POR_PEDIDO_BOSTAMP'

                WHEN i.qtd_idem = 0
                 AND p.Pedido_Bostamp IS NOT NULL
                 AND bp.qtd_bo_pedido = 1
                 AND p.Pedido_Obrano IS NOT NULL
                 AND p.Pedido_Boano IS NOT NULL
                 AND p.Pedido_Ndos = 67
                 AND bp.Bo_via_pedido_obrano = p.Pedido_Obrano
                 AND bp.Bo_via_pedido_boano = p.Pedido_Boano
                 AND bp.Bo_via_pedido_ndos = 67
                    THEN N'SEM_REGISTO_IDEM_MAS_PEDIDO_E_BO_COERENTES'
                    /* Pedido↔bo coerentes; idem ausente — NÃO é OK_ASSOCIACAO. */

                WHEN i.qtd_idem = 0
                 AND p.Pedido_Bostamp IS NOT NULL
                 AND bp.qtd_bo_pedido = 1
                    THEN N'SEM_REGISTO_IDEM_PEDIDO_BO_INCOMPLETO'

                WHEN i.qtd_idem = 1
                 AND (bp.qtd_bo_pedido = 0 OR bi.qtd_bo_idem = 0)
                    THEN N'INCOMPLETO_ASSOCIACAO'

                /* ---- 7) Única, completa e coerente ---- */
                WHEN i.qtd_idem = 1
                 AND bp.qtd_bo_pedido = 1
                 AND bi.qtd_bo_idem = 1
                 AND pm.qtd_pedidos_mesmo_bostamp = 1
                 AND p.Pedido_Bostamp IS NOT NULL
                 AND i.Idem_bostamp IS NOT NULL
                 AND bi.Bo_via_idem_bostamp IS NOT NULL
                 AND bp.Bo_via_pedido_bostamp IS NOT NULL
                 AND p.Pedido_Obrano IS NOT NULL
                 AND p.Pedido_Boano IS NOT NULL
                 AND p.Pedido_Ndos IS NOT NULL
                 AND i.Idem_obrano IS NOT NULL
                 AND i.Idem_boano IS NOT NULL
                 AND bi.Bo_via_idem_obrano IS NOT NULL
                 AND bi.Bo_via_idem_boano IS NOT NULL
                 AND bi.Bo_via_idem_ndos IS NOT NULL
                 AND bp.Bo_via_pedido_obrano IS NOT NULL
                 AND bp.Bo_via_pedido_boano IS NOT NULL
                 AND bp.Bo_via_pedido_ndos IS NOT NULL
                 AND i.Idem_bostamp = p.Pedido_Bostamp
                 AND bi.Bo_via_idem_bostamp = p.Pedido_Bostamp
                 AND bp.Bo_via_pedido_bostamp = p.Pedido_Bostamp
                 AND i.Idem_obrano = p.Pedido_Obrano
                 AND bi.Bo_via_idem_obrano = p.Pedido_Obrano
                 AND bp.Bo_via_pedido_obrano = p.Pedido_Obrano
                 AND i.Idem_boano = p.Pedido_Boano
                 AND bi.Bo_via_idem_boano = p.Pedido_Boano
                 AND bp.Bo_via_pedido_boano = p.Pedido_Boano
                 AND p.Pedido_Ndos = 67
                 AND bi.Bo_via_idem_ndos = 67
                 AND bp.Bo_via_pedido_ndos = 67
                    THEN N'OK_ASSOCIACAO'

                ELSE N'REVER_MANUAL_NAO_CLASSIFICADO'
            END AS diagnostico
        FROM p
        CROSS JOIN idem_agg i
        CROSS JOIN bo_p_agg bp
        CROSS JOIN bo_i_agg bi
        CROSS JOIN ped_mesmo_bs pm;
    END
END

PRINT N'=== C3. ÂMBITO: só chaves LIKE ''HCA-PM-APROV-%'' (prefixo esperado) ===';
PRINT N'C3/C3b NÃO inventariam todas as chaves inválidas da tabela idem.';
PRINT N'Chaves fora deste LIKE não são classificadas (nem OK nem inválidas) por C3/C3b.';
PRINT N'Sem LTRIM/RTRIM/normalização da chave. TRY_CONVERT só após formato OK.';
PRINT N'DATALENGTH/LEN trailing spaces: só com IdempotencyKey varchar(64); ASCII single-byte.';
IF OBJECT_ID(N'dbo.u_HcaPedidoMobileIdem', N'U') IS NULL
   OR OBJECT_ID(N'dbo.u_HcaPmPedido', N'U') IS NULL
    PRINT N'Tabelas em falta — saltar C3.';
ELSE IF @IdemKeyTipoOk = 0
    PRINT N'AVISO C3: IdempotencyKey ≠ varchar(64) — saltar (ver A4). Validação DATALENGTH/LEN não é universal.';
ELSE
BEGIN
    ;WITH raw AS (
        SELECT
            idem.IdempotencyKey,
            idem.bostamp,
            idem.obrano,
            idem.boano,
            idem.CreatedAt,
            SUBSTRING(idem.IdempotencyKey, @PrefixoLen + 1, 64) AS sufixo
        FROM dbo.u_HcaPedidoMobileIdem idem WITH (READCOMMITTED)
        WHERE idem.IdempotencyKey LIKE @PrefixoAprovacao + '%'
    ),
    classificado AS (
        SELECT
            r.*,
            DATALENGTH(r.IdempotencyKey) AS key_datalength,
            LEN(r.IdempotencyKey) AS key_len,
            DATALENGTH(r.sufixo) AS sufixo_datalength,
            LEN(r.sufixo) AS sufixo_len,
            CASE
                WHEN LEFT(r.IdempotencyKey, @PrefixoLen) <> @PrefixoAprovacao
                    THEN N'PREFIXO_INVALIDO'
                WHEN DATALENGTH(r.IdempotencyKey) <> LEN(r.IdempotencyKey)
                    THEN N'CHAVE_ESPACOS_FINAIS'
                WHEN DATALENGTH(r.IdempotencyKey) < (@PrefixoLen + 1)
                    THEN N'SEM_SUFIXO'
                WHEN DATALENGTH(r.sufixo) = 0
                    THEN N'SUFIXO_VAZIO'
                WHEN DATALENGTH(r.sufixo) <> LEN(r.sufixo)
                    THEN N'SUFIXO_ESPACOS_FINAIS'
                WHEN r.sufixo LIKE '%[^0-9]%'
                    THEN N'SUFIXO_NAO_NUMERICO'
                WHEN TRY_CONVERT(bigint, r.sufixo) IS NULL
                    THEN N'CONVERT_FALHOU'
                ELSE N'OK'
            END AS parse_status,
            CASE
                WHEN LEFT(r.IdempotencyKey, @PrefixoLen) = @PrefixoAprovacao
                 AND DATALENGTH(r.IdempotencyKey) = LEN(r.IdempotencyKey)
                 AND DATALENGTH(r.sufixo) > 0
                 AND DATALENGTH(r.sufixo) = LEN(r.sufixo)
                 AND r.sufixo NOT LIKE '%[^0-9]%'
                THEN TRY_CONVERT(bigint, r.sufixo)
                ELSE CAST(NULL AS bigint)
            END AS PedidoId_parseado
        FROM raw r
    )
    SELECT
        c.IdempotencyKey,
        c.PedidoId_parseado,
        c.parse_status,
        c.sufixo AS sufixo_bruto,
        c.sufixo_datalength,
        c.sufixo_len,
        NULLIF(LTRIM(RTRIM(c.bostamp)), N'') AS bostamp,
        c.obrano,
        c.boano,
        c.CreatedAt
    FROM classificado c
    WHERE c.parse_status = N'OK'
      AND c.PedidoId_parseado IS NOT NULL
      AND NOT EXISTS (
            SELECT 1
            FROM dbo.u_HcaPmPedido p WITH (READCOMMITTED)
            WHERE p.PedidoId = c.PedidoId_parseado
        )
    ORDER BY c.CreatedAt DESC;

    PRINT N'--- C3b. Dentro do âmbito LIKE prefixo: formatos inválidos / CONVERT_FALHOU ---';
    PRINT N'Não inclui chaves da tabela que não entram no LIKE do prefixo esperado.';
    ;WITH raw AS (
        SELECT
            IdempotencyKey,
            bostamp,
            CreatedAt,
            SUBSTRING(IdempotencyKey, @PrefixoLen + 1, 64) AS sufixo
        FROM dbo.u_HcaPedidoMobileIdem WITH (READCOMMITTED)
        WHERE IdempotencyKey LIKE @PrefixoAprovacao + '%'
    ),
    classificado AS (
        SELECT
            *,
            DATALENGTH(sufixo) AS sufixo_datalength,
            LEN(sufixo) AS sufixo_len,
            CASE
                WHEN LEFT(IdempotencyKey, @PrefixoLen) <> @PrefixoAprovacao THEN N'PREFIXO_INVALIDO'
                WHEN DATALENGTH(IdempotencyKey) <> LEN(IdempotencyKey) THEN N'CHAVE_ESPACOS_FINAIS'
                WHEN DATALENGTH(IdempotencyKey) < (@PrefixoLen + 1) THEN N'SEM_SUFIXO'
                WHEN DATALENGTH(sufixo) = 0 THEN N'SUFIXO_VAZIO'
                WHEN DATALENGTH(sufixo) <> LEN(sufixo) THEN N'SUFIXO_ESPACOS_FINAIS'
                WHEN sufixo LIKE '%[^0-9]%' THEN N'SUFIXO_NAO_NUMERICO'
                WHEN TRY_CONVERT(bigint, sufixo) IS NULL THEN N'CONVERT_FALHOU'
                ELSE N'OK'
            END AS parse_status
        FROM raw
    )
    SELECT
        IdempotencyKey,
        sufixo AS sufixo_bruto,
        sufixo_datalength,
        sufixo_len,
        NULLIF(LTRIM(RTRIM(bostamp)), N'') AS bostamp,
        CreatedAt,
        parse_status
    FROM classificado
    WHERE parse_status <> N'OK'
    ORDER BY CreatedAt DESC;
END

PRINT N'=== C4. em_aprovacao/integrado vs presença da chave (observacional) ===';
IF OBJECT_ID(N'dbo.u_HcaPmPedido', N'U') IS NULL
   OR OBJECT_ID(N'dbo.u_HcaPedidoMobileIdem', N'U') IS NULL
    PRINT N'Tabelas em falta — saltar C4.';
ELSE
    SELECT
        p.PedidoId, p.NumeroInterno, p.EstadoInterno,
        NULLIF(LTRIM(RTRIM(p.Bostamp)), N'') AS Pedido_Bostamp,
        @PrefixoAprovacao + CONVERT(varchar(20), p.PedidoId) AS IdemKey,
        CASE WHEN idem.IdempotencyKey IS NULL THEN 0 ELSE 1 END AS tem_idem,
        NULLIF(LTRIM(RTRIM(idem.bostamp)), N'') AS Idem_bostamp
    FROM dbo.u_HcaPmPedido p WITH (READCOMMITTED)
    LEFT JOIN dbo.u_HcaPedidoMobileIdem idem WITH (READCOMMITTED)
        ON idem.IdempotencyKey = @PrefixoAprovacao + CONVERT(varchar(20), p.PedidoId)
    WHERE p.NumeroInterno IS NOT NULL
      AND p.EstadoInterno IN (N'em_aprovacao', N'integrado')
    ORDER BY p.DataAlteracao DESC;

PRINT N'=== C5. Resolver Bostamp (manual → pedido → idem); input 100 → pesquisa 25 ===';
SET @ManualOk = 0;
SET @BostampManual = NULL;
SET @BostampResolvido = NULL;
SET @BostampOrigem = N'NAO_RESOLVIDO';
SET @CntFonte = 0;

IF @BostampManualInput IS NOT NULL
BEGIN
    IF DATALENGTH(@BostampManualInput) = 0 OR LEN(@BostampManualInput) = 0
        PRINT N'AVISO C5: @BostampManualInput vazio — ignorado.';
    ELSE IF DATALENGTH(@BostampManualInput) <> LEN(@BostampManualInput)
        PRINT N'AVISO C5: @BostampManualInput com espaços finais — não pesquisar.';
    ELSE IF @BostampManualInput LIKE ' %'
        PRINT N'AVISO C5: @BostampManualInput com espaço inicial — não pesquisar.';
    ELSE IF LEN(@BostampManualInput) > 25 OR DATALENGTH(@BostampManualInput) > 25
        PRINT N'AVISO C5: @BostampManualInput comprimento >25 — não truncar nem pesquisar.';
    ELSE
    BEGIN
        SET @BostampManual = CONVERT(varchar(25), @BostampManualInput);
        SET @BostampResolvido = @BostampManual;
        SET @BostampOrigem = N'PARAMETRO_MANUAL';
        SET @ManualOk = 1;
    END
END

IF @ManualOk = 0 AND @BostampResolvido IS NULL AND @PedidoId IS NOT NULL
BEGIN
    IF OBJECT_ID(N'dbo.u_HcaPmPedido', N'U') IS NULL
        PRINT N'AVISO C5: u_HcaPmPedido inexistente.';
    ELSE
    BEGIN
        SELECT @CntFonte = COUNT(*)
        FROM dbo.u_HcaPmPedido WITH (READCOMMITTED)
        WHERE PedidoId = @PedidoId;

        IF @CntFonte = 0
            PRINT N'C5: PedidoId sem registo — sem Bostamp via pedido.';
        ELSE IF @CntFonte > 1
            PRINT N'AVISO C5: múltiplos registos para PedidoId — não atribuir Bostamp.';
        ELSE
        BEGIN
            SELECT @BostampResolvido = NULLIF(LTRIM(RTRIM(Bostamp)), N'')
            FROM dbo.u_HcaPmPedido WITH (READCOMMITTED)
            WHERE PedidoId = @PedidoId;

            IF @BostampResolvido IS NOT NULL
                SET @BostampOrigem = N'PEDIDO_INTERNO';
        END
    END
END

IF @BostampResolvido IS NULL AND @IdemKey IS NOT NULL
BEGIN
    IF OBJECT_ID(N'dbo.u_HcaPedidoMobileIdem', N'U') IS NULL
        PRINT N'AVISO C5: tabela idem inexistente.';
    ELSE
    BEGIN
        SELECT @CntFonte = COUNT(*)
        FROM dbo.u_HcaPedidoMobileIdem WITH (READCOMMITTED)
        WHERE IdempotencyKey = @IdemKey;

        IF @CntFonte = 0
            PRINT N'C5: sem registo idem para a chave.';
        ELSE IF @CntFonte > 1
            PRINT N'AVISO C5: múltiplas linhas idem para a chave — não atribuir Bostamp arbitrário.';
        ELSE
        BEGIN
            SELECT @BostampResolvido = NULLIF(LTRIM(RTRIM(bostamp)), N'')
            FROM dbo.u_HcaPedidoMobileIdem WITH (READCOMMITTED)
            WHERE IdempotencyKey = @IdemKey;

            IF @BostampResolvido IS NOT NULL
                SET @BostampOrigem = N'TABELA_IDEMPOTENCIA';
        END
    END
END

IF @BostampResolvido IS NULL
    SET @BostampOrigem = N'NAO_RESOLVIDO';

SELECT @PedidoId AS PedidoId, @IdemKey AS IdemKey,
       @BostampManualInput AS BostampManualInput,
       @BostampManual AS BostampManual_validado,
       @BostampResolvido AS Bostamp_utilizado,
       @BostampOrigem AS Bostamp_origem;

IF @BostampResolvido IS NULL
    PRINT N'C5: Bostamp não resolvido — sem SELECT bo singular.';
ELSE IF OBJECT_ID(N'dbo.bo', N'U') IS NULL
    PRINT N'dbo.bo inexistente.';
ELSE
BEGIN
    SELECT @CntBo = COUNT(*)
    FROM dbo.bo WITH (READCOMMITTED)
    WHERE NULLIF(LTRIM(RTRIM(bostamp)), N'') = @BostampResolvido;

    SELECT @CntBo AS qtd_bo_para_bostamp_resolvido,
           CASE
               WHEN @CntBo = 0 THEN N'SEM_BO'
               WHEN @CntBo = 1 THEN N'UM_BO'
               ELSE N'AMBIGUO_MULTIPLOS_BO'
           END AS resolucao_bo;

    IF @CntBo > 1
        PRINT N'AVISO C5: vários bo com o mesmo Bostamp normalizado — listar todos; não há “o” dossier único.';

    SELECT @BostampOrigem AS Bostamp_origem,
           NULLIF(LTRIM(RTRIM(bo.bostamp)), N'') AS bostamp,
           bo.obrano, bo.boano, bo.ndos,
           bo.no AS cl_no, bo.estab AS cl_estab,
           bo.etotaldeb, bo.dataobra, RTRIM(bo.nmdos) AS nmdos
    FROM dbo.bo bo WITH (READCOMMITTED)
    WHERE NULLIF(LTRIM(RTRIM(bo.bostamp)), N'') = @BostampResolvido;
END

PRINT N'=== C6. Contagem linhas idem pela chave (não prova unicidade sozinha; ver A6 PK) ===';
IF @IdemKey IS NULL
    PRINT N'Saltar C6.';
ELSE IF OBJECT_ID(N'dbo.u_HcaPedidoMobileIdem', N'U') IS NULL
    PRINT N'AVISO C6: saltar.';
ELSE
    SELECT IdempotencyKey, COUNT(*) AS qtd_linhas_idem
    FROM dbo.u_HcaPedidoMobileIdem WITH (READCOMMITTED)
    WHERE IdempotencyKey = @IdemKey
    GROUP BY IdempotencyKey;
GO

/*==============================================================================
  E) PREÇOS — EDITAR PARÂMETROS (sem PrecoSubmissao em SELECT)
==============================================================================*/
DECLARE @PedidoId bigint = 4;                    -- <<< EDITAR
DECLARE @BostampManualInput varchar(100) = NULL; -- <<< EDITAR opcional (entrada)
DECLARE @BostampManual varchar(25) = NULL;       -- só após validação
DECLARE @PrefixoAprovacao varchar(13) = 'HCA-PM-APROV-';
DECLARE @IdemKey varchar(64) = NULL;
DECLARE @BostampResolvido varchar(25) = NULL;
DECLARE @BostampOrigem varchar(40) = N'NAO_RESOLVIDO';
DECLARE @ManualOk bit = 0;
DECLARE @CntFonte int = 0;
DECLARE @CntBo67 int = 0;

IF @PedidoId IS NOT NULL
    SET @IdemKey = @PrefixoAprovacao + CONVERT(varchar(20), @PedidoId);

SET @BostampResolvido = NULL;
SET @BostampOrigem = N'NAO_RESOLVIDO';
SET @ManualOk = 0;
SET @BostampManual = NULL;

IF @BostampManualInput IS NOT NULL
BEGIN
    IF DATALENGTH(@BostampManualInput) = 0 OR LEN(@BostampManualInput) = 0
        PRINT N'AVISO E: @BostampManualInput vazio — ignorado.';
    ELSE IF DATALENGTH(@BostampManualInput) <> LEN(@BostampManualInput)
        PRINT N'AVISO E: @BostampManualInput com espaços finais — não pesquisar.';
    ELSE IF @BostampManualInput LIKE ' %'
        PRINT N'AVISO E: @BostampManualInput com espaço inicial — não pesquisar.';
    ELSE IF LEN(@BostampManualInput) > 25 OR DATALENGTH(@BostampManualInput) > 25
        PRINT N'AVISO E: @BostampManualInput comprimento >25 — não truncar nem pesquisar.';
    ELSE
    BEGIN
        SET @BostampManual = CONVERT(varchar(25), @BostampManualInput);
        SET @BostampResolvido = @BostampManual;
        SET @BostampOrigem = N'PARAMETRO_MANUAL';
        SET @ManualOk = 1;
    END
END

IF @ManualOk = 0 AND @BostampResolvido IS NULL AND @PedidoId IS NOT NULL
   AND OBJECT_ID(N'dbo.u_HcaPmPedido', N'U') IS NOT NULL
BEGIN
    SELECT @CntFonte = COUNT(*)
    FROM dbo.u_HcaPmPedido WITH (READCOMMITTED)
    WHERE PedidoId = @PedidoId;

    IF @CntFonte > 1
        PRINT N'AVISO E: múltiplos pedidos para PedidoId — não atribuir Bostamp.';
    ELSE IF @CntFonte = 1
    BEGIN
        SELECT @BostampResolvido = NULLIF(LTRIM(RTRIM(Bostamp)), N'')
        FROM dbo.u_HcaPmPedido WITH (READCOMMITTED)
        WHERE PedidoId = @PedidoId;

        IF @BostampResolvido IS NOT NULL
            SET @BostampOrigem = N'PEDIDO_INTERNO';
    END
END

IF @BostampResolvido IS NULL AND @IdemKey IS NOT NULL
   AND OBJECT_ID(N'dbo.u_HcaPedidoMobileIdem', N'U') IS NOT NULL
BEGIN
    SELECT @CntFonte = COUNT(*)
    FROM dbo.u_HcaPedidoMobileIdem WITH (READCOMMITTED)
    WHERE IdempotencyKey = @IdemKey;

    IF @CntFonte > 1
        PRINT N'AVISO E: múltiplas linhas idem — não atribuir Bostamp arbitrário.';
    ELSE IF @CntFonte = 1
    BEGIN
        SELECT @BostampResolvido = NULLIF(LTRIM(RTRIM(bostamp)), N'')
        FROM dbo.u_HcaPedidoMobileIdem WITH (READCOMMITTED)
        WHERE IdempotencyKey = @IdemKey;

        IF @BostampResolvido IS NOT NULL
            SET @BostampOrigem = N'TABELA_IDEMPOTENCIA';
    END
END

IF @BostampResolvido IS NULL
    SET @BostampOrigem = N'NAO_RESOLVIDO';

PRINT N'=== E0. Contexto ===';
SELECT @PedidoId AS PedidoId, @IdemKey AS IdemKey,
       @BostampManualInput AS BostampManualInput,
       @BostampResolvido AS Bostamp_utilizado, @BostampOrigem AS Bostamp_origem;

PRINT N'=== E1. Linhas pedido (PrecoUnitario = preço no pedido interno; sem PrecoSubmissao) ===';
IF @PedidoId IS NULL
    PRINT N'Defina @PedidoId.';
ELSE IF OBJECT_ID(N'dbo.u_HcaPmPedidoLin', N'U') IS NULL
    PRINT N'u_HcaPmPedidoLin inexistente.';
ELSE
    SELECT LinhaOrd, LTRIM(RTRIM(Ref)) AS Ref, Qtt, PrecoUnitario, TotalLinha
    FROM dbo.u_HcaPmPedidoLin WITH (READCOMMITTED)
    WHERE PedidoId = @PedidoId
    ORDER BY LinhaOrd;

PRINT N'=== E2. Linhas BI só se existir exactamente UM bo com bostamp e ndos=67 ===';
IF @BostampResolvido IS NULL
    PRINT N'Sem Bostamp resolvido.';
ELSE IF OBJECT_ID(N'dbo.bi', N'U') IS NULL OR OBJECT_ID(N'dbo.bo', N'U') IS NULL
    PRINT N'bo/bi inexistente.';
ELSE
BEGIN
    SELECT @CntBo67 = COUNT(*)
    FROM dbo.bo WITH (READCOMMITTED)
    WHERE NULLIF(LTRIM(RTRIM(bostamp)), N'') = @BostampResolvido
      AND ndos = 67;

    SELECT @CntBo67 AS qtd_bo67_para_bostamp,
           CASE
               WHEN @CntBo67 = 0 THEN N'SEM_BO67'
               WHEN @CntBo67 = 1 THEN N'UM_BO67'
               ELSE N'AMBIGUO_MULTIPLOS_BO67'
           END AS nota;

    IF @CntBo67 = 0
        PRINT N'E2: nenhum bo com este bostamp e ndos=67 — BI não listado.';
    ELSE IF @CntBo67 > 1
    BEGIN
        PRINT N'AVISO E2: AMBIGUO_MULTIPLOS_BO67 — BI NÃO apresentado como dossier único.';
        PRINT N'Listar apenas os cabeçalhos bo ambíguos para revisão manual:';
        SELECT
            NULLIF(LTRIM(RTRIM(bo.bostamp)), N'') AS bostamp,
            bo.obrano, bo.boano, bo.ndos,
            bo.etotaldeb, bo.dataobra, RTRIM(bo.nmdos) AS nmdos
        FROM dbo.bo bo WITH (READCOMMITTED)
        WHERE NULLIF(LTRIM(RTRIM(bo.bostamp)), N'') = @BostampResolvido
          AND bo.ndos = 67;
    END
    ELSE
    BEGIN
        SELECT
            @BostampOrigem AS Bostamp_origem,
            bi.lordem,
            LTRIM(RTRIM(bi.ref)) AS ref,
            bi.qtt,
            bi.edebito,
            bi.ettdeb,
            bi.iva,
            bi.tabiva,
            bi.ivaincl AS ivaincl_bruto,
            TRY_CONVERT(int, bi.ivaincl) AS ivaincl_try_int,
            CASE
                WHEN bi.ivaincl IS NULL THEN N'IVAINCL_NULL'
                WHEN TRY_CONVERT(int, bi.ivaincl) IS NULL THEN N'IVAINCL_NAO_CONVERTIVEL_INT'
                ELSE N'IVAINCL_CONVERTIVEL'
            END AS ivaincl_nota
        FROM dbo.bi bi WITH (READCOMMITTED)
        INNER JOIN dbo.bo bo WITH (READCOMMITTED)
            ON NULLIF(LTRIM(RTRIM(bo.bostamp)), N'') = NULLIF(LTRIM(RTRIM(bi.bostamp)), N'')
           AND bo.ndos = 67
        WHERE NULLIF(LTRIM(RTRIM(bi.bostamp)), N'') = @BostampResolvido
        ORDER BY bi.lordem;
    END
END

PRINT N'=== E3. Cruzamento indiciário Ref + lordem=LinhaOrd*10000 (NÃO é FK) ===';
PRINT N'Coincide Ref/lordem ≠ prova de mesma linha de negócio.';
PRINT N'E3 só corre se existir exactamente UM bo ndos=67 para o Bostamp resolvido.';
IF @PedidoId IS NULL OR @BostampResolvido IS NULL
    PRINT N'E3 saltado — faltam PedidoId/Bostamp.';
ELSE IF OBJECT_ID(N'dbo.u_HcaPmPedidoLin', N'U') IS NULL
    OR OBJECT_ID(N'dbo.bi', N'U') IS NULL
    OR OBJECT_ID(N'dbo.bo', N'U') IS NULL
    PRINT N'E3 saltado — objectos em falta.';
ELSE
BEGIN
    SELECT @CntBo67 = COUNT(*)
    FROM dbo.bo WITH (READCOMMITTED)
    WHERE NULLIF(LTRIM(RTRIM(bostamp)), N'') = @BostampResolvido
      AND ndos = 67;

    IF @CntBo67 <> 1
        PRINT N'E3 saltado — qtd_bo67 <> 1 (sem dossier único confirmado).';
    ELSE
    BEGIN
        /* Agregação em CTE separada — evita Msg 130 (agregado sobre subquery/APPLY).
           bi_agg: só por LinhaOrd; campos da linha interna vêm do SELECT final. */
        ;WITH bi_match AS (
            SELECT
                l.LinhaOrd,
                bi.edebito,
                bi.qtt AS bi_qtt,
                bi.ettdeb,
                bi.lordem
            FROM dbo.u_HcaPmPedidoLin l WITH (READCOMMITTED)
            INNER JOIN dbo.bi bi WITH (READCOMMITTED)
                ON NULLIF(LTRIM(RTRIM(bi.bostamp)), N'') = @BostampResolvido
               AND RTRIM(bi.ref) = RTRIM(l.Ref)
               AND bi.lordem = (l.LinhaOrd * 10000)
            INNER JOIN dbo.bo bo WITH (READCOMMITTED)
                ON NULLIF(LTRIM(RTRIM(bo.bostamp)), N'') = NULLIF(LTRIM(RTRIM(bi.bostamp)), N'')
               AND bo.ndos = 67
            WHERE l.PedidoId = @PedidoId
        ),
        bi_agg AS (
            SELECT
                LinhaOrd,
                COUNT(*) AS qtd_bi_matches,
                MIN(edebito) AS edebito,
                MIN(bi_qtt) AS qtt,
                MIN(ettdeb) AS ettdeb,
                MIN(lordem) AS lordem
            FROM bi_match
            GROUP BY LinhaOrd
        )
        SELECT
            l.LinhaOrd,
            LTRIM(RTRIM(l.Ref)) AS Ref_interno,
            l.PrecoUnitario,
            l.Qtt,
            l.TotalLinha,
            ISNULL(a.qtd_bi_matches, 0) AS qtd_bi_matches,
            a.edebito AS BI_edebito_exemplo,
            a.qtt AS BI_qtt_exemplo,
            a.ettdeb AS BI_ettdeb_exemplo,
            a.lordem AS BI_lordem_exemplo,
            CASE
                WHEN ISNULL(a.qtd_bi_matches, 0) = 0 THEN N'SEM_LINHA_BI_CORRESPONDENTE'
                WHEN a.qtd_bi_matches > 1 THEN N'AMBIGUO_MULTIPLAS_LINHAS_BI'
                WHEN a.edebito = l.PrecoUnitario THEN N'EDEBITO_IGUAL_PRECO_UNITARIO_PEDIDO'
                ELSE N'EDEBITO_DIFERE_REVER_MANUAL'
            END AS comparacao_indiciaria
        FROM dbo.u_HcaPmPedidoLin l WITH (READCOMMITTED)
        LEFT JOIN bi_agg a
            ON a.LinhaOrd = l.LinhaOrd
        WHERE l.PedidoId = @PedidoId
        ORDER BY l.LinhaOrd;
    END
END

PRINT N'Nota E3: com AMBIGUO_MULTIPLAS_LINHAS_BI, edebito/qtt/ettdeb são MIN() só para amostra.';
GO

/*==============================================================================
  F) LEGADO / AMOSTRA ndos=67 — EDITAR @LegacyBostampInput
==============================================================================*/
DECLARE @LegacyBostampInput varchar(100) = NULL; -- <<< EDITAR (entrada; até 100)
DECLARE @LegacyBostamp varchar(25) = NULL;       -- pesquisa; só após validação
DECLARE @PrefixoAprovacao varchar(13) = 'HCA-PM-APROV-';
DECLARE @LegacyOk bit = 0;
DECLARE @CntBo67 int = 0;

PRINT N'=== F1. Amostra idem NÃO staff (origem_provavel = heurística de prefixo) ===';
IF OBJECT_ID(N'dbo.u_HcaPedidoMobileIdem', N'U') IS NULL
    PRINT N'AVISO F1: tabela inexistente.';
ELSE
    SELECT TOP (30)
        IdempotencyKey,
        NULLIF(LTRIM(RTRIM(bostamp)), N'') AS bostamp,
        obrano, boano, no AS cl_no, estab AS cl_estab, CreatedAt,
        CASE
            WHEN IdempotencyKey LIKE @PrefixoAprovacao + '%' THEN N'STAFF_APROVACAO'
            WHEN IdempotencyKey LIKE 'UAT-MOB-%' THEN N'TESTE_091b'
            ELSE N'LEGADO_OU_OUTRA'
        END AS origem_provavel
    FROM dbo.u_HcaPedidoMobileIdem WITH (READCOMMITTED)
    WHERE IdempotencyKey NOT LIKE @PrefixoAprovacao + '%'
    ORDER BY CreatedAt DESC;

PRINT N'=== F2. Dossier com ndos=67 confirmado; BI só se UM bo67 ===';
SET @LegacyOk = 0;
SET @LegacyBostamp = NULL;

IF @LegacyBostampInput IS NULL
    OR DATALENGTH(@LegacyBostampInput) = 0
    OR LEN(@LegacyBostampInput) = 0
    PRINT N'Defina @LegacyBostampInput.';
ELSE IF DATALENGTH(@LegacyBostampInput) <> LEN(@LegacyBostampInput)
    PRINT N'AVISO F2: espaços finais no input — não pesquisar.';
ELSE IF @LegacyBostampInput LIKE ' %'
    PRINT N'AVISO F2: espaço inicial no input — não pesquisar.';
ELSE IF LEN(@LegacyBostampInput) > 25 OR DATALENGTH(@LegacyBostampInput) > 25
    PRINT N'AVISO F2: comprimento >25 — não truncar nem pesquisar.';
ELSE IF OBJECT_ID(N'dbo.bo', N'U') IS NULL
    PRINT N'bo inexistente.';
ELSE
BEGIN
    SET @LegacyBostamp = CONVERT(varchar(25), @LegacyBostampInput);
    SET @LegacyOk = 1;
END

IF @LegacyOk = 1
BEGIN
    SELECT @CntBo67 = COUNT(*)
    FROM dbo.bo WITH (READCOMMITTED)
    WHERE NULLIF(LTRIM(RTRIM(bostamp)), N'') = @LegacyBostamp
      AND ndos = 67;

    SELECT
        @LegacyBostampInput AS LegacyBostampInput,
        @LegacyBostamp AS LegacyBostamp_validado,
        @CntBo67 AS qtd_bo67,
        CASE
            WHEN @CntBo67 = 0 THEN N'SEM_BO67'
            WHEN @CntBo67 = 1 THEN N'UM_BO67'
            ELSE N'AMBIGUO_MULTIPLOS_BO67'
        END AS nota;

    SELECT
        NULLIF(LTRIM(RTRIM(bo.bostamp)), N'') AS bostamp,
        bo.obrano, bo.boano, bo.ndos, bo.etotaldeb
    FROM dbo.bo bo WITH (READCOMMITTED)
    WHERE NULLIF(LTRIM(RTRIM(bo.bostamp)), N'') = @LegacyBostamp
      AND bo.ndos = 67;

    IF @CntBo67 = 0
        PRINT N'F2: sem bo ndos=67 — BI não apresentado.';
    ELSE IF @CntBo67 > 1
    BEGIN
        PRINT N'AVISO F2: AMBIGUO_MULTIPLOS_BO67 — BI NÃO apresentado como dossier único.';
    END
    ELSE IF OBJECT_ID(N'dbo.bi', N'U') IS NULL
        PRINT N'bi inexistente.';
    ELSE
    BEGIN
        SELECT
            LTRIM(RTRIM(bi.ref)) AS ref,
            bi.qtt,
            bi.edebito,
            bi.ettdeb,
            bi.iva,
            bi.lordem,
            NULLIF(LTRIM(RTRIM(bo.bostamp)), N'') AS bo_bostamp,
            bo.ndos AS bo_ndos_confirmado
        FROM dbo.bi bi WITH (READCOMMITTED)
        INNER JOIN dbo.bo bo WITH (READCOMMITTED)
            ON NULLIF(LTRIM(RTRIM(bo.bostamp)), N'') = NULLIF(LTRIM(RTRIM(bi.bostamp)), N'')
           AND bo.ndos = 67
        WHERE NULLIF(LTRIM(RTRIM(bi.bostamp)), N'') = @LegacyBostamp
        ORDER BY bi.lordem;

        PRINT N'Comparar bi.edebito com ST.epvN via CL.preco — MANUAL (este script não calcula).';
        PRINT N'ndos=67 confirmado no JOIN; não prova origem portal mobile.';
    END
END

PRINT N'=== F3. Amostra TOP 200 dossiers ndos=67 (1 linha por Bostamp normalizado) ===';
PRINT N'Dedupe: PARTITION BY NULLIF(LTRIM(RTRIM(bostamp)), N'''');';
PRINT N'ORDER BY dataobra DESC, obrano DESC, bostamp DESC.';
PRINT N'Se linhas 100% idênticas nesses campos, ROW_NUMBER pode ser não determinístico (ver A6b).';
PRINT N'Bostamp NULL/vazio/só espaços excluídos. Não é inventário completo.';
PRINT N'Esperado: com_pedido_interno + sem_pedido_interno = amostra_bo67 (zeros se amostra vazia).';

IF OBJECT_ID(N'dbo.bo', N'U') IS NULL
   OR OBJECT_ID(N'dbo.u_HcaPmPedido', N'U') IS NULL
    PRINT N'F3 saltado — objectos em falta.';
ELSE
BEGIN
    SELECT COUNT(*) AS bo67_com_bostamp_nulo_ou_vazio_excluidos_da_amostra
    FROM dbo.bo WITH (READCOMMITTED)
    WHERE ndos = 67
      AND NULLIF(LTRIM(RTRIM(bostamp)), N'') IS NULL;

    ;WITH ordered AS (
        SELECT
            NULLIF(LTRIM(RTRIM(bostamp)), N'') AS bs,
            dataobra,
            obrano,
            bostamp AS bostamp_bruto,
            ROW_NUMBER() OVER (
                PARTITION BY NULLIF(LTRIM(RTRIM(bostamp)), N'')
                ORDER BY dataobra DESC, obrano DESC, bostamp DESC
            ) AS rn_dup
        FROM dbo.bo WITH (READCOMMITTED)
        WHERE ndos = 67
          AND NULLIF(LTRIM(RTRIM(bostamp)), N'') IS NOT NULL
    ),
    dedup AS (
        SELECT bs, dataobra, obrano
        FROM ordered
        WHERE rn_dup = 1
    ),
    bo_sample AS (
        SELECT TOP (200) bs
        FROM dedup
        ORDER BY dataobra DESC, obrano DESC, bs DESC
    ),
    /* EXISTS no SELECT (não dentro de SUM) — evita Msg 130 */
    marcado AS (
        SELECT
            s.bs,
            CASE
                WHEN EXISTS (
                    SELECT 1
                    FROM dbo.u_HcaPmPedido p WITH (READCOMMITTED)
                    WHERE NULLIF(LTRIM(RTRIM(p.Bostamp)), N'') = s.bs
                ) THEN 1
                ELSE 0
            END AS tem_pedido_interno
        FROM bo_sample s
    )
    SELECT
        COUNT(*) AS amostra_bo67,
        ISNULL(SUM(tem_pedido_interno), 0) AS com_pedido_interno,
        ISNULL(SUM(1 - tem_pedido_interno), 0) AS sem_pedido_interno
    FROM marcado;
END

PRINT N'=== FIM diagnóstico read-only ===';
GO
GO


/* ========== 88 / 103_precheck_sp_mobile_edebito_readonly.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Pré-check READ-ONLY antes do script 100
-- Script: 103_precheck_sp_mobile_edebito_readonly.sql
--
-- Objetivo: avaliar se é seguro executar
--   sql/100_alter_sp_HCA_criar_pedido_mobile_edebito_opcional.sql
-- (DROP/recriação de dbo.HCA_PedidoMobileLinhaType + dbo.sp_HCA_criar_pedido_mobile)
--
-- READ-ONLY: SELECT, metadados (sys.*/dm_*), OBJECT_ID/TYPE_ID/COL_LENGTH,
-- PRINT, SET NOCOUNT ON.
-- PROIBIDO: CREATE/ALTER/DROP/TRUNCATE; GRANT/REVOKE/DENY;
-- INSERT/UPDATE/DELETE/MERGE; EXEC/EXECUTE de SPs de negócio.
--
-- Alinhado com verificações de:
--   102 (A1/A5/A7/A8), 091c / 093 / 100 (GRANT EXECUTE → portal_app).
-- Não substitui revisão humana nem janela de manutenção.
-- =============================================================================

SET NOCOUNT ON;
GO

PRINT N'=== 103 — Pré-check TYPE/SP mobile (antes do SQL 100) ===';
PRINT N'Só leitura. Não executa sp_HCA_criar_pedido_mobile.';
PRINT N'Esperado ANTES do 100 (pós-093): TVP com linha_ord, ref, qtt, cor — SEM edebito.';
PRINT N'Após 100: mesmas colunas + edebito numeric(19,6) NULL.';
GO

/*==============================================================================
  P1. Existência de objectos e principal portal_app
==============================================================================*/
PRINT N'=== P1. Existência TYPE / SP / portal_app ===';

SELECT
    CASE WHEN TYPE_ID(N'dbo.HCA_PedidoMobileLinhaType') IS NOT NULL
         THEN N'SIM' ELSE N'NÃO' END AS type_existe,
    CASE WHEN OBJECT_ID(N'dbo.sp_HCA_criar_pedido_mobile', N'P') IS NOT NULL
         THEN N'SIM' ELSE N'NÃO' END AS sp_existe,
    CASE WHEN EXISTS (
             SELECT 1 FROM sys.database_principals WHERE name = N'portal_app'
         ) THEN N'SIM' ELSE N'NÃO' END AS portal_app_existe;

PRINT N'Interpretação P1:';
PRINT N'  - TYPE ou SP ausentes: investigar baseline 091/093 antes do 100.';
PRINT N'  - portal_app ausente: o 100 salta GRANTs (PRINT aviso); app pode ficar sem EXECUTE.';
PRINT N'Impedimento: TYPE/SP em falta sem plano de recriar baseline.';
GO

/*==============================================================================
  P2. Estrutura atual do TYPE (ordem das colunas)
  Reutiliza o padrão 102 A5.
==============================================================================*/
PRINT N'=== P2. Colunas do TYPE HCA_PedidoMobileLinhaType (ordem column_id) ===';

IF TYPE_ID(N'dbo.HCA_PedidoMobileLinhaType') IS NULL
    PRINT N'TYPE inexistente — saltar P2.';
ELSE
BEGIN
    SELECT
        c.column_id,
        c.name AS coluna,
        ty.name AS tipo,
        c.max_length,
        c.precision,
        c.scale,
        c.is_nullable,
        OBJECT_DEFINITION(c.default_object_id) AS default_definition
    FROM sys.table_types tt
    JOIN sys.columns c ON c.object_id = tt.type_table_object_id
    JOIN sys.types ty ON c.user_type_id = ty.user_type_id
    WHERE tt.schema_id = SCHEMA_ID(N'dbo')
      AND tt.name = N'HCA_PedidoMobileLinhaType'
    ORDER BY c.column_id;

    SELECT
        CASE
            WHEN EXISTS (
                SELECT 1
                FROM sys.table_types tt
                JOIN sys.columns c ON c.object_id = tt.type_table_object_id
                WHERE tt.schema_id = SCHEMA_ID(N'dbo')
                  AND tt.name = N'HCA_PedidoMobileLinhaType'
                  AND c.name = N'edebito'
            ) THEN N'JA_TEM_EDEBITO — confirmar se 100 já foi aplicado; reexecutar 100 é DROP+CREATE de novo'
            WHEN EXISTS (
                SELECT 1
                FROM sys.table_types tt
                JOIN sys.columns c ON c.object_id = tt.type_table_object_id
                WHERE tt.schema_id = SCHEMA_ID(N'dbo')
                  AND tt.name = N'HCA_PedidoMobileLinhaType'
                  AND c.name = N'cor'
            ) THEN N'POS_093_SEM_EDEBITO — estado esperado antes do 100'
            ELSE N'SEM_COR — possível TYPE só 091; aplicar/confirmar 093 antes do 100'
        END AS diagnostico_estrutura_tvp;
END

PRINT N'Interpretação P2:';
PRINT N'  - Ordem esperada pós-093: 1 linha_ord, 2 ref, 3 qtt, 4 cor.';
PRINT N'  - 100 acrescenta 5 edebito NULL; não deve haver outras colunas inesperadas.';
PRINT N'Investigar: falta cor; colunas extra; edebito já presente (100 já corrido?).';
PRINT N'Impedimento: TYPE sem cor se o pré-requisito 093 não estiver aplicado.';
GO

/*==============================================================================
  P3. Dependências catalogadas do TYPE
==============================================================================*/
PRINT N'=== P3a. Referenciadores do TYPE (dm_sql_referencing_entities) ===';

IF TYPE_ID(N'dbo.HCA_PedidoMobileLinhaType') IS NULL
    PRINT N'TYPE inexistente — saltar P3a.';
ELSE
BEGIN
    SELECT
        referencing_schema_name,
        referencing_entity_name,
        referencing_id,
        referencing_class_desc,
        is_caller_dependent
    FROM sys.dm_sql_referencing_entities(
        N'dbo.HCA_PedidoMobileLinhaType',
        N'TYPE'
    )
    ORDER BY referencing_schema_name, referencing_entity_name;

    SELECT COUNT(*) AS qtd_referenciadores_type
    FROM sys.dm_sql_referencing_entities(
        N'dbo.HCA_PedidoMobileLinhaType',
        N'TYPE'
    );
END

PRINT N'=== P3b. sql_expression_dependencies → TYPE (quando disponível) ===';

IF TYPE_ID(N'dbo.HCA_PedidoMobileLinhaType') IS NULL
    PRINT N'TYPE inexistente — saltar P3b.';
ELSE
    SELECT
        OBJECT_SCHEMA_NAME(d.referencing_id) AS referencing_schema,
        OBJECT_NAME(d.referencing_id) AS referencing_entity,
        o.type_desc AS referencing_type,
        d.referenced_entity_name,
        d.referenced_class_desc
    FROM sys.sql_expression_dependencies d
    LEFT JOIN sys.objects o ON o.object_id = d.referencing_id
    WHERE d.referenced_entity_name = N'HCA_PedidoMobileLinhaType'
    ORDER BY referencing_schema, referencing_entity;

PRINT N'Interpretação P3:';
PRINT N'  - Esperado: apenas sp_HCA_criar_pedido_mobile (o 100 faz DROP da SP antes do TYPE).';
PRINT N'  - Qualquer OUTRO objeto (outra SP, função, trigger, etc.): IMPEDIMENTO até analisar.';
PRINT N'Limitação: DMVs não listam clientes .NET, jobs externos, nem SQL dinâmico ad-hoc.';
GO

/*==============================================================================
  P4. Dependências catalogadas da SP
==============================================================================*/
PRINT N'=== P4a. Quem referencia a SP ===';

IF OBJECT_ID(N'dbo.sp_HCA_criar_pedido_mobile', N'P') IS NULL
    PRINT N'SP inexistente — saltar P4a.';
ELSE
    SELECT
        referencing_schema_name,
        referencing_entity_name,
        referencing_class_desc,
        is_caller_dependent
    FROM sys.dm_sql_referencing_entities(
        N'dbo.sp_HCA_criar_pedido_mobile',
        N'OBJECT'
    )
    ORDER BY referencing_schema_name, referencing_entity_name;

PRINT N'=== P4b. O que a SP referencia (amostra de dependências) ===';

IF OBJECT_ID(N'dbo.sp_HCA_criar_pedido_mobile', N'P') IS NULL
    PRINT N'SP inexistente — saltar P4b.';
ELSE
    SELECT
        referenced_schema_name,
        referenced_entity_name,
        referenced_class_desc,
        is_caller_dependent,
        is_ambiguous
    FROM sys.dm_sql_referenced_entities(
        N'dbo.sp_HCA_criar_pedido_mobile',
        N'OBJECT'
    )
    ORDER BY referenced_class_desc, referenced_schema_name, referenced_entity_name;

PRINT N'Interpretação P4:';
PRINT N'  - P4a com outras SPs/jobs a chamar esta SP: coordenar janela (não bloqueia DROP por si).';
PRINT N'  - P4b: contexto (bo/bi/st/cl/idem); falhas aqui são informativas, não impedem o 100.';
PRINT N'Limitação: chamadas só via app/.NET não aparecem nestas DMVs.';
GO

/*==============================================================================
  P5. Permissões explícitas TYPE + SP (GRANT e DENY)
  Padrão semelhante ao 102 A8, alargado a todos os grantees.
==============================================================================*/
PRINT N'=== P5a. Permissões na SP (class = 1 OBJECT) ===';

IF OBJECT_ID(N'dbo.sp_HCA_criar_pedido_mobile', N'P') IS NULL
    PRINT N'SP inexistente — saltar P5a.';
ELSE
    SELECT
        dp.name AS grantee,
        dp.type_desc AS grantee_type,
        perm.permission_name,
        perm.state_desc,  -- GRANT / DENY / GRANT_WITH_GRANT_OPTION
        OBJECT_SCHEMA_NAME(o.object_id) + N'.' + o.name AS objeto
    FROM sys.database_permissions perm
    JOIN sys.database_principals dp ON perm.grantee_principal_id = dp.principal_id
    JOIN sys.objects o ON perm.major_id = o.object_id AND perm.class = 1
    WHERE o.object_id = OBJECT_ID(N'dbo.sp_HCA_criar_pedido_mobile')
    ORDER BY dp.name, perm.permission_name, perm.state_desc;

PRINT N'=== P5b. Permissões no TYPE (class = 6 TYPE) ===';

IF TYPE_ID(N'dbo.HCA_PedidoMobileLinhaType') IS NULL
    PRINT N'TYPE inexistente — saltar P5b.';
ELSE
    SELECT
        dp.name AS grantee,
        dp.type_desc AS grantee_type,
        perm.permission_name,
        perm.state_desc,
        SCHEMA_NAME(tt.schema_id) + N'.' + tt.name AS tipo_tvp
    FROM sys.database_permissions perm
    JOIN sys.database_principals dp ON perm.grantee_principal_id = dp.principal_id
    JOIN sys.types tt ON perm.major_id = tt.user_type_id AND perm.class = 6
    WHERE tt.user_type_id = TYPE_ID(N'dbo.HCA_PedidoMobileLinhaType')
    ORDER BY dp.name, perm.permission_name, perm.state_desc;

PRINT N'=== P5c. Snapshot: grantees ≠ portal_app (a repor manualmente após 100) ===';

SELECT
    N'SP' AS alvo,
    dp.name AS grantee,
    perm.permission_name,
    perm.state_desc
FROM sys.database_permissions perm
JOIN sys.database_principals dp ON perm.grantee_principal_id = dp.principal_id
JOIN sys.objects o ON perm.major_id = o.object_id AND perm.class = 1
WHERE o.object_id = OBJECT_ID(N'dbo.sp_HCA_criar_pedido_mobile')
  AND dp.name <> N'portal_app'
UNION ALL
SELECT
    N'TYPE' AS alvo,
    dp.name AS grantee,
    perm.permission_name,
    perm.state_desc
FROM sys.database_permissions perm
JOIN sys.database_principals dp ON perm.grantee_principal_id = dp.principal_id
JOIN sys.types tt ON perm.major_id = tt.user_type_id AND perm.class = 6
WHERE tt.user_type_id = TYPE_ID(N'dbo.HCA_PedidoMobileLinhaType')
  AND dp.name <> N'portal_app'
ORDER BY alvo, grantee;

PRINT N'Interpretação P5:';
PRINT N'  - Repo (091c/093/100) só documenta GRANT EXECUTE a portal_app.';
PRINT N'  - 100 reaplica EXECUTE TYPE+SP a portal_app; NÃO restaura outros grantees.';
PRINT N'  - DENY presente: investigar antes (pode bloquear a app mesmo com GRANT).';
PRINT N'  - P5c com linhas: COPIAR e planear re-GRANT após 100.';
PRINT N'Impedimento: DENY inesperado em portal_app; grantees críticos em P5c sem plano de reposição.';
PRINT N'Limitação: permissões via role membership indireta podem não aparecer como GRANT no objeto.';
GO

/*==============================================================================
  P6. Membership portal_app (contexto; não prova effective permissions)
==============================================================================*/
PRINT N'=== P6. portal_app — existência e roles ===';

IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
    PRINT N'Principal portal_app inexistente.';
ELSE
BEGIN
    SELECT
        dp.name,
        dp.type_desc,
        dp.authentication_type_desc,
        dp.default_schema_name
    FROM sys.database_principals dp
    WHERE dp.name = N'portal_app';

    SELECT r.name AS role_name, m.name AS member_name
    FROM sys.database_role_members drm
    JOIN sys.database_principals r ON drm.role_principal_id = r.principal_id
    JOIN sys.database_principals m ON drm.member_principal_id = m.principal_id
    WHERE m.name = N'portal_app';
END

PRINT N'Interpretação P6: roles vazias são possíveis; EXECUTE explícito (P5) é o que o 100 restaura.';
GO

/*==============================================================================
  P7. Execuções atualmente visíveis da SP (dm_exec_requests)
  Pode falhar ou devolver vazio sem VIEW SERVER STATE / permissões adequadas.
==============================================================================*/
PRINT N'=== P7. Pedidos em execução que referem a SP (melhor esforço) ===';

BEGIN TRY
    SELECT
        r.session_id,
        r.status,
        r.command,
        r.cpu_time,
        r.total_elapsed_time,
        r.blocking_session_id,
        DB_NAME(r.database_id) AS database_name,
        SUBSTRING(t.text, 1, 400) AS sql_text_prefix
    FROM sys.dm_exec_requests r
    CROSS APPLY sys.dm_exec_sql_text(r.sql_handle) t
    WHERE t.text LIKE N'%sp_HCA_criar_pedido_mobile%'
      AND t.text NOT LIKE N'%103_precheck%'
    ORDER BY r.total_elapsed_time DESC;

    PRINT N'Interpretação P7: qualquer linha = SP/batch relacionado ativo — ADIAR 100 até terminar.';
END TRY
BEGIN CATCH
    PRINT N'AVISO P7: não foi possível consultar dm_exec_requests/sql_text.';
    PRINT N'Erro: ' + ERROR_MESSAGE();
    PRINT N'Limitação: sem VIEW SERVER STATE (ou equivalente) esta verificação não é fiável.';
    PRINT N'Nesse caso: confirmar janela de manutenção / ausência de tráfego portal por outro meio.';
END CATCH
GO

/*==============================================================================
  P8. Síntese orientadora (mensagens; não substitui análise das grelhas)
==============================================================================*/
PRINT N'=== P8. Critérios antes de executar o SQL 100 ===';
PRINT N'PROSSEGUIR tipicamente se:';
PRINT N'  - TYPE pós-093 (tem cor, sem edebito) OU já tem edebito e se aceita re-DROP;';
PRINT N'  - P3: só sp_HCA_criar_pedido_mobile referencia o TYPE (ou zero após DROP SP);';
PRINT N'  - P5c vazio OU lista de grants extra documentada para repor;';
PRINT N'  - P7 sem sessões ativas;';
PRINT N'  - portal_app existe (senão planear GRANT manual).';
PRINT N'NÃO PROSSEGUIR / INVESTIGAR se:';
PRINT N'  - Outro objeto além da SP referencia o TYPE;';
PRINT N'  - DENY em portal_app;';
PRINT N'  - TYPE sem cor (093 em falta);';
PRINT N'  - Execuções ativas da SP.';
PRINT N'=== FIM 103 pré-check read-only ===';
GO
GO


/* ========== 89 / 104_doc_estados_operacionais_pedidos_mobile.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Pedidos Mobile: estados operacionais pós-aprovação
-- Script: 104_doc_estados_operacionais_pedidos_mobile.sql
-- NÃO altera schema. Documentação + verificação de leitura.
--
-- Semântica (EstadoInterno varchar existente — sem CHECK):
--   recebido / em_analise     → pendente (preços / rejeição)
--   em_aprovacao              → claim antes da SP BO67
--   em_separacao              → dossier PHC ligado; em separação (preferido pós-aprovação)
--   integrado                 → legado equivalente a em_separacao (ainda listado)
--   pronto_levantamento       → separado; aguarda levantamento do cliente
--   concluido                 → processo terminado
--   rejeitado / cancelado     → terminais
-- =============================================================================

SET NOCOUNT ON;
GO

IF OBJECT_ID(N'dbo.u_HcaPmPedido', N'U') IS NULL
BEGIN
    RAISERROR(N'u_HcaPmPedido em falta — aplicar 096 primeiro.', 16, 1);
    RETURN;
END
GO

PRINT N'OK: 104 — documentação estados operacionais.';
PRINT N'Valores: recebido | em_analise | em_aprovacao | em_separacao | integrado | pronto_levantamento | concluido | rejeitado | cancelado';
GO
GO


/* ========== 90 / 105_grant_delete_u_HcaPmPedidoLin.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Pedidos Mobile staff: editar linhas (qtt/add/remove)
-- Script: 105_grant_delete_u_HcaPmPedidoLin.sql
-- Pré-requisito: 096b + 096c (+ 099 recomendado)
-- NÃO executar automaticamente pelo deploy — aplicar em UAT/SSMS.
--
-- Motivo: PUT /api/v1/staff/pedidos-mobile/{id}/linhas substitui o conjunto de
-- linhas com DELETE + INSERT. 096c/099 só concederam SELECT/INSERT/UPDATE.
-- Sem DELETE, o gravar falha com erro genérico 500 (SqlException 229).
-- =============================================================================

SET NOCOUNT ON;
GO

IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
BEGIN
    PRINT N'AVISO: user portal_app inexistente — saltar GRANT 105.';
END
ELSE IF OBJECT_ID(N'dbo.u_HcaPmPedidoLin', N'U') IS NULL
BEGIN
    RAISERROR(N'u_HcaPmPedidoLin em falta — aplicar 096b primeiro.', 16, 1);
END
ELSE
BEGIN
    GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.u_HcaPmPedidoLin TO [portal_app];
    PRINT N'OK: 105 — GRANT DELETE (e reafirma SELECT/INSERT/UPDATE) em u_HcaPmPedidoLin → portal_app.';
END
GO
GO


/* ========== 91 / 106_alter_sp_HCA_prev_entrada_seed_qtd_encomendas.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 106_alter_sp_HCA_prev_entrada_seed_qtd_encomendas.sql
-- Ambiente: UAT primeiro; Produção com autorização
-- Pré-requisito: 079 (criar seed), 081 (atualizar linhas)
-- =============================================================================
-- QuantidadePrevista no seed = SUM do restante das encomendas abertas (Ref+Cor):
--   SUM( ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2 )
-- Mesmo universo: ndos=1, fechada=0, dataobra no período, u_dispPort=1, restante > 0.
--
-- sp_HCA_prev_entrada_criar: seed com essa soma (já não 0).
-- sp_HCA_prev_entrada_atualizar_linhas:
--   - novas linhas: soma;
--   - existentes com QuantidadePrevista = 0: actualizar para a soma;
--   - existentes com quantidade > 0: intactas.
-- =============================================================================

SET NOCOUNT ON;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_criar
    @dataInicio date,
    @dataFim    date,
    @usrlogin   nvarchar(100),
    @id         uniqueidentifier OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @dataInicio IS NULL OR @dataFim IS NULL
    BEGIN
        RAISERROR(N'Data início e data fim são obrigatórias.', 16, 1);
        RETURN;
    END;

    IF @dataInicio > @dataFim
    BEGIN
        RAISERROR(N'A data de início não pode ser posterior à data de fim.', 16, 1);
        RETURN;
    END;

    BEGIN TRAN;

    IF EXISTS (
        SELECT 1
        FROM dbo.u_HcaPrevEntrada WITH (UPDLOCK, HOLDLOCK)
        WHERE Fechada = 0
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'Já existe uma previsão aberta. Feche-a antes de criar outra.', 16, 1);
        RETURN;
    END;

    IF EXISTS (
        SELECT 1
        FROM dbo.u_HcaPrevEntrada WITH (UPDLOCK, HOLDLOCK)
        WHERE DataInicio <= @dataFim
          AND DataFim >= @dataInicio
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'Já existe uma previsão com período sobreposto a estas datas.', 16, 1);
        RETURN;
    END;

    DECLARE @out TABLE (Id uniqueidentifier NOT NULL);

    INSERT INTO dbo.u_HcaPrevEntrada (
        DataInicio,
        DataFim,
        CriadoEm,
        CriadoPor,
        Fechada,
        FechadaEm,
        FechadaPor
    )
    OUTPUT inserted.Id INTO @out
    VALUES (
        @dataInicio,
        @dataFim,
        SYSUTCDATETIME(),
        LEFT(LTRIM(RTRIM(ISNULL(@usrlogin, N''))), 100),
        0,
        NULL,
        NULL
    );

    SELECT @id = Id FROM @out;

    /* Seed: Ref + Cor com soma do restante das encomendas abertas no período. */
    INSERT INTO dbo.u_HcaPrevEntradaLin (PrevisaoId, Ref, Cor, QuantidadePrevista)
    SELECT
        @id,
        LEFT(LTRIM(RTRIM(bi.ref)), 18),
        ISNULL(bi.u_cor, N''),
        SUM(ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2)
    FROM dbo.bi bi WITH (NOLOCK)
    INNER JOIN dbo.bo bo WITH (NOLOCK)
        ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    INNER JOIN dbo.stobs o WITH (NOLOCK)
        ON LTRIM(RTRIM(o.ref)) COLLATE DATABASE_DEFAULT
         = LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
    WHERE bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0
      AND CAST(bo.dataobra AS date) >= @dataInicio
      AND CAST(bo.dataobra AS date) <= @dataFim
      AND CAST(ISNULL(o.u_dispPort, 0) AS bit) = 1
      AND LTRIM(RTRIM(ISNULL(bi.ref, N''))) <> N''
      AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0
    GROUP BY
        LEFT(LTRIM(RTRIM(bi.ref)), 18),
        ISNULL(bi.u_cor, N'');

    COMMIT TRAN;

    SELECT
        @id AS Id,
        @dataInicio AS DataInicio,
        @dataFim AS DataFim,
        CAST(0 AS bit) AS Fechada,
        CAST(NULL AS datetime2(0)) AS FechadaEm,
        CAST(N'' AS nvarchar(100)) AS FechadaPor;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_atualizar_linhas
    @id       uniqueidentifier,
    @usrlogin nvarchar(100)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    DECLARE
        @fechada bit,
        @dataInicio date,
        @dataFim date,
        @adicionadas int = 0;

    SELECT
        @fechada = Fechada,
        @dataInicio = DataInicio,
        @dataFim = DataFim
    FROM dbo.u_HcaPrevEntrada WITH (UPDLOCK, ROWLOCK)
    WHERE Id = @id;

    IF @fechada IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Previsão não encontrada.', 16, 1);
        RETURN;
    END;

    IF @fechada = 1
    BEGIN
        ROLLBACK;
        RAISERROR(N'Previsão fechada: não pode ser actualizada.', 16, 1);
        RETURN;
    END;

    ;WITH candidatos AS (
        SELECT
            LEFT(LTRIM(RTRIM(bi.ref)), 18) AS Ref,
            ISNULL(bi.u_cor, N'') AS Cor,
            SUM(ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) AS QuantidadePrevista
        FROM dbo.bi bi WITH (NOLOCK)
        INNER JOIN dbo.bo bo WITH (NOLOCK)
            ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
        LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        INNER JOIN dbo.stobs o WITH (NOLOCK)
            ON LTRIM(RTRIM(o.ref)) COLLATE DATABASE_DEFAULT
             = LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
        WHERE bo.ndos = 1
          AND ISNULL(bo.fechada, 0) = 0
          AND CAST(bo.dataobra AS date) >= @dataInicio
          AND CAST(bo.dataobra AS date) <= @dataFim
          AND CAST(ISNULL(o.u_dispPort, 0) AS bit) = 1
          AND LTRIM(RTRIM(ISNULL(bi.ref, N''))) <> N''
          AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0
        GROUP BY
            LEFT(LTRIM(RTRIM(bi.ref)), 18),
            ISNULL(bi.u_cor, N'')
    )
    INSERT INTO dbo.u_HcaPrevEntradaLin (PrevisaoId, Ref, Cor, QuantidadePrevista)
    SELECT
        @id,
        c.Ref,
        c.Cor,
        c.QuantidadePrevista
    FROM candidatos c
    WHERE NOT EXISTS (
        SELECT 1
        FROM dbo.u_HcaPrevEntradaLin l WITH (UPDLOCK, HOLDLOCK)
        WHERE l.PrevisaoId = @id
          AND LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT
              = c.Ref COLLATE DATABASE_DEFAULT
          AND l.Cor COLLATE DATABASE_DEFAULT = c.Cor COLLATE DATABASE_DEFAULT
    );

    SET @adicionadas = @@ROWCOUNT;

    /* Linhas ainda a 0: alinhar à soma actual das encomendas (não tocar qty > 0). */
    ;WITH candidatos AS (
        SELECT
            LEFT(LTRIM(RTRIM(bi.ref)), 18) AS Ref,
            ISNULL(bi.u_cor, N'') AS Cor,
            SUM(ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) AS QuantidadePrevista
        FROM dbo.bi bi WITH (NOLOCK)
        INNER JOIN dbo.bo bo WITH (NOLOCK)
            ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
        LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        INNER JOIN dbo.stobs o WITH (NOLOCK)
            ON LTRIM(RTRIM(o.ref)) COLLATE DATABASE_DEFAULT
             = LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
        WHERE bo.ndos = 1
          AND ISNULL(bo.fechada, 0) = 0
          AND CAST(bo.dataobra AS date) >= @dataInicio
          AND CAST(bo.dataobra AS date) <= @dataFim
          AND CAST(ISNULL(o.u_dispPort, 0) AS bit) = 1
          AND LTRIM(RTRIM(ISNULL(bi.ref, N''))) <> N''
          AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0
        GROUP BY
            LEFT(LTRIM(RTRIM(bi.ref)), 18),
            ISNULL(bi.u_cor, N'')
    )
    UPDATE l
    SET QuantidadePrevista = c.QuantidadePrevista
    FROM dbo.u_HcaPrevEntradaLin l
    INNER JOIN candidatos c
        ON LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT = c.Ref COLLATE DATABASE_DEFAULT
       AND l.Cor COLLATE DATABASE_DEFAULT = c.Cor COLLATE DATABASE_DEFAULT
    WHERE l.PrevisaoId = @id
      AND l.QuantidadePrevista = 0;

    UPDATE dbo.u_HcaPrevEntrada
    SET AlteradoEm = SYSUTCDATETIME(),
        AlteradoPor = LEFT(LTRIM(RTRIM(ISNULL(@usrlogin, N''))), 100)
    WHERE Id = @id;

    COMMIT TRAN;

    /* 1º RS: número de linhas novas (contrato UI inalterado). */
    SELECT @adicionadas AS LinhasAdicionadas;

    EXEC dbo.sp_HCA_prev_entrada_obter @id = @id;
END;
GO

IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
BEGIN
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_criar TO [portal_app];
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_atualizar_linhas TO [portal_app];
END
GO

PRINT N'OK: 106 — seed QuantidadePrevista = soma restante encomendas; actualizar linhas a 0.';
GO
GO


/* ========== 92 / 107_alter_prev_entrada_continua.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 107_alter_prev_entrada_continua.sql
-- Ambiente: UAT primeiro; Produção com autorização
-- Pré-requisito: 085 (obter perf), 106 (seed qtd encomendas)
-- =============================================================================
-- Previsão contínua (sem períodos):
--   - Uma única previsão aberta (livro contínuo Ref + Cor + QuantidadePrevista)
--   - Editável a qualquer momento; fecho desactivado
--   - Disponibilidade = Previsto − Alocado (inalterado; ver obter / queries Portal)
--   - Sugestão automática só a partir de encomendas cliente (ndos=1) abertas
--     com restante > 0 e u_dispPort=1 — SEM filtro de datas, SEM stock físico,
--     SEM encomendas a fornecedor
-- =============================================================================

SET NOCOUNT ON;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* ---------- Cutover: consolidar num único livro aberto ---------- */
BEGIN TRAN;

DECLARE
    @continuaId uniqueidentifier,
    @continuaIdStr varchar(50);

/* Preferir a aberta mais antiga; se nenhuma, a mais recente (reabrir). */
SELECT TOP (1) @continuaId = p.Id
FROM dbo.u_HcaPrevEntrada p WITH (UPDLOCK, HOLDLOCK)
WHERE ISNULL(p.Fechada, 0) = 0
ORDER BY p.DataInicio ASC, p.CriadoEm ASC;

IF @continuaId IS NULL
BEGIN
    SELECT TOP (1) @continuaId = p.Id
    FROM dbo.u_HcaPrevEntrada p WITH (UPDLOCK, HOLDLOCK)
    ORDER BY p.CriadoEm DESC, p.DataInicio DESC;
END;

IF @continuaId IS NULL
BEGIN
    DECLARE @outNew TABLE (Id uniqueidentifier NOT NULL);

    INSERT INTO dbo.u_HcaPrevEntrada (
        DataInicio,
        DataFim,
        CriadoEm,
        CriadoPor,
        Fechada,
        FechadaEm,
        FechadaPor
    )
    OUTPUT inserted.Id INTO @outNew
    VALUES (
        CAST('19000101' AS date),
        CAST('99991231' AS date),
        SYSUTCDATETIME(),
        N'system:107-continua',
        0,
        NULL,
        NULL
    );

    SELECT @continuaId = Id FROM @outNew;
END;

SET @continuaIdStr = CONVERT(varchar(50), @continuaId);

/* Reabrir e marcar datas sentinela (compat schema; sem significado de período). */
UPDATE dbo.u_HcaPrevEntrada
SET Fechada = 0,
    FechadaEm = NULL,
    FechadaPor = NULL,
    DataInicio = CAST('19000101' AS date),
    DataFim = CAST('99991231' AS date),
    AlteradoEm = SYSUTCDATETIME(),
    AlteradoPor = N'system:107-continua'
WHERE Id = @continuaId;

/* Fundir linhas de outras previsões (não sobrescrever Ref+Cor já existentes). */
INSERT INTO dbo.u_HcaPrevEntradaLin (PrevisaoId, Ref, Cor, QuantidadePrevista)
SELECT
    @continuaId,
    LEFT(LTRIM(RTRIM(src.Ref)), 18),
    src.Cor,
    src.QuantidadePrevista
FROM (
    SELECT
        LTRIM(RTRIM(l.Ref)) AS Ref,
        l.Cor,
        MAX(l.QuantidadePrevista) AS QuantidadePrevista
    FROM dbo.u_HcaPrevEntradaLin l WITH (UPDLOCK, HOLDLOCK)
    WHERE l.PrevisaoId <> @continuaId
    GROUP BY LTRIM(RTRIM(l.Ref)), l.Cor
) src
WHERE NOT EXISTS (
    SELECT 1
    FROM dbo.u_HcaPrevEntradaLin x WITH (UPDLOCK, HOLDLOCK)
    WHERE x.PrevisaoId = @continuaId
      AND LTRIM(RTRIM(x.Ref)) COLLATE DATABASE_DEFAULT
          = src.Ref COLLATE DATABASE_DEFAULT
      AND x.Cor COLLATE DATABASE_DEFAULT = src.Cor COLLATE DATABASE_DEFAULT
);

/* Remapear autorizações (u_prevId) das previsões antigas para o livro contínuo. */
UPDATE bi2
SET u_prevId = @continuaIdStr
FROM dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
INNER JOIN dbo.u_HcaPrevEntrada p WITH (NOLOCK)
    ON LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))) COLLATE DATABASE_DEFAULT
       = CONVERT(varchar(50), p.Id) COLLATE DATABASE_DEFAULT
WHERE p.Id <> @continuaId
  AND LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))) <> N'';

/* Fechar cabeçalhos históricos (só leitura residual; UI deixa de os usar). */
UPDATE dbo.u_HcaPrevEntrada
SET Fechada = 1,
    FechadaEm = ISNULL(FechadaEm, SYSUTCDATETIME()),
    FechadaPor = ISNULL(NULLIF(LTRIM(RTRIM(FechadaPor)), N''), N'system:107-continua'),
    AlteradoEm = SYSUTCDATETIME(),
    AlteradoPor = N'system:107-continua'
WHERE Id <> @continuaId
  AND ISNULL(Fechada, 0) = 0;

COMMIT TRAN;
GO

/* ---------- garantir: devolve (cria se preciso) o livro contínuo ---------- */
CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_garantir
    @usrlogin nvarchar(100),
    @id       uniqueidentifier OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    SELECT TOP (1) @id = p.Id
    FROM dbo.u_HcaPrevEntrada p WITH (UPDLOCK, HOLDLOCK)
    WHERE ISNULL(p.Fechada, 0) = 0
    ORDER BY p.DataInicio ASC, p.CriadoEm ASC;

    IF @id IS NOT NULL
    BEGIN
        COMMIT TRAN;
        SELECT
            @id AS Id,
            CAST('19000101' AS date) AS DataInicio,
            CAST('99991231' AS date) AS DataFim,
            CAST(0 AS bit) AS Fechada,
            CAST(NULL AS datetime2(0)) AS FechadaEm,
            CAST(N'' AS nvarchar(100)) AS FechadaPor;
        RETURN;
    END;

    DECLARE @out TABLE (Id uniqueidentifier NOT NULL);

    INSERT INTO dbo.u_HcaPrevEntrada (
        DataInicio,
        DataFim,
        CriadoEm,
        CriadoPor,
        Fechada,
        FechadaEm,
        FechadaPor
    )
    OUTPUT inserted.Id INTO @out
    VALUES (
        CAST('19000101' AS date),
        CAST('99991231' AS date),
        SYSUTCDATETIME(),
        LEFT(LTRIM(RTRIM(ISNULL(@usrlogin, N''))), 100),
        0,
        NULL,
        NULL
    );

    SELECT @id = Id FROM @out;

    /* Seed: todas as encomendas cliente abertas (sem filtro de datas). */
    INSERT INTO dbo.u_HcaPrevEntradaLin (PrevisaoId, Ref, Cor, QuantidadePrevista)
    SELECT
        @id,
        LEFT(LTRIM(RTRIM(bi.ref)), 18),
        ISNULL(bi.u_cor, N''),
        SUM(ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2)
    FROM dbo.bi bi WITH (NOLOCK)
    INNER JOIN dbo.bo bo WITH (NOLOCK)
        ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    INNER JOIN dbo.stobs o WITH (NOLOCK)
        ON LTRIM(RTRIM(o.ref)) COLLATE DATABASE_DEFAULT
         = LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
    WHERE bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0
      AND CAST(ISNULL(o.u_dispPort, 0) AS bit) = 1
      AND LTRIM(RTRIM(ISNULL(bi.ref, N''))) <> N''
      AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0
    GROUP BY
        LEFT(LTRIM(RTRIM(bi.ref)), 18),
        ISNULL(bi.u_cor, N'');

    COMMIT TRAN;

    SELECT
        @id AS Id,
        CAST('19000101' AS date) AS DataInicio,
        CAST('99991231' AS date) AS DataFim,
        CAST(0 AS bit) AS Fechada,
        CAST(NULL AS datetime2(0)) AS FechadaEm,
        CAST(N'' AS nvarchar(100)) AS FechadaPor;
END;
GO

/* ---------- criar: compat API — ignora datas; delega em garantir ---------- */
CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_criar
    @dataInicio date = NULL, -- legado; ignorado (modelo contínuo)
    @dataFim    date = NULL, -- legado; ignorado (modelo contínuo)
    @usrlogin   nvarchar(100),
    @id         uniqueidentifier OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    /* Evitar warning de parâmetros legados não usados. */
    SET @dataInicio = @dataInicio;
    SET @dataFim = @dataFim;

    EXEC dbo.sp_HCA_prev_entrada_garantir
        @usrlogin = @usrlogin,
        @id = @id OUTPUT;
END;
GO

/* ---------- guardar: só linhas; sem datas; sempre editável se aberta ---------- */
CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_guardar
    @id         uniqueidentifier,
    @usrlogin   nvarchar(100),
    @linhas     nvarchar(max), -- JSON: [{"ref":"…","cor":"…","quantidadePrevista":0}]
    @dataInicio date = NULL,   -- legado; ignorado
    @dataFim    date = NULL    -- legado; ignorado
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @dataInicio = @dataInicio;
    SET @dataFim = @dataFim;

    BEGIN TRAN;

    DECLARE @fechada bit;

    SELECT @fechada = Fechada
    FROM dbo.u_HcaPrevEntrada WITH (UPDLOCK, HOLDLOCK)
    WHERE Id = @id;

    IF @fechada IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Previsão não encontrada.', 16, 1);
        RETURN;
    END;

    IF @fechada = 1
    BEGIN
        ROLLBACK;
        RAISERROR(N'Previsão fechada: não pode ser alterada. Use o livro contínuo aberto.', 16, 1);
        RETURN;
    END;

    UPDATE dbo.u_HcaPrevEntrada
    SET AlteradoEm = SYSUTCDATETIME(),
        AlteradoPor = LEFT(LTRIM(RTRIM(ISNULL(@usrlogin, N''))), 100)
    WHERE Id = @id;

    DELETE FROM dbo.u_HcaPrevEntradaLin WHERE PrevisaoId = @id;

    IF @linhas IS NOT NULL AND LTRIM(RTRIM(@linhas)) <> N'' AND LTRIM(RTRIM(@linhas)) <> N'[]'
    BEGIN
        ;WITH src AS (
            SELECT
                LTRIM(RTRIM(j.ref)) AS Ref,
                ISNULL(j.cor, '') AS Cor,
                CAST(j.quantidadePrevista AS numeric(16, 2)) AS QuantidadePrevista
            FROM OPENJSON(@linhas)
            WITH (
                ref nvarchar(40) '$.ref',
                cor nvarchar(100) '$.cor',
                quantidadePrevista float '$.quantidadePrevista'
            ) j
        ),
        dedup AS (
            SELECT
                Ref,
                Cor,
                QuantidadePrevista,
                ROW_NUMBER() OVER (
                    PARTITION BY Ref, Cor
                    ORDER BY (SELECT NULL)
                ) AS rn
            FROM src
            WHERE Ref <> N''
        )
        INSERT INTO dbo.u_HcaPrevEntradaLin (PrevisaoId, Ref, Cor, QuantidadePrevista)
        SELECT
            @id,
            LEFT(d.Ref, 18),
            LEFT(d.Cor, 100),
            CASE WHEN d.QuantidadePrevista < 0 THEN 0 ELSE d.QuantidadePrevista END
        FROM dedup d
        WHERE d.rn = 1
          AND EXISTS (
              SELECT 1
              FROM dbo.stobs o WITH (NOLOCK)
              WHERE LTRIM(RTRIM(o.ref)) = d.Ref
                AND CAST(ISNULL(o.u_dispPort, 0) AS bit) = 1
          );
    END;

    COMMIT TRAN;

    EXEC dbo.sp_HCA_prev_entrada_obter @id = @id;
END;
GO

/* ---------- actualizar linhas: encomendas abertas sem filtro de datas ---------- */
CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_atualizar_linhas
    @id       uniqueidentifier,
    @usrlogin nvarchar(100)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    DECLARE
        @fechada bit,
        @adicionadas int = 0;

    SELECT @fechada = Fechada
    FROM dbo.u_HcaPrevEntrada WITH (UPDLOCK, ROWLOCK)
    WHERE Id = @id;

    IF @fechada IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Previsão não encontrada.', 16, 1);
        RETURN;
    END;

    IF @fechada = 1
    BEGIN
        ROLLBACK;
        RAISERROR(N'Previsão fechada: não pode ser actualizada.', 16, 1);
        RETURN;
    END;

    ;WITH candidatos AS (
        SELECT
            LEFT(LTRIM(RTRIM(bi.ref)), 18) AS Ref,
            ISNULL(bi.u_cor, N'') AS Cor,
            SUM(ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) AS QuantidadePrevista
        FROM dbo.bi bi WITH (NOLOCK)
        INNER JOIN dbo.bo bo WITH (NOLOCK)
            ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
        LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        INNER JOIN dbo.stobs o WITH (NOLOCK)
            ON LTRIM(RTRIM(o.ref)) COLLATE DATABASE_DEFAULT
             = LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
        WHERE bo.ndos = 1
          AND ISNULL(bo.fechada, 0) = 0
          AND CAST(ISNULL(o.u_dispPort, 0) AS bit) = 1
          AND LTRIM(RTRIM(ISNULL(bi.ref, N''))) <> N''
          AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0
        GROUP BY
            LEFT(LTRIM(RTRIM(bi.ref)), 18),
            ISNULL(bi.u_cor, N'')
    )
    INSERT INTO dbo.u_HcaPrevEntradaLin (PrevisaoId, Ref, Cor, QuantidadePrevista)
    SELECT
        @id,
        c.Ref,
        c.Cor,
        c.QuantidadePrevista
    FROM candidatos c
    WHERE NOT EXISTS (
        SELECT 1
        FROM dbo.u_HcaPrevEntradaLin l WITH (UPDLOCK, HOLDLOCK)
        WHERE l.PrevisaoId = @id
          AND LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT
              = c.Ref COLLATE DATABASE_DEFAULT
          AND l.Cor COLLATE DATABASE_DEFAULT = c.Cor COLLATE DATABASE_DEFAULT
    );

    SET @adicionadas = @@ROWCOUNT;

    ;WITH candidatos AS (
        SELECT
            LEFT(LTRIM(RTRIM(bi.ref)), 18) AS Ref,
            ISNULL(bi.u_cor, N'') AS Cor,
            SUM(ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) AS QuantidadePrevista
        FROM dbo.bi bi WITH (NOLOCK)
        INNER JOIN dbo.bo bo WITH (NOLOCK)
            ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
        LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        INNER JOIN dbo.stobs o WITH (NOLOCK)
            ON LTRIM(RTRIM(o.ref)) COLLATE DATABASE_DEFAULT
             = LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
        WHERE bo.ndos = 1
          AND ISNULL(bo.fechada, 0) = 0
          AND CAST(ISNULL(o.u_dispPort, 0) AS bit) = 1
          AND LTRIM(RTRIM(ISNULL(bi.ref, N''))) <> N''
          AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0
        GROUP BY
            LEFT(LTRIM(RTRIM(bi.ref)), 18),
            ISNULL(bi.u_cor, N'')
    )
    UPDATE l
    SET QuantidadePrevista = c.QuantidadePrevista
    FROM dbo.u_HcaPrevEntradaLin l
    INNER JOIN candidatos c
        ON LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT = c.Ref COLLATE DATABASE_DEFAULT
       AND l.Cor COLLATE DATABASE_DEFAULT = c.Cor COLLATE DATABASE_DEFAULT
    WHERE l.PrevisaoId = @id
      AND l.QuantidadePrevista = 0;

    UPDATE dbo.u_HcaPrevEntrada
    SET AlteradoEm = SYSUTCDATETIME(),
        AlteradoPor = LEFT(LTRIM(RTRIM(ISNULL(@usrlogin, N''))), 100)
    WHERE Id = @id;

    COMMIT TRAN;

    SELECT @adicionadas AS LinhasAdicionadas;

    EXEC dbo.sp_HCA_prev_entrada_obter @id = @id;
END;
GO

/* ---------- fechar: desactivado no modelo contínuo ---------- */
CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_fechar
    @id       uniqueidentifier,
    @usrlogin nvarchar(100)
AS
BEGIN
    SET NOCOUNT ON;

    SET @id = @id;
    SET @usrlogin = @usrlogin;

    RAISERROR(N'O modelo contínuo de previsão não permite fechar períodos.', 16, 1);
END;
GO

IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
BEGIN
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_garantir TO [portal_app];
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_criar TO [portal_app];
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_guardar TO [portal_app];
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_atualizar_linhas TO [portal_app];
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_fechar TO [portal_app];
END
GO

PRINT N'OK: 107 — previsão contínua (sem períodos); seed só encomendas cliente; fecho desactivado.';
GO
GO


/* ========== 93 / 108_alter_sp_HCA_prev_entrada_obter_stock_ef.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 108_alter_sp_HCA_prev_entrada_obter_stock_ef.sql
-- Ambiente: UAT primeiro; Produção com autorização
-- Pré-requisito: 085 (obter perf); 107 (modelo contínuo) recomendado
-- =============================================================================
-- Coluna informativa no detalhe da previsão:
--   StockMaisEncomendasForn = ISNULL(ST.stock,0) + ISNULL(ST.qttfor,0)
--   (stock físico PHC + quantidades em encomendas a fornecedores)
-- Por referência (ST não tem cor): o mesmo valor repete-se em todas as cores
-- da mesma Ref. Não altera seed, Previsto, Alocado nem Disponível.
-- =============================================================================

SET NOCOUNT ON;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_obter
    @id uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        p.Id,
        p.DataInicio,
        p.DataFim,
        CAST(p.Fechada AS bit) AS Fechada,
        p.FechadaEm,
        LTRIM(RTRIM(ISNULL(p.FechadaPor, N''))) AS FechadaPor
    FROM dbo.u_HcaPrevEntrada p WITH (NOLOCK)
    WHERE p.Id = @id;

    DECLARE @prevIdStr varchar(50) = CONVERT(varchar(50), @id);

    CREATE TABLE #Alocado (
        Ref varchar(18) COLLATE SQL_Latin1_General_CP1_CI_AI NOT NULL,
        Cor varchar(50) COLLATE SQL_Latin1_General_CP1_CI_AI NOT NULL,
        QuantidadeAlocada decimal(18, 3) NOT NULL
    );

    INSERT INTO #Alocado (Ref, Cor, QuantidadeAlocada)
    SELECT
        LTRIM(RTRIM(bi.ref)),
        bi.u_cor,
        SUM(ISNULL(bi2.u_qtdaut, 0))
    FROM dbo.bi2 bi2 WITH (NOLOCK)
    INNER JOIN dbo.bi bi WITH (NOLOCK)
        ON bi.bistamp = bi2.bi2stamp
    WHERE bi2.u_previd = @prevIdStr
    GROUP BY
        LTRIM(RTRIM(bi.ref)),
        bi.u_cor;

    SELECT
        l.Id,
        l.PrevisaoId,
        LTRIM(RTRIM(l.Ref)) AS Ref,
        l.Cor AS Cor,
        LTRIM(RTRIM(ISNULL(st.design, ''))) AS Design,
        l.QuantidadePrevista,
        ISNULL(a.QuantidadeAlocada, 0) AS QuantidadeAlocada,
        (l.QuantidadePrevista - ISNULL(a.QuantidadeAlocada, 0)) AS QuantidadeDisponivel,
        ISNULL(st.stock, 0) AS StockPhc,
        ISNULL(st.qttfor, 0) AS EncomendasFornecedor,
        (ISNULL(st.stock, 0) + ISNULL(st.qttfor, 0)) AS StockMaisEncomendasForn
    FROM dbo.u_HcaPrevEntradaLin l WITH (NOLOCK)
    LEFT JOIN dbo.st st WITH (NOLOCK)
        ON st.ref = l.Ref
    LEFT JOIN #Alocado a
        ON a.Ref = LTRIM(RTRIM(l.Ref))
       AND a.Cor = l.Cor
    WHERE l.PrevisaoId = @id
    ORDER BY LTRIM(RTRIM(l.Ref)), l.Cor;

    DROP TABLE #Alocado;
END;
GO

IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_obter TO [portal_app];
GO

PRINT N'OK: 108 — obter Previsto/Alocado/Disponível + StockMaisEncomendasForn (ST.stock+ST.qttfor).';
GO
GO


/* ========== 94 / 109_alter_sp_HCA_prev_entrada_obter_sem_stock_ef.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 109_alter_sp_HCA_prev_entrada_obter_sem_stock_ef.sql
-- Ambiente: UAT primeiro; Produção com autorização
-- Pré-requisito: 108 (obter com StockMaisEncomendasForn)
-- =============================================================================
-- Remove colunas StockPhc / EncomendasFornecedor / StockMaisEncomendasForn.
-- ST.stock e ST.qttfor são por referência (sem cor); a previsão é Ref+Cor —
-- a coluna informativa não faz sentido neste ecrã.
-- Restaura o contrato de 085 (Previsto / Alocado / Disponível).
-- =============================================================================

SET NOCOUNT ON;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_obter
    @id uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        p.Id,
        p.DataInicio,
        p.DataFim,
        CAST(p.Fechada AS bit) AS Fechada,
        p.FechadaEm,
        LTRIM(RTRIM(ISNULL(p.FechadaPor, N''))) AS FechadaPor
    FROM dbo.u_HcaPrevEntrada p WITH (NOLOCK)
    WHERE p.Id = @id;

    DECLARE @prevIdStr varchar(50) = CONVERT(varchar(50), @id);

    CREATE TABLE #Alocado (
        Ref varchar(18) COLLATE SQL_Latin1_General_CP1_CI_AI NOT NULL,
        Cor varchar(50) COLLATE SQL_Latin1_General_CP1_CI_AI NOT NULL,
        QuantidadeAlocada decimal(18, 3) NOT NULL
    );

    INSERT INTO #Alocado (Ref, Cor, QuantidadeAlocada)
    SELECT
        LTRIM(RTRIM(bi.ref)),
        bi.u_cor,
        SUM(ISNULL(bi2.u_qtdaut, 0))
    FROM dbo.bi2 bi2 WITH (NOLOCK)
    INNER JOIN dbo.bi bi WITH (NOLOCK)
        ON bi.bistamp = bi2.bi2stamp
    WHERE bi2.u_previd = @prevIdStr
    GROUP BY
        LTRIM(RTRIM(bi.ref)),
        bi.u_cor;

    SELECT
        l.Id,
        l.PrevisaoId,
        LTRIM(RTRIM(l.Ref)) AS Ref,
        l.Cor AS Cor,
        LTRIM(RTRIM(ISNULL(st.design, ''))) AS Design,
        l.QuantidadePrevista,
        ISNULL(a.QuantidadeAlocada, 0) AS QuantidadeAlocada,
        (l.QuantidadePrevista - ISNULL(a.QuantidadeAlocada, 0)) AS QuantidadeDisponivel
    FROM dbo.u_HcaPrevEntradaLin l WITH (NOLOCK)
    LEFT JOIN dbo.st st WITH (NOLOCK)
        ON st.ref = l.Ref
    LEFT JOIN #Alocado a
        ON a.Ref = LTRIM(RTRIM(l.Ref))
       AND a.Cor = l.Cor
    WHERE l.PrevisaoId = @id
    ORDER BY LTRIM(RTRIM(l.Ref)), l.Cor;

    DROP TABLE #Alocado;
END;
GO

IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_obter TO [portal_app];
GO

PRINT N'OK: 109 — obter sem StockMaisEncomendasForn (ST sem stock por cor).';
GO
GO


/* ========== 95 / 110_alter_prev_consumir_no_fecho_65.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 110_alter_prev_consumir_no_fecho_65.sql
-- Ambiente: UAT primeiro; Produção com autorização
-- Pré-requisito: 083/084 (fecho/reabrir 65); 107 (livro contínuo); 109 (obter)
-- =============================================================================
-- No fecho do ndos=65 (Concluídas):
--   QuantidadePrevista -= u_qtdaut (Ref+Cor, livro aberto)
--   BI2.u_prevId = ''  → deixa de contar no Alocado
-- Na reabertura: operação inversa.
-- Cadeia: 65.obistamp → 66.bistamp ; 66.obistamp → 1.bistamp
-- =============================================================================

SET NOCOUNT ON;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_fechar_expedicao_dossier
    @bostamp           varchar(25),
    @serie_separacao   int = 65,
    @usrlogin          varchar(100) = NULL,
    @serie_picking     int = 66
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN
        RAISERROR(N'bostamp obrigatório.', 16, 1);
        RETURN;
    END;

    IF @serie_separacao IS NULL OR @serie_separacao <= 0
    BEGIN
        RAISERROR(N'serie_separacao inválida.', 16, 1);
        RETURN;
    END;

    IF @serie_picking IS NULL OR @serie_picking <= 0
        SET @serie_picking = 66;

    DECLARE @agora datetime = GETDATE(),
            @usrdata date,
            @usrhora varchar(8),
            @usrinis_n varchar(3),
            @ja_fechada bit,
            @prevId uniqueidentifier,
            @prevIdStr varchar(50);

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrlogin, ''), 'PRT'))), 3);

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = @serie_separacao
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'Dossier de expedição não encontrado ou série inválida.', 16, 1);
        RETURN;
    END;

    SELECT @ja_fechada = CAST(ISNULL(bo.fechada, 0) AS bit)
    FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
      AND bo.ndos = @serie_separacao;

    IF ISNULL(@ja_fechada, 0) = 1
    BEGIN
        ROLLBACK;
        RAISERROR(N'Expedição já fechada.', 16, 1);
        RETURN;
    END;

    /* Linhas ndos=1 alcançáveis a partir deste 65, com autorização ligada à previsão. */
    CREATE TABLE #ConsomoPrev (
        bistamp varchar(25) COLLATE SQL_Latin1_General_CP1_CI_AI NOT NULL PRIMARY KEY,
        Ref varchar(18) COLLATE SQL_Latin1_General_CP1_CI_AI NOT NULL,
        Cor varchar(100) COLLATE SQL_Latin1_General_CP1_CI_AI NOT NULL,
        QtdAut numeric(16, 2) NOT NULL
    );

    INSERT INTO #ConsomoPrev (bistamp, Ref, Cor, QtdAut)
    SELECT
        bi1.bistamp,
        LEFT(LTRIM(RTRIM(bi1.ref)), 18),
        ISNULL(bi1.u_cor, N''),
        ISNULL(bi21.u_qtdaut, 0)
    FROM (
        SELECT DISTINCT bi1.bistamp
        FROM dbo.bi bi65 WITH (UPDLOCK, ROWLOCK)
        INNER JOIN dbo.bi bi66 WITH (UPDLOCK, ROWLOCK)
            ON bi66.bistamp COLLATE DATABASE_DEFAULT = bi65.obistamp COLLATE DATABASE_DEFAULT
        INNER JOIN dbo.bo bo66 WITH (UPDLOCK, ROWLOCK)
            ON bo66.bostamp COLLATE DATABASE_DEFAULT = bi66.bostamp COLLATE DATABASE_DEFAULT
           AND bo66.ndos = @serie_picking
        INNER JOIN dbo.bi bi1 WITH (UPDLOCK, ROWLOCK)
            ON bi1.bistamp COLLATE DATABASE_DEFAULT = bi66.obistamp COLLATE DATABASE_DEFAULT
        INNER JOIN dbo.bo bo1 WITH (UPDLOCK, ROWLOCK)
            ON bo1.bostamp COLLATE DATABASE_DEFAULT = bi1.bostamp COLLATE DATABASE_DEFAULT
           AND bo1.ndos = 1
        WHERE bi65.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
    ) d
    INNER JOIN dbo.bi bi1 WITH (UPDLOCK, ROWLOCK)
        ON bi1.bistamp COLLATE DATABASE_DEFAULT = d.bistamp COLLATE DATABASE_DEFAULT
    INNER JOIN dbo.bi2 bi21 WITH (UPDLOCK, ROWLOCK)
        ON bi21.bi2stamp COLLATE DATABASE_DEFAULT = bi1.bistamp COLLATE DATABASE_DEFAULT
    WHERE LTRIM(RTRIM(ISNULL(bi21.u_prevId, ''))) <> N''
      AND ISNULL(bi21.u_qtdaut, 0) > 0;

    SELECT TOP (1) @prevId = p.Id
    FROM dbo.u_HcaPrevEntrada p WITH (UPDLOCK, HOLDLOCK)
    WHERE ISNULL(p.Fechada, 0) = 0
    ORDER BY p.DataInicio ASC, p.CriadoEm ASC;

    IF @prevId IS NOT NULL AND EXISTS (SELECT 1 FROM #ConsomoPrev)
    BEGIN
        SET @prevIdStr = CONVERT(varchar(50), @prevId);

        ;WITH agg AS (
            SELECT Ref, Cor, SUM(QtdAut) AS Qty
            FROM #ConsomoPrev
            GROUP BY Ref, Cor
        )
        UPDATE lin
        SET QuantidadePrevista = CASE
                WHEN lin.QuantidadePrevista > a.Qty THEN lin.QuantidadePrevista - a.Qty
                ELSE CAST(0 AS numeric(16, 2))
            END
        FROM dbo.u_HcaPrevEntradaLin lin WITH (UPDLOCK, ROWLOCK)
        INNER JOIN agg a
            ON LTRIM(RTRIM(lin.Ref)) COLLATE DATABASE_DEFAULT = a.Ref COLLATE DATABASE_DEFAULT
           AND lin.Cor COLLATE DATABASE_DEFAULT = a.Cor COLLATE DATABASE_DEFAULT
        WHERE lin.PrevisaoId = @prevId;

        UPDATE bi2
        SET u_prevId = N''
        FROM dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
        INNER JOIN #ConsomoPrev c
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = c.bistamp COLLATE DATABASE_DEFAULT
        WHERE LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))) <> N'';

        UPDATE dbo.u_HcaPrevEntrada
        SET AlteradoEm = SYSUTCDATETIME(),
            AlteradoPor = LEFT(LTRIM(RTRIM(ISNULL(@usrlogin, N''))), 100)
        WHERE Id = @prevId;
    END;

    UPDATE dbo.bo
    SET
        fechada = 1,
        usrinis = @usrinis_n,
        usrdata = @usrdata,
        usrhora = @usrhora
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
      AND ndos = @serie_separacao
      AND ISNULL(fechada, 0) = 0;

    IF @@ROWCOUNT <> 1
    BEGIN
        ROLLBACK;
        RAISERROR(N'Expedição já fechada.', 16, 1);
        RETURN;
    END;

    UPDATE dbo.bi
    SET
        fechada = 1,
        usrinis = @usrinis_n,
        usrdata = @usrdata,
        usrhora = @usrhora
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    DROP TABLE #ConsomoPrev;

    COMMIT;

    SELECT
        bo.bostamp,
        CAST(ISNULL(bo.fechada, 0) AS bit) AS fechada,
        bo.obrano,
        bo.ndos
    FROM dbo.bo bo WITH (NOLOCK)
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_reabrir_expedicao_dossier
    @bostamp           varchar(25),
    @serie_separacao   int = 65,
    @usrlogin          varchar(100) = NULL,
    @serie_picking     int = 66
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN
        RAISERROR(N'bostamp obrigatório.', 16, 1);
        RETURN;
    END;

    IF @serie_separacao IS NULL OR @serie_separacao <= 0
    BEGIN
        RAISERROR(N'serie_separacao inválida.', 16, 1);
        RETURN;
    END;

    IF @serie_picking IS NULL OR @serie_picking <= 0
        SET @serie_picking = 66;

    DECLARE @agora datetime = GETDATE(),
            @usrdata date,
            @usrhora varchar(8),
            @usrinis_n varchar(3),
            @ja_fechada bit,
            @prevId uniqueidentifier,
            @prevIdStr varchar(50);

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrlogin, ''), 'PRT'))), 3);

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = @serie_separacao
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'Dossier de expedição não encontrado ou série inválida.', 16, 1);
        RETURN;
    END;

    SELECT @ja_fechada = CAST(ISNULL(bo.fechada, 0) AS bit)
    FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
      AND bo.ndos = @serie_separacao;

    IF ISNULL(@ja_fechada, 0) = 0
    BEGIN
        ROLLBACK;
        RAISERROR(N'Expedição já aberta.', 16, 1);
        RETURN;
    END;

    CREATE TABLE #RepoePrev (
        bistamp varchar(25) COLLATE SQL_Latin1_General_CP1_CI_AI NOT NULL PRIMARY KEY,
        Ref varchar(18) COLLATE SQL_Latin1_General_CP1_CI_AI NOT NULL,
        Cor varchar(100) COLLATE SQL_Latin1_General_CP1_CI_AI NOT NULL,
        QtdAut numeric(16, 2) NOT NULL
    );

    INSERT INTO #RepoePrev (bistamp, Ref, Cor, QtdAut)
    SELECT
        bi1.bistamp,
        LEFT(LTRIM(RTRIM(bi1.ref)), 18),
        ISNULL(bi1.u_cor, N''),
        ISNULL(bi21.u_qtdaut, 0)
    FROM (
        SELECT DISTINCT bi1.bistamp
        FROM dbo.bi bi65 WITH (UPDLOCK, ROWLOCK)
        INNER JOIN dbo.bi bi66 WITH (UPDLOCK, ROWLOCK)
            ON bi66.bistamp COLLATE DATABASE_DEFAULT = bi65.obistamp COLLATE DATABASE_DEFAULT
        INNER JOIN dbo.bo bo66 WITH (UPDLOCK, ROWLOCK)
            ON bo66.bostamp COLLATE DATABASE_DEFAULT = bi66.bostamp COLLATE DATABASE_DEFAULT
           AND bo66.ndos = @serie_picking
        INNER JOIN dbo.bi bi1 WITH (UPDLOCK, ROWLOCK)
            ON bi1.bistamp COLLATE DATABASE_DEFAULT = bi66.obistamp COLLATE DATABASE_DEFAULT
        INNER JOIN dbo.bo bo1 WITH (UPDLOCK, ROWLOCK)
            ON bo1.bostamp COLLATE DATABASE_DEFAULT = bi1.bostamp COLLATE DATABASE_DEFAULT
           AND bo1.ndos = 1
        WHERE bi65.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
    ) d
    INNER JOIN dbo.bi bi1 WITH (UPDLOCK, ROWLOCK)
        ON bi1.bistamp COLLATE DATABASE_DEFAULT = d.bistamp COLLATE DATABASE_DEFAULT
    INNER JOIN dbo.bi2 bi21 WITH (UPDLOCK, ROWLOCK)
        ON bi21.bi2stamp COLLATE DATABASE_DEFAULT = bi1.bistamp COLLATE DATABASE_DEFAULT
    WHERE LTRIM(RTRIM(ISNULL(bi21.u_prevId, ''))) = N''
      AND ISNULL(bi21.u_qtdaut, 0) > 0;

    SELECT TOP (1) @prevId = p.Id
    FROM dbo.u_HcaPrevEntrada p WITH (UPDLOCK, HOLDLOCK)
    WHERE ISNULL(p.Fechada, 0) = 0
    ORDER BY p.DataInicio ASC, p.CriadoEm ASC;

    IF @prevId IS NOT NULL AND EXISTS (SELECT 1 FROM #RepoePrev)
    BEGIN
        SET @prevIdStr = CONVERT(varchar(50), @prevId);

        ;WITH agg AS (
            SELECT Ref, Cor, SUM(QtdAut) AS Qty
            FROM #RepoePrev
            GROUP BY Ref, Cor
        )
        UPDATE lin
        SET QuantidadePrevista = lin.QuantidadePrevista + a.Qty
        FROM dbo.u_HcaPrevEntradaLin lin WITH (UPDLOCK, ROWLOCK)
        INNER JOIN agg a
            ON LTRIM(RTRIM(lin.Ref)) COLLATE DATABASE_DEFAULT = a.Ref COLLATE DATABASE_DEFAULT
           AND lin.Cor COLLATE DATABASE_DEFAULT = a.Cor COLLATE DATABASE_DEFAULT
        WHERE lin.PrevisaoId = @prevId;

        /* Linhas Ref+Cor que ainda não existiam no livro: criar. */
        ;WITH agg AS (
            SELECT Ref, Cor, SUM(QtdAut) AS Qty
            FROM #RepoePrev
            GROUP BY Ref, Cor
        )
        INSERT INTO dbo.u_HcaPrevEntradaLin (PrevisaoId, Ref, Cor, QuantidadePrevista)
        SELECT @prevId, a.Ref, a.Cor, a.Qty
        FROM agg a
        WHERE NOT EXISTS (
            SELECT 1
            FROM dbo.u_HcaPrevEntradaLin lin WITH (UPDLOCK, HOLDLOCK)
            WHERE lin.PrevisaoId = @prevId
              AND LTRIM(RTRIM(lin.Ref)) COLLATE DATABASE_DEFAULT = a.Ref COLLATE DATABASE_DEFAULT
              AND lin.Cor COLLATE DATABASE_DEFAULT = a.Cor COLLATE DATABASE_DEFAULT
        );

        UPDATE bi2
        SET u_prevId = @prevIdStr
        FROM dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
        INNER JOIN #RepoePrev c
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = c.bistamp COLLATE DATABASE_DEFAULT
        WHERE LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))) = N'';

        UPDATE dbo.u_HcaPrevEntrada
        SET AlteradoEm = SYSUTCDATETIME(),
            AlteradoPor = LEFT(LTRIM(RTRIM(ISNULL(@usrlogin, N''))), 100)
        WHERE Id = @prevId;
    END;

    UPDATE dbo.bo
    SET
        fechada = 0,
        usrinis = @usrinis_n,
        usrdata = @usrdata,
        usrhora = @usrhora
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
      AND ndos = @serie_separacao
      AND ISNULL(fechada, 0) = 1;

    IF @@ROWCOUNT <> 1
    BEGIN
        ROLLBACK;
        RAISERROR(N'Expedição já aberta.', 16, 1);
        RETURN;
    END;

    UPDATE dbo.bi
    SET
        fechada = 0,
        usrinis = @usrinis_n,
        usrdata = @usrdata,
        usrhora = @usrhora
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    DROP TABLE #RepoePrev;

    COMMIT;

    SELECT
        bo.bostamp,
        CAST(ISNULL(bo.fechada, 0) AS bit) AS fechada,
        bo.obrano,
        bo.ndos
    FROM dbo.bo bo WITH (NOLOCK)
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO

/* Alocado: só linhas com u_prevId e documento ndos=1 ainda aberto. */
CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_obter
    @id uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        p.Id,
        p.DataInicio,
        p.DataFim,
        CAST(p.Fechada AS bit) AS Fechada,
        p.FechadaEm,
        LTRIM(RTRIM(ISNULL(p.FechadaPor, N''))) AS FechadaPor
    FROM dbo.u_HcaPrevEntrada p WITH (NOLOCK)
    WHERE p.Id = @id;

    DECLARE @prevIdStr varchar(50) = CONVERT(varchar(50), @id);

    CREATE TABLE #Alocado (
        Ref varchar(18) COLLATE SQL_Latin1_General_CP1_CI_AI NOT NULL,
        Cor varchar(50) COLLATE SQL_Latin1_General_CP1_CI_AI NOT NULL,
        QuantidadeAlocada decimal(18, 3) NOT NULL
    );

    INSERT INTO #Alocado (Ref, Cor, QuantidadeAlocada)
    SELECT
        LTRIM(RTRIM(bi.ref)),
        bi.u_cor,
        SUM(ISNULL(bi2.u_qtdaut, 0))
    FROM dbo.bi2 bi2 WITH (NOLOCK)
    INNER JOIN dbo.bi bi WITH (NOLOCK)
        ON bi.bistamp = bi2.bi2stamp
    INNER JOIN dbo.bo bo WITH (NOLOCK)
        ON bo.bostamp = bi.bostamp
    WHERE bi2.u_previd = @prevIdStr
      AND bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0
    GROUP BY
        LTRIM(RTRIM(bi.ref)),
        bi.u_cor;

    SELECT
        l.Id,
        l.PrevisaoId,
        LTRIM(RTRIM(l.Ref)) AS Ref,
        l.Cor AS Cor,
        LTRIM(RTRIM(ISNULL(st.design, ''))) AS Design,
        l.QuantidadePrevista,
        ISNULL(a.QuantidadeAlocada, 0) AS QuantidadeAlocada,
        (l.QuantidadePrevista - ISNULL(a.QuantidadeAlocada, 0)) AS QuantidadeDisponivel
    FROM dbo.u_HcaPrevEntradaLin l WITH (NOLOCK)
    LEFT JOIN dbo.st st WITH (NOLOCK)
        ON st.ref = l.Ref
    LEFT JOIN #Alocado a
        ON a.Ref = LTRIM(RTRIM(l.Ref))
       AND a.Cor = l.Cor
    WHERE l.PrevisaoId = @id
    ORDER BY LTRIM(RTRIM(l.Ref)), l.Cor;

    DROP TABLE #Alocado;
END;
GO

IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
BEGIN
    GRANT EXECUTE ON dbo.sp_HCA_fechar_expedicao_dossier TO [portal_app];
    GRANT EXECUTE ON dbo.sp_HCA_reabrir_expedicao_dossier TO [portal_app];
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_obter TO [portal_app];
END
GO

PRINT N'OK: 110 — fecho 65 consome Previsto e limpa u_prevId; reabrir repõe; Alocado só ndos=1 aberta.';
GO
GO


/* ========== 96 / 111_alter_cancelar_encomenda_limpar_prev.sql ========== */
-- =============================================================================
-- Liliana & Serodio — Portal Logistico
-- Script: 111_alter_cancelar_encomenda_limpar_prev.sql
-- Ambiente: UAT primeiro; Producao com autorizacao
-- Pre-requisito: 058 (cancelar); 082 (autorizar/alocacao); 110 (consumo 65)
-- =============================================================================
-- 1) Cancelar encomenda (ndos=1): limpa BI2.u_prevId (liberta Alocado; NAO consome Previsto).
-- 2) alocado_outros em autorizar/alocacao: so ndos=1 aberta.
-- =============================================================================

SET NOCOUNT ON;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_cancelar_encomenda
    @bostamp  varchar(25),
    @usrlogin varchar(100),
    @usrinis  varchar(3) = NULL,
    @motivo   varchar(254)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = ''
    BEGIN RAISERROR(N'bostamp obrigatório.', 16, 1); RETURN; END;
    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN RAISERROR(N'usrlogin obrigatório.', 16, 1); RETURN; END;
    IF @motivo IS NULL OR LTRIM(RTRIM(@motivo)) = ''
    BEGIN RAISERROR(N'Motivo de cancelamento obrigatório.', 16, 1); RETURN; END;

    DECLARE @agora datetime = GETDATE(),
            @usrdata datetime,
            @usrhora varchar(8),
            @usrinis_n varchar(3),
            @motivo_n varchar(254),
            @pickrdy bit;

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);
    SET @motivo_n = LEFT(LTRIM(RTRIM(@motivo)), 254);

    BEGIN TRAN;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND bo.ndos = 1
          AND ISNULL(bo.fechada, 0) = 0)
    BEGIN
        ROLLBACK;
        RAISERROR(N'Encomenda não encontrada ou já fechada/série inválida.', 16, 1);
        RETURN;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
        WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
    )
        INSERT INTO dbo.bo3 (bo3stamp) VALUES (@bostamp);

    SELECT @pickrdy = CAST(ISNULL(u_pickrdy, 0) AS bit)
    FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    IF ISNULL(@pickrdy, 0) = 1
    BEGIN
        ROLLBACK;
        RAISERROR(N'Não é possível cancelar: a encomenda já está em picking. Cancele o picking primeiro.', 16, 1);
        RETURN;
    END;

    UPDATE dbo.bo3
    SET u_pickcobs = @motivo_n
    WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    /* 111: libertar Alocado na previsão (não consome Previsto). */
    UPDATE bi2
    SET u_prevId = N''
    FROM dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bi bi WITH (UPDLOCK, ROWLOCK)
        ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
    WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
      AND LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))) <> N'';

    UPDATE dbo.bo
    SET
        fechada = 1,
        usrinis = @usrinis_n,
        usrdata = @usrdata,
        usrhora = @usrhora
    WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
      AND ndos = 1;

    COMMIT;

    SELECT
        bo.bostamp,
        CAST(ISNULL(bo.fechada, 0) AS bit) AS fechada,
        bo.obrano,
        LTRIM(RTRIM(ISNULL(bo3.u_pickcobs, ''))) AS motivo
    FROM dbo.bo bo WITH (NOLOCK)
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
        ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_atualizar_qtd_autorizada
    @bistamp                   varchar(25),
    @quantidade_autorizada     numeric(16, 2),
    @usrlogin                  varchar(100),
    @valor_anterior_esperado   numeric(16, 2) = NULL,
    @permitir_acima_stock      bit = 0,  -- legado API; ignorado (PR3-C: sem teto de previsão)
    @usrinis                   varchar(3) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bistamp IS NULL OR LTRIM(RTRIM(@bistamp)) = ''
    BEGIN
        RAISERROR(N'bistamp obrigatório.', 16, 1);
        RETURN;
    END;

    IF @quantidade_autorizada IS NULL OR @quantidade_autorizada < 0
    BEGIN
        RAISERROR(N'quantidade_autorizada inválida.', 16, 1);
        RETURN;
    END;

    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN
        RAISERROR(N'usrlogin obrigatório.', 16, 1);
        RETURN;
    END;

    SET @permitir_acima_stock = ISNULL(@permitir_acima_stock, 0);

    DECLARE
        @ref varchar(18),
        @cor varchar(100),
        @bostamp varchar(25),
        @u_qtdaut_atual numeric(16, 2),
        @u_qtdautur_atual varchar(100),
        @qtt_atual numeric(16, 2),
        @edebito_atual numeric(16, 2),
        @primeira_autorizacao bit,
        @pickstat int,
        @prevIdAtual varchar(50),
        @prevIdGuid uniqueidentifier,
        @prevIdStr varchar(50),
        @fechada bit,
        @previsto numeric(16, 2),
        @alocado_outros numeric(16, 2),
        @tem_linha_prev bit,
        @agora datetime = GETDATE(),
        @usrdata datetime,
        @usrhora varchar(8),
        @usrinis_n varchar(3),
        @msg nvarchar(400);

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);

    BEGIN TRAN;

    SELECT
        @ref = LTRIM(RTRIM(bi.ref)),
        @cor = bi.u_cor, /* exacto; sem TRIM */
        @bostamp = bi.bostamp,
        @u_qtdaut_atual = ISNULL(bi2.u_qtdaut, 0),
        @u_qtdautur_atual = ISNULL(bi2.u_qtdautur, ''),
        @qtt_atual = bi.qtt,
        @edebito_atual = bi.edebito,
        @prevIdAtual = LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))),
        @pickstat = CAST(ISNULL(bo3.u_pickstat, 0) AS int)
    FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bo3 bo3 WITH (UPDLOCK, ROWLOCK)
        ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE bi.bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT
      AND bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0;

    IF @ref IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Linha não encontrada ou documento fechado/série inválida.', 16, 1);
        RETURN;
    END;

    SET @cor = ISNULL(@cor, '');

    IF NOT EXISTS (
        SELECT 1 FROM dbo.bi2 WITH (UPDLOCK, ROWLOCK)
        WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT
    )
    BEGIN
        INSERT INTO dbo.bi2 (bi2stamp)
        VALUES (@bistamp);
        SET @prevIdAtual = '';
        SET @u_qtdaut_atual = 0;
        SET @u_qtdautur_atual = '';
    END;

    IF @valor_anterior_esperado IS NOT NULL AND @u_qtdaut_atual <> @valor_anterior_esperado
    BEGIN
        ROLLBACK;
        RAISERROR(N'Conflito de concorrência na quantidade autorizada.', 16, 1);
        RETURN;
    END;

    IF ISNULL(@pickstat, 0) >= 1
    BEGIN
        ROLLBACK;
        RAISERROR(N'Quantidade autorizada congelada (pronta para picking).', 16, 1);
        RETURN;
    END;

    SET @primeira_autorizacao = CASE
        WHEN LTRIM(RTRIM(ISNULL(@u_qtdautur_atual, ''))) = '' THEN 1
        ELSE 0
    END;

    /* ---------- Zero: libertar consumo; limpar u_prevId ---------- */
    IF @quantidade_autorizada = 0
    BEGIN
        IF @primeira_autorizacao = 1
        BEGIN
            UPDATE dbo.bi2
            SET u_qttorig = CASE
                WHEN ISNULL(u_qttorig, 0) = 0 THEN @qtt_atual
                ELSE u_qttorig
            END
            WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

            UPDATE dbo.bi
            SET
                qtt = 0,
                ettdeb = 0,
                usrinis = @usrinis_n,
                usrdata = @usrdata,
                usrhora = @usrhora
            WHERE bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

            UPDATE dbo.bo
            SET
                usrinis = @usrinis_n,
                usrdata = @usrdata,
                usrhora = @usrhora
            WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
        END;

        UPDATE dbo.bi2
        SET
            u_qtdaut = 0,
            u_qtdautur = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
            u_qtdautdt = @agora,
            u_prevId = ''
        WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

        COMMIT;

        SELECT
            bi.bistamp,
            bi.bostamp,
            LTRIM(RTRIM(bi.ref)) AS ref,
            bi.u_cor AS cor,
            ISNULL(bi2.u_qtdaut, 0) AS quantidade_autorizada,
            LTRIM(RTRIM(ISNULL(bi2.u_qtdautur, ''))) AS quantidade_autorizada_por,
            bi2.u_qtdautdt AS quantidade_autorizada_em,
            bi.qtt AS quantidade_atual,
            ISNULL(bi2.u_qttorig, 0) AS quantidade_original_campo,
            ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) AS quantidade_original_considerada,
            bi.qtt2 AS quantidade_fornecida,
            CAST(0 AS numeric(16, 2)) AS stock_disponivel,
            CAST(0 AS numeric(16, 2)) AS soma_autorizada_artigo,
            @primeira_autorizacao AS primeira_autorizacao,
            CAST('' AS varchar(50)) AS u_prevId,
            CAST(0 AS numeric(16, 2)) AS previsto,
            CAST(0 AS numeric(16, 2)) AS alocado,
            CAST(0 AS numeric(16, 2)) AS disponivel_previsao
        FROM dbo.bi bi WITH (NOLOCK)
        LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE bi.bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

        RETURN;
    END;

    /* ---------- qty > 0: associar / manter previsão (PR3-C: sem teto de capacidade) ---------- */
    SET @prevIdGuid = NULL;
    SET @prevIdStr = NULL;
    SET @fechada = NULL;

    IF @prevIdAtual <> ''
    BEGIN
        SET @prevIdGuid = TRY_CONVERT(uniqueidentifier, @prevIdAtual);
        IF @prevIdGuid IS NULL
        BEGIN
            ROLLBACK;
            RAISERROR(N'A autorização está associada a uma previsão fechada.', 16, 1);
            RETURN;
        END;

        SELECT
            @fechada = CAST(ISNULL(p.Fechada, 0) AS bit),
            @prevIdStr = CONVERT(varchar(36), p.Id)
        FROM dbo.u_HcaPrevEntrada p WITH (UPDLOCK, ROWLOCK)
        WHERE p.Id = @prevIdGuid;

        IF @prevIdStr IS NULL
        BEGIN
            ROLLBACK;
            RAISERROR(N'A autorização está associada a uma previsão fechada.', 16, 1);
            RETURN;
        END;

        IF ISNULL(@fechada, 1) = 1
        BEGIN
            ROLLBACK;
            RAISERROR(N'A autorização está associada a uma previsão fechada.', 16, 1);
            RETURN;
        END;
    END
    ELSE
    BEGIN
        SELECT TOP (1)
            @prevIdGuid = p.Id,
            @prevIdStr = CONVERT(varchar(36), p.Id)
        FROM dbo.u_HcaPrevEntrada p WITH (UPDLOCK, ROWLOCK)
        WHERE ISNULL(p.Fechada, 0) = 0
        ORDER BY p.DataInicio ASC, p.DataFim ASC;

        IF @prevIdGuid IS NULL
        BEGIN
            ROLLBACK;
            RAISERROR(N'Não existe uma previsão de entrada aberta.', 16, 1);
            RETURN;
        END;
    END;

    SET @tem_linha_prev = 0;
    SET @previsto = NULL;

    SELECT
        @tem_linha_prev = 1,
        @previsto = ISNULL(l.QuantidadePrevista, 0)
    FROM dbo.u_HcaPrevEntradaLin l WITH (UPDLOCK, ROWLOCK)
    WHERE l.PrevisaoId = @prevIdGuid
      AND LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT = @ref COLLATE DATABASE_DEFAULT
      AND l.Cor COLLATE DATABASE_DEFAULT = @cor COLLATE DATABASE_DEFAULT;

    IF ISNULL(@tem_linha_prev, 0) = 0
    BEGIN
        ROLLBACK;
        SET @msg = N'A referência ' + @ref + N' não tem quantidade prevista registada.';
        RAISERROR(@msg, 16, 1);
        RETURN;
    END;

    SET @previsto = ISNULL(@previsto, 0);

    -- Alocado noutras linhas do mesmo ciclo+ref+cor (sem filtro ndos/fechada).
    -- 111: Alocado so ndos=1 aberta
    SELECT @alocado_outros = ISNULL(SUM(ISNULL(bi2.u_qtdaut, 0)), 0)
    FROM dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bi bi WITH (UPDLOCK, ROWLOCK)
        ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
    INNER JOIN dbo.bo bo_aloc WITH (UPDLOCK, ROWLOCK)
        ON bo_aloc.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    WHERE bo_aloc.ndos = 1
      AND ISNULL(bo_aloc.fechada, 0) = 0
      AND LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))) COLLATE DATABASE_DEFAULT
          = @prevIdStr COLLATE DATABASE_DEFAULT
      AND LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT = @ref COLLATE DATABASE_DEFAULT
      AND bi.u_cor COLLATE DATABASE_DEFAULT = @cor COLLATE DATABASE_DEFAULT
      AND bi.bistamp COLLATE DATABASE_DEFAULT <> @bistamp COLLATE DATABASE_DEFAULT;

    SET @alocado_outros = ISNULL(@alocado_outros, 0);
    /* PR3-C: sem teto — (@alocado_outros + @quantidade_autorizada) pode exceder @previsto;
       stock_disponivel / disponivel_previsao no SELECT podem ser negativos. */

    IF @primeira_autorizacao = 1
    BEGIN
        UPDATE dbo.bi2
        SET u_qttorig = CASE
            WHEN ISNULL(u_qttorig, 0) = 0 THEN @qtt_atual
            ELSE u_qttorig
        END
        WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

        UPDATE dbo.bi
        SET
            qtt = @quantidade_autorizada,
            ettdeb = ROUND(@quantidade_autorizada * @edebito_atual, 2),
            usrinis = @usrinis_n,
            usrdata = @usrdata,
            usrhora = @usrhora
        WHERE bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

        UPDATE dbo.bo
        SET
            usrinis = @usrinis_n,
            usrdata = @usrdata,
            usrhora = @usrhora
        WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;
    END;

    UPDATE dbo.bi2
    SET
        u_qtdaut = @quantidade_autorizada,
        u_qtdautur = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
        u_qtdautdt = @agora,
        u_prevId = @prevIdStr
    WHERE bi2stamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;

    COMMIT;

    SELECT
        bi.bistamp,
        bi.bostamp,
        LTRIM(RTRIM(bi.ref)) AS ref,
        bi.u_cor AS cor,
        ISNULL(bi2.u_qtdaut, 0) AS quantidade_autorizada,
        LTRIM(RTRIM(ISNULL(bi2.u_qtdautur, ''))) AS quantidade_autorizada_por,
        bi2.u_qtdautdt AS quantidade_autorizada_em,
        bi.qtt AS quantidade_atual,
        ISNULL(bi2.u_qttorig, 0) AS quantidade_original_campo,
        ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) AS quantidade_original_considerada,
        bi.qtt2 AS quantidade_fornecida,
        (@previsto - (@alocado_outros + @quantidade_autorizada)) AS stock_disponivel,
        (@alocado_outros + @quantidade_autorizada) AS soma_autorizada_artigo,
        @primeira_autorizacao AS primeira_autorizacao,
        LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))) AS u_prevId,
        @previsto AS previsto,
        (@alocado_outros + @quantidade_autorizada) AS alocado,
        (@previsto - (@alocado_outros + @quantidade_autorizada)) AS disponivel_previsao
    FROM dbo.bi bi WITH (NOLOCK)
    LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    WHERE bi.bistamp COLLATE DATABASE_DEFAULT = @bistamp COLLATE DATABASE_DEFAULT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_alocacao_proporcional
    @ref          varchar(18),
    @usrlogin     varchar(100),
    @simular      bit = 0,
    @disponivel   numeric(16, 2) = NULL,  -- legado; ignorado (fonte = previsão)
    @cor          varchar(100) = NULL,
    @filtrar_cor  bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @ref IS NULL OR LTRIM(RTRIM(@ref)) = ''
    BEGIN
        RAISERROR(N'ref obrigatória.', 16, 1);
        RETURN;
    END;

    IF @simular = 0 AND (@usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = '')
    BEGIN
        RAISERROR(N'usrlogin obrigatório para gravar.', 16, 1);
        RETURN;
    END;

    SET @disponivel = NULL;

    DECLARE
        @ref_n varchar(18) = LTRIM(RTRIM(@ref)),
        /* Capacidade sempre por uma combinação Ref+Cor; não misturar cores. */
        @cor_cap varchar(100) = CASE
            WHEN ISNULL(@filtrar_cor, 0) = 1 THEN ISNULL(@cor, '')
            ELSE ''
        END,
        @prevIdGuid uniqueidentifier,
        @prevIdStr varchar(50),
        @previsto numeric(16, 2),
        @alocado_outros numeric(16, 2),
        @disponivel_usado numeric(16, 2),
        @tem_linha_prev bit,
        @R numeric(16, 4),
        @sobra int,
        @agora datetime = GETDATE(),
        @msg nvarchar(400);

    IF OBJECT_ID('tempdb..#linhas') IS NOT NULL
        DROP TABLE #linhas;

    CREATE TABLE #linhas (
        bistamp varchar(25) COLLATE DATABASE_DEFAULT NOT NULL PRIMARY KEY,
        bostamp varchar(25) COLLATE DATABASE_DEFAULT NOT NULL,
        dataobra datetime NULL,
        obrano int NULL,
        restante numeric(16, 4) NOT NULL,
        bruto numeric(16, 8) NOT NULL DEFAULT 0,
        auth_floor int NOT NULL DEFAULT 0,
        frac numeric(16, 8) NOT NULL DEFAULT 0,
        auth_final int NOT NULL DEFAULT 0,
        rn int NULL,
        primeira bit NOT NULL DEFAULT 0
    );

    BEGIN TRAN;

    SELECT TOP (1)
        @prevIdGuid = p.Id,
        @prevIdStr = CONVERT(varchar(36), p.Id)
    FROM dbo.u_HcaPrevEntrada p WITH (UPDLOCK, ROWLOCK)
    WHERE ISNULL(p.Fechada, 0) = 0
    ORDER BY p.DataInicio ASC, p.DataFim ASC;

    IF @prevIdGuid IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Não existe uma previsão de entrada aberta.', 16, 1);
        RETURN;
    END;

    SET @tem_linha_prev = 0;
    SET @previsto = NULL;

    SELECT
        @tem_linha_prev = 1,
        @previsto = ISNULL(l.QuantidadePrevista, 0)
    FROM dbo.u_HcaPrevEntradaLin l WITH (UPDLOCK, ROWLOCK)
    WHERE l.PrevisaoId = @prevIdGuid
      AND LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT = @ref_n COLLATE DATABASE_DEFAULT
      AND l.Cor COLLATE DATABASE_DEFAULT = @cor_cap COLLATE DATABASE_DEFAULT;

    IF ISNULL(@tem_linha_prev, 0) = 0
    BEGIN
        ROLLBACK;
        SET @msg = N'A referência ' + @ref_n + N' não tem quantidade prevista registada.';
        RAISERROR(@msg, 16, 1);
        RETURN;
    END;

    SET @previsto = ISNULL(@previsto, 0);

    INSERT INTO #linhas (bistamp, bostamp, dataobra, obrano, restante, primeira)
    SELECT
        bi.bistamp,
        bi.bostamp,
        bo.dataobra,
        bo.obrano,
        (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2),
        CASE WHEN LTRIM(RTRIM(ISNULL(bi2.u_qtdautur, ''))) = '' THEN 1 ELSE 0 END
    FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bo3 bo3 WITH (NOLOCK)
        ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
    WHERE LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
          = @ref_n COLLATE DATABASE_DEFAULT
      AND bi.u_cor COLLATE DATABASE_DEFAULT = @cor_cap COLLATE DATABASE_DEFAULT
      AND bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0
      AND ISNULL(bo3.u_pickrdy, 0) = 0
      AND ISNULL(bo3.u_pickstat, 0) = 0
      AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;

    IF EXISTS (
        SELECT 1
        FROM #linhas l
        INNER JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = l.bistamp COLLATE DATABASE_DEFAULT
        INNER JOIN dbo.u_HcaPrevEntrada p WITH (UPDLOCK, ROWLOCK)
            ON p.Id = TRY_CONVERT(uniqueidentifier, LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))))
        WHERE LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))) <> ''
          AND ISNULL(p.Fechada, 0) = 1
          AND ISNULL(bi2.u_qtdaut, 0) > 0
    )
    BEGIN
        ROLLBACK;
        RAISERROR(N'A autorização está associada a uma previsão fechada.', 16, 1);
        RETURN;
    END;

    -- 111: Alocado so ndos=1 aberta
    SELECT @alocado_outros = ISNULL(SUM(ISNULL(bi2.u_qtdaut, 0)), 0)
    FROM dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
    INNER JOIN dbo.bi bi WITH (UPDLOCK, ROWLOCK)
        ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
    INNER JOIN dbo.bo bo_aloc WITH (UPDLOCK, ROWLOCK)
        ON bo_aloc.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    WHERE bo_aloc.ndos = 1
      AND ISNULL(bo_aloc.fechada, 0) = 0
      AND LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))) COLLATE DATABASE_DEFAULT
          = @prevIdStr COLLATE DATABASE_DEFAULT
      AND LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT = @ref_n COLLATE DATABASE_DEFAULT
      AND bi.u_cor COLLATE DATABASE_DEFAULT = @cor_cap COLLATE DATABASE_DEFAULT
      AND NOT EXISTS (
            SELECT 1 FROM #linhas l
            WHERE l.bistamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        );

    SET @alocado_outros = ISNULL(@alocado_outros, 0);
    SET @disponivel_usado = @previsto - @alocado_outros;
    IF @disponivel_usado < 0
        SET @disponivel_usado = 0;

    SELECT @R = ISNULL(SUM(restante), 0) FROM #linhas;

    IF @R = 0 OR @disponivel_usado <= 0
    BEGIN
        UPDATE #linhas SET auth_final = 0, bruto = 0, auth_floor = 0, frac = 0;
    END
    ELSE
    BEGIN
        UPDATE #linhas
        SET
            bruto = CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R),
            auth_floor = FLOOR(CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R)),
            frac = (CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R))
                   - FLOOR(CAST(@disponivel_usado AS numeric(16, 8)) * (restante / @R));

        UPDATE #linhas SET auth_final = auth_floor;

        SELECT @sobra = CAST(FLOOR(@disponivel_usado) AS int) - ISNULL(SUM(auth_floor), 0)
        FROM #linhas;

        ;WITH ranked AS (
            SELECT
                bistamp,
                ROW_NUMBER() OVER (
                    ORDER BY frac DESC, dataobra ASC, obrano ASC, bistamp ASC
                ) AS rn
            FROM #linhas
        )
        UPDATE l
        SET
            l.rn = r.rn,
            l.auth_final = CASE
                WHEN r.rn <= @sobra THEN l.auth_floor + 1
                ELSE l.auth_floor
            END
        FROM #linhas l
        INNER JOIN ranked r ON r.bistamp = l.bistamp;

        UPDATE #linhas
        SET auth_final = CASE
            WHEN auth_final > FLOOR(restante) THEN FLOOR(restante)
            ELSE auth_final
        END;
    END;

    IF @simular = 0
    BEGIN
        INSERT INTO dbo.bi2 (bi2stamp)
        SELECT l.bistamp
        FROM #linhas l
        WHERE NOT EXISTS (
            SELECT 1 FROM dbo.bi2 bi2
            WHERE bi2.bi2stamp COLLATE DATABASE_DEFAULT = l.bistamp COLLATE DATABASE_DEFAULT
        );

        UPDATE bi2
        SET u_qttorig = bi.qtt
        FROM dbo.bi2 bi2
        INNER JOIN #linhas l
            ON l.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
        INNER JOIN dbo.bi bi
            ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
        WHERE l.primeira = 1
          AND ISNULL(bi2.u_qttorig, 0) = 0;

        UPDATE bi
        SET
            qtt = l.auth_final,
            ettdeb = ROUND(l.auth_final * bi.edebito, 2),
            usrinis = LEFT(LTRIM(RTRIM(@usrlogin)), 3),
            usrdata = CAST(@agora AS date),
            usrhora = CONVERT(varchar(8), @agora, 108)
        FROM dbo.bi bi
        INNER JOIN #linhas l
            ON l.bistamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE l.primeira = 1;

        UPDATE bi2
        SET
            u_qtdaut = l.auth_final,
            u_qtdautur = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
            u_qtdautdt = @agora,
            u_prevId = CASE
                WHEN l.auth_final > 0 THEN @prevIdStr
                ELSE ''
            END
        FROM dbo.bi2 bi2
        INNER JOIN #linhas l
            ON l.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT;
    END;

    COMMIT;

    SELECT
        @ref_n AS ref,
        @cor_cap AS cor,
        CAST(0 AS numeric(16, 2)) AS stock_disponivel,
        @disponivel_usado AS disponivel_usado,
        @simular AS simular,
        ISNULL(SUM(auth_final), 0) AS soma_proposta,
        @previsto AS previsto,
        @alocado_outros AS alocado_outros,
        @prevIdStr AS u_prevId
    FROM #linhas;

    SELECT
        l.bistamp,
        l.bostamp,
        l.obrano,
        l.dataobra,
        l.restante AS quantidade_por_satisfazer,
        l.bruto,
        l.auth_final AS quantidade_proposta
    FROM #linhas l
    ORDER BY l.dataobra ASC, l.obrano ASC, l.bistamp ASC;
END;
GO

IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
BEGIN
    GRANT EXECUTE ON dbo.sp_HCA_cancelar_encomenda TO [portal_app];
    GRANT EXECUTE ON dbo.sp_HCA_atualizar_qtd_autorizada TO [portal_app];
    GRANT EXECUTE ON dbo.sp_HCA_alocacao_proporcional TO [portal_app];
END
GO

PRINT N'OK: 111 — cancelar limpa u_prevId; alocado_outros só ndos=1 aberta.';
GO
GO


/* ========== 97 / 112_alter_prev_entrada_origem_data.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 112_alter_prev_entrada_origem_data.sql
-- Ambiente: UAT primeiro; Produção com autorização
-- Pré-requisito: 110 (obter Alocado ndos=1); 107 (guardar contínuo)
-- =============================================================================
-- Campos de utilizador por linha (Ref+Cor):
--   Origem       nvarchar(100) — texto livre (ex.: fornecedor / armazém)
--   DataPrevista date NULL    — data esperada; «ultrapassada» = DataPrevista < hoje
-- Actualiza obter + guardar para ler/gravar estes campos.
-- =============================================================================

SET NOCOUNT ON;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF COL_LENGTH(N'dbo.u_HcaPrevEntradaLin', N'Origem') IS NULL
BEGIN
    ALTER TABLE dbo.u_HcaPrevEntradaLin
        ADD Origem nvarchar(100) NOT NULL
            CONSTRAINT DF_u_HcaPrevEntradaLin_Origem DEFAULT (N'');
END;
GO

IF COL_LENGTH(N'dbo.u_HcaPrevEntradaLin', N'DataPrevista') IS NULL
BEGIN
    ALTER TABLE dbo.u_HcaPrevEntradaLin
        ADD DataPrevista date NULL;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_obter
    @id uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        p.Id,
        p.DataInicio,
        p.DataFim,
        CAST(p.Fechada AS bit) AS Fechada,
        p.FechadaEm,
        LTRIM(RTRIM(ISNULL(p.FechadaPor, N''))) AS FechadaPor
    FROM dbo.u_HcaPrevEntrada p WITH (NOLOCK)
    WHERE p.Id = @id;

    DECLARE @prevIdStr varchar(50) = CONVERT(varchar(50), @id);
    DECLARE @hoje date = CAST(GETDATE() AS date);

    CREATE TABLE #Alocado (
        Ref varchar(18) COLLATE SQL_Latin1_General_CP1_CI_AI NOT NULL,
        Cor varchar(50) COLLATE SQL_Latin1_General_CP1_CI_AI NOT NULL,
        QuantidadeAlocada decimal(18, 3) NOT NULL
    );

    INSERT INTO #Alocado (Ref, Cor, QuantidadeAlocada)
    SELECT
        LTRIM(RTRIM(bi.ref)),
        bi.u_cor,
        SUM(ISNULL(bi2.u_qtdaut, 0))
    FROM dbo.bi2 bi2 WITH (NOLOCK)
    INNER JOIN dbo.bi bi WITH (NOLOCK)
        ON bi.bistamp = bi2.bi2stamp
    INNER JOIN dbo.bo bo WITH (NOLOCK)
        ON bo.bostamp = bi.bostamp
    WHERE bi2.u_previd = @prevIdStr
      AND bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0
    GROUP BY
        LTRIM(RTRIM(bi.ref)),
        bi.u_cor;

    SELECT
        l.Id,
        l.PrevisaoId,
        LTRIM(RTRIM(l.Ref)) AS Ref,
        l.Cor AS Cor,
        LTRIM(RTRIM(ISNULL(st.design, ''))) AS Design,
        LTRIM(RTRIM(ISNULL(l.Origem, N''))) AS Origem,
        l.DataPrevista,
        CAST(
            CASE
                WHEN (l.QuantidadePrevista - ISNULL(a.QuantidadeAlocada, 0)) < 0 THEN 1
                WHEN l.DataPrevista IS NOT NULL AND l.DataPrevista < @hoje THEN 1
                ELSE 0
            END AS bit
        ) AS Ultrapassada,
        l.QuantidadePrevista,
        ISNULL(a.QuantidadeAlocada, 0) AS QuantidadeAlocada,
        (l.QuantidadePrevista - ISNULL(a.QuantidadeAlocada, 0)) AS QuantidadeDisponivel
    FROM dbo.u_HcaPrevEntradaLin l WITH (NOLOCK)
    LEFT JOIN dbo.st st WITH (NOLOCK)
        ON st.ref = l.Ref
    LEFT JOIN #Alocado a
        ON a.Ref = LTRIM(RTRIM(l.Ref))
       AND a.Cor = l.Cor
    WHERE l.PrevisaoId = @id
    ORDER BY LTRIM(RTRIM(l.Ref)), l.Cor;

    DROP TABLE #Alocado;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_guardar
    @id         uniqueidentifier,
    @usrlogin   nvarchar(100),
    @linhas     nvarchar(max), -- JSON: [{"ref":"…","cor":"…","origem":"…","dataPrevista":"yyyy-MM-dd"|null,"quantidadePrevista":0}]
    @dataInicio date = NULL,   -- legado; ignorado
    @dataFim    date = NULL    -- legado; ignorado
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @dataInicio = @dataInicio;
    SET @dataFim = @dataFim;

    BEGIN TRAN;

    DECLARE @fechada bit;

    SELECT @fechada = Fechada
    FROM dbo.u_HcaPrevEntrada WITH (UPDLOCK, HOLDLOCK)
    WHERE Id = @id;

    IF @fechada IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Previsão não encontrada.', 16, 1);
        RETURN;
    END;

    IF @fechada = 1
    BEGIN
        ROLLBACK;
        RAISERROR(N'Previsão fechada: não pode ser alterada. Use o livro contínuo aberto.', 16, 1);
        RETURN;
    END;

    UPDATE dbo.u_HcaPrevEntrada
    SET AlteradoEm = SYSUTCDATETIME(),
        AlteradoPor = LEFT(LTRIM(RTRIM(ISNULL(@usrlogin, N''))), 100)
    WHERE Id = @id;

    DELETE FROM dbo.u_HcaPrevEntradaLin WHERE PrevisaoId = @id;

    IF @linhas IS NOT NULL AND LTRIM(RTRIM(@linhas)) <> N'' AND LTRIM(RTRIM(@linhas)) <> N'[]'
    BEGIN
        ;WITH src AS (
            SELECT
                LTRIM(RTRIM(j.ref)) AS Ref,
                ISNULL(j.cor, N'') AS Cor,
                LEFT(LTRIM(RTRIM(ISNULL(j.origem, N''))), 100) AS Origem,
                TRY_CONVERT(date, NULLIF(LTRIM(RTRIM(ISNULL(j.dataPrevista, N''))), N'')) AS DataPrevista,
                CAST(j.quantidadePrevista AS numeric(16, 2)) AS QuantidadePrevista
            FROM OPENJSON(@linhas)
            WITH (
                ref nvarchar(40) '$.ref',
                cor nvarchar(100) '$.cor',
                origem nvarchar(100) '$.origem',
                dataPrevista nvarchar(30) '$.dataPrevista',
                quantidadePrevista float '$.quantidadePrevista'
            ) j
        ),
        dedup AS (
            SELECT
                Ref,
                Cor,
                Origem,
                DataPrevista,
                QuantidadePrevista,
                ROW_NUMBER() OVER (
                    PARTITION BY Ref, Cor
                    ORDER BY (SELECT NULL)
                ) AS rn
            FROM src
            WHERE Ref <> N''
        )
        INSERT INTO dbo.u_HcaPrevEntradaLin (
            PrevisaoId,
            Ref,
            Cor,
            QuantidadePrevista,
            Origem,
            DataPrevista
        )
        SELECT
            @id,
            LEFT(d.Ref, 18),
            LEFT(d.Cor, 100),
            CASE WHEN d.QuantidadePrevista < 0 THEN 0 ELSE d.QuantidadePrevista END,
            ISNULL(d.Origem, N''),
            d.DataPrevista
        FROM dedup d
        WHERE d.rn = 1
          AND EXISTS (
              SELECT 1
              FROM dbo.stobs o WITH (NOLOCK)
              WHERE LTRIM(RTRIM(o.ref)) = d.Ref
                AND CAST(ISNULL(o.u_dispPort, 0) AS bit) = 1
          );
    END;

    COMMIT TRAN;

    EXEC dbo.sp_HCA_prev_entrada_obter @id = @id;
END;
GO

IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
BEGIN
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_obter TO [portal_app];
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_guardar TO [portal_app];
END
GO

PRINT N'OK: 112 — Origem + DataPrevista em u_HcaPrevEntradaLin; obter/guardar actualizados.';
GO
GO


/* ========== 98 / 113_alter_prev_entrada_sem_data_prevista.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 113_alter_prev_entrada_sem_data_prevista.sql
-- Ambiente: UAT primeiro; Produção com autorização
-- Pré-requisito: 112 (Origem + DataPrevista)
-- =============================================================================
-- Remove DataPrevista do contrato obter/guardar.
-- Mantém Origem (filtro UI). Ultrapassada = Disponível < 0.
-- Coluna DataPrevista fica órfã (DROP opcional abaixo).
-- =============================================================================

SET NOCOUNT ON;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_obter
    @id uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        p.Id,
        p.DataInicio,
        p.DataFim,
        CAST(p.Fechada AS bit) AS Fechada,
        p.FechadaEm,
        LTRIM(RTRIM(ISNULL(p.FechadaPor, N''))) AS FechadaPor
    FROM dbo.u_HcaPrevEntrada p WITH (NOLOCK)
    WHERE p.Id = @id;

    DECLARE @prevIdStr varchar(50) = CONVERT(varchar(50), @id);

    CREATE TABLE #Alocado (
        Ref varchar(18) COLLATE SQL_Latin1_General_CP1_CI_AI NOT NULL,
        Cor varchar(50) COLLATE SQL_Latin1_General_CP1_CI_AI NOT NULL,
        QuantidadeAlocada decimal(18, 3) NOT NULL
    );

    INSERT INTO #Alocado (Ref, Cor, QuantidadeAlocada)
    SELECT
        LTRIM(RTRIM(bi.ref)),
        bi.u_cor,
        SUM(ISNULL(bi2.u_qtdaut, 0))
    FROM dbo.bi2 bi2 WITH (NOLOCK)
    INNER JOIN dbo.bi bi WITH (NOLOCK)
        ON bi.bistamp = bi2.bi2stamp
    INNER JOIN dbo.bo bo WITH (NOLOCK)
        ON bo.bostamp = bi.bostamp
    WHERE bi2.u_previd = @prevIdStr
      AND bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0
    GROUP BY
        LTRIM(RTRIM(bi.ref)),
        bi.u_cor;

    SELECT
        l.Id,
        l.PrevisaoId,
        LTRIM(RTRIM(l.Ref)) AS Ref,
        l.Cor AS Cor,
        LTRIM(RTRIM(ISNULL(st.design, ''))) AS Design,
        LTRIM(RTRIM(ISNULL(l.Origem, N''))) AS Origem,
        CAST(
            CASE
                WHEN (l.QuantidadePrevista - ISNULL(a.QuantidadeAlocada, 0)) < 0 THEN 1
                ELSE 0
            END AS bit
        ) AS Ultrapassada,
        l.QuantidadePrevista,
        ISNULL(a.QuantidadeAlocada, 0) AS QuantidadeAlocada,
        (l.QuantidadePrevista - ISNULL(a.QuantidadeAlocada, 0)) AS QuantidadeDisponivel
    FROM dbo.u_HcaPrevEntradaLin l WITH (NOLOCK)
    LEFT JOIN dbo.st st WITH (NOLOCK)
        ON st.ref = l.Ref
    LEFT JOIN #Alocado a
        ON a.Ref = LTRIM(RTRIM(l.Ref))
       AND a.Cor = l.Cor
    WHERE l.PrevisaoId = @id
    ORDER BY LTRIM(RTRIM(l.Ref)), l.Cor;

    DROP TABLE #Alocado;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_guardar
    @id         uniqueidentifier,
    @usrlogin   nvarchar(100),
    @linhas     nvarchar(max), -- JSON: [{"ref":"…","cor":"…","origem":"…","quantidadePrevista":0}]
    @dataInicio date = NULL,   -- legado; ignorado
    @dataFim    date = NULL    -- legado; ignorado
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @dataInicio = @dataInicio;
    SET @dataFim = @dataFim;

    BEGIN TRAN;

    DECLARE @fechada bit;

    SELECT @fechada = Fechada
    FROM dbo.u_HcaPrevEntrada WITH (UPDLOCK, HOLDLOCK)
    WHERE Id = @id;

    IF @fechada IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Previsão não encontrada.', 16, 1);
        RETURN;
    END;

    IF @fechada = 1
    BEGIN
        ROLLBACK;
        RAISERROR(N'Previsão fechada: não pode ser alterada. Use o livro contínuo aberto.', 16, 1);
        RETURN;
    END;

    UPDATE dbo.u_HcaPrevEntrada
    SET AlteradoEm = SYSUTCDATETIME(),
        AlteradoPor = LEFT(LTRIM(RTRIM(ISNULL(@usrlogin, N''))), 100)
    WHERE Id = @id;

    DELETE FROM dbo.u_HcaPrevEntradaLin WHERE PrevisaoId = @id;

    IF @linhas IS NOT NULL AND LTRIM(RTRIM(@linhas)) <> N'' AND LTRIM(RTRIM(@linhas)) <> N'[]'
    BEGIN
        ;WITH src AS (
            SELECT
                LTRIM(RTRIM(j.ref)) AS Ref,
                ISNULL(j.cor, N'') AS Cor,
                LEFT(LTRIM(RTRIM(ISNULL(j.origem, N''))), 100) AS Origem,
                CAST(j.quantidadePrevista AS numeric(16, 2)) AS QuantidadePrevista
            FROM OPENJSON(@linhas)
            WITH (
                ref nvarchar(40) '$.ref',
                cor nvarchar(100) '$.cor',
                origem nvarchar(100) '$.origem',
                quantidadePrevista float '$.quantidadePrevista'
            ) j
        ),
        dedup AS (
            SELECT
                Ref,
                Cor,
                Origem,
                QuantidadePrevista,
                ROW_NUMBER() OVER (
                    PARTITION BY Ref, Cor
                    ORDER BY (SELECT NULL)
                ) AS rn
            FROM src
            WHERE Ref <> N''
        )
        INSERT INTO dbo.u_HcaPrevEntradaLin (
            PrevisaoId,
            Ref,
            Cor,
            QuantidadePrevista,
            Origem
        )
        SELECT
            @id,
            LEFT(d.Ref, 18),
            LEFT(d.Cor, 100),
            CASE WHEN d.QuantidadePrevista < 0 THEN 0 ELSE d.QuantidadePrevista END,
            ISNULL(d.Origem, N'')
        FROM dedup d
        WHERE d.rn = 1
          AND EXISTS (
              SELECT 1
              FROM dbo.stobs o WITH (NOLOCK)
              WHERE LTRIM(RTRIM(o.ref)) = d.Ref
                AND CAST(ISNULL(o.u_dispPort, 0) AS bit) = 1
          );
    END;

    COMMIT TRAN;

    EXEC dbo.sp_HCA_prev_entrada_obter @id = @id;
END;
GO

IF COL_LENGTH(N'dbo.u_HcaPrevEntradaLin', N'DataPrevista') IS NOT NULL
BEGIN
    ALTER TABLE dbo.u_HcaPrevEntradaLin DROP COLUMN DataPrevista;
END;
GO

IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
BEGIN
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_obter TO [portal_app];
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_guardar TO [portal_app];
END
GO

PRINT N'OK: 113 — remove DataPrevista; Origem mantida; Ultrapassada = Disponível < 0.';
GO
GO


/* ========== 99 / 114_create_sp_HCA_autorizar_lote_picking.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 114_create_sp_HCA_autorizar_lote_picking.sql
-- Ambiente: UAT primeiro; Produção com autorização
-- Pré-requisito: 111 (autorizar/alocado ndos=1); 086 (pronta picking)
-- =============================================================================
-- Autoriza um lote de encomendas (ndos=1 Em Aberto) e marca u_pickrdy=1.
-- Cobertura 2C: só entram encomendas que cabem por completo no Stock Previsto
-- (Ref+Cor). Ordem = ordem do JSON @bostamps (ordem do ecrã).
-- =============================================================================

SET NOCOUNT ON;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_autorizar_lote_picking
    @bostamps  nvarchar(max), -- JSON: ["stamp1","stamp2",…] na ordem do ecrã
    @usrlogin  varchar(100),
    @usrinis   varchar(3) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @usrlogin IS NULL OR LTRIM(RTRIM(@usrlogin)) = ''
    BEGIN
        RAISERROR(N'usrlogin obrigatório.', 16, 1);
        RETURN;
    END;

    IF @bostamps IS NULL OR LTRIM(RTRIM(@bostamps)) = N'' OR LTRIM(RTRIM(@bostamps)) = N'[]'
    BEGIN
        RAISERROR(N'Seleccione pelo menos uma encomenda.', 16, 1);
        RETURN;
    END;

    DECLARE
        @agora datetime = GETDATE(),
        @usrdata datetime,
        @usrhora varchar(8),
        @usrinis_n varchar(3),
        @prevIdGuid uniqueidentifier,
        @prevIdStr varchar(50);

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis_n = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrinis, ''), @usrlogin))), 3);

    CREATE TABLE #Ordem (
        seq int NOT NULL PRIMARY KEY,
        bostamp varchar(25) COLLATE DATABASE_DEFAULT NOT NULL
    );

    INSERT INTO #Ordem (seq, bostamp)
    SELECT
        CAST([key] AS int),
        LEFT(LTRIM(RTRIM(CAST([value] AS nvarchar(50)))), 25)
    FROM OPENJSON(@bostamps)
    WHERE LTRIM(RTRIM(CAST([value] AS nvarchar(50)))) <> N'';

    IF NOT EXISTS (SELECT 1 FROM #Ordem)
    BEGIN
        RAISERROR(N'Seleccione pelo menos uma encomenda.', 16, 1);
        RETURN;
    END;

    CREATE TABLE #Resultado (
        incluida bit NOT NULL,
        bostamp varchar(25) COLLATE DATABASE_DEFAULT NOT NULL,
        obrano int NULL,
        motivo nvarchar(200) NOT NULL
    );

    CREATE TABLE #Pool (
        Ref varchar(18) COLLATE SQL_Latin1_General_CP1_CI_AI NOT NULL,
        Cor varchar(100) COLLATE SQL_Latin1_General_CP1_CI_AI NOT NULL,
        Disponivel numeric(18, 3) NOT NULL,
        PRIMARY KEY (Ref, Cor)
    );

    BEGIN TRAN;

    SELECT TOP (1)
        @prevIdGuid = p.Id,
        @prevIdStr = CONVERT(varchar(50), p.Id)
    FROM dbo.u_HcaPrevEntrada p WITH (UPDLOCK, HOLDLOCK)
    WHERE ISNULL(p.Fechada, 0) = 0
    ORDER BY p.DataInicio ASC, p.CriadoEm ASC;

    IF @prevIdGuid IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Não existe uma previsão de entrada aberta.', 16, 1);
        RETURN;
    END;

    /* Pool = Previsto − Alocado fora do lote seleccionado. */
    INSERT INTO #Pool (Ref, Cor, Disponivel)
    SELECT
        LTRIM(RTRIM(l.Ref)),
        l.Cor,
        l.QuantidadePrevista - ISNULL(a.Alocado, 0)
    FROM dbo.u_HcaPrevEntradaLin l WITH (UPDLOCK, HOLDLOCK)
    OUTER APPLY (
        SELECT SUM(ISNULL(bi2.u_qtdaut, 0)) AS Alocado
        FROM dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
        INNER JOIN dbo.bi bi WITH (UPDLOCK, ROWLOCK)
            ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
        INNER JOIN dbo.bo bo WITH (UPDLOCK, ROWLOCK)
            ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
        WHERE bo.ndos = 1
          AND ISNULL(bo.fechada, 0) = 0
          AND LTRIM(RTRIM(ISNULL(bi2.u_prevId, ''))) COLLATE DATABASE_DEFAULT
              = @prevIdStr COLLATE DATABASE_DEFAULT
          AND LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
              = LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT
          AND bi.u_cor COLLATE DATABASE_DEFAULT = l.Cor COLLATE DATABASE_DEFAULT
          AND NOT EXISTS (
              SELECT 1
              FROM #Ordem o
              WHERE o.bostamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
          )
    ) a
    WHERE l.PrevisaoId = @prevIdGuid;

    DECLARE
        @seq int,
        @bostamp varchar(25),
        @obrano int,
        @pickrdy bit,
        @pickstat int,
        @fechada bit,
        @ndos int,
        @cabe bit,
        @motivo nvarchar(200);

    DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT seq, bostamp FROM #Ordem ORDER BY seq;

    OPEN cur;
    FETCH NEXT FROM cur INTO @seq, @bostamp;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @obrano = NULL;
        SET @pickrdy = NULL;
        SET @pickstat = NULL;
        SET @fechada = NULL;
        SET @ndos = NULL;
        SET @cabe = 1;
        SET @motivo = N'';

        SELECT
            @obrano = bo.obrano,
            @fechada = CAST(ISNULL(bo.fechada, 0) AS bit),
            @ndos = bo.ndos,
            @pickrdy = CAST(ISNULL(bo3.u_pickrdy, 0) AS bit),
            @pickstat = CAST(ISNULL(bo3.u_pickstat, 0) AS int)
        FROM dbo.bo bo WITH (UPDLOCK, ROWLOCK)
        LEFT JOIN dbo.bo3 bo3 WITH (UPDLOCK, ROWLOCK)
            ON bo3.bo3stamp COLLATE DATABASE_DEFAULT = bo.bostamp COLLATE DATABASE_DEFAULT
        WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

        IF @ndos IS NULL
        BEGIN
            INSERT INTO #Resultado (incluida, bostamp, obrano, motivo)
            VALUES (0, @bostamp, NULL, N'Encomenda não encontrada.');
            GOTO NEXT_ORD;
        END;

        IF @ndos <> 1 OR ISNULL(@fechada, 1) = 1
        BEGIN
            INSERT INTO #Resultado (incluida, bostamp, obrano, motivo)
            VALUES (0, @bostamp, @obrano, N'Documento inválido ou fechado.');
            GOTO NEXT_ORD;
        END;

        IF ISNULL(@pickrdy, 0) = 1 OR ISNULL(@pickstat, 0) <> 0
        BEGIN
            INSERT INTO #Resultado (incluida, bostamp, obrano, motivo)
            VALUES (0, @bostamp, @obrano, N'Já está em Picking.');
            GOTO NEXT_ORD;
        END;

        /* Necessidade por Ref+Cor (restante a satisfazer). */
        IF OBJECT_ID('tempdb..#Need') IS NOT NULL
            DROP TABLE #Need;

        CREATE TABLE #Need (
            Ref varchar(18) COLLATE SQL_Latin1_General_CP1_CI_AI NOT NULL,
            Cor varchar(100) COLLATE SQL_Latin1_General_CP1_CI_AI NOT NULL,
            Qty numeric(18, 3) NOT NULL,
            PRIMARY KEY (Ref, Cor)
        );

        INSERT INTO #Need (Ref, Cor, Qty)
        SELECT
            LTRIM(RTRIM(bi.ref)),
            ISNULL(bi.u_cor, N''),
            SUM(ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2)
        FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
        LEFT JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND LTRIM(RTRIM(ISNULL(bi.ref, N''))) <> N''
          AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0
        GROUP BY LTRIM(RTRIM(bi.ref)), ISNULL(bi.u_cor, N'');

        IF NOT EXISTS (SELECT 1 FROM #Need)
        BEGIN
            INSERT INTO #Resultado (incluida, bostamp, obrano, motivo)
            VALUES (0, @bostamp, @obrano, N'Sem quantidade por satisfazer.');
            GOTO NEXT_ORD;
        END;

        /* Todas as Ref+Cor têm de existir na previsão e caber no pool. */
        IF EXISTS (
            SELECT 1
            FROM #Need n
            WHERE NOT EXISTS (
                SELECT 1
                FROM #Pool p
                WHERE p.Ref = n.Ref AND p.Cor = n.Cor
            )
        )
        BEGIN
            SELECT TOP (1) @motivo =
                N'Sem quantidade prevista para ' + n.Ref
                + CASE WHEN n.Cor = N'' THEN N'' ELSE N' / ' + n.Cor END + N'.'
            FROM #Need n
            WHERE NOT EXISTS (
                SELECT 1 FROM #Pool p WHERE p.Ref = n.Ref AND p.Cor = n.Cor
            );

            INSERT INTO #Resultado (incluida, bostamp, obrano, motivo)
            VALUES (0, @bostamp, @obrano, ISNULL(@motivo, N'Sem quantidade prevista.'));
            GOTO NEXT_ORD;
        END;

        IF EXISTS (
            SELECT 1
            FROM #Need n
            INNER JOIN #Pool p ON p.Ref = n.Ref AND p.Cor = n.Cor
            WHERE n.Qty > p.Disponivel
        )
        BEGIN
            SELECT TOP (1) @motivo =
                N'Stock Previsto insuficiente para ' + n.Ref
                + CASE WHEN n.Cor = N'' THEN N'' ELSE N' / ' + n.Cor END
                + N' (precisa '
                + CONVERT(nvarchar(40), CAST(n.Qty AS float))
                + N', disponível '
                + CONVERT(nvarchar(40), CAST(p.Disponivel AS float))
                + N').'
            FROM #Need n
            INNER JOIN #Pool p ON p.Ref = n.Ref AND p.Cor = n.Cor
            WHERE n.Qty > p.Disponivel;

            INSERT INTO #Resultado (incluida, bostamp, obrano, motivo)
            VALUES (0, @bostamp, @obrano, ISNULL(@motivo, N'Stock Previsto insuficiente.'));
            GOTO NEXT_ORD;
        END;

        /* Snapshot das linhas a autorizar (restante) antes de escrever. */
        IF OBJECT_ID('tempdb..#LinAuth') IS NOT NULL
            DROP TABLE #LinAuth;

        CREATE TABLE #LinAuth (
            bistamp varchar(25) COLLATE DATABASE_DEFAULT NOT NULL PRIMARY KEY,
            qtt_atual numeric(16, 2) NOT NULL,
            edebito numeric(16, 2) NOT NULL,
            qttorig_atual numeric(16, 2) NOT NULL,
            qtdaut_atual numeric(16, 2) NOT NULL,
            qtdautur_atual varchar(100) COLLATE DATABASE_DEFAULT NOT NULL,
            restante numeric(16, 2) NOT NULL,
            primeira bit NOT NULL
        );

        INSERT INTO #LinAuth (
            bistamp, qtt_atual, edebito, qttorig_atual, qtdaut_atual, qtdautur_atual, restante, primeira
        )
        SELECT
            bi.bistamp,
            bi.qtt,
            bi.edebito,
            ISNULL(bi2.u_qttorig, 0),
            ISNULL(bi2.u_qtdaut, 0),
            LTRIM(RTRIM(ISNULL(bi2.u_qtdautur, ''))),
            ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2,
            CASE WHEN LTRIM(RTRIM(ISNULL(bi2.u_qtdautur, ''))) = '' THEN 1 ELSE 0 END
        FROM dbo.bi bi WITH (UPDLOCK, ROWLOCK)
        LEFT JOIN dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
          AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0;

        INSERT INTO dbo.bi2 (bi2stamp)
        SELECT a.bistamp
        FROM #LinAuth a
        WHERE NOT EXISTS (
            SELECT 1 FROM dbo.bi2 bi2 WITH (UPDLOCK, ROWLOCK)
            WHERE bi2.bi2stamp COLLATE DATABASE_DEFAULT = a.bistamp COLLATE DATABASE_DEFAULT
        );

        UPDATE bi2
        SET u_qttorig = CASE
                WHEN ISNULL(bi2.u_qttorig, 0) = 0 THEN a.qtt_atual
                ELSE bi2.u_qttorig
            END
        FROM dbo.bi2 bi2
        INNER JOIN #LinAuth a
            ON a.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
        WHERE a.primeira = 1;

        UPDATE bi
        SET
            qtt = a.restante,
            ettdeb = ROUND(a.restante * a.edebito, 2),
            usrinis = @usrinis_n,
            usrdata = @usrdata,
            usrhora = @usrhora
        FROM dbo.bi bi
        INNER JOIN #LinAuth a
            ON a.bistamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        WHERE a.primeira = 1
           OR a.qtdaut_atual <> a.restante;

        UPDATE bi2
        SET
            u_qtdaut = a.restante,
            u_qtdautur = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
            u_qtdautdt = @agora,
            u_prevId = @prevIdStr
        FROM dbo.bi2 bi2
        INNER JOIN #LinAuth a
            ON a.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT;

        DROP TABLE #LinAuth;

        IF NOT EXISTS (
            SELECT 1 FROM dbo.bo3 WITH (UPDLOCK, ROWLOCK)
            WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
        )
            INSERT INTO dbo.bo3 (bo3stamp) VALUES (@bostamp);

        UPDATE dbo.bo3
        SET
            u_pickrdy = 1,
            u_pickstat = 1,
            u_pickrdr = LEFT(LTRIM(RTRIM(@usrlogin)), 100),
            u_pickrdt = @agora,
            u_pickcobs = ''
        WHERE bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

        UPDATE dbo.bo
        SET
            usrinis = @usrinis_n,
            usrdata = @usrdata,
            usrhora = @usrhora
        WHERE bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

        /* Consumir pool. */
        UPDATE p
        SET Disponivel = p.Disponivel - n.Qty
        FROM #Pool p
        INNER JOIN #Need n ON n.Ref = p.Ref AND n.Cor = p.Cor;

        INSERT INTO #Resultado (incluida, bostamp, obrano, motivo)
        VALUES (1, @bostamp, @obrano, N'');

    NEXT_ORD:
        IF OBJECT_ID('tempdb..#Need') IS NOT NULL
            DROP TABLE #Need;

        FETCH NEXT FROM cur INTO @seq, @bostamp;
    END;

    CLOSE cur;
    DEALLOCATE cur;

    COMMIT TRAN;

    SELECT
        r.bostamp AS BoStamp,
        r.obrano AS Obrano
    FROM #Resultado r
    WHERE r.incluida = 1
    ORDER BY (
        SELECT o.seq FROM #Ordem o
        WHERE o.bostamp COLLATE DATABASE_DEFAULT = r.bostamp COLLATE DATABASE_DEFAULT
    );

    SELECT
        r.bostamp AS BoStamp,
        r.obrano AS Obrano,
        r.motivo AS Motivo
    FROM #Resultado r
    WHERE r.incluida = 0
    ORDER BY (
        SELECT o.seq FROM #Ordem o
        WHERE o.bostamp COLLATE DATABASE_DEFAULT = r.bostamp COLLATE DATABASE_DEFAULT
    );

    DROP TABLE #Ordem;
    DROP TABLE #Resultado;
    DROP TABLE #Pool;
END;
GO

IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
    GRANT EXECUTE ON dbo.sp_HCA_autorizar_lote_picking TO [portal_app];
GO

PRINT N'OK: 114 — sp_HCA_autorizar_lote_picking (2C, ordem do ecrã).';
GO
GO


/* ========== 100 / 115_alter_prev_entrada_atualizar_qtd_encomendas.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 115_alter_prev_entrada_atualizar_qtd_encomendas.sql
-- Ambiente: UAT primeiro; Produção com autorização
-- Pré-requisito: 107 (actualizar contínuo); 113 (obter)
-- =============================================================================
-- «Actualizar de encomendas»: QuantidadePrevista = SUM(restante) das encomendas
-- cliente abertas (ndos=1) por Ref+Cor — em TODAS as linhas existentes (não só qty=0),
-- e adiciona Ref+Cor novos. Não remove linhas manuais sem encomenda.
-- =============================================================================

SET NOCOUNT ON;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_atualizar_linhas
    @id       uniqueidentifier,
    @usrlogin nvarchar(100)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    DECLARE
        @fechada bit,
        @adicionadas int = 0,
        @actualizadas int = 0;

    SELECT @fechada = Fechada
    FROM dbo.u_HcaPrevEntrada WITH (UPDLOCK, ROWLOCK)
    WHERE Id = @id;

    IF @fechada IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Previsão não encontrada.', 16, 1);
        RETURN;
    END;

    IF @fechada = 1
    BEGIN
        ROLLBACK;
        RAISERROR(N'Previsão fechada: não pode ser actualizada.', 16, 1);
        RETURN;
    END;

    IF OBJECT_ID('tempdb..#Candidatos') IS NOT NULL
        DROP TABLE #Candidatos;

    CREATE TABLE #Candidatos (
        Ref varchar(18) COLLATE DATABASE_DEFAULT NOT NULL,
        Cor nvarchar(100) COLLATE DATABASE_DEFAULT NOT NULL,
        QuantidadePrevista numeric(16, 2) NOT NULL,
        PRIMARY KEY (Ref, Cor)
    );

    INSERT INTO #Candidatos (Ref, Cor, QuantidadePrevista)
    SELECT
        LEFT(LTRIM(RTRIM(bi.ref)), 18),
        ISNULL(bi.u_cor, N''),
        SUM(ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2)
    FROM dbo.bi bi WITH (NOLOCK)
    INNER JOIN dbo.bo bo WITH (NOLOCK)
        ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    INNER JOIN dbo.stobs o WITH (NOLOCK)
        ON LTRIM(RTRIM(o.ref)) COLLATE DATABASE_DEFAULT
         = LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
    WHERE bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0
      AND CAST(ISNULL(o.u_dispPort, 0) AS bit) = 1
      AND LTRIM(RTRIM(ISNULL(bi.ref, N''))) <> N''
      AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0
    GROUP BY
        LEFT(LTRIM(RTRIM(bi.ref)), 18),
        ISNULL(bi.u_cor, N'');

    INSERT INTO dbo.u_HcaPrevEntradaLin (PrevisaoId, Ref, Cor, QuantidadePrevista)
    SELECT
        @id,
        c.Ref,
        c.Cor,
        c.QuantidadePrevista
    FROM #Candidatos c
    WHERE NOT EXISTS (
        SELECT 1
        FROM dbo.u_HcaPrevEntradaLin l WITH (UPDLOCK, HOLDLOCK)
        WHERE l.PrevisaoId = @id
          AND LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT
              = c.Ref COLLATE DATABASE_DEFAULT
          AND l.Cor COLLATE DATABASE_DEFAULT = c.Cor COLLATE DATABASE_DEFAULT
    );

    SET @adicionadas = @@ROWCOUNT;

    UPDATE l
    SET QuantidadePrevista = c.QuantidadePrevista
    FROM dbo.u_HcaPrevEntradaLin l
    INNER JOIN #Candidatos c
        ON LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT = c.Ref COLLATE DATABASE_DEFAULT
       AND l.Cor COLLATE DATABASE_DEFAULT = c.Cor COLLATE DATABASE_DEFAULT
    WHERE l.PrevisaoId = @id
      AND l.QuantidadePrevista <> c.QuantidadePrevista;

    SET @actualizadas = @@ROWCOUNT;

    UPDATE dbo.u_HcaPrevEntrada
    SET AlteradoEm = SYSUTCDATETIME(),
        AlteradoPor = LEFT(LTRIM(RTRIM(ISNULL(@usrlogin, N''))), 100)
    WHERE Id = @id;

    COMMIT TRAN;

    DROP TABLE #Candidatos;

    SELECT
        @adicionadas AS LinhasAdicionadas,
        @actualizadas AS LinhasActualizadas;

    EXEC dbo.sp_HCA_prev_entrada_obter @id = @id;
END;
GO

IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_atualizar_linhas TO [portal_app];
GO

PRINT N'OK: 115 — actualizar Previsto = soma restante de todas as encomendas abertas.';
GO
GO


/* ========== 101 / 116_alter_prev_entrada_atualizar_modo.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 116_alter_prev_entrada_atualizar_modo.sql
-- Ambiente: UAT primeiro; Produção com autorização
-- Pré-requisito: 115 (actualizar qtd encomendas)
-- =============================================================================
-- @modo:
--   'zeros' — adiciona Ref+Cor novos; só actualiza linhas com QuantidadePrevista = 0
--   'todas' — adiciona novos; actualiza TODAS as linhas para SUM(restante)
-- =============================================================================

SET NOCOUNT ON;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_atualizar_linhas
    @id       uniqueidentifier,
    @usrlogin nvarchar(100),
    @modo     nvarchar(10) = N'zeros' -- 'zeros' | 'todas'
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @modo = LOWER(LTRIM(RTRIM(ISNULL(@modo, N'zeros'))));
    IF @modo NOT IN (N'zeros', N'todas')
        SET @modo = N'zeros';

    BEGIN TRAN;

    DECLARE
        @fechada bit,
        @adicionadas int = 0,
        @actualizadas int = 0;

    SELECT @fechada = Fechada
    FROM dbo.u_HcaPrevEntrada WITH (UPDLOCK, ROWLOCK)
    WHERE Id = @id;

    IF @fechada IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Previsão não encontrada.', 16, 1);
        RETURN;
    END;

    IF @fechada = 1
    BEGIN
        ROLLBACK;
        RAISERROR(N'Previsão fechada: não pode ser actualizada.', 16, 1);
        RETURN;
    END;

    IF OBJECT_ID('tempdb..#Candidatos') IS NOT NULL
        DROP TABLE #Candidatos;

    CREATE TABLE #Candidatos (
        Ref varchar(18) COLLATE DATABASE_DEFAULT NOT NULL,
        Cor nvarchar(100) COLLATE DATABASE_DEFAULT NOT NULL,
        QuantidadePrevista numeric(16, 2) NOT NULL,
        PRIMARY KEY (Ref, Cor)
    );

    INSERT INTO #Candidatos (Ref, Cor, QuantidadePrevista)
    SELECT
        LEFT(LTRIM(RTRIM(bi.ref)), 18),
        ISNULL(bi.u_cor, N''),
        SUM(ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2)
    FROM dbo.bi bi WITH (NOLOCK)
    INNER JOIN dbo.bo bo WITH (NOLOCK)
        ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    INNER JOIN dbo.stobs o WITH (NOLOCK)
        ON LTRIM(RTRIM(o.ref)) COLLATE DATABASE_DEFAULT
         = LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
    WHERE bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0
      AND CAST(ISNULL(o.u_dispPort, 0) AS bit) = 1
      AND LTRIM(RTRIM(ISNULL(bi.ref, N''))) <> N''
      AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0
    GROUP BY
        LEFT(LTRIM(RTRIM(bi.ref)), 18),
        ISNULL(bi.u_cor, N'');

    INSERT INTO dbo.u_HcaPrevEntradaLin (PrevisaoId, Ref, Cor, QuantidadePrevista)
    SELECT
        @id,
        c.Ref,
        c.Cor,
        c.QuantidadePrevista
    FROM #Candidatos c
    WHERE NOT EXISTS (
        SELECT 1
        FROM dbo.u_HcaPrevEntradaLin l WITH (UPDLOCK, HOLDLOCK)
        WHERE l.PrevisaoId = @id
          AND LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT
              = c.Ref COLLATE DATABASE_DEFAULT
          AND l.Cor COLLATE DATABASE_DEFAULT = c.Cor COLLATE DATABASE_DEFAULT
    );

    SET @adicionadas = @@ROWCOUNT;

    IF @modo = N'todas'
    BEGIN
        UPDATE l
        SET QuantidadePrevista = c.QuantidadePrevista
        FROM dbo.u_HcaPrevEntradaLin l
        INNER JOIN #Candidatos c
            ON LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT = c.Ref COLLATE DATABASE_DEFAULT
           AND l.Cor COLLATE DATABASE_DEFAULT = c.Cor COLLATE DATABASE_DEFAULT
        WHERE l.PrevisaoId = @id
          AND l.QuantidadePrevista <> c.QuantidadePrevista;

        SET @actualizadas = @@ROWCOUNT;
    END
    ELSE
    BEGIN
        UPDATE l
        SET QuantidadePrevista = c.QuantidadePrevista
        FROM dbo.u_HcaPrevEntradaLin l
        INNER JOIN #Candidatos c
            ON LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT = c.Ref COLLATE DATABASE_DEFAULT
           AND l.Cor COLLATE DATABASE_DEFAULT = c.Cor COLLATE DATABASE_DEFAULT
        WHERE l.PrevisaoId = @id
          AND l.QuantidadePrevista = 0
          AND c.QuantidadePrevista <> 0;

        SET @actualizadas = @@ROWCOUNT;
    END;

    UPDATE dbo.u_HcaPrevEntrada
    SET AlteradoEm = SYSUTCDATETIME(),
        AlteradoPor = LEFT(LTRIM(RTRIM(ISNULL(@usrlogin, N''))), 100)
    WHERE Id = @id;

    COMMIT TRAN;

    DROP TABLE #Candidatos;

    SELECT
        @adicionadas AS LinhasAdicionadas,
        @actualizadas AS LinhasActualizadas;

    EXEC dbo.sp_HCA_prev_entrada_obter @id = @id;
END;
GO

IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_atualizar_linhas TO [portal_app];
GO

PRINT N'OK: 116 — actualizar linhas com @modo zeros|todas.';
GO
GO


/* ========== 102 / 117_alter_prev_entrada_atualizar_simular.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 117_alter_prev_entrada_atualizar_simular.sql
-- Ambiente: UAT primeiro; Produção com autorização
-- Pré-requisito: 116 (@modo zeros|todas)
-- =============================================================================
-- @simular = 1: não grava; devolve propostas (Ref, Cor, Design, qty actual/proposta).
-- @simular = 0: comportamento 116 (grava).
-- UI: simular → rascunho assinalado → Guardar alterações.
-- =============================================================================

SET NOCOUNT ON;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_atualizar_linhas
    @id       uniqueidentifier,
    @usrlogin nvarchar(100),
    @modo     nvarchar(10) = N'zeros', -- 'zeros' | 'todas'
    @simular  bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @modo = LOWER(LTRIM(RTRIM(ISNULL(@modo, N'zeros'))));
    IF @modo NOT IN (N'zeros', N'todas')
        SET @modo = N'zeros';
    SET @simular = ISNULL(@simular, 0);

    DECLARE
        @fechada bit,
        @adicionadas int = 0,
        @actualizadas int = 0;

    IF @simular = 1
    BEGIN
        SELECT @fechada = Fechada
        FROM dbo.u_HcaPrevEntrada WITH (NOLOCK)
        WHERE Id = @id;

        IF @fechada IS NULL
        BEGIN
            RAISERROR(N'Previsão não encontrada.', 16, 1);
            RETURN;
        END;

        IF @fechada = 1
        BEGIN
            RAISERROR(N'Previsão fechada: não pode ser actualizada.', 16, 1);
            RETURN;
        END;

        ;WITH candidatos AS (
            SELECT
                LEFT(LTRIM(RTRIM(bi.ref)), 18) AS Ref,
                ISNULL(bi.u_cor, N'') AS Cor,
                CAST(SUM(ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) AS numeric(16, 2)) AS QuantidadeProposta
            FROM dbo.bi bi WITH (NOLOCK)
            INNER JOIN dbo.bo bo WITH (NOLOCK)
                ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
            LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
                ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
            INNER JOIN dbo.stobs o WITH (NOLOCK)
                ON LTRIM(RTRIM(o.ref)) COLLATE DATABASE_DEFAULT
                 = LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
            WHERE bo.ndos = 1
              AND ISNULL(bo.fechada, 0) = 0
              AND CAST(ISNULL(o.u_dispPort, 0) AS bit) = 1
              AND LTRIM(RTRIM(ISNULL(bi.ref, N''))) <> N''
              AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0
            GROUP BY
                LEFT(LTRIM(RTRIM(bi.ref)), 18),
                ISNULL(bi.u_cor, N'')
        ),
        propostas AS (
            SELECT
                c.Ref,
                c.Cor,
                LTRIM(RTRIM(ISNULL(st.design, N''))) AS Design,
                CAST(ISNULL(l.QuantidadePrevista, 0) AS numeric(16, 2)) AS QuantidadeAtual,
                c.QuantidadeProposta,
                CAST(CASE WHEN l.Id IS NULL THEN 1 ELSE 0 END AS bit) AS Nova,
                CAST(CASE
                    WHEN l.Id IS NULL THEN 1
                    WHEN @modo = N'todas' AND ISNULL(l.QuantidadePrevista, 0) <> c.QuantidadeProposta THEN 1
                    WHEN @modo = N'zeros'
                         AND ISNULL(l.QuantidadePrevista, 0) = 0
                         AND c.QuantidadeProposta <> 0 THEN 1
                    ELSE 0
                END AS bit) AS Alterada
            FROM candidatos c
            LEFT JOIN dbo.u_HcaPrevEntradaLin l WITH (NOLOCK)
                ON l.PrevisaoId = @id
               AND LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT = c.Ref COLLATE DATABASE_DEFAULT
               AND l.Cor COLLATE DATABASE_DEFAULT = c.Cor COLLATE DATABASE_DEFAULT
            LEFT JOIN dbo.st st WITH (NOLOCK)
                ON st.ref = c.Ref
        )
        SELECT
            Ref,
            Cor,
            Design,
            QuantidadeAtual,
            QuantidadeProposta,
            Nova,
            Alterada
        FROM propostas
        WHERE Alterada = 1
        ORDER BY Ref, Cor;

        RETURN;
    END;

    BEGIN TRAN;

    SELECT @fechada = Fechada
    FROM dbo.u_HcaPrevEntrada WITH (UPDLOCK, ROWLOCK)
    WHERE Id = @id;

    IF @fechada IS NULL
    BEGIN
        ROLLBACK;
        RAISERROR(N'Previsão não encontrada.', 16, 1);
        RETURN;
    END;

    IF @fechada = 1
    BEGIN
        ROLLBACK;
        RAISERROR(N'Previsão fechada: não pode ser actualizada.', 16, 1);
        RETURN;
    END;

    IF OBJECT_ID('tempdb..#Candidatos') IS NOT NULL
        DROP TABLE #Candidatos;

    CREATE TABLE #Candidatos (
        Ref varchar(18) COLLATE DATABASE_DEFAULT NOT NULL,
        Cor nvarchar(100) COLLATE DATABASE_DEFAULT NOT NULL,
        QuantidadePrevista numeric(16, 2) NOT NULL,
        PRIMARY KEY (Ref, Cor)
    );

    INSERT INTO #Candidatos (Ref, Cor, QuantidadePrevista)
    SELECT
        LEFT(LTRIM(RTRIM(bi.ref)), 18),
        ISNULL(bi.u_cor, N''),
        SUM(ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2)
    FROM dbo.bi bi WITH (NOLOCK)
    INNER JOIN dbo.bo bo WITH (NOLOCK)
        ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
    LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
        ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
    INNER JOIN dbo.stobs o WITH (NOLOCK)
        ON LTRIM(RTRIM(o.ref)) COLLATE DATABASE_DEFAULT
         = LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
    WHERE bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0
      AND CAST(ISNULL(o.u_dispPort, 0) AS bit) = 1
      AND LTRIM(RTRIM(ISNULL(bi.ref, N''))) <> N''
      AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0
    GROUP BY
        LEFT(LTRIM(RTRIM(bi.ref)), 18),
        ISNULL(bi.u_cor, N'');

    INSERT INTO dbo.u_HcaPrevEntradaLin (PrevisaoId, Ref, Cor, QuantidadePrevista)
    SELECT
        @id,
        c.Ref,
        c.Cor,
        c.QuantidadePrevista
    FROM #Candidatos c
    WHERE NOT EXISTS (
        SELECT 1
        FROM dbo.u_HcaPrevEntradaLin l WITH (UPDLOCK, HOLDLOCK)
        WHERE l.PrevisaoId = @id
          AND LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT
              = c.Ref COLLATE DATABASE_DEFAULT
          AND l.Cor COLLATE DATABASE_DEFAULT = c.Cor COLLATE DATABASE_DEFAULT
    );

    SET @adicionadas = @@ROWCOUNT;

    IF @modo = N'todas'
    BEGIN
        UPDATE l
        SET QuantidadePrevista = c.QuantidadePrevista
        FROM dbo.u_HcaPrevEntradaLin l
        INNER JOIN #Candidatos c
            ON LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT = c.Ref COLLATE DATABASE_DEFAULT
           AND l.Cor COLLATE DATABASE_DEFAULT = c.Cor COLLATE DATABASE_DEFAULT
        WHERE l.PrevisaoId = @id
          AND l.QuantidadePrevista <> c.QuantidadePrevista;

        SET @actualizadas = @@ROWCOUNT;
    END
    ELSE
    BEGIN
        UPDATE l
        SET QuantidadePrevista = c.QuantidadePrevista
        FROM dbo.u_HcaPrevEntradaLin l
        INNER JOIN #Candidatos c
            ON LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT = c.Ref COLLATE DATABASE_DEFAULT
           AND l.Cor COLLATE DATABASE_DEFAULT = c.Cor COLLATE DATABASE_DEFAULT
        WHERE l.PrevisaoId = @id
          AND l.QuantidadePrevista = 0
          AND c.QuantidadePrevista <> 0;

        SET @actualizadas = @@ROWCOUNT;
    END;

    UPDATE dbo.u_HcaPrevEntrada
    SET AlteradoEm = SYSUTCDATETIME(),
        AlteradoPor = LEFT(LTRIM(RTRIM(ISNULL(@usrlogin, N''))), 100)
    WHERE Id = @id;

    COMMIT TRAN;

    DROP TABLE #Candidatos;

    SELECT
        @adicionadas AS LinhasAdicionadas,
        @actualizadas AS LinhasActualizadas;

    EXEC dbo.sp_HCA_prev_entrada_obter @id = @id;
END;
GO

IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_atualizar_linhas TO [portal_app];
GO

PRINT N'OK: 117 — actualizar linhas com @simular (propostas sem gravar).';
GO
GO


/* ========== 103 / 118_alter_prev_entrada_atualizar_max_alocado.sql ========== */
-- =============================================================================
-- Liliana & Seródio — Portal Logístico
-- Script: 118_alter_prev_entrada_atualizar_max_alocado.sql
-- Ambiente: UAT primeiro; Produção com autorização
-- Pré-requisito: 117 (@simular)
-- =============================================================================
-- «Actualizar de encomendas»: QuantidadeProposta =
--   MAX( restante encomendas abertas (u_qttorig−qtt2), Alocado (u_qtdaut c/ u_prevId) )
-- Garante Previsto ≥ Alocado nas propostas (ex. ultrapassadas).
-- Universo = Ref+Cor com restante>0 OU alocado>0 nesta previsão.
-- =============================================================================

SET NOCOUNT ON;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_atualizar_linhas
    @id       uniqueidentifier,
    @usrlogin nvarchar(100),
    @modo     nvarchar(10) = N'zeros', -- 'zeros' | 'todas'
    @simular  bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @modo = LOWER(LTRIM(RTRIM(ISNULL(@modo, N'zeros'))));
    IF @modo NOT IN (N'zeros', N'todas')
        SET @modo = N'zeros';
    SET @simular = ISNULL(@simular, 0);

    DECLARE
        @fechada bit,
        @adicionadas int = 0,
        @actualizadas int = 0,
        @prevIdStr varchar(50) = CONVERT(varchar(50), @id);

    IF OBJECT_ID('tempdb..#Candidatos') IS NOT NULL
        DROP TABLE #Candidatos;

    CREATE TABLE #Candidatos (
        Ref varchar(18) COLLATE DATABASE_DEFAULT NOT NULL,
        Cor nvarchar(100) COLLATE DATABASE_DEFAULT NOT NULL,
        QuantidadePrevista numeric(16, 2) NOT NULL,
        PRIMARY KEY (Ref, Cor)
    );

    ;WITH restante AS (
        SELECT
            LEFT(LTRIM(RTRIM(bi.ref)), 18) AS Ref,
            ISNULL(bi.u_cor, N'') AS Cor,
            CAST(SUM(ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) AS numeric(16, 2)) AS Restante
        FROM dbo.bi bi WITH (NOLOCK)
        INNER JOIN dbo.bo bo WITH (NOLOCK)
            ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
        LEFT JOIN dbo.bi2 bi2 WITH (NOLOCK)
            ON bi2.bi2stamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
        INNER JOIN dbo.stobs o WITH (NOLOCK)
            ON LTRIM(RTRIM(o.ref)) COLLATE DATABASE_DEFAULT
             = LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
        WHERE bo.ndos = 1
          AND ISNULL(bo.fechada, 0) = 0
          AND CAST(ISNULL(o.u_dispPort, 0) AS bit) = 1
          AND LTRIM(RTRIM(ISNULL(bi.ref, N''))) <> N''
          AND (ISNULL(NULLIF(bi2.u_qttorig, 0), bi.qtt) - bi.qtt2) > 0
        GROUP BY
            LEFT(LTRIM(RTRIM(bi.ref)), 18),
            ISNULL(bi.u_cor, N'')
    ),
    alocado AS (
        SELECT
            LEFT(LTRIM(RTRIM(bi.ref)), 18) AS Ref,
            ISNULL(bi.u_cor, N'') AS Cor,
            CAST(SUM(ISNULL(bi2.u_qtdaut, 0)) AS numeric(16, 2)) AS Alocado
        FROM dbo.bi2 bi2 WITH (NOLOCK)
        INNER JOIN dbo.bi bi WITH (NOLOCK)
            ON bi.bistamp COLLATE DATABASE_DEFAULT = bi2.bi2stamp COLLATE DATABASE_DEFAULT
        INNER JOIN dbo.bo bo WITH (NOLOCK)
            ON bo.bostamp COLLATE DATABASE_DEFAULT = bi.bostamp COLLATE DATABASE_DEFAULT
        INNER JOIN dbo.stobs o WITH (NOLOCK)
            ON LTRIM(RTRIM(o.ref)) COLLATE DATABASE_DEFAULT
             = LTRIM(RTRIM(bi.ref)) COLLATE DATABASE_DEFAULT
        WHERE bi2.u_previd = @prevIdStr
          AND bo.ndos = 1
          AND ISNULL(bo.fechada, 0) = 0
          AND CAST(ISNULL(o.u_dispPort, 0) AS bit) = 1
          AND LTRIM(RTRIM(ISNULL(bi.ref, N''))) <> N''
          AND ISNULL(bi2.u_qtdaut, 0) > 0
        GROUP BY
            LEFT(LTRIM(RTRIM(bi.ref)), 18),
            ISNULL(bi.u_cor, N'')
    )
    INSERT INTO #Candidatos (Ref, Cor, QuantidadePrevista)
    SELECT
        COALESCE(r.Ref, a.Ref),
        COALESCE(r.Cor, a.Cor),
        CASE
            WHEN ISNULL(r.Restante, 0) >= ISNULL(a.Alocado, 0) THEN ISNULL(r.Restante, 0)
            ELSE ISNULL(a.Alocado, 0)
        END
    FROM restante r
    FULL OUTER JOIN alocado a
        ON a.Ref COLLATE DATABASE_DEFAULT = r.Ref COLLATE DATABASE_DEFAULT
       AND a.Cor COLLATE DATABASE_DEFAULT = r.Cor COLLATE DATABASE_DEFAULT
    WHERE CASE
              WHEN ISNULL(r.Restante, 0) >= ISNULL(a.Alocado, 0) THEN ISNULL(r.Restante, 0)
              ELSE ISNULL(a.Alocado, 0)
          END > 0;

    IF @simular = 1
    BEGIN
        SELECT @fechada = Fechada
        FROM dbo.u_HcaPrevEntrada WITH (NOLOCK)
        WHERE Id = @id;

        IF @fechada IS NULL
        BEGIN
            DROP TABLE #Candidatos;
            RAISERROR(N'Previsão não encontrada.', 16, 1);
            RETURN;
        END;

        IF @fechada = 1
        BEGIN
            DROP TABLE #Candidatos;
            RAISERROR(N'Previsão fechada: não pode ser actualizada.', 16, 1);
            RETURN;
        END;

        SELECT
            c.Ref,
            c.Cor,
            LTRIM(RTRIM(ISNULL(st.design, N''))) AS Design,
            CAST(ISNULL(l.QuantidadePrevista, 0) AS numeric(16, 2)) AS QuantidadeAtual,
            c.QuantidadePrevista AS QuantidadeProposta,
            CAST(CASE WHEN l.Id IS NULL THEN 1 ELSE 0 END AS bit) AS Nova,
            CAST(CASE
                WHEN l.Id IS NULL THEN 1
                WHEN @modo = N'todas' AND ISNULL(l.QuantidadePrevista, 0) <> c.QuantidadePrevista THEN 1
                WHEN @modo = N'zeros'
                     AND ISNULL(l.QuantidadePrevista, 0) = 0
                     AND c.QuantidadePrevista <> 0 THEN 1
                ELSE 0
            END AS bit) AS Alterada
        FROM #Candidatos c
        LEFT JOIN dbo.u_HcaPrevEntradaLin l WITH (NOLOCK)
            ON l.PrevisaoId = @id
           AND LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT = c.Ref COLLATE DATABASE_DEFAULT
           AND l.Cor COLLATE DATABASE_DEFAULT = c.Cor COLLATE DATABASE_DEFAULT
        LEFT JOIN dbo.st st WITH (NOLOCK)
            ON st.ref = c.Ref
        WHERE
            CASE
                WHEN l.Id IS NULL THEN 1
                WHEN @modo = N'todas' AND ISNULL(l.QuantidadePrevista, 0) <> c.QuantidadePrevista THEN 1
                WHEN @modo = N'zeros'
                     AND ISNULL(l.QuantidadePrevista, 0) = 0
                     AND c.QuantidadePrevista <> 0 THEN 1
                ELSE 0
            END = 1
        ORDER BY c.Ref, c.Cor;

        DROP TABLE #Candidatos;
        RETURN;
    END;

    BEGIN TRAN;

    SELECT @fechada = Fechada
    FROM dbo.u_HcaPrevEntrada WITH (UPDLOCK, ROWLOCK)
    WHERE Id = @id;

    IF @fechada IS NULL
    BEGIN
        ROLLBACK;
        DROP TABLE #Candidatos;
        RAISERROR(N'Previsão não encontrada.', 16, 1);
        RETURN;
    END;

    IF @fechada = 1
    BEGIN
        ROLLBACK;
        DROP TABLE #Candidatos;
        RAISERROR(N'Previsão fechada: não pode ser actualizada.', 16, 1);
        RETURN;
    END;

    INSERT INTO dbo.u_HcaPrevEntradaLin (PrevisaoId, Ref, Cor, QuantidadePrevista)
    SELECT
        @id,
        c.Ref,
        c.Cor,
        c.QuantidadePrevista
    FROM #Candidatos c
    WHERE NOT EXISTS (
        SELECT 1
        FROM dbo.u_HcaPrevEntradaLin l WITH (UPDLOCK, HOLDLOCK)
        WHERE l.PrevisaoId = @id
          AND LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT
              = c.Ref COLLATE DATABASE_DEFAULT
          AND l.Cor COLLATE DATABASE_DEFAULT = c.Cor COLLATE DATABASE_DEFAULT
    );

    SET @adicionadas = @@ROWCOUNT;

    IF @modo = N'todas'
    BEGIN
        UPDATE l
        SET QuantidadePrevista = c.QuantidadePrevista
        FROM dbo.u_HcaPrevEntradaLin l
        INNER JOIN #Candidatos c
            ON LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT = c.Ref COLLATE DATABASE_DEFAULT
           AND l.Cor COLLATE DATABASE_DEFAULT = c.Cor COLLATE DATABASE_DEFAULT
        WHERE l.PrevisaoId = @id
          AND l.QuantidadePrevista <> c.QuantidadePrevista;

        SET @actualizadas = @@ROWCOUNT;
    END
    ELSE
    BEGIN
        UPDATE l
        SET QuantidadePrevista = c.QuantidadePrevista
        FROM dbo.u_HcaPrevEntradaLin l
        INNER JOIN #Candidatos c
            ON LTRIM(RTRIM(l.Ref)) COLLATE DATABASE_DEFAULT = c.Ref COLLATE DATABASE_DEFAULT
           AND l.Cor COLLATE DATABASE_DEFAULT = c.Cor COLLATE DATABASE_DEFAULT
        WHERE l.PrevisaoId = @id
          AND l.QuantidadePrevista = 0
          AND c.QuantidadePrevista <> 0;

        SET @actualizadas = @@ROWCOUNT;
    END;

    UPDATE dbo.u_HcaPrevEntrada
    SET AlteradoEm = SYSUTCDATETIME(),
        AlteradoPor = LEFT(LTRIM(RTRIM(ISNULL(@usrlogin, N''))), 100)
    WHERE Id = @id;

    COMMIT TRAN;

    DROP TABLE #Candidatos;

    SELECT
        @adicionadas AS LinhasAdicionadas,
        @actualizadas AS LinhasActualizadas;

    EXEC dbo.sp_HCA_prev_entrada_obter @id = @id;
END;
GO

IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'portal_app')
    GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_atualizar_linhas TO [portal_app];
GO

PRINT N'OK: 118 — Actualizar: Previsto = MAX(restante encomendas, Alocado).';
GO
GO


/* ========== 104 / 119_alter_prev_entrada_obter_sf_origem.sql ========== */
-- =============================================================================
-- Script: 119_alter_prev_entrada_obter_sf_origem.sql
-- Ambiente: UAT primeiro
-- =============================================================================
-- 1) Campo STOBS.u_sfOrigem (preferível Framework PHC + «Atualizar a Tabela»).
-- 2) sp_HCA_prev_entrada_obter passa a devolver SfOrigem (subfamília do artigo).
-- Distinto de u_HcaPrevEntradaLin.Origem (texto livre da linha).
-- =============================================================================

IF COL_LENGTH(N'dbo.stobs', N'u_sfOrigem') IS NULL
BEGIN
    ALTER TABLE dbo.stobs ADD u_sfOrigem nvarchar(100) NOT NULL
        CONSTRAINT DF_stobs_u_sfOrigem DEFAULT (N'');
    PRINT N'OK: STOBS.u_sfOrigem criada.';
END
ELSE
    PRINT N'OK: STOBS.u_sfOrigem já existe.';
GO

CREATE OR ALTER PROCEDURE dbo.sp_HCA_prev_entrada_obter
    @id uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        p.Id,
        p.DataInicio,
        p.DataFim,
        CAST(p.Fechada AS bit) AS Fechada,
        p.FechadaEm,
        LTRIM(RTRIM(ISNULL(p.FechadaPor, N''))) AS FechadaPor
    FROM dbo.u_HcaPrevEntrada p WITH (NOLOCK)
    WHERE p.Id = @id;

    DECLARE @prevIdStr varchar(50) = CONVERT(varchar(50), @id);

    CREATE TABLE #Alocado (
        Ref varchar(18) COLLATE SQL_Latin1_General_CP1_CI_AI NOT NULL,
        Cor varchar(50) COLLATE SQL_Latin1_General_CP1_CI_AI NOT NULL,
        QuantidadeAlocada decimal(18, 3) NOT NULL
    );

    INSERT INTO #Alocado (Ref, Cor, QuantidadeAlocada)
    SELECT
        LTRIM(RTRIM(bi.ref)),
        bi.u_cor,
        SUM(ISNULL(bi2.u_qtdaut, 0))
    FROM dbo.bi2 bi2 WITH (NOLOCK)
    INNER JOIN dbo.bi bi WITH (NOLOCK)
        ON bi.bistamp = bi2.bi2stamp
    INNER JOIN dbo.bo bo WITH (NOLOCK)
        ON bo.bostamp = bi.bostamp
    WHERE bi2.u_previd = @prevIdStr
      AND bo.ndos = 1
      AND ISNULL(bo.fechada, 0) = 0
    GROUP BY
        LTRIM(RTRIM(bi.ref)),
        bi.u_cor;

    SELECT
        l.Id,
        l.PrevisaoId,
        LTRIM(RTRIM(l.Ref)) AS Ref,
        l.Cor AS Cor,
        LTRIM(RTRIM(ISNULL(st.design, ''))) AS Design,
        LTRIM(RTRIM(ISNULL(l.Origem, N''))) AS Origem,
        LTRIM(RTRIM(ISNULL(o.u_sfOrigem, N''))) AS SfOrigem,
        CAST(
            CASE
                WHEN (l.QuantidadePrevista - ISNULL(a.QuantidadeAlocada, 0)) < 0 THEN 1
                ELSE 0
            END AS bit
        ) AS Ultrapassada,
        l.QuantidadePrevista,
        ISNULL(a.QuantidadeAlocada, 0) AS QuantidadeAlocada,
        (l.QuantidadePrevista - ISNULL(a.QuantidadeAlocada, 0)) AS QuantidadeDisponivel
    FROM dbo.u_HcaPrevEntradaLin l WITH (NOLOCK)
    LEFT JOIN dbo.st st WITH (NOLOCK)
        ON st.ref = l.Ref
    LEFT JOIN dbo.stobs o WITH (NOLOCK)
        ON LTRIM(RTRIM(o.ref)) = LTRIM(RTRIM(l.Ref))
    LEFT JOIN #Alocado a
        ON a.Ref = LTRIM(RTRIM(l.Ref))
       AND a.Cor = l.Cor
    WHERE l.PrevisaoId = @id
    ORDER BY LTRIM(RTRIM(l.Ref)), l.Cor;

    DROP TABLE #Alocado;
END;
GO

GRANT EXECUTE ON dbo.sp_HCA_prev_entrada_obter TO [portal_app];
GO

PRINT N'OK: 119 — STOBS.u_sfOrigem + sp_HCA_prev_entrada_obter.SfOrigem.';
GO
GO


/* ========== 105 / 120_create_sp_HCA_copiar_expedicao_para_pedido.sql ========== */
-- =============================================================================
-- Script: 120_create_sp_HCA_copiar_expedicao_para_pedido.sql
-- Ambiente: UAT primeiro
-- =============================================================================
-- Cópia integral Separação (ndos=@serie_separacao, default 65) → Pedido (ndos=10).
-- Equivalente operacional à Cópia de Dossier Desktop.
-- Após criar (ou se já existir): fecha a origem 65 (Concluídas) via sp_HCA_fechar_expedicao_dossier.
-- Idempotência: se já existir Pedido 10 com BI.obistamp ∈ bistamps do 65, devolve-o e reconcilia fecho.
-- Contrato: docs/copia-expedicao-65-para-pedido-10.md
-- =============================================================================

CREATE OR ALTER PROCEDURE dbo.sp_HCA_copiar_expedicao_para_pedido
    @bostamp           varchar(25),
    @serie_separacao   int = 65,
    @serie_pedido      int = 10,
    @usrlogin          varchar(100) = NULL
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @bostamp IS NULL OR LTRIM(RTRIM(@bostamp)) = N''
    BEGIN
        RAISERROR(N'bostamp obrigatório.', 16, 1);
        RETURN;
    END;

    IF @serie_separacao IS NULL OR @serie_separacao <= 0
    BEGIN
        RAISERROR(N'serie_separacao inválida.', 16, 1);
        RETURN;
    END;

    IF @serie_pedido IS NULL OR @serie_pedido <= 0
    BEGIN
        RAISERROR(N'serie_pedido inválida.', 16, 1);
        RETURN;
    END;

    DECLARE
        @agora datetime = GETDATE(),
        @usrdata date,
        @usrhora varchar(8),
        @usrinis varchar(3),
        @src_ndos int,
        @src_nmdos varchar(20),
        @src_no int,
        @src_estab int,
        @src_nome varchar(100),
        @src_morada varchar(50),
        @src_local varchar(50),
        @src_codpost varchar(20),
        @src_ncont varchar(20),
        @src_zona varchar(20),
        @src_vendedor varchar(20),
        @src_moeda varchar(3),
        @src_memissao varchar(3),
        @dest_bostamp varchar(25),
        @dest_obrano int,
        @dest_boano int,
        @dest_nmdos varchar(20) = N'Pedido',
        @linhaCount int,
        @etotaldeb numeric(19, 6),
        @totaldeb numeric(18, 5),
        @lockRes int,
        @stampAttempts int,
        @mEntrega nvarchar(254),
        @modExp nvarchar(100),
        @origemFechada bit = 0,
        @already bit = 0,
        @origemAberta bit;

    SET @usrdata = CAST(@agora AS date);
    SET @usrhora = CONVERT(varchar(8), @agora, 108);
    SET @usrinis = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(@usrlogin, N''), N'PRT'))), 3);
    SET @dest_boano = YEAR(@agora);

    SELECT
        @src_ndos = bo.ndos,
        @src_nmdos = LTRIM(RTRIM(ISNULL(bo.nmdos, N''))),
        @src_no = bo.no,
        @src_estab = ISNULL(bo.estab, 0),
        @src_nome = LTRIM(RTRIM(ISNULL(bo.nome, N''))),
        @src_morada = LTRIM(RTRIM(ISNULL(bo.morada, N''))),
        @src_local = LTRIM(RTRIM(ISNULL(bo.[local], N''))),
        @src_codpost = LTRIM(RTRIM(ISNULL(bo.codpost, N''))),
        @src_ncont = LTRIM(RTRIM(ISNULL(bo.ncont, N''))),
        @src_zona = LTRIM(RTRIM(ISNULL(bo.zona, N''))),
        @src_vendedor = LTRIM(RTRIM(ISNULL(bo.vendedor, N''))),
        @src_moeda = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(bo.moeda, N''), N'EURO'))), 3),
        @src_memissao = LEFT(LTRIM(RTRIM(ISNULL(NULLIF(bo.memissao, N''), ISNULL(NULLIF(bo.moeda, N''), N'EURO')))), 3)
    FROM dbo.bo bo WITH (NOLOCK)
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    IF @src_ndos IS NULL
    BEGIN
        RAISERROR(N'Dossier de expedição não encontrado.', 16, 1);
        RETURN;
    END;

    IF @src_ndos <> @serie_separacao
    BEGIN
        RAISERROR(N'Dossier não é da série de separação/expedição.', 16, 1);
        RETURN;
    END;

    SELECT @linhaCount = COUNT(*)
    FROM dbo.bi bi WITH (NOLOCK)
    WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    IF ISNULL(@linhaCount, 0) = 0
    BEGIN
        RAISERROR(N'Dossier de expedição sem linhas.', 16, 1);
        RETURN;
    END;

    /* Idempotência: Pedido 10 já ligado a alguma linha deste 65 */
    SELECT TOP 1
        @dest_bostamp = LTRIM(RTRIM(bo10.bostamp)),
        @dest_obrano = bo10.obrano,
        @dest_boano = bo10.boano
    FROM dbo.bi bi65 WITH (NOLOCK)
    INNER JOIN dbo.bi bi10 WITH (NOLOCK)
        ON bi10.obistamp COLLATE DATABASE_DEFAULT = bi65.bistamp COLLATE DATABASE_DEFAULT
    INNER JOIN dbo.bo bo10 WITH (NOLOCK)
        ON bo10.bostamp = bi10.bostamp
       AND bo10.ndos = @serie_pedido
    WHERE bi65.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
    ORDER BY bo10.obrano DESC;

    IF @dest_bostamp IS NOT NULL
        SET @already = 1;

    IF @already = 1
        GOTO FecharOrigemEDevolver;

    SELECT @mEntrega = LTRIM(RTRIM(ISNULL(CAST(bo2.u_mEntrega AS nvarchar(254)), N'')))
    FROM dbo.bo2 bo2 WITH (NOLOCK)
    WHERE bo2.bo2stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    SELECT @modExp = LTRIM(RTRIM(ISNULL(CAST(bo3.u_modExp AS nvarchar(100)), N'')))
    FROM dbo.bo3 bo3 WITH (NOLOCK)
    WHERE bo3.bo3stamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    IF OBJECT_ID(N'tempdb..#lin') IS NOT NULL
        DROP TABLE #lin;

    CREATE TABLE #lin
    (
        src_bistamp char(25)       NOT NULL,
        ref         varchar(18)    NOT NULL,
        design      varchar(60)    NOT NULL,
        qtt         numeric(16, 4) NOT NULL,
        unidade     varchar(4)     NOT NULL,
        armazem     numeric(10, 0) NOT NULL,
        edebito     numeric(19, 6) NOT NULL,
        debito      numeric(18, 5) NOT NULL,
        ettdeb      numeric(19, 6) NOT NULL,
        ttdeb       numeric(18, 5) NOT NULL,
        iva         numeric(5, 2)  NOT NULL,
        tabiva      numeric(1, 0)  NOT NULL,
        ivaincl     bit            NOT NULL,
        stipo       numeric(2, 0)  NOT NULL,
        lordem      numeric(10, 0) NOT NULL,
        u_cor       varchar(50)    NOT NULL,
        bistamp     char(25)       NULL
    );

    INSERT INTO #lin
    (
        src_bistamp, ref, design, qtt, unidade, armazem,
        edebito, debito, ettdeb, ttdeb, iva, tabiva, ivaincl, stipo, lordem, u_cor
    )
    SELECT
        bi.bistamp,
        LEFT(LTRIM(RTRIM(bi.ref)), 18),
        LEFT(LTRIM(RTRIM(ISNULL(bi.design, N''))), 60),
        ISNULL(bi.qtt, 0),
        LEFT(NULLIF(LTRIM(RTRIM(ISNULL(bi.unidade, N''))), N''), 4),
        ISNULL(bi.armazem, 1),
        ISNULL(bi.edebito, 0),
        ISNULL(bi.debito, 0),
        ISNULL(bi.ettdeb, 0),
        ISNULL(bi.ttdeb, 0),
        ISNULL(bi.iva, 0),
        ISNULL(bi.tabiva, 0),
        CAST(ISNULL(bi.ivaincl, 1) AS bit),
        ISNULL(bi.stipo, 4),
        ISNULL(bi.lordem, 0),
        LEFT(LTRIM(RTRIM(ISNULL(bi.u_cor, N''))), 50)
    FROM dbo.bi bi WITH (NOLOCK)
    WHERE bi.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT;

    UPDATE #lin SET unidade = N'UN' WHERE unidade IS NULL OR unidade = N'';

    SELECT
        @etotaldeb = CAST(SUM(ettdeb) AS numeric(19, 6)),
        @totaldeb = CAST(SUM(ttdeb) AS numeric(18, 5))
    FROM #lin;

    BEGIN TRAN;

    BEGIN TRY
        /* Re-check idempotência sob lock */
        SELECT TOP 1
            @dest_bostamp = LTRIM(RTRIM(bo10.bostamp)),
            @dest_obrano = bo10.obrano,
            @dest_boano = bo10.boano
        FROM dbo.bi bi65 WITH (UPDLOCK, HOLDLOCK)
        INNER JOIN dbo.bi bi10 WITH (UPDLOCK, HOLDLOCK)
            ON bi10.obistamp COLLATE DATABASE_DEFAULT = bi65.bistamp COLLATE DATABASE_DEFAULT
        INNER JOIN dbo.bo bo10 WITH (UPDLOCK, HOLDLOCK)
            ON bo10.bostamp = bi10.bostamp
           AND bo10.ndos = @serie_pedido
        WHERE bi65.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
        ORDER BY bo10.obrano DESC;

        IF @dest_bostamp IS NOT NULL
        BEGIN
            COMMIT;
            SET @already = 1;
            GOTO FecharOrigemEDevolver;
        END;

        EXEC @lockRes = sys.sp_getapplock
            @Resource = N'HCA_copia_65_pedido_obrano_10',
            @LockMode = N'Exclusive',
            @LockOwner = N'Transaction',
            @LockTimeout = 15000;

        IF @lockRes < 0
        BEGIN
            RAISERROR(N'Não foi possível obter lock de numeração (obrano Pedido).', 16, 1);
        END;

        SELECT @dest_obrano = ISNULL(MAX(bo.obrano), 0) + 1
        FROM dbo.bo bo WITH (UPDLOCK, HOLDLOCK)
        WHERE bo.ndos = @serie_pedido
          AND bo.boano = @dest_boano;

        SET @stampAttempts = 0;
        SET @dest_bostamp = NULL;
        WHILE @dest_bostamp IS NULL AND @stampAttempts < 20
        BEGIN
            SET @stampAttempts += 1;
            SET @dest_bostamp = CONVERT(char(25), LEFT(CONVERT(varchar(36), NEWID()), 23));
            IF EXISTS (SELECT 1 FROM dbo.bo WHERE bostamp = @dest_bostamp)
                SET @dest_bostamp = NULL;
        END;

        IF @dest_bostamp IS NULL
        BEGIN
            RAISERROR(N'Falha a gerar bostamp único.', 16, 1);
        END;

        DECLARE @src_bistamp char(25), @cand char(25), @ok bit;
        DECLARE c_lin CURSOR LOCAL FAST_FORWARD FOR
            SELECT src_bistamp FROM #lin ORDER BY lordem, src_bistamp;
        OPEN c_lin;
        FETCH NEXT FROM c_lin INTO @src_bistamp;
        WHILE @@FETCH_STATUS = 0
        BEGIN
            SET @ok = 0;
            SET @stampAttempts = 0;
            WHILE @ok = 0 AND @stampAttempts < 30
            BEGIN
                SET @stampAttempts += 1;
                SET @cand = CONVERT(char(25), LEFT(CONVERT(varchar(36), NEWID()), 23));
                IF NOT EXISTS (SELECT 1 FROM dbo.bi WHERE bistamp = @cand)
                   AND NOT EXISTS (SELECT 1 FROM #lin WHERE bistamp = @cand)
                BEGIN
                    UPDATE #lin SET bistamp = @cand WHERE src_bistamp = @src_bistamp;
                    SET @ok = 1;
                END
            END
            IF @ok = 0
            BEGIN
                CLOSE c_lin; DEALLOCATE c_lin;
                RAISERROR(N'Falha a gerar bistamp único.', 16, 1);
            END
            FETCH NEXT FROM c_lin INTO @src_bistamp;
        END
        CLOSE c_lin;
        DEALLOCATE c_lin;

        INSERT INTO dbo.bo
        (
            bostamp, nmdos, obrano, dataobra, no, boano, fechada, ndos,
            moeda, estab, memissao, nome, morada, [local], codpost, ncont,
            zona, vendedor, origem,
            etotaldeb, totaldeb, etotal, total,
            ousrinis, ousrdata, ousrhora, usrinis, usrdata, usrhora
        )
        VALUES
        (
            @dest_bostamp, @dest_nmdos, @dest_obrano, @usrdata, @src_no, @dest_boano, 0, @serie_pedido,
            @src_moeda, @src_estab, @src_memissao, @src_nome, @src_morada, @src_local, @src_codpost, @src_ncont,
            @src_zona, @src_vendedor, N'BO',
            @etotaldeb, @totaldeb, @etotaldeb, @totaldeb,
            @usrinis, @usrdata, @usrhora, @usrinis, @usrdata, @usrhora
        );

        INSERT INTO dbo.bo2 (bo2stamp)
        VALUES (@dest_bostamp);

        INSERT INTO dbo.bo3 (bo3stamp)
        VALUES (@dest_bostamp);

        IF COL_LENGTH(N'dbo.bo2', N'u_mEntrega') IS NOT NULL AND ISNULL(@mEntrega, N'') <> N''
        BEGIN
            UPDATE dbo.bo2
            SET u_mEntrega = @mEntrega
            WHERE bo2stamp = @dest_bostamp;
        END;

        IF COL_LENGTH(N'dbo.bo3', N'u_modExp') IS NOT NULL AND ISNULL(@modExp, N'') <> N''
        BEGIN
            UPDATE dbo.bo3
            SET u_modExp = @modExp
            WHERE bo3stamp = @dest_bostamp;
        END;

        INSERT INTO dbo.bi
        (
            bistamp, bostamp, ndos, obrano, no, estab,
            ref, design, qtt, qtt2, unidade, armazem,
            edebito, debito, ettdeb, ttdeb,
            iva, tabiva, ivaincl, stipo, lordem, fechada, rdata,
            obistamp, oobistamp,
            ousrinis, ousrdata, ousrhora, usrinis, usrdata, usrhora
        )
        SELECT
            l.bistamp, @dest_bostamp, @serie_pedido, @dest_obrano, @src_no, @src_estab,
            l.ref, l.design, l.qtt, 0, l.unidade, l.armazem,
            l.edebito, l.debito, l.ettdeb, l.ttdeb,
            l.iva, l.tabiva, l.ivaincl, l.stipo, l.lordem, 0, @usrdata,
            l.src_bistamp, N'',
            @usrinis, @usrdata, @usrhora, @usrinis, @usrdata, @usrhora
        FROM #lin l
        ORDER BY l.lordem, l.src_bistamp;

        INSERT INTO dbo.bi2 (bi2stamp)
        SELECT l.bistamp FROM #lin l;

        IF COL_LENGTH(N'dbo.bi', N'u_cor') IS NOT NULL
        BEGIN
            UPDATE bi
            SET u_cor = l.u_cor
            FROM dbo.bi bi
            INNER JOIN #lin l
                ON l.bistamp COLLATE DATABASE_DEFAULT = bi.bistamp COLLATE DATABASE_DEFAULT
            WHERE NULLIF(l.u_cor, N'') IS NOT NULL;
        END;

        COMMIT;

        SET @already = 0;
        GOTO FecharOrigemEDevolver;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK;
        THROW;
    END CATCH

FecharOrigemEDevolver:
    /* Ciclo portal termina: Separação → Concluídas */
    SELECT @origemAberta = CASE WHEN ISNULL(bo.fechada, 0) = 0 THEN 1 ELSE 0 END
    FROM dbo.bo bo WITH (NOLOCK)
    WHERE bo.bostamp COLLATE DATABASE_DEFAULT = @bostamp COLLATE DATABASE_DEFAULT
      AND bo.ndos = @serie_separacao;

    IF ISNULL(@origemAberta, 0) = 1
    BEGIN
        BEGIN TRY
            EXEC dbo.sp_HCA_fechar_expedicao_dossier
                @bostamp = @bostamp,
                @serie_separacao = @serie_separacao,
                @usrlogin = @usrlogin;
            SET @origemFechada = 1;
        END TRY
        BEGIN CATCH
            IF ERROR_MESSAGE() LIKE N'%já fechada%'
                SET @origemFechada = 1;
            ELSE
                THROW;
        END CATCH
    END
    ELSE
        SET @origemFechada = 1;

    SELECT
        CAST(@already AS bit) AS alreadyExists,
        RTRIM(@dest_bostamp) AS bostamp,
        @dest_obrano AS obrano,
        @dest_boano AS boano,
        @serie_pedido AS ndos,
        @dest_nmdos AS nmdos,
        @linhaCount AS linhas,
        CAST(@origemFechada AS bit) AS origemFechada;
    RETURN;
END;
GO

GRANT EXECUTE ON dbo.sp_HCA_copiar_expedicao_para_pedido TO [portal_app];
GO

PRINT N'OK: 120 — sp_HCA_copiar_expedicao_para_pedido (65→10 + fecho origem).';
GO
GO


/* ========== 106 / 121_create_sp_HCA_reconciliar_expedicao_apos_pedido.sql ========== */
-- =============================================================================
-- Script: 121_create_sp_HCA_reconciliar_expedicao_apos_pedido.sql
-- Ambiente: UAT primeiro
-- =============================================================================
-- Quando o Pedido (ndos=10) é criado no PHC por Cópia de Dossier a partir da
-- Separação (65) com BI.obistamp ligado, fecha as origens 65 ainda abertas
-- (mesmo efeito que «Criar pedido» no Portal → Concluídas).
-- Pré-requisito: sp_HCA_fechar_expedicao_dossier (083/110).
-- =============================================================================

CREATE OR ALTER PROCEDURE dbo.sp_HCA_reconciliar_expedicao_apos_pedido
    @serie_separacao int = 65,
    @serie_pedido    int = 10,
    @usrlogin        varchar(100) = NULL,
    @maxDocs         int = 50
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @serie_separacao IS NULL OR @serie_separacao <= 0
        SET @serie_separacao = 65;
    IF @serie_pedido IS NULL OR @serie_pedido <= 0
        SET @serie_pedido = 10;
    IF @maxDocs IS NULL OR @maxDocs < 1
        SET @maxDocs = 50;

    DECLARE @fechados int = 0;
    DECLARE @erros int = 0;
    DECLARE @bostamp varchar(25);

    IF OBJECT_ID(N'tempdb..#origens') IS NOT NULL
        DROP TABLE #origens;

    CREATE TABLE #origens
    (
        bostamp varchar(25) NOT NULL PRIMARY KEY
    );

    INSERT INTO #origens (bostamp)
    SELECT TOP (@maxDocs)
        LTRIM(RTRIM(bo65.bostamp))
    FROM dbo.bo bo65 WITH (NOLOCK)
    WHERE bo65.ndos = @serie_separacao
      AND ISNULL(bo65.fechada, 0) = 0
      AND EXISTS
      (
          SELECT 1
          FROM dbo.bi bi65 WITH (NOLOCK)
          INNER JOIN dbo.bi bi10 WITH (NOLOCK)
              ON bi10.obistamp COLLATE DATABASE_DEFAULT = bi65.bistamp COLLATE DATABASE_DEFAULT
          INNER JOIN dbo.bo bo10 WITH (NOLOCK)
              ON bo10.bostamp = bi10.bostamp
             AND bo10.ndos = @serie_pedido
          WHERE bi65.bostamp COLLATE DATABASE_DEFAULT = bo65.bostamp COLLATE DATABASE_DEFAULT
      )
    ORDER BY bo65.dataobra, bo65.obrano;

    DECLARE c CURSOR LOCAL FAST_FORWARD FOR
        SELECT bostamp FROM #origens ORDER BY bostamp;
    OPEN c;
    FETCH NEXT FROM c INTO @bostamp;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            EXEC dbo.sp_HCA_fechar_expedicao_dossier
                @bostamp = @bostamp,
                @serie_separacao = @serie_separacao,
                @usrlogin = @usrlogin;
            SET @fechados += 1;
        END TRY
        BEGIN CATCH
            IF ERROR_MESSAGE() LIKE N'%já fechada%'
                SET @fechados += 1;
            ELSE
                SET @erros += 1;
        END CATCH

        FETCH NEXT FROM c INTO @bostamp;
    END
    CLOSE c;
    DEALLOCATE c;

    SELECT
        @fechados AS documentosFechados,
        @erros AS erros,
        (SELECT COUNT(*) FROM #origens) AS candidatos;
END;
GO

GRANT EXECUTE ON dbo.sp_HCA_reconciliar_expedicao_apos_pedido TO [portal_app];
GO

PRINT N'OK: 121 — sp_HCA_reconciliar_expedicao_apos_pedido.';
GO
GO
