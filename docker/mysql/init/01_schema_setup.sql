/*
==============================================
MySQL VERSION
==============================================
Created by: Clay Cordary
Last modified by: Roselie Freixas
CS 458 - Software Engineering
Version - v0.7
Last Modified: 14-NOV-2026

FILE 1 of 7: SCHEMA SETUP
Contains DROP TABLE / CREATE TABLE statements only.

** WARNING: This file is DESTRUCTIVE. **
Running this file drops and recreates every table in the schema,
permanently deleting all existing data (career_resource entries,
category mappings, user interests, non-reserved user accounts, etc).

Only run this file for an intentional full reset (e.g. initial setup,
or a deliberate wipe during early prototyping). Once real data exists
that you want to keep, do NOT run this file again - use ALTER TABLE
for structural changes instead.

Requires Django auth_user table (run Django auth migrations first).
After running this file, run 02_triggers.sql to restore database triggers, 03_seed_reserved_accounts.sql to restore
the three reserved system accounts, then 04_views.sql to recreate the
curator-visibility and dashboard views.
DASHBOARD ADDITIONS (10-NOV-2026): 10 new tables and 3 updated tables.
==============================================
*/

/*
==============================
DROP ALL TABLES
==============================
*/

SET FOREIGN_KEY_CHECKS = 0;

/* DASHBOARD / PATHWAY / GAMIFICATION: drop dependent tables first. */
drop table if exists xp_transaction;
drop table if exists learning_day;
drop table if exists account_title;
drop table if exists user_gamification;
drop table if exists title;
drop table if exists user_pathway;
drop table if exists user_resource_progress;
drop table if exists resource_visit;
drop table if exists saved_collection;
drop table if exists saved_resource;

drop table if exists account;
drop table if exists category;
drop table if exists source;
drop table if exists price_model;
drop table if exists filter;
drop table if exists career_resource;
drop table if exists curated_collection;
drop table if exists user_interests;
drop table if exists collection_resources;
drop table if exists resource_category;
drop table if exists resource_filter;
drop table if exists category_parent;

SET FOREIGN_KEY_CHECKS = 1;
/*

==============================
CREATE TABLES
==============================

===============================================================================
Table 'account' contains pertinent information about registered users,
including the three reserved system accounts used for career_resource attribution
- acc_id: unique 8-digit identifier for each user
           (00000000 reserved for the scraper/system account,
            99999999 reserved for the developer/testing placeholder account,
            11111111 reserved for the "Unset Curator" fallback account -
            all three are excluded from the UID generator's output range)
- acc_fname: user's first name
- acc_lname: user's last name
- acc_email: user's email address (must contain exactly one '@' and one '.')
- acc_role: role of the user within the system
- acc_status: the current status of the user account

uniqueness prevents multiple accounts from using the same email address
===============================================================================
*/

create table account
(acc_id            char(8)        not null    check (acc_id regexp '^[0-9]{8}$'),
 auth_user_id      int            default null,
 acc_fname         varchar(100)   not null,
 acc_lname         varchar(100)   not null,
 acc_email         varchar(50)    not null    check (regexp_like (
                                                        acc_email,
                                                        '^[^@.]+@[^@.]+[.][^@.]+$'
                                                    )),
 acc_role          varchar(10)    not null    check (acc_role in (
                                                        'student',
                                                        'teacher',
                                                        'admin',
                                                        'alumni',
                                                        'developer',
                                                        'system'
                                                    )),
 acc_status        varchar(20)    not null    check (acc_status in (
                                                        'active',
                                                        'inactive',
                                                        'suspended',
                                                        'pending',
                                                        'locked',
                                                        'archived',
                                                        'deleted'
                                                    )),

 primary key (acc_id),
 foreign key (auth_user_id) references auth_user(id) on delete set null,
 /* Prevents duplicate account email addresses. */
 unique (acc_email),
 /* Prevents multiple CaLLP accounts from linking to one Django user. */
 unique (auth_user_id)
);

