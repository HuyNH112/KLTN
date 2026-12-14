%% Fig. 4.5.2: Execution Cycles, D-Cache Hit Rate, and Avg Load Latency vs AXI4 Latency
clear; clc; close all;

profiles = {'NO\_WAIT', 'FIXED\_WAIT', 'LONG\_WAIT', 'RANDOM\_WAIT'};
cycles   = [5258, 8019, 11112, 8479];
dc_hit   = [62.34, 69.62, 68.35, 69.30];
ld_lat   = [5.26,  6.66,  8.85,  9.03];

figure;

subplot(1, 2, 1);
b1 = bar(cycles);
xticks(1:4);
xticklabels(profiles);
ylabel('Total Execution Cycles');
title('(a) Total Cycles vs. AXI4 Latency');
grid on;
ylim([0 13200]);
text(b1.XEndPoints, b1.YEndPoints + 300, string(cycles), ...
     'HorizontalAlignment', 'center');

subplot(1, 2, 2);
yyaxis left
b2 = bar(dc_hit);
ylabel('D-Cache Hit Rate (%)');
ylim([50 82]);
text(b2.XEndPoints, b2.YEndPoints + 1.0, compose('%.2f%%', dc_hit), ...
     'HorizontalAlignment', 'center');

yyaxis right
plot(1:4, ld_lat, '--s');
ylabel('Average Load Latency (Cycles)');
ylim([3.5 13.8]);
xticks(1:4);
xticklabels(profiles);
title('(b) D-Cache Hit Rate and Avg Load Latency');
legend('D-Cache Hit Rate (%)', 'Avg Load Latency (Cycles)');
grid on;
for i = 1:4
    text(i, ld_lat(i) - 0.7, sprintf('%.2f', ld_lat(i)), ...
         'HorizontalAlignment', 'center');
end
