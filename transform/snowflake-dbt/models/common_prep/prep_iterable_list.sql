{{ simple_cte([
    ('iterable_list_source', 'iterable_list_source'),
    ('iterable_list_user_history_source', 'iterable_list_user_history_source')
]) }}

, final AS (

    SELECT
        {{ dbt_utils.generate_surrogate_key(['iterable_list_source.list_id','iterable_list_user_history_source.user_fivetran_id','iterable_list_user_history_source.list_user_history_updated_at']) }} AS iterable_list_unique_id,
        iterable_list_source.list_id AS iterable_list_id,
        iterable_list_source.list_name AS iterable_list_name,
        iterable_list_source.list_created_at AS iterable_list_created_at,
        iterable_list_source.list_description AS iterable_list_description,
        iterable_list_source.list_type AS iterable_list_type,
        iterable_list_user_history_source.user_fivetran_id AS iterable_list_user_fivetran_id,
        iterable_list_user_history_source.list_user_history_updated_at AS iterable_list_user_updated_at
    FROM iterable_list_source
    LEFT JOIN iterable_list_user_history_source
        ON iterable_list_source.list_id=iterable_list_user_history_source.list_id

)

{{ dbt_audit(
    cte_ref="final",
    created_by="@rkohnke",
    updated_by="@rkohnke",
    created_date="2024-09-23",
    updated_date="2024-09-24"
) }}