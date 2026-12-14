%% Fig. 4.5.1a: L1-D Read Misses, Execution Cycles, and Domino Speedup (WL-1..WL-4)
clear; clc; close all;

labels   = {'WL-1 (Pointer)', 'WL-2 (Divergent)', 'WL-3 (HighLat)', 'WL-4 (Control)'};
miss_pf0 = [16, 13, 16, 8];
miss_pf1 = [1,  5,  2,  8];
cyc_pf0  = [2502, 2153, 3922, 812];
cyc_pf1  = [2216, 2057, 3124, 812];
speedup  = [1.13, 1.05, 1.26, 1.00];

figure;

subplot(1, 2, 1);
b1 = bar([miss_pf0; miss_pf1]');
xticks(1:4);
xticklabels(labels);
ylabel('L1-D Read Misses');
title('(a) L1-D Read Misses');
legend('Domino OFF (PF = 0)', 'Domino ON (PF = 1)');
grid on;
ylim([0 22]);
for k = 1:2
    text(b1(k).XEndPoints, b1(k).YEndPoints + 0.5, string(b1(k).YEndPoints), ...
         'HorizontalAlignment', 'center');
end

subplot(1, 2, 2);
yyaxis left
b2 = bar([cyc_pf0; cyc_pf1]');
ylabel('Execution Cycles');
ylim([0 5800]);
for k = 1:2
    text(b2(k).XEndPoints, b2(k).YEndPoints + 120, string(b2(k).YEndPoints), ...
         'HorizontalAlignment', 'center');
end

yyaxis right
plot(1:4, speedup, '-o');
ylabel('Speedup (x)');
ylim([0.50 1.45]);
xticks(1:4);
xticklabels(labels);
title('(b) Execution Cycles and Speedup');
legend('Cycles (PF = 0)', 'Cycles (PF = 1)', 'Speedup');
grid on;
for i = 1:4
    text(i, speedup(i) + 0.05, sprintf('%.2fx', speedup(i)), ...
         'HorizontalAlignment', 'center');
end
