## Compare 200 between the 3
import pandas as pd
import matplotlib.pyplot as plt
import seaborn as sns
import nltk
from nltk.sentiment.vader import SentimentIntensityAnalyzer
from transformers import pipeline
import torch
import numpy as np

# Download VADER lexicon
nltk.download('vader_lexicon', quiet=True)

# Check if CUDA is available and set device accordingly
device = 0 if torch.cuda.is_available() else -1
print(f"Device set to use {'cuda' if device == 0 else 'cpu'}")

# Initialize both sentiment analyzers
# 1. RoBERTa
roberta_analyzer = pipeline(
    "sentiment-analysis",
    model="cardiffnlp/twitter-roberta-base-sentiment",
    device=device,
    max_length=512,
    truncation=True
)

# 2. VADER
vader_analyzer = SentimentIntensityAnalyzer()

# Load your data - using the new file with 200 rows
file_path = '/Users/a.nelson/Documents/issue_comment_data_folder/200_comment_test.csv'
df = pd.read_csv(file_path, low_memory=False)

# Use all 200 rows
df_sample = df.copy()

# Print basic info
print(f"Dataset shape: {df_sample.shape}")
print("Available columns:")
print(df_sample.columns.tolist())

# Identify the comment column and sentiment score column
note_col = 'NOTE'  # As specified in the prompt
snowflake_sentiment_col = 'SENTIMENT_SCORE'  # As specified in the prompt

# Verify columns exist
if note_col not in df_sample.columns:
    raise ValueError(f"Column '{note_col}' not found in the CSV file")
if snowflake_sentiment_col not in df_sample.columns:
    raise ValueError(f"Column '{snowflake_sentiment_col}' not found in the CSV file")

print(f"Using column '{note_col}' for comment analysis")
print(f"Using column '{snowflake_sentiment_col}' for Snowflake sentiment")

# Function to analyze with RoBERTa
def analyze_with_roberta(text):
    if not isinstance(text, str) or pd.isna(text):
        return None, None, None, None, None
    
    try:
        # Truncate text if needed
        result = roberta_analyzer(text[:10000])[0]
        
        label = result['label']
        score = result['score']
        
        if label == 'LABEL_0':  # Negative
            compound_score = -score
        elif label == 'LABEL_1':  # Neutral
            compound_score = 0.0
        elif label == 'LABEL_2':  # Positive
            compound_score = score
        
        sentiment = 'positive' if compound_score >= 0.05 else ('negative' if compound_score <= -0.05 else 'neutral')
        
        return compound_score, 1.0 if label == 'LABEL_2' else 0.0, 1.0 if label == 'LABEL_0' else 0.0, 1.0 if label == 'LABEL_1' else 0.0, sentiment
    except Exception as e:
        print(f"Error analyzing with RoBERTa: {e}")
        return None, None, None, None, None

# Function to analyze with VADER
def analyze_with_vader(text):
    if not isinstance(text, str) or pd.isna(text):
        return None, None, None, None, None
    
    try:
        scores = vader_analyzer.polarity_scores(text)
        compound = scores['compound']
        sentiment = 'positive' if compound >= 0.05 else ('negative' if compound <= -0.05 else 'neutral')
        
        return compound, scores['pos'], scores['neg'], scores['neu'], sentiment
    except Exception as e:
        print(f"Error analyzing with VADER: {e}")
        return None, None, None, None, None

# Add Snowflake sentiment category using same thresholds
df_sample['snowflake_sentiment'] = df_sample[snowflake_sentiment_col].apply(
    lambda score: 'positive' if score >= 0.05 else ('negative' if score <= -0.05 else 'neutral')
    if pd.notnull(score) else None
)

# Process each comment
for i, row in df_sample.iterrows():
    text = row[note_col]
    
    # RoBERTa analysis
    roberta_compound, roberta_pos, roberta_neg, roberta_neu, roberta_sentiment = analyze_with_roberta(text)
    df_sample.loc[i, 'roberta_compound'] = roberta_compound
    df_sample.loc[i, 'roberta_positive'] = roberta_pos
    df_sample.loc[i, 'roberta_negative'] = roberta_neg
    df_sample.loc[i, 'roberta_neutral'] = roberta_neu
    df_sample.loc[i, 'roberta_sentiment'] = roberta_sentiment
    
    # VADER analysis
    vader_compound, vader_pos, vader_neg, vader_neu, vader_sentiment = analyze_with_vader(text)
    df_sample.loc[i, 'vader_compound'] = vader_compound
    df_sample.loc[i, 'vader_positive'] = vader_pos
    df_sample.loc[i, 'vader_negative'] = vader_neg
    df_sample.loc[i, 'vader_neutral'] = vader_neu
    df_sample.loc[i, 'vader_sentiment'] = vader_sentiment
    
    # Print progress
    if (i + 1) % 20 == 0:
        print(f"Processed {i + 1}/{len(df_sample)} comments")

