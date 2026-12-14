%% Fig. 4.5.1b: Domino Prefetcher Quality Metrics and Speedup (WL-1..WL-4)
clear; clc; close all;

labels   = {'WL-1 (Pointer)', 'WL-2 (Divergent)', 'WL-3 (HighLat)', 'WL-4 (Control)'};
cov_pct  = [93.8, 61.5, 87.5, 0.0];
acc_pct  = [88.2, 61.5, 93.3, 100.0];
over_pct = [12.5, 38.5, 6.2,  0.0];
speedup  = [1.13, 1.05, 1.26, 1.00];

figure;

yyaxis left
b = bar([cov_pct; acc_pct; over_pct]');
ylabel('Percentage (%)');
ylim([0 125]);
for k = 1:3
    text(b(k).XEndPoints, b(k).YEndPoints + 2.5, compose('%.1f%%', b(k).YEndPoints), ...
         'HorizontalAlignment', 'center');
end

yyaxis right
plot(1:4, speedup, '--o');
ylabel('Speedup (x)');
ylim([0.75 1.48]);
xticks(1:4);
xticklabels(labels);
title('Domino Prefetcher Quality Metrics (WL-1 to WL-4)');
legend('Miss Coverage (%)', 'Prefetch Accuracy (%)', 'Overprediction (%)', 'Speedup (x)');
grid on;
for i = 1:4
    text(i, speedup(i) + 0.05, sprintf('%.2fx', speedup(i)), ...
         'HorizontalAlignment', 'center');
end