/*
===============================================================================
Table 'category' contains the list of career-interest categories that
resources and user interests can be associated with
- category_id: unique 8-digit identifier for each category
- curator_id: user-id belonging to user responsible for creating and maintaining category
- category_type: identifies the type of category as 'skill', 'degree program', or 'career field'
- category_name: display name of the category such as 'resume', 'Computer Science', or 'SOC Analyst',
- is_active: flag to identify whether the category is currently in use

uniqueness ensures category names are unique within each category type
===============================================================================
*/

create table category
(category_id        char(8)         not null        check (category_id regexp '^[0-9]{8}$'),
 curator_id         char(8)         not null        default '11111111',
 category_type      varchar(20)     not null        check (category_type in (
                                                                'skill',
                                                                'degree program',
                                                                'career field'
                                                           )),
 category_name      varchar(100)    not null,
 is_active          char(1)         not null        default 'Y'     check (is_active in ('Y', 'N')),

 primary key (category_id),
 foreign key (curator_id) references account(acc_id),
 /* Prevents duplicate category names within the same category type. */
 unique (category_type, category_name)
);

/*
===============================================================================
Table 'source' contains information about each source a resource refers
- source_id: unique 8-digit identifier for each source
- curator_id: foreign key to identify the user who provided the source
- source_name: name of the source
- source_domain: url/domain name that directs to the source
- source_trust: a filter for sources that can classify them as:
    - 'trusted':    vetted by developers, admins, and teachers
    - 'normal':     unvetted, but viewable to all users
    - 'blocked':    unable to be viewed as a resource, only seen by admins and developers
- source_add_date: date/time for when source was added, default current_timestamp
- source_up_date: date/time for when source was last checked/vetted, default null
===============================================================================
*/

create table source
(source_id          char(8)         not null    check (source_id regexp '^[0-9]{8}$'),
 curator_id         char(8)         not null    default '11111111',
 source_name        varchar(50),
 source_domain      varchar(253),
 source_trust       varchar(7)      not null   default 'normal'    check(source_trust in (
                                                                            'trusted',
                                                                            'normal',
                                                                            'blocked'
                                                                         )),
 source_add_date    datetime        not null    default (now()),
 source_up_date     datetime        default null,
 is_active          char(1)         not null    default 'Y'         check (is_active in ('Y', 'N')),

 primary key (source_id),
 foreign key (curator_id) references account(acc_id)
);

/*
===============================================================================
Table 'price_model' contains information regarding the pricing structure
- price_model_id: unique 8-digit identifier for each pricing model
- price_model_name: name of each price model
- is_active: flag to indicate whether the pricing model is accurate/retired

uniqueness prevents duplicate price model names
===============================================================================
*/

create table price_model
( price_model_id    char(8)         not null    check (price_model_id regexp '^[0-9]{8}$'),
  price_model_name  varchar(20)     not null,
  is_active         char(1)         not null    default 'Y'     check (is_active in ('Y', 'N')),

  primary key (price_model_id),
  /* Prevents duplicate pricing model names. */
  unique (price_model_name)
);

/*
===============================================================================
Table 'filter' used to provide additional filters to fine-tune user searches
- filter_id: unique 8-digit identifier for filter
- curator_id: user-id belonging to user responsible for creating and maintaining filter
- filter_type: allows grouping of various filters
- filter_name: name of specific filter for searches
- is_active: flag to determine whether filter is currently in use

uniqueness ensures filter names are unique within each filter type
===============================================================================
*/

create table filter
(filter_id          char(8)         not null    check (filter_id regexp '^[0-9]{8}$'),
 curator_id         char(8)         not null    default '11111111',
 filter_type        varchar(30)     not null,
 filter_name        varchar(30)     not null,
 is_active          char(1)         not null    default 'Y'     check (is_active in ('Y', 'N')),

 primary key (filter_id),
 foreign key (curator_id) references account(acc_id),
 /* Prevents duplicate filter names within the same filter type. */
 unique (filter_type, filter_name)
);

