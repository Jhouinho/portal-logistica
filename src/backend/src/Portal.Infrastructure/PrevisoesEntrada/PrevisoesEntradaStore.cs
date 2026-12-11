using System.Data;
using System.Text.Json;
using Dapper;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Options;
using Portal.Application.Encomendas;
using Portal.Application.PrevisoesEntrada;
using Portal.Infrastructure.Options;
using Portal.Infrastructure.Sql;

namespace Portal.Infrastructure.PrevisoesEntrada;

public sealed class PrevisoesEntradaStore : IPrevisoesEntradaStore
{
    private readonly PhcOptions _options;

    public PrevisoesEntradaStore(IOptions<PhcOptions> options)
    {
        _options = options.Value;
    }

    public async Task<IReadOnlyList<PrevisaoEntradaListaRow>> ListarAsync(
        CancellationToken cancellationToken = default)
    {
        await using var connection = new SqlConnection(_options.ConnectionString);
        await connection.OpenAsync(cancellationToken);

        var rows = await connection.QueryAsync<ListaDb>(
            new CommandDefinition(
                "dbo.sp_HCA_prev_entrada_listar",
                commandType: CommandType.StoredProcedure,
                cancellationToken: cancellationToken));

        return rows.Select(r => new PrevisaoEntradaListaRow(
            r.Id,
            r.DataInicio,
            r.DataFim,
            r.Fechada,
            r.FechadaEm,
            r.FechadaPor,
            r.TotalLinhas,
            r.QuantidadeTotal)).ToList();
    }

    public async Task<PrevisaoEntradaDetalheRow?> ObterAsync(
        Guid id,
        CancellationToken cancellationToken = default)
    {
        await using var connection = new SqlConnection(_options.ConnectionString);
        await connection.OpenAsync(cancellationToken);

        await using var multi = await connection.QueryMultipleAsync(
            new CommandDefinition(
                "dbo.sp_HCA_prev_entrada_obter",
                new { id },
                commandType: CommandType.StoredProcedure,
                commandTimeout: 60,
                cancellationToken: cancellationToken));

        var cab = await multi.ReadSingleOrDefaultAsync<CabDb>();
        if (cab is null) return null;

        var linhas = (await multi.ReadAsync<LinhaDb>()).ToList();
        return MapDetalhe(cab, linhas);
    }

    public async Task<Guid> GarantirAsync(
        string usrLogin,
        CancellationToken cancellationToken = default)
    {
        await using var connection = new SqlConnection(_options.ConnectionString);
        await connection.OpenAsync(cancellationToken);

        var p = new DynamicParameters();
        p.Add("usrlogin", usrLogin ?? string.Empty);
        p.Add("id", dbType: DbType.Guid, direction: ParameterDirection.Output);

        try
        {
            var row = await connection.QuerySingleAsync<CriarDb>(
                new CommandDefinition(
                    "dbo.sp_HCA_prev_entrada_garantir",
                    p,
                    commandType: CommandType.StoredProcedure,
                    cancellationToken: cancellationToken));

            return row.Id;
        }
        catch (SqlException ex)
        {
            SqlBusinessErrorMapper.ThrowMappedOrRethrow(ex);
            throw;
        }
    }

    public async Task<PrevisaoEntradaDetalheRow> GuardarAsync(
        Guid id,
        string usrLogin,
        IReadOnlyList<(string Ref, string Cor, string Origem, decimal QuantidadePrevista)> linhas,
        CancellationToken cancellationToken = default)
    {
        await using var connection = new SqlConnection(_options.ConnectionString);
        await connection.OpenAsync(cancellationToken);

        var payload = JsonSerializer.Serialize(
            linhas.Select(l => new
            {
                @ref = l.Ref,
                cor = l.Cor ?? string.Empty,
                origem = l.Origem ?? string.Empty,
                quantidadePrevista = l.QuantidadePrevista
            }));

        try
        {
            await using var multi = await connection.QueryMultipleAsync(
                new CommandDefinition(
                    "dbo.sp_HCA_prev_entrada_guardar",
                    new
                    {
                        id,
                        usrlogin = usrLogin ?? string.Empty,
                        linhas = payload
                    },
                    commandType: CommandType.StoredProcedure,
                    cancellationToken: cancellationToken));

            var cab = await multi.ReadSingleOrDefaultAsync<CabDb>();
            if (cab is null)
                throw new PortalBusinessException("Previsão não encontrada.", 404);

            var linhasDb = (await multi.ReadAsync<LinhaDb>()).ToList();
            return MapDetalhe(cab, linhasDb);
        }
        catch (SqlException ex)
        {
            SqlBusinessErrorMapper.ThrowMappedOrRethrow(ex);
            throw;
        }
    }

