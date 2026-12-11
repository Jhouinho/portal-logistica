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
