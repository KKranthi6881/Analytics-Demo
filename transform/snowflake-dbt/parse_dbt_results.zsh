#!/bin/zsh
# public/dbt/target
RESULTS_PATH=/Users/pempey/repos/analytics/transform/snowflake-dbt/target
#RESULTS_PATH=public/dbt/target
BUILD_RESULTS_FILE=$RESULTS_PATH/build_results.json
CLONE_RESULTS_FILE=$RESULTS_PATH/clone_results.json

# Initialize output message variable
OUTPUT_MESSAGE=""

# Append to output message function
append_message() {
  OUTPUT_MESSAGE+="$1\n"
}

# Check if jq is installed
if ! command -v jq &> /dev/null; then
  append_message "Error: jq is required but not installed. Please install jq first."
  echo "$OUTPUT_MESSAGE"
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
    append_message "> ⚠️ Warning: $FILE_TYPE results file not found at $RESULTS_FILE"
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

  append_message "\n### $FILE_TYPE Step: $(format_status "$STEP_STATUS")"

  # Print summary
  append_message "<details><summary><b>DBT Run Summary for $FILE_TYPE</b></summary>\n"
  append_message "- Elapsed Time: ${ELAPSED_TIME} seconds"
  append_message "- Total Models: $TOTAL_MODELS"
  append_message "- Total Tests: $TOTAL_TESTS"
  append_message "- Total Seeds: $TOTAL_SEEDS"
  append_message "- Total Snapshots: $TOTAL_SNAPSHOTS"
  append_message "- Command:"
  append_message "\`\`\`"
  append_message "$INVOCATION_CMD"
  append_message "\`\`\`"
  append_message ""
  append_message "\n</details>"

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

  append_message "<details open><summary><b>Error Messages</b></summary>"

  if [[ $error_count -eq 0 ]]; then    
    append_message "\n> ✅ No errors found."
  else 
    append_message "\n> Found $error_count errors:"
    
    jq -r '.results[] | select((.status == "error" or .status == "fail") and (.unique_id | startswith("operation") | not)) | [
      (.unique_id | split(".") | .[2]),
      (.message // "No error message provided" | @json)
    ] | @tsv' $results_file | while IFS=$'\t' read -r model error_message; do
      model=$(truncate_model_name "$model")
      formatted_line=$(echo "$error_message" | jq -r '.' | sed 's/\n/\n/g')
      append_message "\n#### ❌ Error in \`$model\`"
      append_message "\`\`\`"
      append_message "$formatted_line"
      append_message "\`\`\`"
      append_message ""
    done
  fi

  append_message "\n</details>"
}

# Function to print results table
print_results_table() {
  local results_file=$1
  
  append_message "<details><summary><b>Results Table</b></summary>\n"
  append_message "| Model/Test | Status | Execution Time |"
  append_message "|------------|--------|----------------|"

  jq -r '.results[] | select(.thread_id != "main" and (.unique_id | startswith("operation") | not)) | [
    (.unique_id | split(".") | .[2]),
    .status,
    (.execution_time | tostring)
  ] | @tsv' $results_file | while IFS=$'\t' read -r model status_val exec_time thread; do
    model=$(truncate_model_name "$model")
    status_formatted=$(format_status "$status_val")
    formatted_line=$(printf "| \`%s\` | %s | %.2f seconds |\n" "$model" "$status_formatted" "$exec_time")
    append_message "$formatted_line"
  done

  append_message "\n</details>"
}

# Function to print slowest models
print_slowest_models() {
  local results_file=$1
  local time_threshold=3600  # 1 hour in seconds

  append_message "<details><summary><b>Models/Tests Taking Over 1 Hour</b></summary>\n"

  # Check if any models were found
  if [[ $(jq --arg threshold "$time_threshold" '.results | map(select(.execution_time > ($threshold | tonumber))) | length' $results_file) -eq 0 ]]; then
    append_message "No models/tests took longer than 1 hour to execute."
  else  
    
    append_message "| Model/Test | Status | Execution Time |"
    append_message "|------------|--------|----------------|"
    
    # Modified jq query to filter for models with execution_time > time_threshold seconds
    jq -r --arg threshold "$time_threshold" '.results | map(select(.thread_id != "main" and (.unique_id | startswith("operation") | not) and .execution_time > ($threshold | tonumber))) | sort_by(.execution_time) | reverse | .[] | [
      (.unique_id | split(".") | .[2]),
      .status,
      (.execution_time | tostring)
    ] | @tsv' $results_file | while IFS=$'\t' read -r model status_val exec_time; do
      model=$(truncate_model_name "$model")
      status_formatted=$(format_status "$status_val")
      formatted_line=$(printf "| \`%s\` | %s | %.2f seconds |\n" "$model" "$status_formatted" "$exec_time")
      append_message "$formatted_line"
    done

  fi

  append_message "\n</details>"
}

append_message "This is an automated message relaying the output of the 🏗️🏭build_changes Job"
append_message ""

# Process both results files
process_results_file "$CLONE_RESULTS_FILE" "Clone" "true" "true" "false"
process_results_file "$BUILD_RESULTS_FILE" "Build"

# Print the final accumulated message
echo "$OUTPUT_MESSAGE"
