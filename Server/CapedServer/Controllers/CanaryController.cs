using CapedServer.Persistence;
using Microsoft.AspNetCore.Mvc;

namespace CapedServer.Controllers
{
    [ApiController]
    [Route("[controller]")]
    public class CanaryController : ControllerBase
    {
        private readonly IStatsDatabase statsDatabase;

        public CanaryController(IStatsDatabase statsDatabase)
        {
            this.statsDatabase = statsDatabase;
        }

        [HttpGet]
        public string Get()
        {
            statsDatabase.CountRequest(Request);
            statsDatabase.Canary();
            return "OK";
        }
    }
}