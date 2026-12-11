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
