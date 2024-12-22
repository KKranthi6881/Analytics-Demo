{{ simple_cte([
    ('prep_iterable_list','prep_iterable_list')
]) }}

SELECT
-- Ids
    dim_iterable_list_sk,
    iterable_list_id,
    iterable_list_user_fivetran_id,
    iterable_list_created_at_id,
    iterable_list_created_date_id,
    iterable_list_user_history_updated_at_id,
    iterable_list_user_history_updated_date_id,
    
-- Dates
    iterable_list_created_at,
    iterable_list_created_date,
    iterable_list_user_history_updated_at,
    iterable_list_user_history_updated_date
FROM prep_iterable_list