import { createHandler } from './handler.ts';
function assert(value: unknown) { if (!value) throw new Error('Assertion failed'); }
const request = () => new Request('https://example.test', {method:'POST',headers:{Authorization:'Bearer caller-token'}});
Deno.test('denied RPC never reaches privileged storage or finish', async () => {
  const handler = createHandler({claim: async () => ({data:null,error:{code:'42501'}}),
    remove: () => {throw new Error('Must not remove');}, finish: () => {throw new Error('Must not finish');}});
  assert((await handler(request())).status === 403);
});
Deno.test('caller credential is forwarded and a permitted empty queue succeeds', async () => {
  const handler = createHandler({claim: async authorization => {
    assert(authorization === 'Bearer caller-token'); return {data:null,error:null};
  },remove: () => {throw new Error('Must not remove');},finish: () => {throw new Error('Must not finish');}});
  const response = await handler(request());
  assert(response.status === 200 && (await response.json()).completed === 0);
});
Deno.test('failed storage deletion records failure for retry', async () => {
  let failed = false;
  const handler = createHandler({claim: async () => ({data:{id:'job',export_paths:['fixture/export']},error:null}),
    remove: async () => ({error:{}}),finish: async (_id,_token,success) => {failed=!success;return {error:null};}});
  assert((await handler(request())).status === 503 && failed);
});
