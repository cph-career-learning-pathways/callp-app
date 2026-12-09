# CaLLP Repository Architecture

This document describes the organization of the CaLLP application repository,
the responsibilities of its major directories and files, and the infrastructure
supporting the application.

---

## Repository Overview

```text
callp-app/
├── .github/
├── .ebextensions/
├── .platform/
├── docs/
├── infrastructure/
├── config/
├── accounts/
├── career_interests/
├── FooterPages/
├── front_end/
├── resource_discovery/
├── student_dashboard/
├── static/
├── docker/
├── compose.yaml
├── manage.py
├── requirements.txt
├── .env.example
├── Procfile
├── .gitattributes
├── .gitignore
├── CONTRIBUTING.md
├── LICENSE
├── README.md
└── SECURITY.md
```

The repository root is the Django and Elastic Beanstalk deployment root.

---

## `.github/`

GitHub-specific project management, issue tracking, and contribution
configuration.

```text
.github/
├── ISSUE_TEMPLATE/
│   └── GitHub issue templates used to categorize and standardize project work
│
└── pull_request_template.md
    └── standard structure and checklist for project pull requests
```

### `.github/ISSUE_TEMPLATE/`

Templates used when creating GitHub issues. Separating issue types provides
consistent information for different categories of project work.

```text
ISSUE_TEMPLATE/
├── bug.md
│   └── template for reporting software defects and unexpected behavior
│
├── feature.md
│   └── template for proposing new application features or enhancements
│
├── research.md
│   └── template for research, investigation, and exploratory work
│
└── task.md
    └── template for implementation, maintenance, documentation, and other
        general project tasks
```

---

## `docs/`

Project documentation, technical references, and developer guides.

```text
docs/
├── ARCHITECTURE.md
├── INFRASTRUCTURE.md
├── SE - Software Requirements Specification.pdf
├── SE - Software Design Specification.pdf
├── SE - Test Plan.pdf
└── guides/
    ├── git-workflow.md
    ├── CaLLP AWS Deployment Guide.pdf
    ├── CaLLP AWS Application Version Quick Update Guide.pdf
    ├── CaLLP Development Database Access.pdf
    ├── CaLLP Database SQL File Management.pdf
    ├── CaLLP Coding Standards.pdf
    ├── SE - Programmer Manual.pdf
    ├── SE - User Manual.pdf
    └── _CaLLP Local Development and Testing Guide #U2014 Docker, MySQL, and Django.pdf
```