    public async Task<IReadOnlyList<PrevisaoArtigoSugestaoRow>> SugerirArtigosAsync(
        string termo,
        int limit = 20,
        CancellationToken cancellationToken = default)
    {
        await using var connection = new SqlConnection(_options.ConnectionString);
        await connection.OpenAsync(cancellationToken);

        var rows = await connection.QueryAsync<SugestaoDb>(
            new CommandDefinition(
                "dbo.sp_HCA_prev_entrada_sugerir_artigos",
                new { q = termo, limit = Math.Clamp(limit, 1, 50) },
                commandType: CommandType.StoredProcedure,
                cancellationToken: cancellationToken));

        return rows
            .Where(r => !string.IsNullOrWhiteSpace(r.Ref))
            .Select(r => new PrevisaoArtigoSugestaoRow(
                r.Ref!.Trim(),
                (r.Design ?? string.Empty).Trim()))
            .ToList();
    }

    public async Task<IReadOnlyList<PrevisaoCorSugestaoRow>> SugerirCoresAsync(
        string artigoRef,
        string? termo = null,
        int limit = 30,
        CancellationToken cancellationToken = default)
    {
        await using var connection = new SqlConnection(_options.ConnectionString);
        await connection.OpenAsync(cancellationToken);

        var rows = await connection.QueryAsync<CorSugestaoDb>(
            new CommandDefinition(
                "dbo.sp_HCA_prev_entrada_sugerir_cores",
                new
                {
                    @ref = artigoRef,
                    q = string.IsNullOrWhiteSpace(termo) ? null : termo,
                    limit = Math.Clamp(limit, 1, 100)
                },
                commandType: CommandType.StoredProcedure,
                cancellationToken: cancellationToken));

        return rows
            .Select(r => new PrevisaoCorSugestaoRow(r.Cor ?? string.Empty))
            .ToList();
    }

    public async Task<(PrevisaoEntradaDetalheRow Detalhe, int LinhasAdicionadas, int LinhasActualizadas)> AtualizarLinhasAsync(
        Guid id,
        string usrLogin,
        string modo = "zeros",
        CancellationToken cancellationToken = default)
    {
        await using var connection = new SqlConnection(_options.ConnectionString);
        await connection.OpenAsync(cancellationToken);

        var modoN = string.Equals(modo, "todas", StringComparison.OrdinalIgnoreCase)
            ? "todas"
            : "zeros";

        try
        {
            await using var multi = await connection.QueryMultipleAsync(
                new CommandDefinition(
                    "dbo.sp_HCA_prev_entrada_atualizar_linhas",
                    new
                    {
                        id,
                        usrlogin = usrLogin ?? string.Empty,
                        modo = modoN,
                        simular = false
                    },
                    commandType: CommandType.StoredProcedure,
                    cancellationToken: cancellationToken));

            var meta = await multi.ReadSingleOrDefaultAsync<AtualizarMetaDb>();
            var cab = await multi.ReadSingleOrDefaultAsync<CabDb>();
            if (cab is null)
                throw new PortalBusinessException("Previsão não encontrada.", 404);

            var linhasDb = (await multi.ReadAsync<LinhaDb>()).ToList();
            return (
                MapDetalhe(cab, linhasDb),
                meta?.LinhasAdicionadas ?? 0,
                meta?.LinhasActualizadas ?? 0);
        }
        catch (SqlException ex)
        {
            SqlBusinessErrorMapper.ThrowMappedOrRethrow(ex);
            throw;
        }
    }

