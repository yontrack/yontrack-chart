# Security policy

This repository is the Helm chart which deploys Yontrack. Yontrack is self-hosted by the people who use it, so a
vulnerability in the chart, as in the application, is a vulnerability in their infrastructure. Please report it
privately, never in a public issue, discussion or pull request.

## Reporting a vulnerability

Report it privately, either:

- by e-mail to **info@yontrack.com**, or
- by a direct message to the maintainers on the Yontrack Slack -
  never in a public channel.

The report and the conversation that follows stay between you and the maintainers until the fix is
released.

A vulnerability of the application itself (the `yontrack/yontrack` and `yontrack/yontrack-ui` images) is reported
the same way: see the [security policy of Yontrack](https://github.com/yontrack/yontrack/blob/main/SECURITY.md).

## What to include

- **The chart version** (`helm list`), and the Yontrack version it deploys (its `appVersion`, or your own
  `image.tag`).
- **The values** which matter to the issue - with their secrets removed: the identity provider in use (the
  bundled Keycloak, your own OIDC provider, LDAP), the local or external PostgreSQL and RabbitMQ, the ingress,
  the use of External Secrets.
- **A reproduction**: the steps, or the rendered manifests (`helm template`) which show the issue.
- **The impact** as you understand it: what an attacker can read, change or run.

A partial report is still welcome: send what you have rather than holding it back.

## Supported versions

Security fixes are made on the **latest release** of the chart, and ship in the **next release**. The 5.x line
(`v5` branch, published at `oci://registry-1.docker.io/nemerosa/yontrack-chart`) only receives the fixes which
also apply to it. To receive a fix, upgrade to the release that carries it.

| Version                | Security fixes   |
|------------------------|------------------|
| Latest 6.x release     | Yes              |
| Latest 5.x release     | When applicable  |
| Any older release      | No               |

The releases are listed at <https://github.com/yontrack/yontrack-chart/releases>.
