-- =============================================================================
-- Listagem para o cliente preencher STOBS.u_sfOrigem (Holanda / Equador / …).
-- Read-only. Exportar resultado para Excel/CSV; importar de volta no PHC (ou UPDATE DBA).
-- Pré-requisito: coluna STOBS.u_sfOrigem (script 119 ou Framework PHC).
-- Universo: artigos activos com u_dispPort=1 (mesmo universo do Stock Previsto).
-- =============================================================================
SET NOCOUNT ON;

SELECT
    LTRIM(RTRIM(st.ref)) AS ref,
    LTRIM(RTRIM(ISNULL(st.design, N''))) AS design,
    LTRIM(RTRIM(ISNULL(st.familia, N''))) AS familia,
    LTRIM(RTRIM(ISNULL(st.faminome, N''))) AS faminome,
    LTRIM(RTRIM(ISNULL(o.u_sfOrigem, N''))) AS u_sfOrigem
FROM dbo.st st WITH (NOLOCK)
INNER JOIN dbo.stobs o WITH (NOLOCK)
    ON LTRIM(RTRIM(o.ref)) = LTRIM(RTRIM(st.ref))
WHERE ISNULL(st.inactivo, 0) = 0
  AND CAST(ISNULL(o.u_dispPort, 0) AS bit) = 1
ORDER BY LTRIM(RTRIM(st.ref));
GO
