using Portal.Domain.Encomendas;

namespace Portal.Application.Encomendas;

public sealed record MarcarFechoPickingRequest(bool Fechada);

public sealed record FechoPickingAtualizadaDto(
    string BoStamp,
    bool Fechada,
    int NumeroEncomenda,
    int Ndos);

public sealed record CopiaExpedicaoParaPedidoDto(
    bool AlreadyExists,
    string BoStamp,
    int Obrano,
    int Boano,
    int Ndos,
    string Nmdos,
    int Linhas,
    bool OrigemFechada);

public sealed record MarcarCheckInRequest(IReadOnlyList<string> BoStamps);

public sealed record CheckInAtualizadaDto(
    string BoStamp,
    bool CheckIn,
    string? CheckInPor,
    DateTime? CheckInEm,
    int NumeroDossier,
    int Ndos);

public sealed record CheckInLoteItemDto(
    string BoStamp,
    bool Ok,
    string? Erro,
    CheckInAtualizadaDto? Resultado);

public sealed record CheckInLoteResponseDto(
    int Total,
    int Sucesso,
    int Falha,
    IReadOnlyList<CheckInLoteItemDto> Resultados);

public interface IPickingDossiersQuery
{
    Task<(IReadOnlyList<EncomendaResumo> Items, int Total)> ListarAsync(
        EncomendasFiltro filtro,
        int seriePickingNdos,
        bool fechada,
        CancellationToken cancellationToken = default);

    Task<IReadOnlyList<EncomendaLinha>> ListarLinhasAsync(
        string boStamp,
        int seriePickingNdos,
        CancellationToken cancellationToken = default);
}

public interface IPickingDossiersCommands
{
    Task<FechoPickingAtualizadaDto> MarcarFechoAsync(
        string boStamp,
        bool fechada,
        int seriePickingNdos,
        string? usrLogin,
        CancellationToken cancellationToken = default);

    /// <summary>Fecho operacional ndos=65: BO+BI.fechada=1 (sem faturação).</summary>
    Task<FechoPickingAtualizadaDto> FecharExpedicaoAsync(
        string boStamp,
        int serieSeparacaoNdos,
        string? usrLogin,
        CancellationToken cancellationToken = default);

    /// <summary>Reabrir ndos=65: BO+BI.fechada=0.</summary>
    Task<FechoPickingAtualizadaDto> ReabrirExpedicaoAsync(
        string boStamp,
        int serieSeparacaoNdos,
        string? usrLogin,
        CancellationToken cancellationToken = default);

    /// <summary>Cópia integral Separação (65) → Pedido (10).</summary>
    Task<CopiaExpedicaoParaPedidoDto> CriarPedidoFromExpedicaoAsync(
        string boStamp,
        int serieSeparacaoNdos,
        int seriePedidoNdos,
        string? usrLogin,
        CancellationToken cancellationToken = default);

    /// <summary>Fecha 65 abertos que já têm Pedido 10 ligado (cópia PHC).</summary>
    Task<(int DocumentosFechados, int Erros, int Candidatos)> ReconciliarExpedicaoAposPedidoAsync(
        int serieSeparacaoNdos,
        int seriePedidoNdos,
        string? usrLogin,
        CancellationToken cancellationToken = default);

    Task<CheckInAtualizadaDto> MarcarCheckInAsync(
        string boStamp,
        bool checkIn,
        int seriePickingNdos,
        string usrLogin,
        string? usrinis,
        CancellationToken cancellationToken = default);

    Task<CheckInAtualizadaDto> ReverterCheckInAsync(
        string boStamp,
        int seriePickingNdos,
        string usrLogin,
        string? usrinis,
        CancellationToken cancellationToken = default);
}
