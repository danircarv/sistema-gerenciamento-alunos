-- Script do wrk: envia o cookie de sessão (se houver) e, no fim, imprime uma
-- linha de resumo em formato fácil de copiar para docs/TESTE-DE-STRESS.md.
local cookie = os.getenv("STRESS_COOKIE")
if cookie ~= nil and cookie ~= "" then
    wrk.headers["Cookie"] = cookie
end

done = function(summary, latency, requests)
    local e = summary.errors
    local falhas = e.connect + e.read + e.write + e.status + e.timeout
    local segundos = summary.duration / 1e6
    io.write(string.format(
        "RESUMO | req=%d | req/s=%.1f | falhas=%d (%.2f%%) | p50=%.1fms | p90=%.1fms | p99=%.1fms | max=%.1fms\n",
        summary.requests,
        summary.requests / segundos,
        falhas,
        100 * falhas / math.max(summary.requests, 1),
        latency:percentile(50) / 1000,
        latency:percentile(90) / 1000,
        latency:percentile(99) / 1000,
        latency.max / 1000))
end
