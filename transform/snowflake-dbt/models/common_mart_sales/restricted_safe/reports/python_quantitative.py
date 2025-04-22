## cleaning up to change comment sentiment for requests on behalf of customers to 0

import pandas as pd

# Load the data
file_path = '/Users/a.nelson/Documents/issue_comment_data_folder/180_days_with_sentiment.csv'
df = pd.read_csv(file_path, low_memory=False)

# Create the new column that flags notes containing both 'customer' and '~'
df['is_request_on_behalf_of_customer'] = (
    df['NOTE'].str.lower().str.contains('customer', na=False) & 
    df['NOTE'].str.contains('~', na=False)
)

# Show the head of the DataFrame
print(df.head())

# Update the sentiment for customer request comments and save back to file
print("\nUpdating sentiment for customer request comments...")

# Set roberta_compound to 0 for customer request comments
df.loc[df['is_request_on_behalf_of_customer'] == True, 'roberta_compound'] = 0

# If roberta_sentiment column exists, update it too
if 'roberta_sentiment' in df.columns:
    df.loc[df['is_request_on_behalf_of_customer'] == True, 'roberta_sentiment'] = 'neutral'

# Show statistics about the updates
customer_requests = df['is_request_on_behalf_of_customer'].sum()
print(f"Updated sentiment for {customer_requests} customer request comments")
print(f"Percentage of comments updated: {customer_requests/len(df)*100:.2f}%")

# Save the updated dataframe back to the original file
file_path = '/Users/a.nelson/Documents/issue_comment_data_folder/180_days_with_sentiment.csv'
df.to_csv(file_path, index=False)
print(f"Updated data saved back to {file_path}")

# Show a few examples of the updated records
if customer_requests > 0:
    print("\nExamples of updated records:")
    examples = df[df['is_request_on_behalf_of_customer'] == True].head(3)
    for i, (_, row) in enumerate(examples.iterrows(), 1):
        print(f"\nExample {i}:")
        print(f"NOTE: {row['NOTE'][:100]}...")
        print(f"is_request_on_behalf_of_customer: {row['is_request_on_behalf_of_customer']}")
        print(f"roberta_compound: {row['roberta_compound']}")
        if 'roberta_sentiment' in df.columns:
            print(f"roberta_sentiment: {row['roberta_sentiment']}")

## ========
# Clean Duplicates

## =========
import pandas as pd

# Load the data
print("Loading data...")
file_path = '/Users/a.nelson/Documents/issue_comment_data_folder/180_days_with_sentiment.csv'
df = pd.read_csv(file_path, low_memory=False)

# Print original shape
print(f"Original dataset shape: {df.shape}")

# Convert NOTE_UPDATED_AT to datetime
df['NOTE_UPDATED_AT'] = pd.to_datetime(df['NOTE_UPDATED_AT'], errors='coerce')

# Count duplicates
duplicate_count = df.duplicated(subset=['NOTE'], keep=False).sum()
print(f"Number of duplicate comments: {duplicate_count}")

# Sort by NOTE_UPDATED_AT (descending) and keep the first occurrence of each NOTE
df = df.sort_values('NOTE_UPDATED_AT', ascending=False)
df = df.drop_duplicates(subset=['NOTE'], keep='first')

# Print new shape
print(f"Dataset shape after removing duplicates: {df.shape}")

# Save the cleaned data
output_path = '/Users/a.nelson/Documents/issue_comment_data_folder/180_days_with_sentiment_cleaned.csv'
df.to_csv(output_path, index=False)
print(f"Cleaned data saved to: {output_path}")




## ========
# Basic stats

## =========
# Some basic analyses
# Basic GitLab Issues Analysis - Part 1: Data Loading and Basic Distributions
import pandas as pd
import numpy as np
import matplotlib.pyplot as plt
import seaborn as sns
import json
from collections import Counter

# Set plotting style
plt.style.use('ggplot')
sns.set(style="whitegrid")

# 1. Load the data
print("Loading data...")
df = pd.read_csv('/Users/a.nelson/Documents/issue_comment_data_folder/180_days_with_sentiment.csv', low_memory=False)

