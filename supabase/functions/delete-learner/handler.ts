type Dependencies = {
  authenticate: (request: Request) => Promise<string | null>;
  ownsLearner: (parentId: string, childId: string) => Promise<boolean>;
  removeRecordings: (parentId: string, childId: string) => Promise<void>;
  deleteLearner: (parentId: string, childId: string) => Promise<void>;
};

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

export function createHandler(deps: Dependencies) {
  return async (request: Request): Promise<Response> => {
    const respond = (status: number, data: object) =>
      new Response(JSON.stringify(data), {
        status,
        headers: { ...cors, "Content-Type": "application/json" },
      });
    if (request.method === "OPTIONS") {
      return new Response(null, { headers: cors });
    }
    if (request.method !== "POST") return respond(405, { error: "Use POST." });
    try {
      const parentId = await deps.authenticate(request);
      if (!parentId) {
        return respond(401, { error: "Sign in to delete a learner." });
      }
      let body;
      try {
        body = await request.json();
      } catch {
        return respond(400, { error: "Invalid request." });
      }
      const childId = body?.child_id;
      if (
        typeof childId !== "string" ||
        !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(
          childId,
        )
      ) {
        return respond(400, { error: "A learner ID is required." });
      }
      if (!await deps.ownsLearner(parentId, childId)) {
        return respond(404, { error: "Learner not found in your account." });
      }
      // Keep the profile available for a cleanup retry.
      await deps.removeRecordings(parentId, childId);
      await deps.deleteLearner(parentId, childId);
      return respond(200, { deleted_child_id: childId });
    } catch {
      return respond(500, {
        error: "Could not finish deleting the learner. Please try again.",
      });
    }
  };
}
