using System.Data;
using Dapper;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Options;
using Portal.Application.Encomendas;
using Portal.Infrastructure.Options;
using Portal.Infrastructure.Sql;

namespace Portal.Infrastructure.Encomendas;

public sealed class PickingDossiersCommands : IPickingDossiersCommands
{
    private readonly PhcOptions _options;

    public PickingDossiersCommands(IOptions<PhcOptions> options)
    {
        _options = options.Value;
    }

    public async Task<FechoPickingAtualizadaDto> MarcarFechoAsync(
        string boStamp,
        bool fechada,
        int seriePickingNdos,
        string? usrLogin,
        CancellationToken cancellationToken = default)
    {
        await using var connection = new SqlConnection(_options.ConnectionString);
        await connection.OpenAsync(cancellationToken);

        try
        {
            var row = await connection.QuerySingleOrDefaultAsync<FechoRow>(
                new CommandDefinition(
                    "dbo.sp_HCA_marcar_fecho_picking_dossier",
                    new
                    {
                        bostamp = boStamp.Trim(),
                        fechada,
                        serie_picking = seriePickingNdos,
                        usrlogin = string.IsNullOrWhiteSpace(usrLogin) ? null : usrLogin.Trim()
                    },
                    commandType: CommandType.StoredProcedure,
                    cancellationToken: cancellationToken));

            if (row is null)
                throw new PortalBusinessException("Dossier não encontrado após actualização.", 404);

            return new FechoPickingAtualizadaDto(
                row.bostamp.Trim(),
                row.fechada,
                row.obrano,
                row.ndos);
        }
        catch (SqlException ex)
        {
            SqlBusinessErrorMapper.ThrowMappedOrRethrow(ex);
            throw;
        }
    }

    public Task<FechoPickingAtualizadaDto> FecharExpedicaoAsync(
        string boStamp,
        int serieSeparacaoNdos,
        string? usrLogin,
        CancellationToken cancellationToken = default) =>
        ExecutarFechoExpedicaoSpAsync(
            "dbo.sp_HCA_fechar_expedicao_dossier",
            boStamp,
            serieSeparacaoNdos,
            usrLogin,
            cancellationToken);

    public Task<FechoPickingAtualizadaDto> ReabrirExpedicaoAsync(
        string boStamp,
        int serieSeparacaoNdos,
        string? usrLogin,
        CancellationToken cancellationToken = default) =>
        ExecutarFechoExpedicaoSpAsync(
            "dbo.sp_HCA_reabrir_expedicao_dossier",
            boStamp,
            serieSeparacaoNdos,
            usrLogin,
            cancellationToken);

    public async Task<CopiaExpedicaoParaPedidoDto> CriarPedidoFromExpedicaoAsync(
        string boStamp,
        int serieSeparacaoNdos,
        int seriePedidoNdos,
        string? usrLogin,
        CancellationToken cancellationToken = default)
    {
        await using var connection = new SqlConnection(_options.ConnectionString);
        await connection.OpenAsync(cancellationToken);

        try
        {
            var row = await connection.QuerySingleOrDefaultAsync<CopiaPedidoRow>(
                new CommandDefinition(
                    "dbo.sp_HCA_copiar_expedicao_para_pedido",
                    new
                    {
                        bostamp = boStamp.Trim(),
                        serie_separacao = serieSeparacaoNdos,
                        serie_pedido = seriePedidoNdos,
                        usrlogin = string.IsNullOrWhiteSpace(usrLogin) ? null : usrLogin.Trim()
                    },
                    commandType: CommandType.StoredProcedure,
                    commandTimeout: 60,
                    cancellationToken: cancellationToken));

            if (row is null)
                throw new PortalBusinessException("Não foi possível criar o Pedido.", 500);

            return new CopiaExpedicaoParaPedidoDto(
                row.alreadyExists,
                (row.bostamp ?? string.Empty).Trim(),
                row.obrano,
                row.boano,
                row.ndos,
                (row.nmdos ?? string.Empty).Trim(),
                row.linhas,
                row.origemFechada);
        }
        catch (SqlException ex)
        {
            SqlBusinessErrorMapper.ThrowMappedOrRethrow(ex);
            throw;
        }
    }

    public async Task<(int DocumentosFechados, int Erros, int Candidatos)> ReconciliarExpedicaoAposPedidoAsync(
        int serieSeparacaoNdos,
        int seriePedidoNdos,
        string? usrLogin,
        CancellationToken cancellationToken = default)
    {
        await using var connection = new SqlConnection(_options.ConnectionString);
        await connection.OpenAsync(cancellationToken);

        try
        {
            var row = await connection.QuerySingleOrDefaultAsync<ReconciliarRow>(
                new CommandDefinition(
                    "dbo.sp_HCA_reconciliar_expedicao_apos_pedido",
                    new
                    {
                        serie_separacao = serieSeparacaoNdos,
                        serie_pedido = seriePedidoNdos,
                        usrlogin = string.IsNullOrWhiteSpace(usrLogin) ? "portal" : usrLogin.Trim()
                    },
                    commandType: CommandType.StoredProcedure,
                    commandTimeout: 60,
                    cancellationToken: cancellationToken));

            return (
                row?.documentosFechados ?? 0,
                row?.erros ?? 0,
                row?.candidatos ?? 0);
        }
        catch (SqlException ex)
        {
            SqlBusinessErrorMapper.ThrowMappedOrRethrow(ex);
            throw;
        }
    }

