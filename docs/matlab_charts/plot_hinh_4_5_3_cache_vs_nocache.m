%% Fig. 4.5.3: No-Cache vs. L1 Cache (PF = 0) vs. L1 Cache + Domino (PF = 1)
clear; clc; close all;

profiles = {'BRAM (0+0)', 'FAST\_L2 (1+2)', 'L2\_SRAM (3+6)', 'SDRAM (6+14)', 'DDR3 (10+20)'};
cyc_nc   = [5225, 10440, 20842, 39911, 57259];
cyc_pf0  = [4879,  5345,  8471, 10102, 12735];
cyc_pf1  = [5193,  5564,  7954,  9338, 11773];

sp_pf0   = [1.07, 1.95, 2.46, 3.95, 4.50];
sp_pf1   = [1.01, 1.88, 2.62, 4.27, 4.86];

figure;

subplot(1, 2, 1);
bar([cyc_nc; cyc_pf0; cyc_pf1]');
xticks(1:5);
xticklabels(profiles);
xtickangle(15);
ylabel('Total Execution Cycles');
title('(a) Execution Cycles Comparison');
legend('No-Cache', 'L1 Cache (PF = 0)', 'L1 Cache + Domino (PF = 1)');
grid on;

subplot(1, 2, 2);
hold on;
plot(1:5, sp_pf0, '--s');
plot(1:5, sp_pf1, '-o');
hold off;
xticks(1:5);
xticklabels(profiles);
xtickangle(15);
ylabel('Speedup over No-Cache (x)');
title('(b) Speedup over No-Cache');
legend('L1 Cache (PF = 0)', 'L1 Cache + Domino (PF = 1)');
grid on;
for i = 1:5
    text(i, sp_pf1(i) + 0.2, sprintf('%.2fx', sp_pf1(i)), ...
         'HorizontalAlignment', 'center');
end
