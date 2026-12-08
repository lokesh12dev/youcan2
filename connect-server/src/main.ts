import { createConnectServer } from './app.ts';
import { clerkAuthentication } from './auth.ts';
import { openPool } from './db.ts';
import { openWATransport } from './openwa.ts';

const env = process.env;
if (!env.CLERK_ISSUER || !(env.CLERK_SECRET_KEY || env.CLERK_JWT_KEY)) {
  throw new Error('CLERK_ISSUER and a Clerk verification key are required');
}
const origins = (env.CLERK_AUTHORIZED_PARTIES ?? '').split(',').map((origin) => origin.trim()).filter(Boolean);
const pool = openPool();
pool.on('error', (error) => console.error('Connect database connection failed', { name: error.name }));
const gateway = env.OPENWA_URL && env.OPENWA_API_KEY ? openWATransport(env.OPENWA_URL, env.OPENWA_API_KEY) : undefined;
const app = createConnectServer({
  pool, origins, authenticate: clerkAuthentication(env.CLERK_ISSUER, {
    secretKey: env.CLERK_SECRET_KEY || undefined, jwtKey: env.CLERK_JWT_KEY || undefined,
  }, origins),
  attachments: env.ATTACHMENT_ROOT ?? './var/attachments',
  firebaseProject: env.FCM_PROJECT_ID || undefined,
  livekit: env.LIVEKIT_URL && env.LIVEKIT_API_KEY && env.LIVEKIT_API_SECRET ? {
    url: env.LIVEKIT_URL, key: env.LIVEKIT_API_KEY, secret: env.LIVEKIT_API_SECRET,
  } : undefined,
  webhook: env.OPENWA_WEBHOOK_SECRET && env.OPENWA_WEBHOOK_SESSION ? {
    secret: env.OPENWA_WEBHOOK_SECRET, session: env.OPENWA_WEBHOOK_SESSION,
    chats: new Set((env.OPENWA_WEBHOOK_CHATS ?? '').split(',').map((chat) => chat.trim()).filter(Boolean)),
  } : undefined,
});
app.server.listen(Number(env.PORT ?? 4175), env.HOST ?? '127.0.0.1', () => {
  console.info('YouCan Connect is listening.');
  if (gateway) void gateway.health().then(
    () => console.info('OpenWA gateway is ready.'),
    () => console.warn('OpenWA gateway is unavailable; native Connect remains online.'),
  );
});
function stop() {
  app.closeRealtime();
  app.server.close(() => void pool.end());
}
process.once('SIGINT', stop);
process.once('SIGTERM', stop);