/*
===============================================================================
Table 'career_resource' contains pertinent information about each career resource
made available to users
- resource_id: unique 8-digit identifier for each career_resource
- curator_id: unique identifier of the real user who created this career_resource
              record (always a real user account - the scraper explicitly sets its
              own id on every insert it performs; defaults at the DB level to the
              reserved "Unset Curator" account, 11111111, ONLY as a safety net if
              an insert fails to supply curator_id - rows carrying this value flag
              an application-layer gap and should be audited/corrected)
- is_anonymous: 'Y'/'N' flag - when 'Y', the real curator_id above is preserved for
                internal auditing/moderation, but a public-facing view should mask it
                (display null/blank) rather than expose the creator's identity
- source_id: identifies the source associated with the career resource
- resource_title: title of the career resource displayed to users
- resource_url: unique URL linking to the external career resource
- resource_type: type of resource as 'course', 'article', or 'collection'
- resource_format: format of resource content as 'video', 'document', 'webpage', or 'mixed'
- resource_snippet: short description used for card-style previews
- resource_pub_date: date the career resource was originally published, when known
- resource_refresh_date: date and time the resource metadata was last refreshed by the application
- resource_duration: estimated duration in seconds to consume the resource, when known
- price_model_id: identifies the pricing model associated with the resource
- other_metadata: optional JSON data for additional resource-specific metadata
- is_active: 'Y'/'N' flag indicating whether the resource is currently in use
DASHBOARD / GAMIFICATION ADDITION (10-NOV-2026):
- completion_xp: XP reward for first completion by an account

uniqueness prevents the same resource URL from being stored more than once
===============================================================================
*/

create table career_resource
(resource_id            char(8)         not null    check (resource_id regexp '^[0-9]{8}$'),
 curator_id             char(8)         not null    default '11111111',
 is_anonymous           char(1)         not null    default 'N'     check (is_anonymous in ('Y', 'N')),
 source_id              char(8)         not null,
 resource_title         varchar(150)    not null,
 resource_url           varchar(767)    not null,
 resource_type          varchar(15)     not null    check (resource_type in (
                                                                'course',
                                                                'article',
                                                                'collection'
                                                         )),
 resource_format        varchar(20)     not null    check (resource_format in (
                                                                'video',
                                                                'document',
                                                                'webpage',
                                                                'mixed'
                                                          )),
 resource_snippet       text,
 resource_pub_date      datetime,
 resource_refresh_date  datetime        not null    default (now()),
 resource_duration      bigint unsigned default null,
 price_model_id         char(8)         not null,
 other_metadata         JSON            default null,
 /* DASHBOARD / GAMIFICATION: XP awarded once on first completion. */
 completion_xp         int unsigned    not null    default 0,
 is_active              char(1)         not null    default 'Y'     check (is_active in ('Y', 'N')),

 primary key (resource_id),
 foreign key (curator_id) references account(acc_id),
 foreign key (source_id) references source(source_id),
 foreign key (price_model_id) references price_model(price_model_id),
 /* Prevents duplicate career resources with the same URL. */
 unique (resource_url)
);

/*
===============================================================================
Table 'curated_collection' used to gather resources into one manageable list
- collection_id: unique 8-digit identifier used to identify the collection
- curator_id: unique identifier of the real user who created this curated_collection
              record (always a real user account - the scraper explicitly sets its
              own id on every insert it performs; defaults at the DB level to the
              reserved "Unset Curator" account, 11111111, ONLY as a safety net if
              an insert fails to supply curator_id - rows carrying this value flag
              an application-layer gap and should be audited/corrected)
- collection_name: title of the collection
- collection_description: holds custom description for the collection
- collection_add_date: datetime collection was created
- collection_up_date: datetime collection was last checked/updated
- is_active: flag to determine whether collection is currently in use/active
DASHBOARD / PATHWAY ADDITIONS (10-NOV-2026):
- collection_type: general collection or reusable pathway definition
- collection_visibility: public, unlisted or private discovery/access policy
- completion_xp: one-time XP reward for pathway completion
===============================================================================
*/

