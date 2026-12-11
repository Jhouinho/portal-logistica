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
