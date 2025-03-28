
#!/bin/zsh
# Script Arguments
MSG=$1
# Expected Environment Variables
# DBT_RESULTS_REPORTER | The users GitLab token.
#        CI_PROJECT_ID | The GitLab project id.
# CI_MERGE_REQUEST_IID | The GitLab merge request IID.
# Log In to glab CLI https://gitlab.com/gitlab-org/cli
glab auth login -t $DBT_RESULTS_REPORTER

# Get current user info - check if this works first
if ! user_info=$(glab api /user); then
  echo "Error: Failed to get user info. Check the DBT_RESULTS_REPORTER variable."
  exit 1
fi

# Extract user ID
user_id=$(echo "$user_info" | jq -r '.id')

# Check if we got a valid user ID
if [ -z "$user_id" ] || [ "$user_id" = "null" ]; then
  echo "Error: Failed to get valid user ID."
  exit 1
fi

# Process notes more safely
note_id=$(glab api projects/$CI_PROJECT_ID/merge_requests/$CI_MERGE_REQUEST_IID/notes | jq -c "last(.[] | select( .author | .id | contains($user_id))) | .id")

# If the note already exists, update the message to reduce MR notes.
if [ -n "$note_id" ] && [ "$note_id" != "null" ]; then
  echo "Found existing note with id: $note_id"
  glab api "projects/$CI_PROJECT_ID/merge_requests/$CI_MERGE_REQUEST_IID/notes/$note_id" -X PUT -f body="$MSG"
else
  echo "Creating new note with results..."
  glab mr note --unique $CI_MERGE_REQUEST_IID -m "$MSG"
fi