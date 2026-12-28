# Dhiya Ledger

Customer accounts, payments and reminders, on the web and on Android/iOS. Both apps use one Supabase database.

```
apps/web          Next.js web app and the PDF statement API (Vercel)
apps/mobile       Flutter app
packages/core     Shared TypeScript: types, validation, formatting, API layer
supabase          Schema, security rules, ledger logic and database tests
```

## How it fits together

- **The database owns the rules.** Balances, statements, customer IDs, duplicate checks, the audit trail and access
  control are in `supabase/migrations`. Neither app calculates a balance itself.
- **Debit** is "you gave", **credit** is "you got". Balance = debit - credit, so a positive balance is owed to you.
- **A payment is a credit entry** marked as a payment. It appears in the ledger, transactions and payments at once.
- **Deletes are soft.** Rows leave every screen and total, and stay in the audit history.
- **Photos and PDFs** added to a customer in the mobile app are in a private Supabase Storage bucket. The web app does
  not show them.
- **Dates use Indian time** (Asia/Kolkata) on every device.
- **PDFs come from one place**, `GET /api/customers/:id/statement`. The browser sends its cookie and the mobile app
  sends its access token.

## Run it locally

Needs Node 22+, Docker, the Supabase CLI and Flutter.

```bash
npm install
npm run db:start      # local database, applies the migrations
npm run dev:local     # http://localhost:3000, using the local database
```

Local sign-up emails arrive at http://127.0.0.1:54324.

### On a real phone (sslip.io)

```bash
npm run dev:lan
```

This serves the app at a name like `http://192-168-1-5.sslip.io:3000`, which resolves to this computer, and prints the
matching `flutter run` command. The phone must be on the same network. Addresses are plain http, so use debug builds.

## Tests

```bash
npm run typecheck     # TypeScript and flutter analyze
npm test              # unit tests for core, web and mobile
npm run db:test       # ledger rules, access control and audit trail
npm run test:e2e      # full browser flows, local database only
```

## Go live

1. **Database.** Sign the CLI in to the account that owns the project, then:
   ```bash
   supabase login
   supabase link --project-ref YOUR_PROJECT_REF
   supabase db push
   ```
2. **Vercel.** Import the repository and set **Root Directory** to `apps/web`. Add the variables listed in
   `apps/web/.env.example`. `SUPABASE_SECRET_KEY` is not used by this app, so leave it out.
3. **Supabase Auth > URL Configuration.** Set the Site URL to your Vercel address and add
   `https://YOUR-APP.vercel.app/**` to the redirect URLs. Set up custom SMTP before real users sign up, because the
   built-in email sender is heavily rate limited.
4. **Mobile.** Copy `apps/mobile/env.example.json` to `env.json`, fill it in, then:
   ```bash
   cd apps/mobile
   flutter build appbundle --release --dart-define-from-file=env.json
   ```
   Release builds currently use the debug signing key. Add your own before publishing to the Play Store.

### Cloudflare R2 (optional)

R2 is used only for WhatsApp links to statement PDFs. Create a **private** bucket and an API token limited to it, then
set the four `R2_` variables. Links expire after 7 days. Add a bucket lifecycle rule that deletes objects after 7 days
to stay inside the free tier. Without R2, Share uses the device's share sheet or downloads the file.

sslip.io cannot be used as a Vercel domain, because it only points to IP addresses. Use the free `vercel.app` address or
your own domain.
