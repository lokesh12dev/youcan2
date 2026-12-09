# YouCan account deletion and retention policy

Status: **software workflow implemented; policy requires owner approval before production use.**

## What a confirmed deletion does

The member confirms with the word `DELETE` in Settings → account. The app calls
`DELETE /v1/me` on the Connect service, removes the Clerk identity when Clerk allows
it, clears the account's secure Connect storage and erases the local fitness records,
then returns to the welcome screen. If the Connect request fails, nothing is removed.

Immediately deleted or anonymized on the server:

| Data | Treatment |
| --- | --- |
| Display name | Replaced with `Deleted account`; the Clerk identifier is retained only as an opaque tombstone so the deleted token cannot recreate access. |
| Profile photo, push devices, pending push deliveries | Deleted. |
| Attachments owned by the account (files and rows) | Deleted. |
| Messages sent by the account | Content erased (`body=''`, `payload='{}'`), marked deleted; sequence and conversation structure kept. |
| Reactions, hidden-message markers, coaching responses, blocks | Deleted. |
| Active coaching relationships | Ended (`ended_at`). |
| Unconsumed coaching invitations created by a trainer | Revoked. |
| Trainer professional profile | Professional text erased and access revoked. |

## What is retained, and why

| Data | Reason | Proposed retention |
| --- | --- | --- |
| The other participant's messages and the conversation structure | A coach or client keeps their own professional records; deleting one side must not erase the other's words. | Until the other participant deletes their account or requests erasure. |
| Appointment and call metadata (times, participants, status) | Scheduling and dispute records; no chat content. | 24 months. |
| `connect_audit` rows with opaque user ids | Security and deletion audit. | 24 months. |
| Opaque `connect_user` tombstone row | Foreign keys from retained records; prevents the deleted session from being reused. | Until retained records are purged. |

No message content, photo, attachment, name or device token is retained.

## Owner approval required

1. Approve or change the 24-month audit/appointment retention.
2. Approve whether coaching records should be retained longer for professional or
   legal reasons in any jurisdiction YouCan operates in.
3. Approve and schedule the retention purge. `npm run purge` is a dry run that reports
   expired audit, push-delivery, external-event, appointment and call rows;
   `YOUCAN_RETENTION_DAYS=730 npm run purge -- --apply` deletes them. Nothing purges
   automatically until this is scheduled with the approved period.
4. Confirm the production Clerk instance allows self-deletion ("Delete self").
5. Test with isolated production-like accounts before enabling in production.

## Verification

- Server integration test: `connect-server/test/account_deletion.test.ts` (runs against PostgreSQL).
- It verifies rejected confirmation, personal-content erasure, attachment file removal,
  relationship termination, preservation of the counterpart's message, and loss of access
  for the deleted token.
- Retention purge test: `connect-server/test/retention.test.ts` verifies dry-run behavior,
  deletion of expired audit rows and preservation of current rows.
- The Clerk identity deletion itself cannot be exercised here without a live Clerk instance.
