// Minimal ambient surface for offline tsc verification; deployment uses Deno's native types.
declare namespace Deno {
  const env: { get(name: string): string | undefined };
  function serve(handler: (request: Request) => Response | Promise<Response>): void;
}
