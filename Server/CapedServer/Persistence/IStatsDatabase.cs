using System;
using CapedServer.Model;
using Microsoft.AspNetCore.Http;

namespace CapedServer.Persistence;

public interface IStatsDatabase : IDisposable
{
    void Save();
    void Canary();
    void Consent(ConsentRequest request);
    PluginStats GetStats(string playerHash);
    void Track(TrackRequest request);
    PluginStat Vote(VoteRequest request);
    void CountRequest(HttpRequest endpoint);
    void CountUniquePlayer(string playerHash);
}