# After loading the data, create two separate dataframes:
# 1. A comment-level dataframe (what you already have)
# 2. An issue-level dataframe (with unique issues)

# Create issue-level dataframe with unique issues
issue_df = df.drop_duplicates(subset=['ISSUE_ID'])
print(f"Dataset shape (all comments): {df.shape}")
print(f"Dataset shape (unique issues): {issue_df.shape}")

# 2. Basic dataset info
print(f"Number of columns: {len(df.columns)}")

# 3. Check for missing values in key columns
key_columns = ['ISSUE_ID', 'ISSUE_EPIC_TITLE', 'ISSUE_EPIC_CREATED_AT', 'PRODUCT_GROUP', 'CRM_ACCOUNT_NAME']
missing_values = {col: df[col].isna().sum() for col in key_columns if col in df.columns}
print("\nMissing values in key columns:")
for col, count in missing_values.items():
    print(f"- {col}: {count} ({count/len(df):.1%})")

# 4. Basic counts - these are already counting unique values
print("\nBasic counts:")
print(f"Number of unique issues: {df['ISSUE_ID'].nunique() if 'ISSUE_ID' in df.columns else 'N/A'}")
print(f"Number of unique epics: {df['EPIC_ID'].nunique() if 'EPIC_ID' in df.columns else 'N/A'}")
print(f"Number of unique customers: {df['CRM_ACCOUNT_NAME'].nunique() if 'CRM_ACCOUNT_NAME' in df.columns else 'N/A'}")
print(f"Number of unique notes/comments: {df['NOTE_ID'].nunique() if 'NOTE_ID' in df.columns else 'N/A'}")

# 5. Convert date columns for temporal analysis
if 'ISSUE_EPIC_CREATED_AT' in df.columns:
    issue_df['ISSUE_EPIC_CREATED_AT'] = pd.to_datetime(issue_df['ISSUE_EPIC_CREATED_AT'], errors='coerce')
    print(f"\nDate range: {issue_df['ISSUE_EPIC_CREATED_AT'].min()} to {issue_df['ISSUE_EPIC_CREATED_AT'].max()}")
    
    # Create month column for grouping
    issue_df['created_month'] = issue_df['ISSUE_EPIC_CREATED_AT'].dt.to_period('M')
    
    # Count UNIQUE issues by month (using issue_df)
    monthly_issues = issue_df.groupby('created_month').size()
    
    plt.figure(figsize=(12, 6))
    monthly_issues.plot(kind='line', marker='o')
    plt.title('Unique Issues Created by Month')
    plt.xlabel('Month')
    plt.ylabel('Number of Issues')
    plt.tight_layout()
    plt.show()
    
    # Also analyze comments by month if NOTE_CREATED_AT exists
    if 'NOTE_CREATED_AT' in df.columns:
        df['NOTE_CREATED_AT'] = pd.to_datetime(df['NOTE_CREATED_AT'], errors='coerce')
        df['note_month'] = df['NOTE_CREATED_AT'].dt.to_period('M')
        monthly_comments = df.groupby('note_month').size()
        
        plt.figure(figsize=(12, 6))
        monthly_comments.plot(kind='line', marker='o')
        plt.title('Comments by Month')
        plt.xlabel('Month')
        plt.ylabel('Number of Comments')
        plt.tight_layout()
        plt.show()

# 6. Distribution of issues by product group (use issue_df for unique issues)
if 'PRODUCT_GROUP' in df.columns:
    product_counts = issue_df['PRODUCT_GROUP'].value_counts().head(15)
    
    plt.figure(figsize=(12, 8))
    product_counts.plot(kind='barh')
    plt.title('Top 15 Product Groups by Unique Issue Count')
    plt.xlabel('Number of Unique Issues')
    plt.tight_layout()
    plt.show()
    
    # Also show comment distribution by product group
    comment_product_counts = df['PRODUCT_GROUP'].value_counts().head(15)
    
    plt.figure(figsize=(12, 8))
    comment_product_counts.plot(kind='barh')
    plt.title('Top 15 Product Groups by Comment Count')
    plt.xlabel('Number of Comments')
    plt.tight_layout()
    plt.show()

