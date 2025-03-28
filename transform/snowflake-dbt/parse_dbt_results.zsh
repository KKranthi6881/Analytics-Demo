#!/bin/zsh
# public/dbt/target
#RESULTS_PATH=/Users/pempey/repos/analytics/transform/snowflake-dbt/target
RESULTS_PATH=public/dbt/target
BUILD_RESULTS_FILE=$RESULTS_PATH/build_results.json
CLONE_RESULTS_FILE=$RESULTS_PATH/clone_results.json

# Check if jq is installed
if ! command -v jq &> /dev/null; then
  echo "Error: jq is required but not installed. Please install jq first."
  exit 1
fi

# Function to process a single results file
process_results_file() {
  local RESULTS_FILE=$1
  local FILE_TYPE=$2
  local PRINT_ERRORS=${3:-true}    # Default to true
  local PRINT_TABLE=${4:-true}     # Default to true
  local PRINT_SLOWEST=${5:-true}   # Default to true
  
  if [[ ! -f $RESULTS_FILE ]]; then
    echo "> ⚠️ Warning: $FILE_TYPE results file not found at $RESULTS_FILE"
    return
  fi

  # Extract summary information
  ELAPSED_TIME=$(jq -r '.elapsed_time' $RESULTS_FILE | awk '{printf "%.2f", $1}')
  INVOCATION_CMD=$(jq -r '.args.invocation_command' $RESULTS_FILE)
  TOTAL_MODELS=$(jq -r '.results | map(select(.unique_id | startswith("model") )) | length' $RESULTS_FILE)
  TOTAL_TESTS=$(jq -r '.results | map(select(.unique_id | startswith("test") )) | length' $RESULTS_FILE)
  TOTAL_SEEDS=$(jq -r '.results | map(select(.unique_id | startswith("seed") )) | length' $RESULTS_FILE)
  TOTAL_SNAPSHOTS=$(jq -r '.results | map(select(.unique_id | startswith("snapshot") )) | length' $RESULTS_FILE)

  # Base query to filter out operations
  BASE_QUERY='.results | map(select(.unique_id | startswith("operation") | not))'

  # Count successes, failures, passes, and errors
  SUCCESS_COUNT=$(get_status_count '.status == "success"' $RESULTS_FILE)
  PASS_COUNT=$(get_status_count '.status == "pass"' $RESULTS_FILE)
  FAILURE_COUNT=$(get_status_count '.status == "fail"' $RESULTS_FILE)
  ERROR_COUNT=$(get_status_count '.status == "error"' $RESULTS_FILE)

  if [[ $ERROR_COUNT -gt 0 || $FAILURE_COUNT -gt 0 ]]; then
    STEP_STATUS="error"
  else 
    STEP_STATUS="success"
  fi

  echo "\n### $FILE_TYPE Step: $(format_status "$STEP_STATUS")\n"

  # Print summary
  echo "<details><summary><b>DBT Run Summary for $FILE_TYPE</b></summary>\n"
  echo "- Elapsed Time: ${ELAPSED_TIME} seconds"
  echo "- Total Models: $TOTAL_MODELS"
  echo "- Total Tests: $TOTAL_TESTS"
  echo "- Total Seeds: $TOTAL_SEEDS"
  echo "- Total Snapshots: $TOTAL_SNAPSHOTS"
  echo "- Command:"
  echo "\`\`\`"
  echo "$INVOCATION_CMD"
  echo "\`\`\`"
  echo ""
  echo "\n</details>"

  # Conditionally print sections based on parameters
  if [[ "$PRINT_ERRORS" == "true" && ($ERROR_COUNT -gt 0 || $FAILURE_COUNT -gt 0)]]; then
    print_error_messages $RESULTS_FILE $((ERROR_COUNT + FAILURE_COUNT))
  fi

  if [[ "$PRINT_TABLE" == "true" ]]; then
    print_results_table $RESULTS_FILE
  fi

  if [[ "$PRINT_SLOWEST" == "true" ]]; then
    print_slowest_models $RESULTS_FILE
  fi
}

# Function to get count based on status condition
get_status_count() {
  local status_condition=$1
  local results_file=$2
  jq -r "$BASE_QUERY | map(select($status_condition)) | length" $results_file
}



# Function to format status with markdown
format_status() {
  local status_val=$1
  case $status_val in
    success) echo "✅ $status_val" ;;
    pass) echo "✅ $status_val" ;;
    error|fail) echo "❌ $status_val" ;;
    *) echo "$status_val" ;;
  esac
}

# Function to truncate model name
truncate_model_name() {
  local model=$1
  if [[ ${#model} -gt 48 ]]; then
    echo "${model:0:45}..."
  else
    echo "$model"
  fi
}

# Function to print error messages
print_error_messages() {
  local results_file=$1
  local error_count=$2

  echo "<details open><summary><b>Error Messages</b></summary>\n"

  if [[ $error_count -eq 0 ]]; then    
    echo "> ✅ No errors found."
  else 
    echo "> Found $error_count errors:\n"
    
    jq -r '.results[] | select((.status == "error" or .status == "fail") and (.unique_id | startswith("operation") | not)) | [
      (.unique_id | split(".") | .[2]),
      (.message // "No error message provided" | @json)
    ] | @tsv' $results_file | while IFS=$'\t' read -r model error_message; do
      model=$(truncate_model_name "$model")
      echo "#### ❌ Error in \`$model\`"
      echo "\`\`\`"
      echo "$error_message" | jq -r '.' | sed 's/\n/\n/g'
      echo "\`\`\`"
      echo ""
    done
  fi

  echo "\n</details>"
}

# Function to print results table
print_results_table() {
  local results_file=$1
  
  echo "<details><summary><b>Results Table</b></summary>\n"
  echo "| Model/Test | Status | Execution Time |"
  echo "|------------|--------|----------------|"

  jq -r '.results[] | select(.thread_id != "main" and (.unique_id | startswith("operation") | not)) | [
    (.unique_id | split(".") | .[2]),
    .status,
    (.execution_time | tostring)
  ] | @tsv' $results_file | while IFS=$'\t' read -r model status_val exec_time thread; do
    model=$(truncate_model_name "$model")
    status_formatted=$(format_status "$status_val")
    printf "| \`%s\` | %s | %.2f seconds |\n" "$model" "$status_formatted" "$exec_time"
  done

  echo "\n</details>"
}

# Function to print slowest models
print_slowest_models() {
  local results_file=$1
  
  echo ""
  echo "<details><summary><b>Top 5 Slowest Models/Tests</b></summary>\n"
  echo "| Model/Test | Status | Execution Time |"
  echo "|------------|--------|----------------|"
  
  jq -r '.results | map(select(.thread_id != "main" and (.unique_id | startswith("operation") | not))) | sort_by(.execution_time) | reverse | .[0:5] | .[] | [
    (.unique_id | split(".") | .[2]),
    .status,
    (.execution_time | tostring)
  ] | @tsv' $results_file | while IFS=$'\t' read -r model status_val exec_time; do
    model=$(truncate_model_name "$model")
    status_formatted=$(format_status "$status_val")
    printf "| \`%s\` | %s | %.2f seconds |\n" "$model" "$status_formatted" "$exec_time"
  done

  echo "\n</details>"
}

echo "This is an automated message relaying the output of the 🏗️🏭build_changes Job"
echo ""

# Process both results files
process_results_file "$CLONE_RESULTS_FILE" "Clone" "true" "true" "false"
process_results_file "$BUILD_RESULTS_FILE" "Build"