# Display summary statistics
print("\nSentiment Analysis Results:")
print(f"Total comments analyzed: {len(df_sample)}")

# Snowflake results
snowflake_counts = df_sample['snowflake_sentiment'].value_counts()
print("\nSnowflake Results:")
print(f"Positive comments: {snowflake_counts.get('positive', 0)}")
print(f"Negative comments: {snowflake_counts.get('negative', 0)}")
print(f"Neutral comments: {snowflake_counts.get('neutral', 0)}")

# RoBERTa results
roberta_counts = df_sample['roberta_sentiment'].value_counts()
print("\nRoBERTa Results:")
print(f"Positive comments: {roberta_counts.get('positive', 0)}")
print(f"Negative comments: {roberta_counts.get('negative', 0)}")
print(f"Neutral comments: {roberta_counts.get('neutral', 0)}")

# VADER results
vader_counts = df_sample['vader_sentiment'].value_counts()
print("\nVADER Results:")
print(f"Positive comments: {vader_counts.get('positive', 0)}")
print(f"Negative comments: {vader_counts.get('negative', 0)}")
print(f"Neutral comments: {vader_counts.get('neutral', 0)}")

# Compare agreement between models
df_sample['vader_roberta_agree'] = df_sample['roberta_sentiment'] == df_sample['vader_sentiment']
df_sample['vader_snowflake_agree'] = df_sample['vader_sentiment'] == df_sample['snowflake_sentiment']
df_sample['roberta_snowflake_agree'] = df_sample['roberta_sentiment'] == df_sample['snowflake_sentiment']
df_sample['all_agree'] = (df_sample['vader_sentiment'] == df_sample['roberta_sentiment']) & (df_sample['roberta_sentiment'] == df_sample['snowflake_sentiment'])

# Calculate agreement percentages
vader_roberta_pct = df_sample['vader_roberta_agree'].mean() * 100
vader_snowflake_pct = df_sample['vader_snowflake_agree'].mean() * 100
roberta_snowflake_pct = df_sample['roberta_snowflake_agree'].mean() * 100
all_agree_pct = df_sample['all_agree'].mean() * 100

print("\nModel Agreement:")
print(f"VADER-RoBERTa agreement: {vader_roberta_pct:.1f}%")
print(f"VADER-Snowflake agreement: {vader_snowflake_pct:.1f}%")
print(f"RoBERTa-Snowflake agreement: {roberta_snowflake_pct:.1f}%")
print(f"All three models agree: {all_agree_pct:.1f}%")

# Create visualizations
# 1. Sentiment distribution comparison
plt.figure(figsize=(15, 5))

plt.subplot(1, 3, 1)
sns.countplot(x='snowflake_sentiment', data=df_sample, palette="viridis")
plt.title('Snowflake Sentiment Distribution')
plt.ylabel('Count')

plt.subplot(1, 3, 2)
sns.countplot(x='roberta_sentiment', data=df_sample, palette="viridis")
plt.title('RoBERTa Sentiment Distribution')
plt.ylabel('Count')

plt.subplot(1, 3, 3)
sns.countplot(x='vader_sentiment', data=df_sample, palette="viridis")
plt.title('VADER Sentiment Distribution')
plt.ylabel('Count')

plt.tight_layout()
plt.show()

# 2. Compound score comparison
plt.figure(figsize=(15, 5))

plt.subplot(1, 3, 1)
plt.hist(df_sample[snowflake_sentiment_col].dropna(), bins=20, alpha=0.7)
plt.title('Snowflake Sentiment Scores')
plt.xlabel('Sentiment Score')
plt.axvline(x=0.05, color='g', linestyle='--')
plt.axvline(x=-0.05, color='r', linestyle='--')

