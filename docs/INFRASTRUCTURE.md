# CaLLP Infrastructure

This document describes the infrastructure used to deploy and operate the
Career and Lifelong Learning Pathway (CaLLP) application.

It documents the relationship between the application's AWS resources,
networking, domain, HTTPS configuration, database, credentials, and deployment
environment.

Procedural instructions for developers should be maintained separately in the
appropriate access or setup guide.

---

## 1. Infrastructure Overview

The CaLLP development application is hosted in AWS using Elastic Beanstalk and
Amazon RDS.

The public development domain is registered and managed through Porkbun.

```text
                         Internet
                            │
                            │ HTTPS
                            ▼
                        callp.dev
                            │
                            ▼
                       Porkbun DNS
                            │
                            ▼
                 Elastic Beanstalk
                   CaLLP-Dev-Recovery-env
                            │
                            ▼
                      EC2 Instance
                            │
                     nginx / HTTPS
                            │
                     Django / WSGI
                            │
                            │ MySQL TCP 3306
                            ▼
                       Amazon RDS
                      callp-dev-db
                            │
                            ▼
                      callp_dev_db
```

The RDS database is provisioned independently from Elastic Beanstalk.

This separation is intentional. Replacing or terminating the Elastic Beanstalk
environment must not terminate the RDS database or its stored application data.

---

## 2. Development Environment

The following is the documented AWS deployment baseline (see the AWS Deployment
Guide). Live resource names, platform versions, DNS and grants must be verified
before infrastructure changes.

```text
Environment
├── Elastic Beanstalk: CaLLP-Dev-Recovery-env
├── Environment type: Single instance
├── AWS Region: us-west-2
├── Platform: Python 3.14 / Amazon Linux 2023
├── Architecture: x86_64
├── EC2 instance class: t3.micro
└── Database: callp-dev-db
```

The environment currently uses a single-instance Elastic Beanstalk
configuration rather than a load-balanced environment.

This keeps the development infrastructure relatively simple and avoids the
additional recurring cost of an Application Load Balancer.

A future production environment may use a different architecture.

---

## 3. Domain and DNS

The public development domain is:

```text
callp.dev
```

The domain is registered through Porkbun, which also provides authoritative DNS
for the domain.

The public domain resolves to the Elastic Beanstalk environment through Porkbun
DNS. The deployment guide documents the recovery environment and DNS validation.
Use the current environment CNAME as the DNS destination; do not point the domain
permanently at an individual EC2 instance IP address.

The current repository HTTPS automation targets `callp.dev` only. Historical
`www.callp.dev` DNS and certificate coverage are not established by the current
configuration.

### `.dev` HTTPS Requirement

The `.dev` top-level domain is HSTS-preloaded by modern browsers.

As a result, the CaLLP development site must provide valid HTTPS. Plain HTTP
cannot be relied upon for browser access to the domain.

---

## 4. Elastic Beanstalk

Elastic Beanstalk manages the application hosting environment.

```text
Elastic Beanstalk
└── CaLLP-Dev-Recovery-env
    ├── Python platform
    ├── Amazon Linux 2023
    ├── EC2 instance
    ├── nginx reverse proxy
    ├── application environment variables
    └── application deployment lifecycle
```

Elastic Beanstalk may replace its underlying EC2 instance during environment
rebuilds, platform updates, configuration changes, or other lifecycle events.

The application must therefore treat EC2 instances as replaceable
infrastructure.

Configuration performed manually on an EC2 instance must not be considered
permanent infrastructure.

---

## 5. HTTPS and nginx

HTTPS terminates directly on the single Elastic Beanstalk EC2 instance.

```text
Internet
   ├── HTTP :80 → nginx / ACME HTTP-01 challenge
   └── HTTPS :443 → nginx → Gunicorn :8000 → Django
                         └── /static/ → collected static files
```

### Certificate

Let's Encrypt certificates are obtained using Certbot with the HTTP-01 webroot
challenge. The current bootstrap targets `callp.dev` and uses:

