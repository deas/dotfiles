# gws with a personal Google account

How to authenticate the [Google Workspace CLI](https://github.com/googleworkspace/cli)
for agentic skills on a headless node, using a free `@gmail.com` account with no
Workspace organisation. The node-side flow was verified 2026-09-06 on `h0`
against `gws 0.22.5`, with claims checked against the CLI's own source rather
than its README — which documents the interactive desktop case and omits the
one thing that breaks an unattended agent.

> **Status (2026-12-10).** The recommended path below — a **Personal mode**
> project — is taken from Google's documentation and has **not yet been run on
> `h0`**. The credential currently on `h0` (project `sl0p-507808`, External /
> `Testing`, logged in 2025-09-25) has died of the 7-day expiry described below:
> `gws auth status` reports `token_valid: false`. Remove this note once a
> Personal-mode login is still making API calls more than 7 days after consent.

## tl;dr

1. **OAuth user credentials are the only option.** Service accounts cannot work.
2. **Create the OAuth client in a *Personal mode* project.** An ordinary
   External app in `Testing` status has its refresh token revoked after
   **7 days**, so the agent dies weekly. Personal mode is exempt from that
   expiry and needs no domain, no publishing and no verification. It is for
   your own use only: only the account that created the project can sign in.
3. **Login needs a browser that can reach this box's loopback** — `gws` has no
   device-code flow, so tunnel the callback port over SSH.
4. **Set `GOOGLE_WORKSPACE_CLI_KEYRING_BACKEND=file`** — a node has no keyring.

The fallback, publishing an External app to `In production`, also stops the
expiry but needs a homepage and privacy policy on a domain. It is kept at the
end of this page: [Fallback: publish an External app](#fallback-publish-an-external-app).

The CLI itself is already provisioned: `npm:@googleworkspace/cli` is declared in
`tag-node/config/mise/conf.d/h0.toml`. That file is Ansible-managed by the s0n
`mise` role — do not edit it to add or pin `gws`.

## The 7-day trap

This is the single most important thing on the page, and the CLI's README never
mentions it. Google's [App Audience
docs](https://support.google.com/cloud/answer/15549945?hl=en) are explicit: for
an **External** app whose publishing status is **Testing**, "authorizations by a
test user will expire seven days from the time of consent" — the refresh token
included. The only carve-out is an app that requests nothing beyond `openid`,
email and profile, which does not reach Drive or Gmail.

So the naive setup works perfectly, then fails the following week with:

```
invalid_grant: Token has been expired or revoked
```

and `gws` exits **2**.

There are three ways out:

| Way out | Cost | Fit here |
| --- | --- | --- |
| **Personal** user type | New project; single account only | **Recommended** |
| External, published `In production` | Homepage + privacy policy on a domain; unverified-app screen | Fallback |
| **Internal** user type | Needs a Workspace organisation | Not possible on `@gmail.com` |

## Why not a service account

The usual answer for non-interactive auth is a service account key. It does not
work here, for two independent reasons:

- **`gws` cannot impersonate.** In `crates/google-workspace-cli/src/auth.rs` the
  service-account branch builds `ServiceAccountAuthenticator::builder(key)` with
  no `.with_subject(...)` anywhere in the file. There is no domain-wide
  delegation support, so the key can only ever act *as itself* — it has no
  mailbox, no calendar, and no Drive of yours.
- **A personal account has no admin console.** Even if `gws` grew impersonation,
  domain-wide delegation is granted in Workspace Admin, which does not exist for
  a `@gmail.com` account.

A service account is still fine for resources it owns itself, but not for
anything reached "as you". Everything below is the OAuth user flow.

## Personal mode

Google's [Auth Platform
docs](https://support.google.com/cloud/answer/15544987?hl=en) describe Personal
mode as an app "solely for your own use". The parts that matter here:

- **Exempt from the 7-day test-token expiry**, the 100-user cap, OAuth app
  verification and the unverified-app screen.
- **No branding, domain, homepage or privacy policy.** Nothing to publish.
- **Desktop app clients are supported**, which is what `gws` needs (see below).
- **Single account.** Authorization from any other Google account fails with
  `client_user_mismatch` — including accounts that are Owner or Editor on the
  same project. Sign in as the account that created the project.
- **One-way choice.** A project's user type is set once. A Personal project can
  never become External or Internal, and an existing External project — such as
  `sl0p-507808` — can never become Personal. Use a new project.

Not stated in the docs, and so to be confirmed by the first real login: that a
consumer `@gmail.com` account is eligible, and that Gmail's restricted scopes
are granted without verification. Google's own Workspace MCP setup guide offers
Personal mode for personal Claude Pro/Max setups, which suggests both, but that
is not the same as saying so.

## One-time setup — browser side

On a machine with a browser, signed in to the Google account the agent will act
as:

1. Open **Personal mode onboarding**:
   `https://console.cloud.google.com/auth/overview/personal`. (Google's
   [Workspace MCP guide](https://developers.google.com/workspace/guides/configure-mcp-servers)
   links it with `?clientType=web` preselected — that is for MCP clients; do
   not use it here.)
2. **Select Project → Create a new project** (default name
   `personal-mode-app`). Do not pick `sl0p-507808`; it is External and cannot
   be converted.
3. **Application type: Desktop app.** This matters: a *Web application* client
   rejects the loopback redirect `gws` uses, and Web clients default to online
   access (no refresh token). Leave the AI-agent checkbox as you like; it does
   not change the client type.
4. Accept the Google API Services User Data Policy → **Continue**.
5. In the **OAuth client created** dialog, **download the client JSON now.**
   The full client secret is shown once and cannot be viewed or downloaded
   again after the dialog closes. Losing it means creating another client.
6. **Enable the APIs you plan to call** — Drive, Gmail, Sheets, Calendar — under
   APIs & Services → Library in the new project. Onboarding may auto-enable
   some, but Google warns this can fail; check each.

Skipping step 6 does not break login. It breaks the first API call, with a 403
whose `reason` is `accessNotConfigured`. `gws` prints the console `enable_url`
to **stderr** along with the JSON error, so the fix is a click and a retry ten
seconds later. Enabling them upfront is simply cheaper than discovering them one
at a time.

Scopes are requested by `gws` at login and do not need to be pre-registered.
If consent ever rejects a scope outright, add it on the **Data Access** page.

## One-time setup — node side

`gws auth login` builds an `InstalledFlowAuthenticator` with
`InstalledFlowReturnMethod::HTTPRedirect` and binds a **random** loopback port.
Its flow delegate only prints the URL and returns an empty string, so there is
no paste-the-code fallback: a browser must reach `127.0.0.1:PORT` *on this
machine*. An SSH local forward is how.

Skip `gws auth setup` — it shells out to `gcloud`, which on `h0` has no
credentialed accounts, so it would only add a second OAuth dance.

```bash
mkdir -p ~/.config/gws && chmod 700 ~/.config/gws
# copy the downloaded client JSON to ~/.config/gws/client_secret.json
chmod 600 ~/.config/gws/client_secret.json

export GOOGLE_WORKSPACE_CLI_KEYRING_BACKEND=file
gws auth login -s drive,gmail,sheets,calendar
```

The command prints a URL containing `redirect_uri=http://127.0.0.1:PORT` and
then blocks. Note that `PORT`, and from the **browser machine**:

```bash
ssh -N -L PORT:127.0.0.1:PORT sl0p@<node>
```

Open the URL there and approve. (A Personal-mode app shows no unverified-app
warning; with the External fallback, click through it.) The
redirect lands on the browser machine's `localhost:PORT`, crosses the tunnel,
and reaches the listener here; `gws auth login` returns and writes
`~/.config/gws/credentials.enc`.

The port is fresh on every run, so the forward has to be opened *after* the URL
appears — there is no hurry, the listener stays up. In an interactive SSH
session you can instead press `Enter` then `~C` and type
`-L PORT:127.0.0.1:PORT` to add the forward without a second terminal.

### Scopes are decided here

Scopes are fixed at login; adding one later means repeating this whole flow.
`-s <services>` filters the picker, and `openid`, `userinfo.email` and
`userinfo.profile` are appended automatically. Keep the set tight — this is a
long-lived credential sitting on a server. `--full` requests 85+ scopes and will
fail consent outright.

## Verify

```bash
gws auth status | jq -e '.auth_method != "none"' >/dev/null \
  && gws drive files list --params '{"pageSize":1}' >/dev/null \
  && echo ok
```

Both halves matter, and this is the right precondition for a skill to gate on.
`gws auth status` reports whether a credential *exists* and always exits 0;
only a real API call proves the refresh token still works — exactly the
distinction a revoked token turns on. API calls exit **2** on auth failure.

## What a personal account cannot do

`gws-admin-reports` needs the Admin SDK, which requires a Workspace
organisation. It will 403 however you authenticate. Expect `gws-chat`,
`gws-keep` and `gws-events` to fail the same way — those APIs are
Workspace-scoped, though that is untested here; smoke-test before building on
them. Drive, Gmail, Calendar, Sheets, Docs, Slides, Tasks and People are all
fine on a personal account.

## Credential resolution

The README's precedence table stops at four entries and omits the ADC fallback.
The real order, from `load_credentials_inner` in `auth.rs`:

| # | Source | Notes |
| --- | --- | --- |
| 1 | `GOOGLE_WORKSPACE_CLI_TOKEN` | Raw access token, bypasses all file loading |
| 2 | `GOOGLE_WORKSPACE_CLI_CREDENTIALS_FILE` | User **or** service account JSON |
| 3 | `~/.config/gws/credentials.enc` | Written by `gws auth login` — what we use |
| 4 | `~/.config/gws/credentials.json` | Plaintext, user only |
| 5 | `GOOGLE_APPLICATION_CREDENTIALS` | Standard ADC path |
| 6 | `~/.config/gcloud/application_default_credentials.json` | `gcloud auth application-default login` |

Both env-var paths **hard-error** if the file is missing rather than falling
through to the next source.

Do not use `GOOGLE_WORKSPACE_CLI_TOKEN` for an agent: it is an access token that
expires in about an hour with no refresh. The README's
`$(gcloud auth print-access-token)` example also mints a cloud-platform token
that lacks Gmail and Drive user scopes.

## Environment

| Variable | Why it matters here |
| --- | --- |
| `GOOGLE_WORKSPACE_CLI_KEYRING_BACKEND=file` | **Required on a node.** No secret-service; key goes to `~/.config/gws/.encryption_key` |
| `GOOGLE_WORKSPACE_CLI_CONFIG_DIR` | Override `~/.config/gws` |
| `GOOGLE_WORKSPACE_CLI_CLIENT_ID` / `_CLIENT_SECRET` | Alternative to saving `client_secret.json` |
| `GOOGLE_WORKSPACE_CLI_LOG=gws=debug` | Auth troubleshooting, stderr |

All of these are also read from a `.env` file via `dotenvy`.

Note what the encryption is worth: `credentials.enc` is AES-256-GCM, but with
`KEYRING_BACKEND=file` the key sits in `.encryption_key` in the *same
directory*. That is obfuscation against a casual `cat`, not protection against
anyone who can read the directory. The real control is filesystem permissions —
`gws` warns on a key file with a loose mode, and creates the directory `0700`.
Anything holding a refresh token is a durable credential to the whole account:
never commit it, and prefer letting `gws auth login` write it here over copying
an exported one around. `fnox` (also provisioned on this node) is an option if
you want the credential materialised only for the duration of a command.

## Exit codes

| Code | Meaning |
| --- | --- |
| 0 | Success |
| 1 | API error |
| 2 | **Auth error** — credentials missing, expired, or revoked |
| 3 | Validation error |
| 4 | Discovery error |
| 5 | Internal error |


## What still revokes a token

Personal mode removes the 7-day expiry. It does not make a refresh token
permanent. Google still revokes it when:

- it goes **unused for 6 months** — not a problem for a daily agent, but it is
  why a rarely-run skill can fail out of nowhere;
- the account's **password is changed** and the token carries Gmail scopes;
- access is **removed by hand** under Google Account → Security → Third-party
  connections;
- the same account collects too many refresh tokens for one client — Google
  caps the number per account per client and silently invalidates the oldest.
  Repeated `gws auth login` runs are fine; just don't log in from many machines
  with one client.

## When it breaks

`invalid_grant` with exit 2 means the refresh token is gone. First check that
`client_id` in `gws auth status` belongs to the **Personal** project — if it is
still the old External one, this is the 7-day expiry and the fix is the browser
setup above, not another login. Otherwise go through the list above, then
re-run the tunnel login; `client_secret.json` survives, so it is only the
`gws auth login` step plus one `ssh -L`.

`gws auth status` prints the config paths and the active keyring backend as
JSON, which is the fastest way to see what the CLI thinks it is using.

## Alternative: log in elsewhere and copy

If the tunnel is impractical, authenticate on the browser machine and move the
credential:

```bash
# browser machine
gws auth export --unmasked > agent-credentials.json
scp agent-credentials.json <node>:~/.config/gws/
# node
chmod 600 ~/.config/gws/agent-credentials.json
export GOOGLE_WORKSPACE_CLI_CREDENTIALS_FILE=~/.config/gws/agent-credentials.json
```

`gws auth export` reads `credentials.enc`, so it only works after a real
`gws auth login` on that machine. `--unmasked` prints `client_id`,
`client_secret` and the refresh token in clear. Prefer the tunnel: it avoids a
long-lived secret crossing machines and sitting in shell history and a laptop's
filesystem.

## Fallback: publish an External app

Use this only if Personal mode turns out not to work for the account — for
example if it refuses Gmail's restricted scopes. It is how this page solved the
problem before Personal mode existed.

An External app published to `In production` is not subject to the 7-day
expiry. It needs no verification *review*, but it stays unverified, which costs:

| Consequence | Impact here |
| --- | --- |
| "Google hasn't verified this app" screen | Once, at login. Click **Advanced → Go to \<app\> (unsafe)** |
| Hard cap of 100 users total | You are one user |
| App name/logo not shown on consent | Cosmetic |
| Verification review | Not required to publish |

The browser steps differ from Personal mode:

1. Create or pick a project.
2. **Branding** — complete it first. Until it validates, the *Audience* and
   *Clients* pages stay blocked with "your app's OAuth configuration is
   incomplete". **App name**, **User support email** and **Developer contact
   information → Email addresses** are enough to save. Skip the logo —
   uploading one invites brand-verification review. The **App domain** links
   and **Authorized domains** are optional to save but mandatory to *publish*;
   see [Publishing requires a domain](#publishing-requires-a-domain).
3. **Audience**: user type **External**.
4. **Publish app** → status must read `In production`, not `Testing`. Once
   published you can ignore the *Test users* list.
5. **Clients → Create client → Desktop app**, download the JSON, and enable the
   APIs — as in steps 3–6 of the Personal-mode setup.

The node-side flow is identical.

### Publishing requires a domain

To publish you need a homepage URL and a privacy policy URL, both under a domain
listed in **Authorized domains**. The analysis below concludes that domain must
be one you own and have DNS-verified. Note that [rclone's
docs](https://rclone.org/drive/) say a free GitHub Pages site is accepted for
these URLs, which contradicts the `github.io` section below. That conflict was
not tested here — one more reason to prefer Personal mode.


#### What the domain is actually used for

Almost nothing. It plays **no part in the OAuth flow**: the client is a Desktop
app, `gws` builds its `ApplicationSecret` with `redirect_uris: vec!["http://localhost"]`
and binds a random loopback port, so no redirect URI, JavaScript origin or
callback ever touches the domain. Nothing fetches those URLs at runtime.

The domain exists to satisfy the consent-screen configuration — an identity
claim that whoever requests this data is reachable somewhere they demonstrably
control. Once verified, it is inert: it renders two hyperlinks on a consent
screen only you will ever see, and click past. Keep the pages live and let the
privacy policy honestly describe what the agent does with the data, because a
published app can be reviewed retroactively.

#### Verification must be DNS-level

This is the constraint that eliminates the free options.
[Domain Verification](https://support.google.com/cloud/answer/13804266?hl=en):

> You must verify the **Domain Property (DNS-level)**, rather than a "URL
> prefix" or "Site," property.

You add a `google-site-verification` TXT record at your registrar. A URL-prefix
property verified by HTML file or meta tag — the easy method — is not accepted.

#### Why `github.io` does not work

Tempting, since GitHub Pages is free and `github.io` is a public suffix (it sits
in the Public Suffix List's `===BEGIN PRIVATE DOMAINS===` section), which makes
`<user>.github.io` a *top private domain* by the Guava definition Google's docs
link to. The console may well accept the string.

It still fails, on the DNS requirement: GitHub controls DNS for `github.io`, so
there is no registrar panel in which to add a TXT record for your subdomain.
Pages lets you attach a custom domain you already own; it never grants you DNS
authority over the `github.io` name. Verification is not difficult here, it is
impossible. The same reasoning rules out every shared host you do not control
the DNS for.

So the domain is a real purchase, roughly €5–15/year. Hosting is not: point the
domain at GitHub Pages with CNAME/A records and serve the two static pages from
there. The verification TXT record and the Pages records coexist fine.

#### Subdomains

A subdomain is fine, and costs nothing extra on either layer:

- **Verification** — a Search Console Domain property is "a domain-level
  property that includes all subdomains (m, www, and so on) and multiple
  protocols", so the one TXT record on the apex already covers
  `gws.example.com`. No second record. This is the one way the mandated
  DNS method is *easier* than the URL-prefix method it replaced, which needed a
  separate property per subdomain and per protocol.
- **Authorized domains** — list the top private domain (`example.com`), not the
  subdomain: *"after you add an Authorized Domain, you can use any of its
  subdomains or pages"*. The App domain fields then accept
  `https://gws.example.com/`. Entering the subdomain here is rejected with
  *"Invalid domain: must be a top private domain"* — by design, and the same
  top-private-domain validation that made `github.io` look viable above. One
  apex entry authorizes every subdomain under it, forever; there is nothing to
  add when you later add a host.

Keep the homepage and the privacy policy on the **same host** — Google's policy
wants the policy hosted within the same domain as the homepage, and sibling
subdomains are an untested edge with no upside.

This is also how to get the free hosting back: CNAME `gws.example.com` to
`<user>.github.io`, add the repo's `CNAME` file, and Pages serves both pages for
nothing. The apex keeps the verification TXT, where it does not collide with the
Pages records.

#### When the domain is verified by another account

The requirement is about *permissions*, not about who holds the token: the
account that is Owner or Editor on the **GCP project** must be an **owner** of
the domain property in **Search Console**. A delegated owner satisfies it — the
token holder and the publishing account need not be the same.

From the verifying account: Search Console → **Settings → Users and permissions
→ Add user** → the publishing account → permission **Owner**. Immediate, no DNS
wait.

It must be `Owner`. Search Console's three levels are Owner, Full and
Restricted, and only Owner confers ownership — `Full` sees all the data but
cannot manage users and is not an owner, `Restricted` is close to view-only.
Neither satisfies the check, and neither fails loudly. The "Owner or **Editor**"
wording in Google's OAuth docs is about GCP project IAM roles, not this page;
Search Console has no Editor level.

Prefer to follow that with **independent verification**, because delegated
ownership is derivative — *"if all verified owners are removed, then all
remaining users and delegated owners will lose access to the property after a
grace period."* The publishing account's ownership then hangs off the other
account's continued verification, and Google re-checks periodically, so a
removed record or a closed account resurfaces much later as an app that has
quietly reverted to unverified.

Add the publishing account as its own Domain property and put its
`google-site-verification` TXT record alongside the first. Multiple TXT records
coexist on the same name; each account gets its own token. Neither account then
depends on the other. Delegate to unblock, verify independently to stay
unblocked.

Two things that are easy to miss:

- **Never remove the TXT records after it verifies.** Verification is re-checked,
  not one-and-done. A later DNS tidy-up silently breaks the app.
- **Check the Cloud side too.** Search Console ownership alone is not enough —
  the same account needs Owner or Editor on the GCP project under IAM.

Note also that Search Console has no read-only owner: verified and delegated
owners are identical in power, and both can read all search data, add and remove
users, submit URL removals, and delete the property. Immaterial when both
accounts are yours; a genuine consideration when one is not.