    private async Task<FechoPickingAtualizadaDto> ExecutarFechoExpedicaoSpAsync(
        string procedureName,
        string boStamp,
        int serieSeparacaoNdos,
        string? usrLogin,
        CancellationToken cancellationToken)
    {
        await using var connection = new SqlConnection(_options.ConnectionString);
        await connection.OpenAsync(cancellationToken);

        try
        {
            var row = await connection.QuerySingleOrDefaultAsync<FechoRow>(
                new CommandDefinition(
                    procedureName,
                    new
                    {
                        bostamp = boStamp.Trim(),
                        serie_separacao = serieSeparacaoNdos,
                        usrlogin = string.IsNullOrWhiteSpace(usrLogin) ? null : usrLogin.Trim()
                    },
                    commandType: CommandType.StoredProcedure,
                    cancellationToken: cancellationToken));

            if (row is null)
                throw new PortalBusinessException("Dossier não encontrado após actualização.", 404);

            return new FechoPickingAtualizadaDto(
                row.bostamp.Trim(),
                row.fechada,
                row.obrano,
                row.ndos);
        }
        catch (SqlException ex)
        {
            SqlBusinessErrorMapper.ThrowMappedOrRethrow(ex);
            throw;
        }
    }

    public async Task<CheckInAtualizadaDto> MarcarCheckInAsync(
        string boStamp,
        bool checkIn,
        int seriePickingNdos,
        string usrLogin,
        string? usrinis,
        CancellationToken cancellationToken = default)
    {
        await using var connection = new SqlConnection(_options.ConnectionString);
        await connection.OpenAsync(cancellationToken);

        try
        {
            var row = await connection.QuerySingleOrDefaultAsync<CheckInRow>(
                new CommandDefinition(
                    "dbo.sp_HCA_marcar_checkin_dossier",
                    new
                    {
                        bostamp = boStamp.Trim(),
                        checkin = checkIn,
                        serie_picking = seriePickingNdos,
                        usrlogin = usrLogin.Trim(),
                        usrinis = string.IsNullOrWhiteSpace(usrinis) ? null : usrinis.Trim()
                    },
                    commandType: CommandType.StoredProcedure,
                    cancellationToken: cancellationToken));

            if (row is null)
                throw new PortalBusinessException("Dossier não encontrado após Check-in.", 404);

            return new CheckInAtualizadaDto(
                row.bostamp.Trim(),
                row.check_in,
                string.IsNullOrWhiteSpace(row.check_in_por) ? null : row.check_in_por.Trim(),
                row.check_in_em,
                row.obrano,
                row.ndos);
        }
        catch (SqlException ex)
        {
            SqlBusinessErrorMapper.ThrowMappedOrRethrow(ex);
            throw;
        }
    }

    public async Task<CheckInAtualizadaDto> ReverterCheckInAsync(
        string boStamp,
        int seriePickingNdos,
        string usrLogin,
        string? usrinis,
        CancellationToken cancellationToken = default)
    {
        await using var connection = new SqlConnection(_options.ConnectionString);
        await connection.OpenAsync(cancellationToken);

        try
        {
            var row = await connection.QuerySingleOrDefaultAsync<CheckInRow>(
                new CommandDefinition(
                    "dbo.sp_HCA_reverter_checkin_dossier",
                    new
                    {
                        bostamp = boStamp.Trim(),
                        serie_picking = seriePickingNdos,
                        usrlogin = usrLogin.Trim(),
                        usrinis = string.IsNullOrWhiteSpace(usrinis) ? null : usrinis.Trim()
                    },
                    commandType: CommandType.StoredProcedure,
                    cancellationToken: cancellationToken));

            if (row is null)
                throw new PortalBusinessException("Dossier não encontrado após reverter Check-in.", 404);

            return new CheckInAtualizadaDto(
                row.bostamp.Trim(),
                row.check_in,
                string.IsNullOrWhiteSpace(row.check_in_por) ? null : row.check_in_por.Trim(),
                row.check_in_em,
                row.obrano,
                row.ndos);
        }
        catch (SqlException ex)
        {
            SqlBusinessErrorMapper.ThrowMappedOrRethrow(ex);
            throw;
        }
    }

    private sealed class FechoRow
    {
        public string bostamp { get; init; } = string.Empty;
        public bool fechada { get; init; }
        public int obrano { get; init; }
        public int ndos { get; init; }
    }

    private sealed class CheckInRow
    {
        public string bostamp { get; init; } = string.Empty;
        public bool check_in { get; init; }
        public string? check_in_por { get; init; }
        public DateTime? check_in_em { get; init; }
        public int obrano { get; init; }
        public int ndos { get; init; }
    }

    private sealed class CopiaPedidoRow
    {
        public bool alreadyExists { get; init; }
        public string? bostamp { get; init; }
        public int obrano { get; init; }
        public int boano { get; init; }
        public int ndos { get; init; }
        public string? nmdos { get; init; }
        public int linhas { get; init; }
        public bool origemFechada { get; init; }
    }

    private sealed class ReconciliarRow
    {
        public int documentosFechados { get; init; }
        public int erros { get; init; }
        public int candidatos { get; init; }
    }
}