See the [documentation index](../README.md#documentation) for direct links.

---

## `.platform/` and `.ebextensions/`

Elastic Beanstalk platform configuration deployed with the application.

```text
.platform/
├── hooks/prebuild/10_install_certbot.sh
├── hooks/postdeploy/20_install_https_services.sh
├── confighooks/postdeploy/20_restore_https.sh
├── scripts/bootstrap_https.sh
├── templates/20_callp_https.conf
├── nginx/conf.d/
└── systemd/

.ebextensions/
├── 10_web_security.config
├── collectstatic.config
└── staticfiles.config
```

These files automate HTTPS bootstrap and renewal, nginx configuration, web
security group ingress, and static-file collection and serving. The saved
Elastic Beanstalk configuration is maintained under `infrastructure/elasticbeanstalk/`.
See [Infrastructure](INFRASTRUCTURE.md) for deployment details.

---

## `config/`

Project-wide Django configuration. Application functionality should normally
live in individual Django applications rather than this package.

```text
config/
├── __init__.py
│   └── identifies config as a Python package
│
├── settings.py
│   └── Django project settings and environment configuration
│
├── urls.py
│   └── root URL configuration
│
├── asgi.py
│   └── ASGI application entry point
│
└── wsgi.py
    └── WSGI application entry point used by the deployed web application
```

---

## Django Applications

The user-facing Django components are organized by functional responsibility.
`config/urls.py` connects the application URL configurations.

```text
accounts/
    └── registration forms and signup; Django authentication routes
career_interests/
    └── onboarding questionnaire, suggestions, and saved interests
FooterPages/
    └── about, contact, feedback, license, and user manual pages
front_end/
    └── landing page, collection search, web discovery presentation,
        collection details, shared models, and resource visit service
student_dashboard/
    └── dashboard presentation, saved resources and collections,
        learning progress, pathways, and gamification data
```

Applications use Django views, templates, URL routing, models and static assets
as appropriate. Shared CSS and JavaScript are maintained in `static/`, with
application-specific assets also maintained within individual applications.

```text
Browser
   │
   ▼
config/urls.py
   │
   ├── /accounts/     → Django authentication / accounts
   ├── /interests/    → career_interests
   ├── /footer/       → FooterPages
   ├── /              → front_end (collection search)
   ├── /discover/     → front_end → resource_discovery
   └── /dashboard/    → student_dashboard
```

---

## `resource_discovery/`

Resource discovery logic is separated from the user-facing search interface.
It is a Python package consumed by `front_end`, not a separately installed
Django application.

```text
resource_discovery/
├── discovery_filters.py
│   └── filter normalization and discovery query construction
├── search.py
│   └── Brave Search requests, concurrent page inspection and result filtering
├── resource_classifier.py
│   └── pricing, resource type and difficulty classification
├── resource_normalizer.py
│   └── metadata cleanup and normalized resource records
├── youtube_parser.py
│   └── YouTube-specific metadata extraction
├── profile_discovery.py
│   └── discovery performance profiling
└── test_discovery_regression.py
    └── automated discovery regression tests
```

```text
Search query / filters
    → Brave Search API
    → concurrent candidate webpage inspection
    → metadata extraction and classification
    → normalization and result filtering
    → Django template rendering
```

Page inspection prefers publisher Open Graph titles with Brave result titles
as a fallback. Descriptions use Open Graph, HTML metadata, structured data,
or Brave result descriptions. YouTube pages have a dedicated metadata parser.

Collection search uses the CaLLP database; web discovery searches external
resources. The frontend retains previous search results in the Django session
for restoration without repeating API requests. Web discovery results are not
automatically persisted as catalog records by the search view.

---

## Database Architecture

MySQL is used in both the AWS deployment and local development. The CaLLP
schema is maintained in SQL, with unmanaged Django models (`managed = False`)
in `front_end/models.py` and `student_dashboard/models.py`. Django migrations
manage Django-owned tables, including authentication and sessions, rather than
creating the unmanaged CaLLP schema.

```text
docker/mysql/
├── 00_initialize.sh
└── init/
    ├── 01_schema_setup.sql
    ├── 02_triggers.sql
    ├── 03_seed_reserved_accounts.sql
    ├── 04_views.sql
    └── 05_populate.sql
```

The initialization script executes schema, triggers, reserved accounts,
population, then views. The schema includes accounts, categories, resources,
collections, interests, saved items, visits, resource progress, pathways,
learning days, titles and XP transactions. The `pathway_progress_summary` view
provides pathway progress data; resource completion is represented by
`user_resource_progress`.

`compose.yaml` provides a local MySQL 8.4.9 container with a persistent named
volume and a loopback-only port binding. Django runs separately on the host.
The SQL initialization runs when the MySQL data directory is first initialized.

See [Local Development and Testing Guide](guides/_CaLLP%20Local%20Development%20and%20Testing%20Guide%20%23U2014%20Docker%2C%20MySQL%2C%20and%20Django.pdf) and [Database SQL File Management](guides/CaLLP%20Database%20SQL%20File%20Management.pdf).

---

## Root Files

Repository-wide Django, deployment, dependency, and project configuration.

```text
callp-app/
├── compose.yaml
│   └── local MySQL container configuration
│
├── manage.py
│   └── Django administrative command entry point
│
├── requirements.txt
│   └── Python dependencies required by the deployed application
│
├── .env.example
│   └── template documenting required local environment variables without
│       storing credentials
│
├── Procfile
│   └── defines the web process used by Elastic Beanstalk
│
├── .gitignore
│   └── excludes generated, local, secret, and machine-specific files from
│       source control
│
├── CONTRIBUTING.md
│   └── project contribution guidelines
│
├── LICENSE
│   └── project software license
│
├── README.md
│   └── primary project introduction and documentation entry point
│
└── SECURITY.md
    └── project security policy and vulnerability reporting information
```
