# Users and MFA

How people get access to Graph-RAG and how multi-factor authentication (MFA) is handled with
each sign-in mode (`AUTH_MODE` in `.env`). Setting the modes up: README, *Signing in with your
organisation*.

## Two places, two jobs

| | Identity provider (Keycloak, Microsoft, Google) | Graph-RAG, *Administration ▸ Accounts* |
|---|---|---|
| Answers | *Who is this person?* Password, MFA, locking | *What may they do?* Role (admin, contributor, analyst), active or not |
| Matched by | E-mail address | The same e-mail address |

Someone needs both: an account at the provider and an active account in *Administration ▸
Accounts* with the same e-mail. Someone the provider lets in without a Graph-RAG account sees
"account not provisioned". On an empty account store, the first person to sign in becomes
administrator.

In `standalone` mode (no provider) Graph-RAG does both: *Administration ▸ Accounts* creates the
account and its password, *Administration ▸ MFA* makes MFA mandatory, and each person sets it up
in *My security* (click your name).

## Adding and removing people

| | Keycloak | Microsoft (`office365`, `azure`) | Google (`google`) |
|---|---|---|---|
| Add | Keycloak console ▸ realm *graphrag* ▸ *Users* ▸ *Add user* (e-mail, *Email verified*), then *Credentials ▸ Set password* (temporary), **and** *Administration ▸ Accounts* | The person already exists in your Entra ID tenant: add them in *Administration ▸ Accounts* | The person already exists in Google Workspace: add them in *Administration ▸ Accounts* |
| Remove | Keycloak ▸ *Users* ▸ disable or delete, and deactivate in *Administration ▸ Accounts* | Deactivate in *Administration ▸ Accounts* (or block in Entra ID) | Deactivate in *Administration ▸ Accounts* (or suspend in Google) |
| Forgotten password | Keycloak ▸ *Users* ▸ *Credentials* ▸ *Reset password* | Your Microsoft 365 administrator | Your Google Workspace administrator |

**The Keycloak console** is only served on the server itself:
`http://127.0.0.1:8180/auth/admin` (from a workstation: `ssh -L 8180:127.0.0.1:8180 <server>`).
Sign in with the Keycloak administrator account (`KEYCLOAK_ADMIN`), not your own
account. *Administration ▸ Users ▸ Open Keycloak* opens it on the realm's users.

## MFA

Graph-RAG never asks for the code itself when a provider signs people in: the provider does.

| | Keycloak | Microsoft Entra ID | Google Workspace |
|---|---|---|---|
| Default | **Optional**: each person turns it on for themselves (row below); Keycloak's *browser* flow then asks them for their code (`KEYCLOAK_MFA=required` makes it mandatory for everyone) | Your tenant's rules | Your domain's rules |
| Make it mandatory for everyone | `KEYCLOAK_MFA=required` and `KEYCLOAK_ADMIN_PASSWORD` in `.env`, restart Keycloak: the start-up script installs and binds *browser-mfa* (once). Already installed: *Authentication ▸ Flows ▸ browser-mfa* ▸ *Action ▸ Bind flow ▸ Browser flow* | entra.microsoft.com ▸ *Protection ▸ Conditional Access*: a policy *Require multifactor authentication* for all users (Entra ID P1), or *Security defaults* (free, all or nothing) | admin.google.com ▸ *Security ▸ 2-Step Verification* ▸ *Enforcement: On* |
| Make it optional | Bind the *browser* flow: people who set up an authenticator are still asked for their code | Exclude users or groups in the policy, or turn it off | *Enforcement: Off* (people may still turn it on) |
| Turn it off for everyone | Bound flow (*browser* or *browser-mfa*): *OTP Form* = *Disabled* | Disable the policy, or turn *Security defaults* off | *Enforcement: Off*, and *Allow users to turn on 2-Step Verification* unticked |
| Exempt one person | Optional (default): they simply don't turn it on. Not with *browser-mfa* | Conditional Access ▸ *Exclude* | Put them in an organisational unit or group where it is not enforced |
| A person sets up or replaces their authenticator | *My security ▸ Manage my authenticator* (Keycloak account page, no new sign-in within `KEYCLOAK_AIA_MAX_AGE`, 12 h by default) | *My security ▸ Manage my authenticator* (opens mysignins.microsoft.com/security-info) | *My security ▸ Manage my authenticator* (opens myaccount.google.com, *2-Step Verification*) |
| Lost phone (administrator) | Keycloak ▸ *Users* ▸ (person) ▸ *Credentials* ▸ delete the OTP entry: they sign in with their password, then set up a new one (at the next sign-in when MFA is mandatory) | Entra admin center ▸ *Users* ▸ (person) ▸ *Authentication methods* ▸ *Require re-register multifactor authentication* | Admin console ▸ *Users* ▸ (person) ▸ *Security* ▸ *Get backup verification codes* |

Changes apply at the next sign-in: people already signed in keep their session (12 h at most).
With `KEYCLOAK_MFA=required` the Keycloak start-up script installs *browser-mfa* only once, so what an administrator changes
later in *Authentication ▸ Flows* survives restarts.

## Good to know

- **Authenticator apps**: Microsoft Authenticator, Google Authenticator, FreeOTP or any TOTP app
  work with Keycloak and with Graph-RAG's own MFA (`standalone`).
- **MCP clients** (Claude, VS Code…) that connect with OAuth sign in through the same provider,
  so the same MFA rules apply. **API keys** never go through a sign-in page: keep them for
  machines and revoke unused ones in *Administration ▸ API keys*.
- **Keycloak in front of Microsoft or Google** (Keycloak *Identity providers*) is possible, to
  mix company accounts with local ones. MFA then comes from Microsoft or Google, Keycloak, or
  both (asked twice): unless you need local accounts, use `office365` or `google` directly.