```text
/etc/letsencrypt/live/callp.dev/fullchain.pem
/etc/letsencrypt/live/callp.dev/privkey.pem
/var/www/callp-acme
```

Certificate files and private keys must never be committed to the repository.

### nginx HTTPS Configuration

`.platform/templates/20_callp_https.conf` defines the HTTPS listener, TLS 1.2/1.3,
proxy headers and static-file alias. It proxies to Gunicorn on `127.0.0.1:8000`.
The repository configures a 90-second Gunicorn timeout and 100-second nginx
proxy read/send timeouts in the Beanstalk nginx configuration for discovery.
The HTTPS template does not itself specify these timeout directives.

### HTTP Redirect

The current repository does not establish a universal HTTP-to-HTTPS redirect.
HTTP must remain available for ACME challenges; `.dev` browsers require HTTPS.
Do not assume the historical redirect or `www` behavior without live validation.

### Current Persistence Status

```text
.platform/
├── hooks/prebuild/10_install_certbot.sh
├── hooks/postdeploy/20_install_https_services.sh
├── confighooks/postdeploy/20_restore_https.sh
├── scripts/bootstrap_https.sh
├── templates/20_callp_https.conf
├── nginx/conf.d/elasticbeanstalk/10_acme_challenge.conf
└── systemd/
    ├── callp-https-bootstrap.service
    ├── callp-https-bootstrap.timer
    ├── callp-certbot-renew.service
    └── callp-certbot-renew.timer
```

Deployment installs Certbot and the bootstrap/renewal services. Bootstrap checks
DNS and challenge reachability before requesting a certificate, reuses valid
certificates, validates nginx and verifies the served certificate before enabling
renewal. The bootstrap timer retries failed setup; renewal checks run twice daily.
Configuration deployments invoke the bootstrap service again.

Complete environment recreation was verified with the sample application on
October 15, 2026. The deployment guide records successful Django deployment on
November 28, 2026, but not complete recreation with the current Django bundle.

---

## 6. VPC and Networking

Elastic Beanstalk and RDS reside in the same AWS VPC.

```text
VPC
vpc-0af02992f0d51bd7a
│
├── Elastic Beanstalk
│   └── EC2 / Django
│
└── Amazon RDS
    └── callp-dev-db
```

The development environment and database use the same VPC so application
traffic can reach RDS through AWS networking without exposing the database
publicly.

The RDS instance is configured as:

```text
Publicly accessible: No
MySQL port:          3306
```

---

## 7. Security Groups

Network access between application components is controlled using AWS security
groups.

### Persistent Application and Elastic Beanstalk Security Groups

```text
Persistent application security group (saved baseline):
callp-dev-app-sg
sg-09bd8bca31993f340
```

Public application traffic currently includes:

```text
HTTP     TCP 80
HTTPS    TCP 443
```

The saved baseline attaches a persistent application security group.
`.ebextensions/10_web_security.config` adds HTTPS and restricted EC2 Instance
Connect ingress to the EB-managed security group (SSH CIDR 18.237.140.160/29).
Verify actual security group rules and RDS ingress before changing them.

### RDS Security Group

```text
Security Group:
callp-dev-rds-sg
sg-003de1d1c5fab41e8
```

The intended RDS ingress permits MySQL traffic on TCP port 3306 from the
persistent application security group attached to the Elastic Beanstalk EC2
instance. Confirm the live ingress source before environment recreation.

Conceptually:

```text
Elastic Beanstalk EC2
Persistent application security group
sg-09bd8bca31993f340
        │
        │ TCP 3306
        ▼
RDS Security Group
sg-003de1d1c5fab41e8
        │
        ▼
callp-dev-db
```

MySQL port 3306 must not be opened to `0.0.0.0/0`.

---

## 8. Amazon RDS

CaLLP uses Amazon RDS for MySQL database hosting.

```text
RDS Instance
└── callp-dev-db
    └── Database
        └── callp_dev_db
```

The database is maintained independently of the Elastic Beanstalk environment.

### Database Lifecycle

The intended resource lifecycle is:

