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
