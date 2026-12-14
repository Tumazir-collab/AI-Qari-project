type Job = { id: string; export_paths: string[] };
type ErrorResult = { error: { code?: string } | null };
export function createHandler(deps: {
  claim: (authorization: string, token: string) => Promise<ErrorResult & { data: Job | null }>;
  remove: (paths: string[]) => Promise<{ error: unknown }>;
  finish: (id: string, token: string, success: boolean) => Promise<ErrorResult>;
}) {
  return async (request: Request) => {
    const authorization = request.headers.get('Authorization');
    if (request.method !== 'POST' || !authorization?.startsWith('Bearer ')) return new Response(null, {status: 403});
    let completed = 0;
    for (let i = 0; i < 5; i++) {
      const token = crypto.randomUUID();
      // The RPC checks the service role.
      const job = await deps.claim(authorization, token);
      if (job.error) return Response.json({error: 'Cleanup unavailable.'}, {
        status: ['42501', 'PGRST301', 'PGRST302', 'PGRST303'].includes(job.error.code ?? '') ? 403 : 500,
      });
      if (!job.data) break;
      let success = false;
      try {
        if (job.data.export_paths.length && (await deps.remove(job.data.export_paths)).error) throw new Error('Removal failed');
        success = true;
        completed++;
      } catch { /* Retry on the next sweep. */ }
      const finished = await deps.finish(job.data.id, token, success);
      if (finished.error || !success) return Response.json({error: 'Cleanup will be retried.', completed}, {status: 503});
    }
    return Response.json({completed});
  };
}