    public async Task<IReadOnlyList<PrevisaoAtualizarPropostaRow>> SimularAtualizarLinhasAsync(
        Guid id,
        string modo = "zeros",
        CancellationToken cancellationToken = default)
    {
        await using var connection = new SqlConnection(_options.ConnectionString);
        await connection.OpenAsync(cancellationToken);

        var modoN = string.Equals(modo, "todas", StringComparison.OrdinalIgnoreCase)
            ? "todas"
            : "zeros";

        try
        {
            var rows = await connection.QueryAsync<PropostaDb>(
                new CommandDefinition(
                    "dbo.sp_HCA_prev_entrada_atualizar_linhas",
                    new
                    {
                        id,
                        usrlogin = string.Empty,
                        modo = modoN,
                        simular = true
                    },
                    commandType: CommandType.StoredProcedure,
                    cancellationToken: cancellationToken));

            return rows
                .Where(r => r.Alterada)
                .Select(r => new PrevisaoAtualizarPropostaRow(
                    (r.Ref ?? string.Empty).Trim(),
                    r.Cor ?? string.Empty,
                    (r.Design ?? string.Empty).Trim(),
                    r.QuantidadeAtual,
                    r.QuantidadeProposta,
                    r.Nova))
                .ToList();
        }
        catch (SqlException ex)
        {
            SqlBusinessErrorMapper.ThrowMappedOrRethrow(ex);
            throw;
        }
    }

    private static PrevisaoEntradaDetalheRow MapDetalhe(CabDb cab, IReadOnlyList<LinhaDb> linhas) =>
        new(
            cab.Id,
            cab.DataInicio,
            cab.DataFim,
            cab.Fechada,
            cab.FechadaEm,
            cab.FechadaPor,
            linhas.Select(l => new PrevisaoEntradaLinhaRow(
                l.Id,
                l.PrevisaoId,
                (l.Ref ?? string.Empty).Trim(),
                l.Cor ?? string.Empty,
                (l.Design ?? string.Empty).Trim(),
                (l.Origem ?? string.Empty).Trim(),
                (l.SfOrigem ?? string.Empty).Trim(),
                l.Ultrapassada,
                l.QuantidadePrevista,
                l.QuantidadeAlocada,
                l.QuantidadeDisponivel)).ToList());

    private sealed class ListaDb
    {
        public Guid Id { get; init; }
        public DateTime DataInicio { get; init; }
        public DateTime DataFim { get; init; }
        public bool Fechada { get; init; }
        public DateTime? FechadaEm { get; init; }
        public string? FechadaPor { get; init; }
        public int TotalLinhas { get; init; }
        public decimal QuantidadeTotal { get; init; }
    }

    private sealed class CabDb
    {
        public Guid Id { get; init; }
        public DateTime DataInicio { get; init; }
        public DateTime DataFim { get; init; }
        public bool Fechada { get; init; }
        public DateTime? FechadaEm { get; init; }
        public string? FechadaPor { get; init; }
    }

    private sealed class LinhaDb
    {
        public Guid Id { get; init; }
        public Guid PrevisaoId { get; init; }
        public string? Ref { get; init; }
        public string? Cor { get; init; }
        public string? Design { get; init; }
        public string? Origem { get; init; }
        public string? SfOrigem { get; init; }
        public bool Ultrapassada { get; init; }
        public decimal QuantidadePrevista { get; init; }
        public decimal QuantidadeAlocada { get; init; }
        public decimal QuantidadeDisponivel { get; init; }
    }

    private sealed class CriarDb
    {
        public Guid Id { get; init; }
    }

    private sealed class SugestaoDb
    {
        public string? Ref { get; init; }
        public string? Design { get; init; }
    }

    private sealed class CorSugestaoDb
    {
        public string? Cor { get; init; }
    }

    private sealed class AtualizarMetaDb
    {
        public int LinhasAdicionadas { get; init; }
        public int LinhasActualizadas { get; init; }
    }

    private sealed class PropostaDb
    {
        public string? Ref { get; init; }
        public string? Cor { get; init; }
        public string? Design { get; init; }
        public decimal QuantidadeAtual { get; init; }
        public decimal QuantidadeProposta { get; init; }
        public bool Nova { get; init; }
        public bool Alterada { get; init; }
    }
}