```text
Elastic Beanstalk
    │
    ├── may be rebuilt
    ├── may replace EC2
    └── may be terminated

RDS
    │
    └── remains intact independently
```

Application deployments and Beanstalk environment replacement must not destroy
the database.

---

## 9. Database Accounts

Database accounts are separated by responsibility. Application code should not
use an administrative or developer database account.

```text
callp_admin
    └── RDS master/admin account

Developer accounts
    ├── BlueSkyes643
    ├── Cxdary
    ├── theRivetedRose-admin
    └── YellowjayFlies

callp_web_app
    └── Django application account
```

### RDS Master Account

```text
callp_admin
```

`callp_admin` is the RDS master administrative account.

It is used for database-level administrative operations that require elevated
privileges, such as creating MySQL users and managing their grants.

The master account must not be used by the Django application for routine
database access.

### Developer Accounts

Each developer requiring direct database access uses an individual account
rather than sharing the RDS master account.

Verified developer accounts are:

```text
BlueSkyes643
Cxdary
theRivetedRose-admin
YellowjayFlies
```

Individual developer accounts provide separation between developer activity,
application access, and RDS master administration.

Developer privileges should be limited to those required for development and
database maintenance. Operations requiring RDS master privileges should use
`callp_admin` only when necessary.

### Django Application Account

Django connects to MySQL using:

```text
callp_web_app
```

The account has privileges on:

```text
callp_dev_db.*
```

It does not receive server-wide administrative privileges.

The verified MySQL grants are:

```text
GRANT USAGE ON *.* TO `callp_web_app`@`%`
GRANT ALL PRIVILEGES ON `callp_dev_db`.* TO `callp_web_app`@`%`
```

The `%` host wildcard applies at the MySQL account layer. Network access remains
restricted by the AWS VPC and security groups.

The application account has been independently verified to authenticate to
`callp_dev_db` and read the populated database.

### Account Responsibility Summary

```text
RDS administration
└── callp_admin

Developer database access
├── BlueSkyes643
├── Cxdary
├── theRivetedRose-admin
└── YellowjayFlies

Django application
└── callp_web_app
```

Database passwords and other authentication credentials for these accounts
must never be committed to the repository or included in project
documentation.

---

## 10. Database Connection Configuration

Django reads database configuration from environment variables in `config/settings.py`.
The deployed application uses the RDS account; local development uses the same
variable names with Docker MySQL credentials.

```text
RDS_DB_NAME  → callp_dev_db (AWS) / callp_local_db (local)
RDS_HOSTNAME → RDS endpoint (AWS) / 127.0.0.1 (local)
RDS_PORT     → 3306
RDS_USERNAME → callp_web_app (AWS) / callp_dev (local)
RDS_PASSWORD → environment-provided password
```

---

## 11. Parameter Store and Secrets

The repository copy of `callp-dev-ssm-baseline_v1` references the following SSM
parameters through Elastic Beanstalk environment secrets:

```text
DJANGO_SECRET_KEY    /callp/dev/django/secret_key
RDS_DB_NAME          /callp/dev/rds/db_name
RDS_HOSTNAME         /callp/dev/rds/host
RDS_PORT             /callp/dev/rds/port
RDS_USERNAME         /callp/dev/rds/username
RDS_PASSWORD         /callp/dev/rds/password
BRAVE_SEARCH_API_KEY /callp/dev/brave/api-key
```

The database password is documented as a SecureString. The saved configuration
references parameters but does not create them. Verify the live saved configuration
and permissions, especially the Brave key, before recreation. Django reads the
resolved environment values; DEBUG defaults to false and must remain disabled
in the deployed environment.

---

## 12. IAM

The saved baseline specifies the EC2 instance profile
`aws-elasticbeanstalk-ec2-role`. It requires permission to retrieve the referenced
SSM parameters and decrypt encrypted values where applicable. The original
`CallpDevRdsPasswordAccess` policy covered the database password; current effective
permissions must be checked against all seven references. Do not grant broad
access to unrelated parameters.

---

## 13. Django Deployment Architecture

