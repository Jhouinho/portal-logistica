using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Portal.Application.Auth;
using Portal.Application.Encomendas;
using Portal.Application.PrevisoesEntrada;

namespace Portal.Api.Controllers;

[ApiController]
[Authorize(Roles = PortalRoles.Admin)]
[Route("api/v1/previsoes-entrada")]
public sealed class PrevisoesEntradaController : ControllerBase
{
    private readonly PrevisoesEntradaService _service;

    public PrevisoesEntradaController(PrevisoesEntradaService service)
    {
        _service = service;
    }

    [HttpGet]
    public async Task<ActionResult<IReadOnlyList<PrevisaoEntradaListaItemDto>>> Listar(
        CancellationToken cancellationToken)
    {
        return Ok(await _service.ListarAsync(cancellationToken));
    }

    /// <summary>Livro contínuo de previsão (cria com seed de encomendas se ainda não existir).</summary>
    [HttpGet("atual")]
    public async Task<ActionResult<PrevisaoEntradaDetalheDto>> ObterAtual(
        CancellationToken cancellationToken)
    {
        try
        {
            var login = User.Identity?.Name ?? string.Empty;
            return Ok(await _service.ObterAtualAsync(login, cancellationToken));
        }
        catch (PortalBusinessException ex)
        {
            return StatusCode(ex.StatusCode, Problem(ex));
        }
    }

    [HttpGet("artigos/sugestoes")]
    public async Task<ActionResult<IReadOnlyList<PrevisaoArtigoSugestaoDto>>> Sugestoes(
        [FromQuery] string? q,
        [FromQuery] int limit = 20,
        CancellationToken cancellationToken = default)
    {
        if (string.IsNullOrWhiteSpace(q))
            return Ok(Array.Empty<PrevisaoArtigoSugestaoDto>());

        var items = await _service.SugerirArtigosAsync(q.Trim(), limit, cancellationToken);
        return Ok(items);
    }

    [HttpGet("cores/sugestoes")]
    public async Task<ActionResult<IReadOnlyList<PrevisaoCorSugestaoDto>>> SugestoesCores(
        [FromQuery] string? artigoRef,
        [FromQuery] string? q,
        [FromQuery] int limit = 30,
        CancellationToken cancellationToken = default)
    {
        if (string.IsNullOrWhiteSpace(artigoRef))
            return Ok(Array.Empty<PrevisaoCorSugestaoDto>());

        var items = await _service.SugerirCoresAsync(artigoRef.Trim(), q, limit, cancellationToken);
        return Ok(items);
    }

    [HttpGet("{id:guid}")]
    public async Task<ActionResult<PrevisaoEntradaDetalheDto>> Obter(
        Guid id,
        CancellationToken cancellationToken)
    {
        var item = await _service.ObterAsync(id, cancellationToken);
        return item is null ? NotFound() : Ok(item);
    }

    [HttpPut("{id:guid}")]
    public async Task<ActionResult<PrevisaoEntradaDetalheDto>> Guardar(
        Guid id,
        [FromBody] GuardarPrevisaoEntradaRequest request,
        CancellationToken cancellationToken)
    {
        try
        {
            var login = User.Identity?.Name ?? string.Empty;
            var saved = await _service.GuardarAsync(id, request, login, cancellationToken);
            return Ok(saved);
        }
        catch (PortalBusinessException ex)
        {
            return StatusCode(ex.StatusCode, Problem(ex));
        }
    }

    public sealed record AtualizarLinhasRequest(string? Modo = "zeros", bool Simular = true);

    public sealed record AtualizarLinhasResponse(
        PrevisaoEntradaDetalheDto? Detalhe,
        int LinhasAdicionadas,
        int LinhasActualizadas,
        IReadOnlyList<PrevisoesEntradaService.PrevisaoAtualizarPropostaDto>? Propostas);

    [HttpPost("{id:guid}/atualizar-linhas")]
    public async Task<ActionResult<AtualizarLinhasResponse>> AtualizarLinhas(
        Guid id,
        [FromBody] AtualizarLinhasRequest? request,
        CancellationToken cancellationToken)
    {
        try
        {
            var login = User.Identity?.Name ?? string.Empty;
            var modo = request?.Modo ?? "zeros";
            var simular = request?.Simular ?? true;

            if (simular)
            {
                var sim = await _service.SimularAtualizarLinhasAsync(id, modo, cancellationToken);
                return Ok(new AtualizarLinhasResponse(
                    null,
                    sim.LinhasAdicionadas,
                    sim.LinhasActualizadas,
                    sim.Propostas));
            }

            var (detalhe, n, u) = await _service.AtualizarLinhasAsync(
                id,
                login,
                modo,
                cancellationToken);
            return Ok(new AtualizarLinhasResponse(detalhe, n, u, null));
        }
        catch (PortalBusinessException ex)
        {
            return StatusCode(ex.StatusCode, Problem(ex));
        }
    }

    private static ProblemDetails Problem(PortalBusinessException ex) => new()
    {
        Title = ex.StatusCode switch
        {
            404 => "Não encontrado",
            409 => "Conflito",
            _ => "Pedido inválido"
        },
        Detail = ex.Message,
        Status = ex.StatusCode
    };
}
