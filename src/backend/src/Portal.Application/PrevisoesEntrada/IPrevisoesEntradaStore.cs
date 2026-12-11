namespace Portal.Application.PrevisoesEntrada;

public sealed record PrevisaoEntradaListaRow(
    Guid Id,
    DateTime DataInicio,
    DateTime DataFim,
    bool Fechada,
    DateTime? FechadaEm,
    string? FechadaPor,
    int TotalLinhas,
    decimal QuantidadeTotal);

public sealed record PrevisaoEntradaLinhaRow(
    Guid Id,
    Guid PrevisaoId,
    string Ref,
    string Cor,
    string Design,
    string Origem,
    string SfOrigem,
    bool Ultrapassada,
    decimal QuantidadePrevista,
    decimal QuantidadeAlocada,
    decimal QuantidadeDisponivel);

public sealed record PrevisaoEntradaDetalheRow(
    Guid Id,
    DateTime DataInicio,
    DateTime DataFim,
    bool Fechada,
    DateTime? FechadaEm,
    string? FechadaPor,
    IReadOnlyList<PrevisaoEntradaLinhaRow> Linhas);

public sealed record PrevisaoArtigoSugestaoRow(string Ref, string Design);

public sealed record PrevisaoCorSugestaoRow(string Cor);

public interface IPrevisoesEntradaStore
{
    Task<IReadOnlyList<PrevisaoEntradaListaRow>> ListarAsync(CancellationToken cancellationToken = default);

    Task<PrevisaoEntradaDetalheRow?> ObterAsync(Guid id, CancellationToken cancellationToken = default);

    /// <summary>Garante o livro contínuo (cria com seed de encomendas se ainda não existir).</summary>
    Task<Guid> GarantirAsync(
        string usrLogin,
        CancellationToken cancellationToken = default);

    Task<PrevisaoEntradaDetalheRow> GuardarAsync(
        Guid id,
        string usrLogin,
        IReadOnlyList<(string Ref, string Cor, string Origem, decimal QuantidadePrevista)> linhas,
        CancellationToken cancellationToken = default);

    Task<IReadOnlyList<PrevisaoArtigoSugestaoRow>> SugerirArtigosAsync(
        string termo,
        int limit = 20,
        CancellationToken cancellationToken = default);

    Task<IReadOnlyList<PrevisaoCorSugestaoRow>> SugerirCoresAsync(
        string artigoRef,
        string? termo = null,
        int limit = 30,
        CancellationToken cancellationToken = default);

    /// <param name="modo">"zeros" = só qty 0 + novas; "todas" = alinhar todas ao restante.</param>
    Task<(PrevisaoEntradaDetalheRow Detalhe, int LinhasAdicionadas, int LinhasActualizadas)> AtualizarLinhasAsync(
        Guid id,
        string usrLogin,
        string modo = "zeros",
        CancellationToken cancellationToken = default);

    /// <summary>Propostas sem gravar (UI rascunho).</summary>
    Task<IReadOnlyList<PrevisaoAtualizarPropostaRow>> SimularAtualizarLinhasAsync(
        Guid id,
        string modo = "zeros",
        CancellationToken cancellationToken = default);
}

public sealed record PrevisaoAtualizarPropostaRow(
    string Ref,
    string Cor,
    string Design,
    decimal QuantidadeAtual,
    decimal QuantidadeProposta,
    bool Nova);