create table curated_collection
(collection_id          char(8)         not null    check (collection_id regexp '^[0-9]{8}$'),
 curator_id             char(8)         not null    default '11111111',
 collection_name        varchar(100)    not null,
 collection_description text,
 collection_add_date    datetime        not null    default (now()),
 collection_up_date     datetime        default null on update current_timestamp,
 /* DASHBOARD / PATHWAY: classification, discovery and recommended resource ordering. */
 collection_type        varchar(20)    not null default 'general'
                        constraint valid_collection_type check (collection_type in ('general', 'pathway')),
 collection_visibility  varchar(10)    not null default 'private'
                        constraint valid_collection_visibility check (collection_visibility in ('public', 'unlisted', 'private')),
 completion_xp          int unsigned   not null default 0,
 is_active              char(1)         not null    default 'Y'     check (is_active in ('Y', 'N')),

 primary key (collection_id),
 foreign key (curator_id) references account(acc_id)
);

/*
===============================================================================
MULTI-VALUE HANDLER TABLE:
===============================================================================
Table 'user_interests' contains pertinent information about 'users' and their
associated 'categories' of interest
- user_id: unique identifier for the user
- category_id: unique identifier for the category
- intr_date: date the user added this category as an interest
- intr_score: priority score, between 1 and 5, user self-reports for skills
===============================================================================
*/

create table user_interests
(user_id            char(8)             not null,
 category_id        char(8)             not null,
 intr_date          datetime            not null        default (now()),
 intr_score         tinyint unsigned    default null    check (intr_score between 1 and 5),

 primary key (user_id, category_id),
 foreign key (user_id) references account(acc_id),
 foreign key (category_id) references category(category_id)
);

/*
===============================================================================
MULTI-VALUE HANDLER TABLE:
===============================================================================
Table 'collection_resources' associates various resources with collections that are curated
- collection_id: identifier of collection
- resource_id: identifier of resource from career_resource
- sort_order: position of resource according to wishes of curator
- add_date: datetime when resource was added to collection
===============================================================================
*/

create table collection_resources
(collection_id      char(8)             not null,
 resource_id        char(8)             not null,
 sort_order         int unsigned        not null,
 add_date           datetime            not null    default (now()),

 primary key (collection_id, resource_id),
 /* DASHBOARD / PATHWAY: each resource occupies a unique collection position. */
 unique (collection_id, sort_order),
 foreign key (collection_id) references curated_collection(collection_id),
 foreign key (resource_id) references career_resource(resource_id)
);

/*
===============================================================================
MULTI-VALUE HANDLER TABLE
===============================================================================
Table 'resource_category' contains pertinent information about 'resources' and their
associated 'category'
- resource_id: unique identifier for the career_resource
- category_id: unique identifier for the category
===============================================================================
*/

create table resource_category
(resource_id        char(8)             not null,
 category_id        char(8)             not null,

 primary key (resource_id, category_id),
 foreign key (resource_id) references career_resource(resource_id),
 foreign key (category_id) references category(category_id)
);

/*
===============================================================================
MULTI-VALUE HANDLER TABLE
===============================================================================
Table 'resource_filter' contains pertinent information about 'resources' and their
associated 'filter'
- resource_id: unique identifier for the career_resource
- filter_id: unique identifier for the filter
===============================================================================
*/

create table resource_filter
(resource_id        char(8)             not null,
 filter_id          char(8)             not null,

 primary key (resource_id, filter_id),
 foreign key (resource_id) references career_resource(resource_id),
 foreign key (filter_id) references filter(filter_id)
);

/*
===============================================================================
MULTI-VALUE HANDLER TABLE
===============================================================================
Table 'category_parent' associates skills with other category types (degree program, career field)
- skill_id: category_id belonging to a category with category_type 'skill'
- parent_id: category_id belonging to a category with category_type
             'degree program' or 'career field'
===============================================================================
*/

create table category_parent
(skill_id           char(8)             not null,
 parent_id          char(8)             not null,

 primary key (skill_id, parent_id),
 foreign key (skill_id) references category(category_id),
 foreign key (parent_id) references category(category_id),
 check (skill_id <> parent_id)
);


/*
===============================================================================
DASHBOARD / PATHWAY / GAMIFICATION ADDITIONS (10-NOV-2026)
New tables support bookmarks, user activity, resource progress, pathway
participation, XP accounting, unlockable titles and streaks.
Existing CaLLP resource and account identifiers remain char(8).
===============================================================================
*/

