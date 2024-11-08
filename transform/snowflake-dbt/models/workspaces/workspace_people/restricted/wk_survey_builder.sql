WITH answers AS (
  SELECT *
  FROM
    prep.greenhouse.greenhouse_survey_builder_answers_source
),

questions AS (
  SELECT *
  FROM
    prep.greenhouse.greenhouse_survey_builder_questions_source
),

delivered_candidate_surveys AS (
  SELECT *
  FROM
    prep.greenhouse.greenhouse_delivered_candidate_surveys_source
),

final AS (
SELECT
  answers.organization_id AS organization_id,
  answers.survey_id AS survey_id,
  answers.answer_id AS answer_id,
  answers.question_id AS question_id,
  questions.candidate_survey_question AS question,
  questions.question_priority AS question_priority,
  questions.answer_type AS answer_type,
  answers.answer  AS answer,
  answers.comment AS comment,
  delivered_candidate_surveys.department_name AS department_name,
  delivered_candidate_surveys.office_name AS office_name
FROM
  answers
LEFT JOIN questions ON answers.question_id = questions.question_id
LEFT JOIN delivered_candidate_surveys ON answers.delivered_candidate_survey_id = delivered_candidate_surveys.id;
)

SELECT * 
FROM final;