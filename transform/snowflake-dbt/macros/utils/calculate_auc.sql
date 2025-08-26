{% macro create_calculate_auc_function() %}
  CREATE OR REPLACE FUNCTION {{ target.database }}.{{ target.schema }}.calculate_auc(prediction_result_array ARRAY)
  RETURNS FLOAT
  LANGUAGE JAVASCRIPT
  AS
  $$
      // AUC calculation using trapezoidal rule on ROC curve
      var pairs = PREDICTION_RESULT_ARRAY.map(item => [item.predictions, item.results]);
      
      // Sort by predictions descending (highest predictions first)
      pairs.sort((a, b) => b[0] - a[0]);
      
      var positives = pairs.filter(p => p[1] === 1).length;
      var negatives = pairs.length - positives;
      
      if (positives === 0 || negatives === 0) return null;
      
      var auc = 0;
      var tp = 0, fp = 0;
      var prev_tpr = 0, prev_fpr = 0;
      
      for (var i = 0; i < pairs.length; i++) {
          if (pairs[i][1] === 1) {
              tp++;
          } else {
              fp++;
          }
          
          var tpr = tp / positives;
          var fpr = fp / negatives;
          
          // Trapezoidal rule: area = width * average_height
          auc += (fpr - prev_fpr) * (tpr + prev_tpr) / 2;
          
          prev_tpr = tpr;
          prev_fpr = fpr;
      }
      
      return auc;
  $$
{% endmacro %}