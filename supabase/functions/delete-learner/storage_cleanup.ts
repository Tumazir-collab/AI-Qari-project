type Storage = {
  list: (
    prefix: string,
  ) => Promise<
    { data: { name: string; id?: string | null }[] | null; error: unknown }
  >;
  remove: (paths: string[]) => Promise<{ error: unknown }>;
};

// Deleting a page shifts the remaining objects to the first page.
export async function removeFolder(
  prefix: string,
  storage: Storage,
): Promise<void> {
  while (true) {
    const { data, error } = await storage.list(prefix);
    if (error) throw error;
    if (!data?.length) return;
    const files: string[] = [];
    for (const entry of data) {
      const path = `${prefix}/${entry.name}`;
      if (entry.id) files.push(path);
      else await removeFolder(path, storage);
    }
    if (files.length) {
      const { error } = await storage.remove(files);
      if (error) throw error;
    }
  }
}
