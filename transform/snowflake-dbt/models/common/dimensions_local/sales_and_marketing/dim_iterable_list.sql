SELECT
-- Ids
    iterable_list_unique_id,
    iterable_list_id,
    iterable_list_user_fivetran_id,
    
-- Dates
    iterable_list_created_at,
    iterable_list_created_date,
    iterable_list_user_history_updated_at,
    iterable_list_user_history_updated_date,

-- Dimensions
    iterable_list_description,
    iterable_list_type
FROM {{ ref('prep_iterable_list')}}