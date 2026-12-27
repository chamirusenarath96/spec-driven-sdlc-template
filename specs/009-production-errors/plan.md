# Implementation Plan: Production errors become issues

**Issue**: #26 | **Date**: 2026-12-27 | **Spec**: [spec.md](spec.md)

## Summary

The starter reports errors to Sentry when an address is set. A scheduled workflow
reads new and changed errors from Sentry with a read-only key and keeps one issue per
error.

## Technical Context

- **App**: `@sentry/nextjs` in `starters/nextjs`, switched on by `NEXT_PUBLIC_SENTRY_DSN`
- **Script**: bash, jq and `curl`, in the style of `costs.sh`
- **Settings**: secret `SENTRY_AUTH_TOKEN`, variables `SENTRY_ORG`, `SENTRY_PROJECT` and `SENTRY_URL` (for a region or an own server)

## Research

- Next.js reports server errors through [`onRequestError`](https://nextjs.org/docs/app/api-reference/file-conventions/instrumentation) and has a [file for browser errors](https://nextjs.org/docs/app/api-reference/file-conventions/instrumentation-client).
- Vercel's own [runtime logs](https://vercel.com/docs/rest-api/logs/get-logs-for-a-deployment) hold what the server wrote, not what broke in a visitor's browser, and don't group errors.
- Sentry lists the errors of an [organization](https://docs.sentry.io/api/events/list-an-organizations-issues/), filtered by project and environment. The key needs `event:read`. The older list per project is marked as outdated.
- What the SDK sends is set with [`dataCollection`](https://docs.sentry.io/platforms/javascript/guides/nextjs/data-management/data-collected__v10.x). Search results differ on whether the IP address is off by default, so it is turned off explicitly and checked.

**Confirmed on Sentry's own pages before building (T001, 2026-12-27):**

- The free plan has one user and 5,000 errors a month, and [keeps errors for 30 days](https://docs.sentry.io/security-legal-pii/security/data-retention-periods/). Whether it includes the API is not clear: see the spec's costs.
- Data can be [kept in the EU](https://docs.sentry.io/organization/data-storage-location/). That is chosen when the organization is created and can't be changed.
- [Issues opened by Sentry itself](https://docs.sentry.io/integrations/source-code-mgmt/github/) need the Business plan, so its GitHub connection is no replacement.
- Since version 11, the SDK [collects IP address, cookies and form content](https://docs.sentry.io/platforms/javascript/guides/nextjs/data-management/data-collected/) unless told not to. So all of it is turned off, and each event is written anew with only the named facts.

## Decisions

| Decision | Why | Not chosen |
|---|---|---|
| Sentry | Groups repeats, sees browser and server, and has a free plan | Vercel logs: see above. An own collector: more code, a database, and a public address that can be flooded |
| The workflow asks Sentry | No address open to the internet, and all rules on privacy are in one tested script | Sentry writes issues itself: we don't control the text, so messages could end up in a public issue |
| Every 6 hours | Enough for a roadmap; email covers urgent cases | Every hour: about 720 minutes a month in a private repo |
| No message in the issue | Messages often quote what a user typed | Cleaning the message: one missed pattern is a leak |
| Numbers change in the text, not in comments | Comments notify everybody each time | A comment per run |

## Constitution Check

| Principle | Result |
|---|---|
| I. Spec before code | Pass |
| II. People decide | Pass: merging accepts the new service; every issue starts as an `idea` |
| III. Tests prove it | Pass: the script with saved answers and fakes; the starter with a fake receiver that shows what would be sent. A real error from a live site needs an account. Manual check in the demo project: cause one error twice and compare the issue |
| IV. Safe and private | Pass: stored are the kind of error, its message, stack trace, route and time, because they are needed to fix it. No personal data on purpose. A message can still contain some by accident; it stays in Sentry, where it can be deleted, and is removed after the plan's time limit |
| V. Simple and in scope | Pass. New dependency `@sentry/nextjs`, only in the optional starter, and one optional service. Cost: $0 a month on the free plan |

## Files

```text
starters/nextjs: instrumentation.ts, instrumentation-client.ts, the shared settings, next.config.ts, error.tsx, tests
.env.example
.github/scripts/production-errors.sh       read, decide, write
.github/scripts/test-production-errors.sh  the tests
.github/workflows/production-errors.yml    every 6 hours and by hand, with a `P2` failure issue
.github/workflows/setup-labels.yml, scripts-test.yml
README.md, CLAUDE.md, docs/SETUP.md, docs/WORKFLOWS.md, docs/LABELS.md, docs/ROADMAP.md
```

## Undo

Remove `NEXT_PUBLIC_SENTRY_DSN` and the secret: the app sends nothing and the workflow
does nothing. Then delete the project in Sentry, which deletes its data.
