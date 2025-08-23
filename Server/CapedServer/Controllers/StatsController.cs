using CapedServer.Model;
using CapedServer.Persistence;
using Microsoft.AspNetCore.Mvc;

namespace CapedServer.Controllers
{
    [ApiController]
    [Route("[controller]")]
    public class StatsController : ControllerBase
    {
        private readonly IStatsDatabase statsDatabase;

        public StatsController(IStatsDatabase statsDatabase)
        {
            this.statsDatabase = statsDatabase;
        }


        [HttpGet]
        public PluginStats Get(string playerHash)
        {
            statsDatabase.CountRequest(Request);
            statsDatabase.CountUniquePlayer(playerHash);
            return statsDatabase.GetStats(playerHash);
        }
    }
}