/*
===============================================================================
Table 'saved_resource' records resources bookmarked by individual accounts
- saved_resource_id: unique identifier for each saved resource record
- acc_id: account that bookmarked the resource
- resource_id: career resource saved by the account
- saved_at: date/time the resource was bookmarked, default current_timestamp

uniqueness prevents an account from bookmarking the same resource twice
===============================================================================
*/

create table saved_resource
(saved_resource_id bigint not null auto_increment,
 acc_id            char(8) not null,
 resource_id       char(8) not null,
 saved_at          datetime not null default current_timestamp,

 primary key (saved_resource_id),
 /* Prevents duplicate account-resource records. */
 unique (acc_id, resource_id),
 foreign key (acc_id) references account(acc_id) on delete cascade,
 foreign key (resource_id) references career_resource(resource_id) on delete cascade
);

/*
===============================================================================
Table 'saved_collection' records curated collections bookmarked by accounts
- saved_collection_id: unique identifier for each saved collection record
- acc_id: account that bookmarked the collection
- collection_id: curated collection saved by the account
- saved_at: date/time the collection was bookmarked, default current_timestamp

uniqueness prevents an account from bookmarking the same collection twice
===============================================================================
*/

create table saved_collection
(saved_collection_id bigint not null auto_increment,
 acc_id             char(8) not null,
 collection_id      char(8) not null,
 saved_at           datetime not null default current_timestamp,

 primary key (saved_collection_id),
 /* Prevents duplicate account-collection records. */
 unique (acc_id, collection_id),
 foreign key (acc_id) references account(acc_id) on delete cascade,
 foreign key (collection_id) references curated_collection(collection_id) on delete cascade
);

/*
===============================================================================
Table 'resource_visit' records when accounts open career resources
- visit_id: unique identifier for each recorded visit
- acc_id: account that opened the resource
- resource_id: career resource accessed by the account
- visited_at: date/time the resource was opened, default current_timestamp

multiple visits to the same resource are permitted; account/time index supports recent history
===============================================================================
*/

create table resource_visit
(visit_id          bigint not null auto_increment,
 acc_id            char(8) not null,
 resource_id       char(8) not null,
 visited_at        datetime not null default current_timestamp,
 
 primary key (visit_id),
 index resource_visit_acc_time (acc_id, visited_at),
 foreign key (acc_id) references account(acc_id) on delete cascade,
 foreign key (resource_id) references career_resource(resource_id) on delete restrict
);

/*
===============================================================================
Table 'user_resource_progress' tracks an account's progress on each resource
- progress_id: unique identifier for each progress record
- acc_id: account tracking progress
- resource_id: career resource being completed
- progress_status: not_started, in_progress, or completed
- percent_complete: user-reported completion percentage between 0 and 100
- started_at: date/time the current attempt began, nullable
- completed_at: date/time the current attempt finished, nullable
- updated_at: date/time progress was last changed, updated automatically

uniqueness permits one current progress record per account/resource; checks keep status, percentage and dates consistent
===============================================================================
*/

create table user_resource_progress
(progress_id       bigint not null auto_increment,
 acc_id            char(8) not null,
 resource_id       char(8) not null,
 progress_status   varchar(20) not null default 'not_started',
 percent_complete  tinyint unsigned not null default 0,
 started_at        datetime default null,
 completed_at      datetime default null,
 updated_at        datetime not null default current_timestamp on update current_timestamp,

 primary key (progress_id),
 /* Prevents duplicate account-resource records. */
 unique (acc_id, resource_id),
 foreign key (acc_id) references account(acc_id) on delete cascade,
 foreign key (resource_id) references career_resource(resource_id) on delete restrict,

 /* Keeps progress status, percentage, and timestamps consistent. */
 constraint valid_resource_progress_state check (
     (progress_status = 'not_started' and percent_complete = 0
      and started_at is null and completed_at is null)
     or (progress_status = 'in_progress' and percent_complete between 1 and 99
         and started_at is not null and completed_at is null)
     or (progress_status = 'completed' and percent_complete = 100
         and started_at is not null and completed_at is not null)
 ),
  /* Prevents completion timestamps from preceding start timestamps. */
  constraint valid_resource_progress_dates check (
      completed_at is null or completed_at >= started_at
 )
);

