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
