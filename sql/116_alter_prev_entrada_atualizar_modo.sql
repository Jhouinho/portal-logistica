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