/*
===============================================================================
Table 'user_pathway' tracks account enrollment in curated pathway collections
- user_pathway_id: unique identifier for each pathway enrollment
- acc_id: account following the pathway
- collection_id: curated collection defining the pathway
- pathway_status: not_started, in_progress, paused, or completed
- started_at: date/time the pathway was started, nullable
- completed_at: date/time the pathway was completed, nullable
- deadline_at: optional deadline for this account's pathway enrollment

uniqueness allows one enrollment per account/pathway; resources may be completed in any order
===============================================================================
*/

create table user_pathway
(user_pathway_id    bigint not null auto_increment,
 acc_id            char(8) not null,
 collection_id     char(8) not null,
 pathway_status    varchar(20) not null default 'not_started',
 started_at        datetime default null,
 completed_at      datetime default null,
 deadline_at       datetime default null,

 primary key (user_pathway_id),
 /* Prevents duplicate account-collection records. */
 unique (acc_id, collection_id),
 foreign key (acc_id) references account(acc_id) on delete cascade,
 foreign key (collection_id) references curated_collection(collection_id) on delete restrict,

 /* Keeps pathway enrollment status and timestamps consistent. */
 constraint valid_user_pathway_state check (
     (pathway_status = 'not_started' and started_at is null and completed_at is null)
     or (pathway_status in ('in_progress', 'paused') and started_at is not null
         and completed_at is null)
     or (pathway_status = 'completed' and started_at is not null
         and completed_at is not null)
 ),
 /* Prevents pathway completion timestamps from preceding start timestamps. */
 constraint valid_user_pathway_dates check (
     completed_at is null or completed_at >= started_at
 )
);

/*
===============================================================================
Table 'title' defines display titles earned through XP or achievements
- title_id: unique identifier for each available title
- title_name: displayed name of the title
- title_description: optional explanation of the title
- unlock_type: xp threshold or achievement-based unlock rule
- min_xp: XP required for an xp title; null for achievement titles
- is_active: whether the title remains available, default true

uniqueness prevents duplicate title names; unlock checks enforce valid threshold configuration
===============================================================================
*/

create table title
(title_id          bigint not null auto_increment,
 title_name        varchar(100) not null,
 title_description varchar(255),
 unlock_type       varchar(20) not null,
 min_xp            int unsigned default null,
 is_active         boolean not null default true,

 primary key (title_id),
 /* Prevents duplicate title names. */
 unique (title_name),

 /* Requires XP thresholds only for XP-based titles. */
 constraint valid_title_unlock check (
     (unlock_type = 'xp' and min_xp is not null)
     or (unlock_type = 'achievement' and min_xp is null)
 )
);

/*
===============================================================================
Table 'user_gamification' stores each account's current XP and displayed title
- acc_id: account identifier, also the primary key
- total_xp: accumulated nonnegative XP, default 0
- equipped_title_id: optional title selected for display
- updated_at: date/time gamification data was last changed

one row per account; Django must ensure the equipped title was unlocked by that account
===============================================================================
*/

create table user_gamification
(acc_id            char(8) not null,
 total_xp          int unsigned not null default 0,
 equipped_title_id bigint default null,
 updated_at        datetime not null default current_timestamp on update current_timestamp,

 primary key (acc_id),
 foreign key (acc_id) references account(acc_id) on delete cascade,
 foreign key (equipped_title_id) references title(title_id) on delete set null
);

/*
===============================================================================
Table 'account_title' records titles unlocked by individual accounts
- acc_id: account that earned the title
- title_id: title unlocked by the account
- unlocked_at: date/time the title was unlocked, default current_timestamp

composite primary key prevents the same title being unlocked twice by an account
===============================================================================
*/

create table account_title
(acc_id            char(8) not null,
 title_id          bigint not null,
 unlocked_at       datetime not null default current_timestamp,

 primary key (acc_id, title_id),
 foreign key (acc_id) references account(acc_id) on delete cascade,
 foreign key (title_id) references title(title_id) on delete restrict
);