The repository root is the deployment root. See [Architecture](ARCHITECTURE.md)
for the complete application tree.

```text
Procfile
└── web: gunicorn --bind 127.0.0.1:8000 --timeout 90 config.wsgi:application
```

Elastic Beanstalk installs `requirements.txt`; `.ebextensions/collectstatic.config`
runs `python manage.py collectstatic --noinput`, and static files are served by
nginx. Django uses PyMySQL and the existing MySQL schema. Django-owned tables
require migrations; unmanaged CaLLP tables are maintained through SQL scripts.

Web discovery additionally makes outbound HTTPS requests to Brave Search and
candidate publisher pages. The application uses `BRAVE_SEARCH_API_KEY` from its
environment.

---

## 14. Infrastructure Lifecycle

The infrastructure is intentionally divided into resources with different
lifecycles.

```text
Persistent
├── RDS database
├── database data
├── persistent application security group
├── Parameter Store secrets
├── Porkbun domain
└── DNS configuration

Replaceable
├── Elastic Beanstalk environment
├── EC2 instance
├── application deployment
└── generated nginx runtime configuration
```

Infrastructure configuration required by a replacement EC2 instance should be
represented in the repository or another persistent infrastructure service.

Manual changes made only to a running EC2 instance are not considered durable
configuration.

---

## 15. Repository Infrastructure Configuration

```text
callp-app/
├── Procfile
├── .platform/
├── .ebextensions/
├── infrastructure/elasticbeanstalk/
│   └── callp-dev-ssm-baseline_v1.cfg.yml
├── .env.example
├── compose.yaml
└── docker/mysql/
```

The saved configuration preserves environment settings, not external AWS
resources. Local Docker MySQL uses a persistent `mysql_data` volume and binds
port 3306 to loopback. The initialization script loads schema, triggers,
reserved accounts, population and views on first initialization.

Never commit `.env`, credentials, TLS private keys, certificate files, or database
dumps containing application data.

---

## 16. Related Documentation

- [Architecture](ARCHITECTURE.md)
- [AWS Deployment Guide](guides/CaLLP%20AWS%20Deployment%20Guide.pdf)
- [AWS Application Version Quick Update Guide](guides/CaLLP%20AWS%20Application%20Version%20Quick%20Update%20Guide.pdf)
- [Development Database Access](guides/CaLLP%20Development%20Database%20Access.pdf)
- [Database SQL File Management](guides/CaLLP%20Database%20SQL%20File%20Management.pdf)
- [Local Development and Testing Guide](guides/_CaLLP%20Local%20Development%20and%20Testing%20Guide%20%E2%80%94%20Docker%2C%20MySQL%2C%20and%20Django.pdf)
- [Git Workflow](guides/git-workflow.md)
- [Documentation index](../README.md#documentation)

---

## 17. Current Infrastructure Status

```text
✓ Django deployment and RDS connectivity documented
✓ HTTPS bootstrap and renewal automation present in repository
✓ Gunicorn process and static-file configuration present
✓ Saved EB configuration and SSM references present
✓ Local Docker/MySQL initialization present
✓ Sample-application environment recreation previously verified
```

Remaining verification:

```text
○ Confirm current live environment, DNS, security groups and IAM permissions
○ Confirm all required SSM references in the live saved configuration
○ Validate complete environment recreation with the current Django application
○ Validate restored SQL scripts against current application and RDS schema
○ Verify HTTP redirect, www coverage and effective HTTPS proxy timeouts if needed
```

Repository evidence does not establish current live AWS state. Historical
resource identifiers and account grants above are retained as documented
references, not newly verified observations.

---

## 18. Maintenance

This document should be updated when changes are made to:

- AWS services used by CaLLP
- VPC or subnet architecture
- security groups
- Elastic Beanstalk environment topology
- database hosting or lifecycle
- database accounts and application access
- IAM roles or application permissions
- Parameter Store configuration
- domain or DNS configuration
- HTTPS termination or certificate management
- deployment architecture
- development, staging, or production environments

Procedural instructions should remain in the appropriate setup/access guide
rather than being duplicated here.
