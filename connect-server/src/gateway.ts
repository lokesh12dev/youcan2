import { writeFile } from 'node:fs/promises';
import { z } from 'zod';
import { openPool } from './db.ts';
import { openWATransport } from './openwa.ts';

const env = process.env;
if (!env.OPENWA_URL || !env.OPENWA_OPERATOR_API_KEY) throw new Error('Configure the operator-only OpenWA credentials.');
const gateway = openWATransport(env.OPENWA_URL, env.OPENWA_OPERATOR_API_KEY);
const [action, argument, operation] = process.argv.slice(2);
const session = () => z.uuid().parse(env.OPENWA_OPERATOR_SESSION);
try {
  switch (action) {
    case 'ready':
      console.log({ ready: (await gateway.health()).status === 'ok', authenticated: (await gateway.validateCredentials()).valid });
      break;
    case 'list':
      console.table((await gateway.listSessions()).map(({ id, name, status }) => ({ id, name, status })));
      break;
    case 'create': {
      const { id, status } = await gateway.createSession(z.string().trim().regex(/^[a-zA-Z0-9-]{3,50}$/).parse(argument));
      console.log({ id, status });
      break;
    }
    case 'start':
      console.log({ status: (await gateway.startSession(session())).status });
      break;
    case 'status':
      console.log({ status: (await gateway.sessionStatus(session())).status });
      break;
    case 'stop':
      console.log({ status: (await gateway.stopSession(session())).status });
      break;
    case 'reconnect':
      if (argument !== '--confirm') throw new Error('Pass --confirm to restart this gateway session.');
      await gateway.stopSession(session());
      console.log({ status: (await gateway.startSession(session())).status });
      break;
    case 'events': {
      const id = session();
      if (id !== env.OPENWA_WEBHOOK_SESSION) throw new Error('Use the configured webhook session.');
      const pool = openPool();
      try {
        const { rows } = await pool.query(`SELECT provider_message_id,event_type,received_at FROM external_event
          WHERE session_id=$1 ORDER BY received_at DESC LIMIT 30`, [id]);
        console.table(rows);
      } finally {
        await pool.end();
      }
      break;
    }
    case 'unlink':
      if (argument !== '--confirm') throw new Error('Pass --confirm to unlink the authorized session.');
      console.log({ status: (await gateway.unlinkSession(session())).status });
      break;
    case 'qr': {
      if (!argument?.endsWith('.png')) throw new Error('Supply a new private PNG path for the short-lived QR.');
      const qr = await gateway.sessionQr(session());
      const data = /^data:image\/png;base64,([A-Za-z0-9+/=]+)$/.exec(qr.qrCode);
      if (!data) throw new Error('No pairing QR is available for this session.');
      await writeFile(argument, Buffer.from(data[1], 'base64'), { flag: 'wx', mode: 0o600 });
      console.log('Pairing QR saved. Open it only on the authorized operator device.');
      break;
    }
    case 'send-text': {
      const id = session();
      const allowed = env.OPENWA_WEBHOOK_CHATS?.split(',').map((chat) => chat.trim());
      if (id !== env.OPENWA_WEBHOOK_SESSION || !argument || !allowed?.includes(argument)) {
        throw new Error('Use an approved chat in the configured session.');
      }
      const key = z.uuid().parse(operation);
      if (process.stdin.isTTY) throw new Error('Pass the message on standard input.');
      let text = '';
      process.stdin.setEncoding('utf8');
      for await (const chunk of process.stdin) {
        text += chunk;
        if (text.length > 4096) throw new Error('Message too long.');
      }
      await gateway.sendText(id, argument, z.string().trim().min(1).parse(text), key);
      console.log('Gateway accepted the text request.');
      break;
    }
    default:
      throw new Error('Usage: npm run gateway -- ready|list|create NAME|start|status|stop|reconnect --confirm|unlink --confirm|qr PRIVATE.png|events|send-text CHAT_ID UUID');
  }
} catch (error) {
  if (error instanceof Error && error.constructor === Error) {
    console.error(error.message);
  } else {
    console.error('Gateway operation failed.', { name: (error as Error).name, status: (error as { status?: unknown }).status });
  }
  process.exitCode = 1;
}
