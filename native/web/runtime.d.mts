// The types of runtime.mjs.
export const ENGINE: string;
export const BOOT: string;
export class LuaError extends Error {}
export type Lua = {
  module(name: string, source: string): void;
  run(source: string): string;
  call(method: string, text?: string): string;
  boot(sources: Record<string, string>): void;
  memory(): { lua: number; total: number };
  close(): void;
};
export function createLua(
  module: WebAssembly.Module,
  options?: { physics?: boolean; clock?: () => number; print?: (line: string) => void },
): Lua;
export function builtFrom(module: WebAssembly.Module): string;
