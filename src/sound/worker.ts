// The thread the sounds are made in, so that the game never waits for them.
import { Studio } from './studio';
import type { Ask } from './orders';

const studio = new Studio((t, give) => (postMessage as (m: unknown, give: Transferable[]) => void)(t, give));
addEventListener('message', (e: MessageEvent<Ask>) => studio.hear(e.data));
