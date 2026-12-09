import { verifyToken } from '@clerk/backend';
import type { Pool } from 'pg';
import { RequestError } from './contracts.ts';

export interface Identity {
  subject: string;
  expires: number;
}

export type Authenticate = (token: string, origin?: string) => Promise<Identity>;

export function clerkAuthentication(
  issuer: string, keys: { secretKey?: string; jwtKey?: string }, authorizedParties: string[],
): Authenticate {
  const url = new URL(issuer);
  if (url.protocol !== 'https:' || url.origin !== issuer) throw new Error('CLERK_ISSUER must be an HTTPS origin');
  const parties = new Set(authorizedParties);
  return async (token, origin) => {
    const claims = await verifyToken(token, {
      ...keys,
      jwksCacheTtlInMs: 300_000,
    });
    // Native SDK bearer tokens omit azp. Browser requests must carry an allowlisted party.
    if (claims.azp ? !parties.has(claims.azp) : origin !== undefined) throw new Error('Invalid token origin');
    if (claims.iss !== issuer || !claims.sub?.startsWith('user_') || !claims.sid?.startsWith('sess_')
        || (claims.sts && claims.sts !== 'active')) throw new Error('Invalid session');
    return { subject: claims.sub, expires: claims.exp * 1000 };
  };
}

export async function userFor(pool: Pool, identity: Identity) {
  const { rows: [known] } = await pool.query('SELECT id, deleted_at FROM connect_user WHERE clerk_id=$1', [identity.subject]);
  if (known) {
    if (known.deleted_at) throw new RequestError(401, 'This account was deleted. Sign in with another account.');
    return known.id as string;
  }
  const { rows: [created] } = await pool.query(`INSERT INTO connect_user (clerk_id) VALUES ($1)
    ON CONFLICT (clerk_id) DO UPDATE SET clerk_id=EXCLUDED.clerk_id RETURNING id`, [identity.subject]);
  return created.id as string;
}
