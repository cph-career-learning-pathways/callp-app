/*
==============================================
MySQL VERSION
==============================================
Created by: Roselie Freixas
Last modified by: Roselie Freixas
CS 458 - Software Engineering
Version - v0.7
Last Modified: 14-NOV-2026

FILE 2 of 7: IMPLEMENT TRIGGERs

Run this AFTER 01_schema_setup.sql (or 06_dashboard_schema_migration.sql)
==============================================
*/

/*
===============================================================================
Trigger 'category_parent_before_insert' validates new category_parent relationships
before they are inserted
- skill_id: must reference a category with category_type 'skill'
- parent_id: must reference a category with category_type 'degree program'
             or 'career field'
- invalid relationships are rejected before insertion

A foreign key verifies that a category exists, but not its type. This trigger
looks up both category types and rejects inserts unless the skill is a 'skill'
and the parent is a 'degree program' or 'career field'.
===============================================================================
*/
drop trigger if exists category_parent_before_insert;
drop trigger if exists category_parent_before_update;

delimiter //

create trigger category_parent_before_insert
before insert on category_parent
for each row
begin
    declare skill_type varchar(20);
    declare parent_type varchar(20);

    select category_type into skill_type
    from category
    where category_id = new.skill_id;

    select category_type into parent_type
    from category
    where category_id = new.parent_id;

    if skill_type <> 'skill' then
        signal sqlstate '45000'
            set message_text = 'skill_id must reference a skill category';
    end if;

    if parent_type not in ('degree program', 'career field') then
        signal sqlstate '45000'
            set message_text = 'parent_id must reference a degree program or career field category';
    end if;
end//


/*
===============================================================================
Trigger 'category_parent_before_update' validates changes to existing
category_parent relationships before they are updated
- skill_id: must reference a category with category_type 'skill'
- parent_id: must reference a category with category_type 'degree program'
             or 'career field'
- invalid relationship changes are rejected before update

A foreign key does not validate category types when an existing relationship
changes. This trigger checks the proposed skill and parent types before
updating, rejecting relationships that violate the required pairing.
===============================================================================
*/

create trigger category_parent_before_update
before update on category_parent
for each row
begin
    declare skill_type varchar(20);
    declare parent_type varchar(20);

    select category_type into skill_type
    from category
    where category_id = new.skill_id;

    select category_type into parent_type
    from category
    where category_id = new.parent_id;

    if skill_type <> 'skill' then
        signal sqlstate '45000'
            set message_text = 'skill_id must reference a skill category';
    end if;

    if parent_type not in ('degree program', 'career field') then
        signal sqlstate '45000'
            set message_text = 'parent_id must reference a degree program or career field category';
    end if;
end//

delimiter ;

/*
===============================================================================
DASHBOARD / PATHWAY TRIGGERS (10-NOV-2026)
Validate that user enrollments reference pathway collections, and prevent
changes that would invalidate existing enrollments. Resource ordering is
presentational only; users may complete resources in any order.
===============================================================================
*/

drop trigger if exists user_pathway_before_insert;
drop trigger if exists user_pathway_before_update;
drop trigger if exists curated_collection_before_update;

delimiter //

/*
===============================================================================
Trigger 'user_pathway_before_insert' validates new user pathway enrollments
before they are inserted
- collection_id: must reference a curated_collection with collection_type 'pathway'
- enrollment in general collections is rejected before insertion

The collection foreign key verifies existence, not whether enrollment is
allowed. This trigger checks the referenced collection_type and rejects new
enrollments unless the collection is a 'pathway'.
===============================================================================
*/

create trigger user_pathway_before_insert
before insert on user_pathway
for each row
begin
    if not exists (
        select 1 from curated_collection
        where collection_id = new.collection_id and collection_type = 'pathway'
    ) then
        signal sqlstate '45000'
            set message_text = 'user_pathway must reference a pathway collection';
    end if;
end//

/*
===============================================================================
Trigger 'user_pathway_before_update' validates changes to existing user
pathway enrollments before they are updated
- collection_id: must reference a curated_collection with collection_type 'pathway'
- reassignment to a general collection is rejected before update

Changing an enrollment's collection_id could point it to a general collection
while still satisfying the foreign key. This trigger checks the proposed
collection_type and rejects updates unless it is a 'pathway'.
===============================================================================
*/

create trigger user_pathway_before_update
before update on user_pathway
for each row
begin
    if not exists (
        select 1 from curated_collection
        where collection_id = new.collection_id and collection_type = 'pathway'
    ) then
        signal sqlstate '45000'
            set message_text = 'user_pathway must reference a pathway collection';
    end if;
end//

/*
===============================================================================
Trigger 'curated_collection_before_update' prevents changes that invalidate
existing pathway enrollments
- collection_type: cannot change from 'pathway' to 'general' while the
                   collection has user_pathway records
- changes to collections without these dependencies remain permitted

Enrollment triggers cannot stop later changes to the referenced collection.
This trigger rejects a change from 'pathway' to 'general' when user_pathway
records still reference that collection.
===============================================================================
*/

create trigger curated_collection_before_update
before update on curated_collection
for each row
begin
    if old.collection_type = 'pathway' and new.collection_type <> 'pathway'
       and exists (select 1 from user_pathway where collection_id = old.collection_id) then
        signal sqlstate '45000'
            set message_text = 'cannot change enrolled pathway to general';
    end if;
end//

delimiter ;
/*
===============================================================================
Trigger 'xp_transaction_before_insert' rejects explicitly assigned XP
transaction IDs that attempt to reverse themselves
- reverses_transaction_id: cannot equal an explicitly assigned transaction ID

MySQL prohibits AUTO_INCREMENT columns in CHECK constraints. This trigger
checks explicit identifiers before insertion; generated IDs are unavailable
at this stage, so Django must also validate reversal targets.
===============================================================================
*/

drop trigger if exists xp_transaction_before_insert;
drop trigger if exists xp_transaction_before_update;

delimiter //

create trigger xp_transaction_before_insert
before insert on xp_transaction
for each row
begin
    if new.reverses_transaction_id is not null
       and new.xp_transaction_id <> 0
       and new.reverses_transaction_id = new.xp_transaction_id then
        signal sqlstate '45000'
            set message_text = 'XP transaction cannot reverse itself';
    end if;
end//

/*
===============================================================================
Trigger 'xp_transaction_before_update' prevents existing XP transactions from
being updated to reference themselves as the transaction being reversed
- reverses_transaction_id: cannot equal xp_transaction_id

The insert trigger cannot protect later changes. This trigger compares the
existing row's identifiers before allowing an update.
===============================================================================
*/

create trigger xp_transaction_before_update
before update on xp_transaction
for each row
begin
    if new.reverses_transaction_id is not null
       and new.reverses_transaction_id = new.xp_transaction_id then
        signal sqlstate '45000'
            set message_text = 'XP transaction cannot reverse itself';
    end if;
end//

delimiter ;
