using CapedServer.Model;
using CapedServer.Persistence;
using Microsoft.AspNetCore.Mvc;

namespace CapedServer.Controllers
{
    [ApiController]
    [Route("[controller]")]
    public class ConsentController : ControllerBase
    {
        private readonly IStatsDatabase statsDatabase;

        public ConsentController(IStatsDatabase statsDatabase)
        {
            this.statsDatabase = statsDatabase;
        }

        [HttpPost]
        public void Post(ConsentRequest request)
        {
            statsDatabase.CountRequest(Request);
            statsDatabase.Consent(request);
        }
    }
}