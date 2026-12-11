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
