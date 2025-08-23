using CapedServer.Model;
using CapedServer.Persistence;
using Microsoft.AspNetCore.Mvc;

namespace CapedServer.Controllers
{
    [ApiController]
    [Route("[controller]")]
    public class TrackController : ControllerBase
    {
        private readonly IStatsDatabase statsDatabase;

        public TrackController(IStatsDatabase statsDatabase)
        {
            this.statsDatabase = statsDatabase;
        }


        [HttpPost]
        public void Post(TrackRequest request)
        {
            statsDatabase.CountRequest(Request);
            statsDatabase.Track(request);
        }
    }
}