plt.subplot(1, 3, 2)
plt.hist(df_sample['roberta_compound'].dropna(), bins=20, alpha=0.7)
plt.title('RoBERTa Compound Scores')
plt.xlabel('Compound Score')
plt.axvline(x=0.05, color='g', linestyle='--')
plt.axvline(x=-0.05, color='r', linestyle='--')

plt.subplot(1, 3, 3)
plt.hist(df_sample['vader_compound'].dropna(), bins=20, alpha=0.7)
plt.title('VADER Compound Scores')
plt.xlabel('Compound Score')
plt.axvline(x=0.05, color='g', linestyle='--')
plt.axvline(x=-0.05, color='r', linestyle='--')

plt.tight_layout()
plt.show()

# 3. Scatter plot matrix comparing all three models
plt.figure(figsize=(15, 15))

# VADER vs RoBERTa
plt.subplot(2, 2, 1)
plt.scatter(df_sample['vader_compound'], df_sample['roberta_compound'], alpha=0.6)
plt.title('VADER vs RoBERTa')
plt.xlabel('VADER Compound Score')
plt.ylabel('RoBERTa Compound Score')
plt.axhline(y=0, color='k', linestyle='-', alpha=0.3)
plt.axvline(x=0, color='k', linestyle='-', alpha=0.3)
plt.grid(True, alpha=0.3)

# VADER vs Snowflake
plt.subplot(2, 2, 2)
plt.scatter(df_sample['vader_compound'], df_sample[snowflake_sentiment_col], alpha=0.6)
plt.title('VADER vs Snowflake')
plt.xlabel('VADER Compound Score')
plt.ylabel('Snowflake Sentiment Score')
plt.axhline(y=0, color='k', linestyle='-', alpha=0.3)
plt.axvline(x=0, color='k', linestyle='-', alpha=0.3)
plt.grid(True, alpha=0.3)

# RoBERTa vs Snowflake
plt.subplot(2, 2, 3)
plt.scatter(df_sample['roberta_compound'], df_sample[snowflake_sentiment_col], alpha=0.6)
plt.title('RoBERTa vs Snowflake')
plt.xlabel('RoBERTa Compound Score')
plt.ylabel('Snowflake Sentiment Score')
plt.axhline(y=0, color='k', linestyle='-', alpha=0.3)
plt.axvline(x=0, color='k', linestyle='-', alpha=0.3)
plt.grid(True, alpha=0.3)

# Correlation heatmap
plt.subplot(2, 2, 4)
corr_data = df_sample[[snowflake_sentiment_col, 'vader_compound', 'roberta_compound']].corr()
sns.heatmap(corr_data, annot=True, cmap='coolwarm', vmin=-1, vmax=1)
plt.title('Correlation Between Models')

plt.tight_layout()
plt.show()

# 4. Agreement visualization
agreement_data = {
    'Pair': ['VADER-RoBERTa', 'VADER-Snowflake', 'RoBERTa-Snowflake', 'All Three'],
    'Agreement (%)': [vader_roberta_pct, vader_snowflake_pct, roberta_snowflake_pct, all_agree_pct]
}
agreement_df = pd.DataFrame(agreement_data)

plt.figure(figsize=(10, 6))
sns.barplot(x='Pair', y='Agreement (%)', data=agreement_df, palette='viridis')
plt.title('Agreement Between Sentiment Models')
plt.ylabel('Agreement (%)')
plt.ylim(0, 100)
for i, v in enumerate(agreement_df['Agreement (%)']):
    plt.text(i, v + 1, f"{v:.1f}%", ha='center')
plt.tight_layout()
plt.show()

# Save results to CSV
output_path = '/Users/a.nelson/Documents/issue_comment_data_folder/three_model_sentiment_comparison_200.csv'
df_sample.to_csv(output_path, index=False)
print(f"\nResults saved to '{output_path}'")




import pandas as pd
import matplotlib.pyplot as plt
import seaborn as sns
from transformers import pipeline
import torch
import time

# Check if CUDA is available and set device accordingly
device = 0 if torch.cuda.is_available() else -1
print(f"Device set to use {'cuda' if device == 0 else 'cpu'}")

# Initialize the RoBERTa sentiment analyzer
roberta_analyzer = pipeline(
    "sentiment-analysis",
    model="cardiffnlp/twitter-roberta-base-sentiment",
    device=device,
    max_length=512,
    truncation=True
)

