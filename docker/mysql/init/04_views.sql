/*
==============================================
Clay Cordary
Last modified by: Roselie Freixas
CS 458 - Software Engineering
Version - v0.7
Last Modified: 14-NOV-2026

FILE 4 of 7: VIEWS
Creates curator-visibility views on top of career_resource.

Run this AFTER 01_schema_setup.sql, 02_triggers, and 03_seed_reserved_accounts.sql.
==============================================
*/

/*
===============================================================================
Views for resource creator visibility
- public_resource_creators: masks curator_id when is_anonymous = 'Y', for use
  by any user-facing display of who added a resource
- admin_resource_creators: always shows the real curator_id, for internal
  moderation/auditing use only - should not be exposed to student-facing
  views or roles
===============================================================================
*/

create or replace view public_resource_creators as
select resource_id,
       resource_title,
       case
           when is_anonymous = 'Y' then null
           else curator_id
       end as curator_id,
       is_anonymous,
       source_id,
       resource_pub_date,
       resource_refresh_date
from career_resource;

create or replace view admin_resource_creators as
select resource_id,
       resource_title,
       curator_id,
       is_anonymous,
       source_id,
       resource_pub_date,
       resource_refresh_date
from career_resource;
/*
===============================================================================
DASHBOARD / PATHWAY VIEWS (10-NOV-2026)
- public_curated_collections: searchable active public collections only
- pathway_progress_summary: computed per-enrollment completion; MUST be
  restricted to the authenticated account in Django (contains private data).
===============================================================================
*/

create or replace view public_curated_collections as
select collection_id, curator_id, collection_name, collection_description,
       collection_type, collection_add_date, collection_up_date
from curated_collection
where collection_visibility = 'public' and is_active = 'Y';

create or replace view pathway_progress_summary as
select up.user_pathway_id, up.acc_id, up.collection_id, up.pathway_status,
       count(cr.resource_id) as total_resources,
       sum(case when urp.progress_status = 'completed' then 1 else 0 end) as completed_resources,
       case when count(cr.resource_id) = 0 then 0
            else round(100.0 * sum(case when urp.progress_status = 'completed' then 1 else 0 end)
                       / count(cr.resource_id), 2) end as percent_complete
from user_pathway up
left join collection_resources cr on cr.collection_id = up.collection_id
left join user_resource_progress urp on urp.acc_id = up.acc_id
                                    and urp.resource_id = cr.resource_id
group by up.user_pathway_id, up.acc_id, up.collection_id, up.pathway_status;