/*
===============================================================================
Table 'xp_transaction' records experience points awarded or reversed through
resource and learning pathway completion
- xp_transaction_id: unique identifier for each XP transaction
- acc_id: identifies the account receiving the XP adjustment
- xp_amount: final XP awarded or deducted after applying any multiplier
- base_xp: XP amount before applying the multiplier
- multiplier: multiplier applied to the base XP reward
- xp_reason: identifies resource completion, pathway completion, or reversal
- resource_id: identifies the completed resource, when applicable
- user_pathway_id: identifies the completed pathway enrollment, when applicable
- awarded_at: date/time when the XP transaction occurred
- event_key: unique identifier preventing duplicate XP awards, even after reset
- reverses_transaction_id: identifies the original XP transaction being reversed

XP awards, reversals, and balance updates must be handled within a single
Django atomic transaction to maintain consistency with user_gamification.
===============================================================================
*/

create table xp_transaction
(xp_transaction_id bigint not null auto_increment,
 acc_id            char(8) not null,
 xp_amount         int not null,
 base_xp           int unsigned not null,
 multiplier        decimal(4,2) not null default 1.00,
 xp_reason         varchar(50) not null,
 resource_id       char(8) default null,
 user_pathway_id   bigint default null,
 awarded_at        datetime not null default current_timestamp,
 event_key         varchar(150) not null,
 reverses_transaction_id bigint default null,

 primary key (xp_transaction_id),

 /* Prevent duplicate XP awards, including after resource progress resets. */
 unique (event_key),

 /* Prevent the same XP transaction from being reversed more than once. */
 unique (reverses_transaction_id),

 foreign key (acc_id) references account(acc_id) on delete restrict,
 foreign key (resource_id) references career_resource(resource_id) on delete restrict,
 foreign key (user_pathway_id) references user_pathway(user_pathway_id) on delete restrict,
 foreign key (reverses_transaction_id) references xp_transaction(xp_transaction_id) on delete restrict,

 /* Require a positive multiplier for XP calculations. */
 constraint valid_xp_multiplier check (multiplier > 0),

 /* Ensure each transaction references the appropriate completion or reversal. */
 constraint valid_xp_reason_target check (
     (xp_reason = 'resource_completion' and resource_id is not null
       and user_pathway_id is null and reverses_transaction_id is null)
     or (xp_reason = 'pathway_completion' and user_pathway_id is not null
          and resource_id is null and reverses_transaction_id is null)
     or (xp_reason = 'reversal' and reverses_transaction_id is not null
          and resource_id is null and user_pathway_id is null)
 ),

 /* Completion awards cannot subtract XP; reversals cannot add XP. */
 constraint valid_xp_amount_direction check (
     (xp_reason in ('resource_completion', 'pathway_completion') and xp_amount >= 0)
     or (xp_reason = 'reversal' and xp_amount <= 0)
 ),

 /* Validate awarded XP using the same rounding policy as Django. */
 constraint valid_xp_award_calculation check (
     (xp_reason in ('resource_completion', 'pathway_completion')
       and xp_amount = round(base_xp * multiplier, 0))
     or (xp_reason = 'reversal' and base_xp = 0 and multiplier = 1.00)
 )
);

/*
===============================================================================
Table 'learning_day' records dates with qualifying learning progress activity
- learning_day_id: unique identifier for each recorded learning day
- acc_id: account that logged qualifying progress
- activity_date: calendar date on which progress was recorded
- recorded_at: date/time the learning day was registered, default current_timestamp

uniqueness permits one qualifying learning-day record per account/date for streak calculation
===============================================================================
*/

create table learning_day
(learning_day_id   bigint not null auto_increment,
 acc_id            char(8) not null,
 activity_date     date not null,
 recorded_at       datetime not null default current_timestamp,
 
 primary key (learning_day_id),
 /* Records at most one qualifying learning day per account and date. */
 unique (acc_id, activity_date),
 foreign key (acc_id) references account(acc_id) on delete cascade
);
