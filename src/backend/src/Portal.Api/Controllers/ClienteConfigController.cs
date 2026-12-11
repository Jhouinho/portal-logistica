using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Extensions.Options;
using Portal.Application.Cliente;
using Portal.Infrastructure.Options;

namespace Portal.Api.Controllers;

[ApiController]
[Authorize(AuthenticationSchemes = ClienteAuthConstants.CookieScheme, Policy = ClienteAuthConstants.PolicyName)]
[Route("api/v1/cliente/config")]
public sealed class ClienteConfigController : ControllerBase
{
    private readonly PortalClienteOptions _options;

    public ClienteConfigController(IOptions<PortalClienteOptions> options) =>
        _options = options.Value;

    public sealed record ClienteConfigDto(bool CriacaoPedidosEnabled);

    [HttpGet]
    public ActionResult<ClienteConfigDto> Get() =>
        Ok(new ClienteConfigDto(_options.CriacaoPedidosEnabled));
}