# 7. Distribution of issues by state (use issue_df for unique issues)
if 'ISSUE_EPIC_STATE_NAME' in df.columns:
    state_counts = issue_df['ISSUE_EPIC_STATE_NAME'].value_counts()
    
    plt.figure(figsize=(10, 6))
    state_counts.plot(kind='pie', autopct='%1.1f%%')
    plt.title('Unique Issues by State')
    plt.ylabel('')
    plt.tight_layout()
    plt.show()

# 8. Distribution by customer segment (use issue_df for unique issues)
if 'PARENT_CRM_ACCOUNT_SALES_SEGMENT' in df.columns:
    segment_counts = issue_df['PARENT_CRM_ACCOUNT_SALES_SEGMENT'].value_counts()
    
    plt.figure(figsize=(10, 6))
    segment_counts.plot(kind='bar')
    plt.title('Unique Issues by Customer Segment')
    plt.xlabel('Segment')
    plt.ylabel('Number of Unique Issues')
    plt.tight_layout()
    plt.show()

# 9. Upvote distribution (use issue_df for unique issues)
if 'UPVOTE_COUNT' in df.columns:
    plt.figure(figsize=(10, 6))
    sns.histplot(issue_df['UPVOTE_COUNT'].dropna(), bins=20, kde=True)
    plt.title('Distribution of Upvotes (Unique Issues)')
    plt.xlabel('Upvote Count')
    plt.ylabel('Frequency')
    plt.tight_layout()
    plt.show()
    
    # Top upvoted issues (using issue_df to avoid duplicates)
    top_upvoted = issue_df.nlargest(10, 'UPVOTE_COUNT')
    print("\nTop 10 most upvoted issues:")
    for _, row in top_upvoted.iterrows():
        print(f"- {row['ISSUE_EPIC_TITLE']} ({row['UPVOTE_COUNT']} upvotes)")

# 10. SENTIMENT ANALYSIS
print("\n--- Sentiment Analysis ---")

