#!/bin/zsh
# public/dbt/target
# /Users/pempey/repos/analytics/transform/snowflake-dbt/target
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

  echo "\n=== Processing $FILE_TYPE Results ===\n"

  if [[ ! -f $RESULTS_FILE ]]; then
    echo "Warning: $FILE_TYPE results file not found at $RESULTS_FILE"
    return
  fi
  

  # Extract summary information
  ELAPSED_TIME=$(jq -r '.elapsed_time' $RESULTS_FILE)
  INVOCATION_CMD=$(jq -r '.args.invocation_command' $RESULTS_FILE)
  TOTAL_MODELS=$(jq -r '.results | map(select(.unique_id | startswith("operation") | not)) | length' $RESULTS_FILE)

  # Base query to filter out operations
  BASE_QUERY='.results | map(select(.unique_id | startswith("operation") | not))'

  # Count successes, failures, passes, and errors
  SUCCESS_COUNT=$(get_status_count '.status == "success"' $RESULTS_FILE)
  PASS_COUNT=$(get_status_count '.status == "pass"' $RESULTS_FILE)
  FAILURE_COUNT=$(get_status_count '(.failures > 0)' $RESULTS_FILE)
  ERROR_COUNT=$(get_status_count '.status == "error"' $RESULTS_FILE)

  # Print summary
  echo "=== DBT Run Summary for $FILE_TYPE ==="
  echo "Elapsed Time: ${ELAPSED_TIME}s"
  echo "Command: $INVOCATION_CMD"
  echo "Total Models: $TOTAL_MODELS"
  echo "Successes: $SUCCESS_COUNT"
  echo "Passes: $PASS_COUNT"
  echo "Failures: $FAILURE_COUNT"
  echo ""

  if [[ $ERROR_COUNT -gt 0 ]]; then
    print_error_messages $RESULTS_FILE $ERROR_COUNT
  else
    print_results_table $RESULTS_FILE
    print_slowest_models $RESULTS_FILE
    echo ""
    echo "=== Error Messages ==="
    echo "No errors found."
  fi
}

# Function to get count based on status condition
get_status_count() {
  local status_condition=$1
  local results_file=$2
  jq -r "$BASE_QUERY | map(select($status_condition)) | length" $results_file
}

# Function to format status with color
format_status() {
  local status_val=$1
  case $status_val in
    success) echo "\033[32m$status_val\033[0m" ;;
    pass) echo "\033[32m$status_val\033[0m" ;;
    error|fail) echo "\033[31m$status_val\033[0m" ;;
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
  
  echo "=== Error Messages ==="
  printf "Found %d errors:\n\n" $error_count
  
  jq -r '.results[] | select(.status == "error" and (.unique_id | startswith("operation") | not)) | [
    (.unique_id | split(".") | last),
    (.message // "No error message provided" | @json)
  ] | @tsv' $results_file | while IFS=$'\t' read -r model error_message; do
    model=$(truncate_model_name "$model")
    printf "\033[31m=== Error in %s ===\033[0m\n" "$model"
    echo "$error_message" | jq -r '.' | sed 's/\n/\n/g'
    printf "\n"
  done
}

# Function to print results table
print_results_table() {
  local results_file=$1
  
  echo "=== Results Table ==="
  printf "%-50s | %-10s | %-15s | %-10s\n" "Model/Test" "Status" "Execution Time" "Thread"
  printf "%s\n" "$(printf '=%.0s' {1..90})"

  jq -r '.results[] | select(.thread_id != "main" and (.unique_id | startswith("operation") | not)) | [
    (.unique_id | split(".") | last),
    .status,
    (.execution_time | tostring),
    .thread_id
  ] | @tsv' $results_file | while IFS=$'\t' read -r model status_val exec_time thread; do
    model=$(truncate_model_name "$model")
    status_formatted=$(format_status "$status_val")
    printf "%-50s | %-10b | %-15.3f | %-10s\n" "$model" "$status_formatted" "$exec_time" "$thread"
  done
}

# Function to print slowest models
print_slowest_models() {
  local results_file=$1
  
  echo ""
  echo "=== Top 5 Slowest Models/Tests ==="
  jq -r '.results | map(select(.thread_id != "main" and (.unique_id | startswith("operation") | not))) | sort_by(.execution_time) | reverse | .[0:5] | .[] | [
    (.unique_id | split(".") | last),
    .status,
    (.execution_time | tostring)
  ] | @tsv' $results_file | while IFS=$'\t' read -r model status_val exec_time; do
    model=$(truncate_model_name "$model")
    printf "%-50s | %-10s | %-15.3f seconds\n" "$model" "$status_val" "$exec_time"
  done
}

# Process both results files
process_results_file "$CLONE_RESULTS_FILE" "Clone"
process_results_file "$BUILD_RESULTS_FILE" "Build"