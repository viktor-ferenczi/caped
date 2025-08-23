using CapedServer.Model;
using CapedServer.Persistence;
using Microsoft.AspNetCore.Mvc;

namespace CapedServer.Controllers
{
    [ApiController]
    [Route("[controller]")]
    public class VoteController : ControllerBase
    {
        private readonly IStatsDatabase statsDatabase;

        public VoteController(IStatsDatabase statsDatabase)
        {
            this.statsDatabase = statsDatabase;
        }

        [HttpPost]
        public PluginStat Post(VoteRequest request)
        {
            statsDatabase.CountRequest(Request);
            return statsDatabase.Vote(request);
        }
    }
}