# Check if sentiment columns exist
sentiment_cols = ['roberta_sentiment', 'roberta_compound']
if all(col in df.columns for col in sentiment_cols):
    # Overall sentiment distribution (comment level)
    sentiment_counts = df['roberta_sentiment'].value_counts()
    print("\nComment Sentiment Distribution:")
    for sentiment, count in sentiment_counts.items():
        print(f"- {sentiment}: {count} ({count/len(df):.1%})")
    
    plt.figure(figsize=(10, 6))
    sns.countplot(x='roberta_sentiment', data=df, palette={"positive": "green", "neutral": "gray", "negative": "red"})
    plt.title('Comment Sentiment Distribution')
    plt.xlabel('Sentiment')
    plt.ylabel('Count')
    plt.tight_layout()
    plt.show()
    
    # Compound score distribution (comment level)
    plt.figure(figsize=(10, 6))
    sns.histplot(df['roberta_compound'].dropna(), bins=30, kde=True)
    plt.axvline(x=0.05, color='g', linestyle='--', label='Positive Threshold')
    plt.axvline(x=-0.05, color='r', linestyle='--', label='Negative Threshold')
    plt.title('Distribution of Comment Sentiment Compound Scores')
    plt.xlabel('Compound Score')
    plt.ylabel('Frequency')
    plt.legend()
    plt.tight_layout()
    plt.show()
    
    # Calculate average sentiment per issue
    issue_sentiment = df.groupby('ISSUE_ID')['roberta_compound'].mean().reset_index()
    issue_df = issue_df.merge(issue_sentiment, on='ISSUE_ID', how='left', suffixes=('', '_avg'))
    
    # Issue-level sentiment distribution
    plt.figure(figsize=(10, 6))
    sns.histplot(issue_df['roberta_compound_avg'].dropna(), bins=30, kde=True)
    plt.axvline(x=0.05, color='g', linestyle='--', label='Positive Threshold')
    plt.axvline(x=-0.05, color='r', linestyle='--', label='Negative Threshold')
    plt.title('Distribution of Issue-Level Sentiment Scores (Avg of Comments)')
    plt.xlabel('Average Compound Score')
    plt.ylabel('Frequency')
    plt.legend()
    plt.tight_layout()
    plt.show()
    
    # Sentiment by Product Group (comment level)
    if 'PRODUCT_GROUP' in df.columns:
        # Get top 10 product groups by count
        top_products = issue_df['PRODUCT_GROUP'].value_counts().head(10).index
        
        # Filter to those products
        product_sentiment = df[df['PRODUCT_GROUP'].isin(top_products)]
        
        # Create a crosstab
        sentiment_by_product = pd.crosstab(
            product_sentiment['PRODUCT_GROUP'], 
            product_sentiment['roberta_sentiment'],
            normalize='index'
        ) * 100  # Convert to percentages
        
        plt.figure(figsize=(14, 8))
        sentiment_by_product.plot(kind='bar', stacked=True, 
                                 color={"positive": "green", "neutral": "gray", "negative": "red"})
        plt.title('Comment Sentiment Distribution by Product Group')
        plt.xlabel('Product Group')
        plt.ylabel('Percentage')
        plt.legend(title='Sentiment')
        plt.xticks(rotation=45, ha='right')
        plt.tight_layout()
        plt.show()
        
        # Average sentiment score by product group (issue level)
        issue_product_sentiment = issue_df.groupby('PRODUCT_GROUP')['roberta_compound_avg'].mean().sort_values()
        
        plt.figure(figsize=(14, 8))
        issue_product_sentiment.plot(kind='barh')
        plt.axvline(x=0, color='k', linestyle='--')
        plt.title('Average Issue-Level Sentiment Score by Product Group')
        plt.xlabel('Average Compound Score')
        plt.tight_layout()
        plt.show()
    
    # Sentiment by Customer Segment (issue level)
    if 'PARENT_CRM_ACCOUNT_SALES_SEGMENT' in df.columns:
        # Create issue-level sentiment categories
        issue_df['sentiment_category'] = pd.cut(
            issue_df['roberta_compound_avg'], 
            bins=[-1, -0.05, 0.05, 1], 
            labels=['negative', 'neutral', 'positive']
        )
        
        segment_sentiment = pd.crosstab(
            issue_df['PARENT_CRM_ACCOUNT_SALES_SEGMENT'], 
            issue_df['sentiment_category'],
            normalize='index'
        ) * 100
        
        plt.figure(figsize=(12, 6))
        segment_sentiment.plot(kind='bar', stacked=True,
                              color={"positive": "green", "neutral": "gray", "negative": "red"})
        plt.title('Issue-Level Sentiment Distribution by Customer Segment')
        plt.xlabel('Customer Segment')
        plt.ylabel('Percentage')
        plt.legend(title='Sentiment')
        plt.tight_layout()
        plt.show()
    
    # Sentiment over time (comment level)
    if 'NOTE_CREATED_AT' in df.columns:
        # Already converted to datetime above
        
        # Calculate monthly sentiment
        monthly_sentiment = df.groupby('note_month')['roberta_compound'].mean()
        
        plt.figure(figsize=(14, 6))
        monthly_sentiment.plot(kind='line', marker='o')
        plt.axhline(y=0, color='k', linestyle='--', alpha=0.3)
        plt.title('Average Comment Sentiment Score by Month')
        plt.xlabel('Month')
        plt.ylabel('Average Compound Score')
        plt.tight_layout()
        plt.show()
        
        # Stacked area chart of sentiment categories over time
        sentiment_time = pd.crosstab(
            df['note_month'], 
            df['roberta_sentiment'],
            normalize='index'
        ) * 100
        
        plt.figure(figsize=(14, 6))
        sentiment_time.plot(kind='area', stacked=True,
                           color={"positive": "green", "neutral": "gray", "negative": "red"})
        plt.title('Comment Sentiment Distribution Over Time')
        plt.xlabel('Month')
        plt.ylabel('Percentage')
        plt.legend(title='Sentiment')
        plt.tight_layout()
        plt.show()
        
        # Issue-level sentiment over time
        # Group by issue creation month
        issue_monthly_sentiment = issue_df.groupby('created_month')['roberta_compound_avg'].mean()
        
        plt.figure(figsize=(14, 6))
        issue_monthly_sentiment.plot(kind='line', marker='o')
        plt.axhline(y=0, color='k', linestyle='--', alpha=0.3)
        plt.title('Average Issue-Level Sentiment Score by Creation Month')
        plt.xlabel('Month')
        plt.ylabel('Average Compound Score')
        plt.tight_layout()
        plt.show()
    
    # Correlation between sentiment and upvotes (issue level)
    if 'UPVOTE_COUNT' in df.columns:
        plt.figure(figsize=(10, 6))
        plt.scatter(issue_df['roberta_compound_avg'], issue_df['UPVOTE_COUNT'], alpha=0.5)
        plt.title('Issue-Level Sentiment Score vs. Upvotes')
        plt.xlabel('Average Sentiment Compound Score')
        plt.ylabel('Upvote Count')
        plt.grid(True, alpha=0.3)
        plt.tight_layout()
        plt.show()
        
        # Calculate correlation
        corr = issue_df['roberta_compound_avg'].corr(issue_df['UPVOTE_COUNT'])
        print(f"\nCorrelation between issue-level sentiment and upvotes: {corr:.3f}")
    
    # Most positive and negative comments (comment level)
    if 'NOTE' in df.columns:
        # Most positive comments
        most_positive = df.nlargest(5, 'roberta_compound')
        print("\nTop 5 Most Positive Comments:")
        for i, (_, row) in enumerate(most_positive.iterrows(), 1):
            note_preview = str(row['NOTE'])[:100] + '...' if len(str(row['NOTE'])) > 100 else str(row['NOTE'])
            print(f"{i}. Score: {row['roberta_compound']:.3f} - {note_preview}")
        
        # Most negative comments
        most_negative = df.nsmallest(5, 'roberta_compound')
        print("\nTop 5 Most Negative Comments:")
        for i, (_, row) in enumerate(most_negative.iterrows(), 1):
            note_preview = str(row['NOTE'])[:100] + '...' if len(str(row['NOTE'])) > 100 else str(row['NOTE'])
            print(f"{i}. Score: {row['roberta_compound']:.3f} - {note_preview}")
