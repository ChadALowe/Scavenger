// Lets Node run the game's TypeScript files, which import each other without file extensions.
import { registerHooks } from 'node:module';
registerHooks({ resolve(name, context, next) { try { return next(name, context); } catch (e) { if (name.startsWith('.')) return next(`${name}.ts`, context); throw e; } } });
