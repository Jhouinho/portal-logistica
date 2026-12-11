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