else:
    print("Sentiment columns not found in the dataset")

# 11. CUSTOMER REQUEST ANALYSIS
print("\n--- Customer Request Analysis ---")

# Basic statistics
customer_request_count = df['is_request_on_behalf_of_customer'].sum()
print(f"Total comments on behalf of customers: {customer_request_count}")
print(f"Percentage of all comments: {customer_request_count/len(df):.2%}")

# Count unique issues with customer requests
issues_with_requests = df[df['is_request_on_behalf_of_customer']]['ISSUE_ID'].nunique()
print(f"Number of unique issues with customer requests: {issues_with_requests}")
print(f"Percentage of all issues: {issues_with_requests/issue_df.shape[0]:.2%}")

# Add a flag to issue_df indicating if the issue has any customer requests
issue_has_request = df[df['is_request_on_behalf_of_customer']].groupby('ISSUE_ID').size().reset_index()
issue_has_request.columns = ['ISSUE_ID', 'customer_request_count']
issue_df = issue_df.merge(issue_has_request, on='ISSUE_ID', how='left')
issue_df['customer_request_count'] = issue_df['customer_request_count'].fillna(0)
issue_df['has_customer_request'] = issue_df['customer_request_count'] > 0

# Distribution of customer requests per issue (for issues that have at least one)
requests_per_issue = issue_df[issue_df['has_customer_request']]['customer_request_count']
plt.figure(figsize=(10, 6))
sns.histplot(requests_per_issue, bins=20, kde=True)
plt.title('Distribution of Customer Requests per Issue')
plt.xlabel('Number of Customer Request Comments')
plt.ylabel('Frequency')
plt.tight_layout()
plt.show()

# Top issues with most customer requests
top_customer_issues = issue_df.nlargest(10, 'customer_request_count')
print("\nTop 10 issues with most customer request comments:")
for _, row in top_customer_issues.iterrows():
    print(f"- {row['ISSUE_EPIC_TITLE']} ({int(row['customer_request_count'])} customer requests)")

