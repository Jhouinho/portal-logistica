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