# Load your data
file_path = '/Users/a.nelson/Documents/issue_comment_data_folder/sql_queries_for_pulling_data_180_days.csv'
df = pd.read_csv(file_path, low_memory=False)

# Print basic info
print(f"Dataset shape: {df.shape}")
print(f"Number of comments to analyze: {len(df)}")

# Identify the comment column
note_col = 'NOTE'
if note_col not in df.columns:
    raise ValueError(f"Column '{note_col}' not found in the CSV file")

print(f"Using column '{note_col}' for comment analysis")

# Function to analyze with RoBERTa
def analyze_with_roberta(text):
    if not isinstance(text, str) or pd.isna(text):
        return None, None, None, None, None
    
    try:
        # Truncate text if needed
        result = roberta_analyzer(text[:10000])[0]
        
        label = result['label']
        score = result['score']
        
        if label == 'LABEL_0':  # Negative
            compound_score = -score
        elif label == 'LABEL_1':  # Neutral
            compound_score = 0.0
        elif label == 'LABEL_2':  # Positive
            compound_score = score
        
        sentiment = 'positive' if compound_score >= 0.05 else ('negative' if compound_score <= -0.05 else 'neutral')
        
        return compound_score, 1.0 if label == 'LABEL_2' else 0.0, 1.0 if label == 'LABEL_0' else 0.0, 1.0 if label == 'LABEL_1' else 0.0, sentiment
    except Exception as e:
        print(f"Error analyzing with RoBERTa: {e}")
        return None, None, None, None, None

# Process in batches to show progress and avoid memory issues
batch_size = 100
start_time = time.time()

for i in range(0, len(df), batch_size):
    batch_end = min(i + batch_size, len(df))
    
    for j in range(i, batch_end):
        text = df.loc[j, note_col]
        
        # RoBERTa analysis
        roberta_compound, roberta_pos, roberta_neg, roberta_neu, roberta_sentiment = analyze_with_roberta(text)
        df.loc[j, 'roberta_compound'] = roberta_compound
        df.loc[j, 'roberta_positive'] = roberta_pos
        df.loc[j, 'roberta_negative'] = roberta_neg
        df.loc[j, 'roberta_neutral'] = roberta_neu
        df.loc[j, 'roberta_sentiment'] = roberta_sentiment
    
    # Print progress and estimated time remaining
    elapsed_time = time.time() - start_time
    progress = batch_end / len(df)
    estimated_total_time = elapsed_time / progress if progress > 0 else 0
    estimated_remaining = estimated_total_time - elapsed_time
    
    print(f"Processed {batch_end}/{len(df)} comments ({progress:.1%}) - Est. remaining: {estimated_remaining/60:.1f} minutes")

# Display summary statistics
print("\nSentiment Analysis Results:")
print(f"Total comments analyzed: {len(df)}")

# RoBERTa results
roberta_counts = df['roberta_sentiment'].value_counts()
print("\nRoBERTa Results:")
print(f"Positive comments: {roberta_counts.get('positive', 0)}")
print(f"Negative comments: {roberta_counts.get('negative', 0)}")
print(f"Neutral comments: {roberta_counts.get('neutral', 0)}")

# Create visualizations
plt.figure(figsize=(12, 6))

# Sentiment distribution
plt.subplot(1, 2, 1)
sns.countplot(x='roberta_sentiment', data=df, palette="viridis")
plt.title('RoBERTa Sentiment Distribution')
plt.ylabel('Count')

# Compound score distribution
plt.subplot(1, 2, 2)
plt.hist(df['roberta_compound'].dropna(), bins=20, alpha=0.7)
plt.title('RoBERTa Compound Scores')
plt.xlabel('Compound Score')
plt.axvline(x=0.05, color='g', linestyle='--', label='Positive Threshold')
plt.axvline(x=-0.05, color='r', linestyle='--', label='Negative Threshold')
plt.legend()

plt.tight_layout()
plt.savefig('/Users/a.nelson/Documents/issue_comment_data_folder/sentiment_distribution.png')
plt.show()

# Save results to CSV with all original columns plus sentiment
output_path = '/Users/a.nelson/Documents/issue_comment_data_folder/180_days_with_sentiment.csv'
df.to_csv(output_path, index=False)
print(f"\nResults saved to '{output_path}'")