# Product groups with most customer requests (issue level)
if 'PRODUCT_GROUP' in issue_df.columns:
    product_request_counts = issue_df.groupby('PRODUCT_GROUP')['has_customer_request'].sum().sort_values(ascending=False).head(15)
    
    plt.figure(figsize=(12, 8))
    product_request_counts.plot(kind='barh')
    plt.title('Top 15 Product Groups by Issues with Customer Requests')
    plt.xlabel('Number of Issues with Customer Requests')
    plt.tight_layout()
    plt.show()
    
    # Percentage of issues with customer requests by product group
    product_request_pct = issue_df.groupby('PRODUCT_GROUP').agg(
        total_issues=('ISSUE_ID', 'count'),
        issues_with_requests=('has_customer_request', 'sum')
    )
    product_request_pct['request_percentage'] = product_request_pct['issues_with_requests'] / product_request_pct['total_issues'] * 100
    product_request_pct = product_request_pct.sort_values('request_percentage', ascending=False)
    
    plt.figure(figsize=(12, 8))
    product_request_pct.head(15)['request_percentage'].plot(kind='barh')
    plt.title('Top 15 Product Groups by Percentage of Issues with Customer Requests')
    plt.xlabel('Percentage of Issues with Customer Requests')
    plt.tight_layout()
    plt.show()

# Customer segment analysis for customer requests
if 'PARENT_CRM_ACCOUNT_SALES_SEGMENT' in issue_df.columns:
    segment_request_pct = issue_df.groupby('PARENT_CRM_ACCOUNT_SALES_SEGMENT').agg(
        total_issues=('ISSUE_ID', 'count'),
        issues_with_requests=('has_customer_request', 'sum')
    )
    segment_request_pct['request_percentage'] = segment_request_pct['issues_with_requests'] / segment_request_pct['total_issues'] * 100
    
    plt.figure(figsize=(10, 6))
    segment_request_pct['request_percentage'].plot(kind='bar')
    plt.title('Percentage of Issues with Customer Requests by Customer Segment')
    plt.xlabel('Customer Segment')
    plt.ylabel('Percentage')
    plt.tight_layout()
    plt.show()

# Sentiment analysis of issues with customer requests vs. without
plt.figure(figsize=(10, 6))
sns.boxplot(x='has_customer_request', y='roberta_compound_avg', data=issue_df)
plt.title('Sentiment Distribution: Issues With vs. Without Customer Requests')
plt.xlabel('Has Customer Request')
plt.ylabel('Average Sentiment Score')
plt.tight_layout()
plt.show()

# Upvotes analysis for issues with customer requests vs. without
if 'UPVOTE_COUNT' in issue_df.columns:
    plt.figure(figsize=(10, 6))
    sns.boxplot(x='has_customer_request', y='UPVOTE_COUNT', data=issue_df)
    plt.title('Upvote Distribution: Issues With vs. Without Customer Requests')
    plt.xlabel('Has Customer Request')
    plt.ylabel('Upvote Count')
    plt.tight_layout()
    plt.show()
    
    # Average upvotes
    avg_upvotes_with = issue_df[issue_df['has_customer_request']]['UPVOTE_COUNT'].mean()
    avg_upvotes_without = issue_df[~issue_df['has_customer_request']]['UPVOTE_COUNT'].mean()
    print(f"\nAverage upvotes for issues with customer requests: {avg_upvotes_with:.1f}")
    print(f"Average upvotes for issues without customer requests: {avg_upvotes_without:.1f}")

# Examples of customer request comments
print("\nExamples of customer request comments:")
examples = df[df['is_request_on_behalf_of_customer']].sample(min(5, customer_request_count))
for i, (_, row) in enumerate(examples.iterrows(), 1):
    print(f"\nExample {i} (Issue: {row['ISSUE_EPIC_TITLE']}):")
    note_preview = str(row['NOTE'])[:150] + '...' if len(str(row['NOTE'])) > 150 else str(row['NOTE'])
    print(note_preview)

print("\nAnalysis complete!")