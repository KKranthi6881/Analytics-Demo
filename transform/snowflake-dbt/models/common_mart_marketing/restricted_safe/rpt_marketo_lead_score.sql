{{ simple_cte([
    ('mart_marketo_activity','mart_marketo_activity'),
    ('sheetload_marketo_lead_scores_source','sheetload_marketo_lead_scores_source')
]) }}
    
, final AS (

    SELECT DISTINCT
        mart_marketo_activity.*,
        sheetload_marketo_lead_scores_source.current_score,
        sheetload_marketo_lead_scores_source.previous_score,
        sheetload_marketo_lead_scores_source.test_score
    FROM mart_marketo_activity
    LEFT JOIN sheetload_marketo_lead_scores_source
        ON mart_marketo_activity.activity_type=sheetload_marketo_lead_scores_source.activity_type
            AND (mart_marketo_activity.scored_action=sheetload_marketo_lead_scores_source.scored_action
            OR sheetload_marketo_lead_scores_source.scored_action IS NULL)

)

SELECT *
FROM final